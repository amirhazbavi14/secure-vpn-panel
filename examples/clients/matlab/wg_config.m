function text = wg_config(opts)
%WG_CONFIG Generate a WireGuard client config (the panel's format).
%   text = wg_config(struct( ...
%       'PrivateKey', '<44-char base64>', ...
%       'Address',    '10.8.0.2/32', ...
%       'PublicKey',  '<server 44-char base64>', ...
%       'Endpoint',   'vpn.example.com:51820', ...
%       'AllowedIPs', '0.0.0.0/0, ::/0'))
%
%   Optional fields: DNS, MTU, PresharedKey, PersistentKeepalive,
%   ListenPort. Required fields are validated with validate_cidr and
%   a base64 key check; invalid input raises an error listing every
%   problem instead of emitting a broken config. The result passes
%   validate_wg_config with no errors.
%
%   Example:
%     cfg = wg_config(opts);
%     fid = fopen('wg0.conf', 'w'); fwrite(fid, cfg); fclose(fid);

required = {'PrivateKey', 'Address', 'PublicKey', 'Endpoint', 'AllowedIPs'};
problems = {};
for i = 1:numel(required)
    if ~isfield(opts, required{i}) || isempty(opts.(required{i}))
        problems{end + 1} = ['missing required field: ' required{i}]; %#ok<AGROW>
    end
end
if isempty(problems)
    if ~is_wg_key(opts.PrivateKey)
        problems{end + 1} = 'PrivateKey is not a 44-char base64 key';
    end
    if ~is_wg_key(opts.PublicKey)
        problems{end + 1} = 'PublicKey is not a 44-char base64 key';
    end
    if isfield(opts, 'PresharedKey') && ~isempty(opts.PresharedKey) && ...
            ~is_wg_key(opts.PresharedKey)
        problems{end + 1} = 'PresharedKey is not a 44-char base64 key';
    end
    cidrs = strtrim(strsplit(opts.Address, ','));
    for i = 1:numel(cidrs)
        if ~validate_cidr(cidrs{i})
            problems{end + 1} = ['Address entry is not a CIDR: ' cidrs{i}]; %#ok<AGROW>
        end
    end
    cidrs = strtrim(strsplit(opts.AllowedIPs, ','));
    for i = 1:numel(cidrs)
        if ~validate_cidr(cidrs{i})
            problems{end + 1} = ['AllowedIPs entry is not a CIDR: ' cidrs{i}]; %#ok<AGROW>
        end
    end
    if isempty(regexp(opts.Endpoint, '^.+:\d+$', 'once'))
        problems{end + 1} = 'Endpoint must be host:port';
    end
end
if ~isempty(problems)
    error('wg_config:invalid', 'Invalid WireGuard config:\n%s', ...
        strjoin(problems, newline));
end

lines = {'[Interface]', ...
    ['PrivateKey = ' opts.PrivateKey], ...
    ['Address = ' opts.Address]};
if isfield(opts, 'DNS') && ~isempty(opts.DNS)
    lines{end + 1} = ['DNS = ' opts.DNS];
end
if isfield(opts, 'MTU') && ~isempty(opts.MTU)
    lines{end + 1} = sprintf('MTU = %d', opts.MTU);
end
if isfield(opts, 'ListenPort') && ~isempty(opts.ListenPort)
    lines{end + 1} = sprintf('ListenPort = %d', opts.ListenPort);
end
lines = [lines, {''}, {'[Peer]'}, ...
    {['PublicKey = ' opts.PublicKey]}];
if isfield(opts, 'PresharedKey') && ~isempty(opts.PresharedKey)
    lines{end + 1} = ['PresharedKey = ' opts.PresharedKey];
end
lines = [lines, ...
    {['Endpoint = ' opts.Endpoint]}, ...
    {['AllowedIPs = ' opts.AllowedIPs]}];
keepalive = 25;
if isfield(opts, 'PersistentKeepalive') && ~isempty(opts.PersistentKeepalive)
    keepalive = opts.PersistentKeepalive;
end
if keepalive > 0
    lines{end + 1} = sprintf('PersistentKeepalive = %d', keepalive);
end
text = [strjoin(lines, newline) newline];
end

function tf = is_wg_key(s)
tf = ischar(s) && numel(s) == 44 && s(end) == '=' && ...
    isempty(regexp(s, '[^A-Za-z0-9+/=]', 'once'));
end
