function report = validate_wg_config(input)
%VALIDATE_WG_CONFIG Validate WireGuard config text (or a file path).
%   report = validate_wg_config(cfgText)
%   report = validate_wg_config('wg0.conf')   % existing file is read
%
%   report.isValid   logical, true when there are no errors
%   report.errors    cellstr of problems that break wg-quick
%   report.warnings  cellstr of likely mistakes
%   report.peers     number of [Peer] sections
%
%   Checks: [Interface] with PrivateKey+Address, at least one [Peer]
%   with PublicKey+AllowedIPs, 44-char base64 keys, CIDR syntax for
%   Address/AllowedIPs (via validate_cidr), Endpoint host:port,
%   numeric ListenPort/PersistentKeepalive, unknown sections/keys,
%   duplicate AllowedIPs across peers.

if ischar(input) && isfile(input)
    text = fileread(input);
else
    text = char(input);
end
errors = {};
warnings = {};
section = '';
seenInterface = false;
hasPrivate = false;
hasAddress = false;
peers = 0;
peerHasPublic = false;
peerHasAllowed = false;
peerHasEndpoint = false;
allAllowed = {};

lines = strsplit(text, newline);
for i = 1:numel(lines)
    line = strtrim(lines{i});
    if isempty(line) || startsWith(line, '#') || startsWith(line, ';')
        continue;
    end
    if startsWith(line, '[')
        if strcmp(section, 'peer')
            [errors, warnings] = check_peer(errors, warnings, ...
                peerHasPublic, peerHasAllowed, peerHasEndpoint);
        end
        closeBracket = strfind(line, ']');
        if isempty(closeBracket) || closeBracket(1) <= 2
            errors{end + 1} = ['malformed section header: ' line]; %#ok<AGROW>
            continue;
        end
        section = lower(strtrim(line(2:closeBracket(1) - 1)));
        switch section
            case 'interface'
                if seenInterface
                    warnings{end + 1} = 'duplicate [Interface] section'; %#ok<AGROW>
                end
                seenInterface = true;
            case 'peer'
                peers = peers + 1;
                peerHasPublic = false;
                peerHasAllowed = false;
                peerHasEndpoint = false;
            otherwise
                warnings{end + 1} = ['unknown section [' section ']']; %#ok<AGROW>
        end
        continue;
    end
    eq = strfind(line, '=');
    if isempty(eq)
        errors{end + 1} = ['expected "key = value": ' line]; %#ok<AGROW>
        continue;
    end
    key = lower(strtrim(line(1:eq(1) - 1)));
    value = strtrim(line(eq(1) + 1:end));
    if isempty(value)
        errors{end + 1} = ['empty value for key ' key]; %#ok<AGROW>
        continue;
    end
    switch section
        case 'interface'
            switch key
                case 'privatekey'
                    hasPrivate = true;
                    if ~is_wg_key(value)
                        warnings{end + 1} = 'PrivateKey is not a 44-char base64 key'; %#ok<AGROW>
                    end
                case 'address'
                    hasAddress = true;
                    entries = strtrim(strsplit(value, ','));
                    for j = 1:numel(entries)
                        if ~validate_cidr(entries{j})
                            errors{end + 1} = ['Address is not a CIDR: ' entries{j}]; %#ok<AGROW>
                        end
                    end
                case 'listenport'
                    n = str2double(value);
                    if isnan(n) || n < 1 || n > 65535
                        errors{end + 1} = ['ListenPort out of range: ' value]; %#ok<AGROW>
                    end
                case {'dns', 'mtu', 'table', 'preup', 'postup', ...
                        'predown', 'postdown', 'saveconfig', 'fwmark'}
                    % known optional keys
                otherwise
                    warnings{end + 1} = ['unknown [Interface] key: ' key]; %#ok<AGROW>
            end
        case 'peer'
            switch key
                case 'publickey'
                    peerHasPublic = true;
                    if ~is_wg_key(value)
                        warnings{end + 1} = 'PublicKey is not a 44-char base64 key'; %#ok<AGROW>
                    end
                case 'presharedkey'
                    if ~is_wg_key(value)
                        warnings{end + 1} = 'PresharedKey is not a 44-char base64 key'; %#ok<AGROW>
                    end
                case 'allowedips'
                    peerHasAllowed = true;
                    entries = strtrim(strsplit(value, ','));
                    for j = 1:numel(entries)
                        if ~validate_cidr(entries{j})
                            errors{end + 1} = ['AllowedIPs is not a CIDR: ' entries{j}]; %#ok<AGROW>
                        elseif any(strcmp(allAllowed, entries{j}))
                            warnings{end + 1} = ['duplicate AllowedIPs: ' entries{j}]; %#ok<AGROW>
                        else
                            allAllowed{end + 1} = entries{j}; %#ok<AGROW>
                        end
                    end
                case 'endpoint'
                    peerHasEndpoint = true;
                    if isempty(regexp(value, '^.+:\d+$', 'once'))
                        errors{end + 1} = ['Endpoint must be host:port: ' value]; %#ok<AGROW>
                    end
                case 'persistentkeepalive'
                    n = str2double(value);
                    if isnan(n) || n < 0 || n > 65535
                        errors{end + 1} = ['PersistentKeepalive out of range: ' value]; %#ok<AGROW>
                    end
                otherwise
                    warnings{end + 1} = ['unknown [Peer] key: ' key]; %#ok<AGROW>
            end
        otherwise
            errors{end + 1} = ['key outside [Interface]/[Peer]: ' key]; %#ok<AGROW>
    end
end
if strcmp(section, 'peer')
    [errors, warnings] = check_peer(errors, warnings, ...
        peerHasPublic, peerHasAllowed, peerHasEndpoint);
end
if ~seenInterface
    errors{end + 1} = 'missing [Interface] section';
else
    if ~hasPrivate
        errors{end + 1} = '[Interface] has no PrivateKey';
    end
    if ~hasAddress
        errors{end + 1} = '[Interface] has no Address';
    end
end
if peers == 0
    errors{end + 1} = 'no [Peer] section';
end
report = struct('isValid', isempty(errors), 'errors', {errors}, ...
                'warnings', {warnings}, 'peers', peers);
end

function [errors, warnings] = check_peer(errors, warnings, ...
        hasPublic, hasAllowed, hasEndpoint)
if ~hasPublic
    errors{end + 1} = '[Peer] has no PublicKey';
end
if ~hasAllowed
    errors{end + 1} = '[Peer] has no AllowedIPs';
end
if ~hasEndpoint
    warnings{end + 1} = ...
        '[Peer] has no Endpoint (normal for server-side peers)';
end
end

function tf = is_wg_key(s)
tf = numel(s) == 44 && s(end) == '=' && ...
    isempty(regexp(s, '[^A-Za-z0-9+/=]', 'once'));
end
