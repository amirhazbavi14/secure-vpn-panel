function body = subscription_body(links, format)
%SUBSCRIPTION_BODY Build a /sub/<token> response body from share links.
%   body = subscription_body(links)              % 'plain' (default)
%   body = subscription_body(links, 'plain')     % base64 of links
%   body = subscription_body(links, 'clash')     % Clash YAML skeleton
%   body = subscription_body(links, 'singbox')   % sing-box JSON skeleton
%
%   links is a cellstr (or string array) of share links, one per
%   server, e.g. {'vless://...', 'trojan://...', 'ss://...'}.
%
%   'plain' is the interoperable format every client accepts: the
%   newline-joined links, base64-encoded. 'clash'/'singbox' emit a
%   valid config skeleton with the links recorded as comments /
%   metadata: converting each share link into a native proxy/outbound
%   object is protocol-specific parsing that belongs in the panel
%   backend, so this function does not pretend to have done it.

if nargin < 2 || isempty(format)
    format = 'plain';
end
if isstring(links)
    links = cellstr(links);
end
links = links(~cellfun(@(s) isempty(strtrim(s)), links));
if isempty(links)
    error('subscription_body:empty', 'At least one share link is required.');
end

switch lower(format)
    case 'plain'
        joined = [strjoin(links, newline) newline];
        body = matlab.net.base64encode(joined);
    case 'raw'
        body = [strjoin(links, newline) newline];
    case 'clash'
        lines = {'# Secure VPN Panel subscription (Clash)', ...
            '# Share links are listed as comments; convert each into a', ...
            '# proxies: entry with your panel backend before serving.', ...
            'mixed-port: 7890', 'allow-lan: false', 'mode: rule', ...
            'log-level: info', 'proxies: []', 'proxy-groups:', ...
            '  - name: PROXY', '    type: select', '    proxies: [DIRECT]', ...
            'rules:', '  - MATCH,PROXY'};
        for i = 1:numel(links)
            lines{end + 1} = ['# link: ' links{i}]; %#ok<AGROW>
        end
        body = [strjoin(lines, newline) newline];
    case 'singbox'
        doc = struct( ...
            'log', struct('level', 'info'), ...
            'outbounds', {{struct('type', 'direct', 'tag', 'direct')}}, ...
            'route', struct('final', 'direct'));
        body = jsonencode(doc, 'PrettyPrint', true);
        % JSON has no comments; links ride along in a trailing note
        % that must be stripped before serving to sing-box itself.
        body = [body newline '% share links (strip before serving):' newline ...
            strjoin(links, newline) newline];
    otherwise
        error('subscription_body:format', ...
            'format must be plain, clash or singbox');
end
end
