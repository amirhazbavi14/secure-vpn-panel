function code = status(varargin)
%STATUS Complete MATLAB client for the secure-vpn-panel agent API.
%   code = status('health')
%   code = status('status' | 'peers' | 'logs')
%   code = status('add-peer', pubkey, allowedIps [, name])
%   code = status('remove-peer', pubkey)
%   code = status('sub', token [, 'plain'|'clash'|'singbox'])
%   code = status('--help')
%
%   Reads SVP_AGENT_URL (default http://127.0.0.1:8787) and
%   SVP_AGENT_TOKEN from the environment. The token is sent as a
%   Bearer header on /api/* except public health and is never printed.
%   Exit-code convention: 0 ok, 1 request/HTTP failure, 2 usage error.
%   In batch mode:  matlab -batch "exit(status('health'))"
%
%   Uses matlab.net.http (R2016b+), no toolboxes required.
%   See also wg_config, validate_wg_config, subscription_body.

usage = strjoin({ ...
    'Usage: status <command> [args]' ...
    '  health | status | peers | logs' ...
    '  add-peer <pubkey> <allowed-ips> [name]' ...
    '  remove-peer <pubkey>' ...
    '  sub <token> [plain|clash|singbox]' ...
    '  --help' ...
    'Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN'}, ...
    newline);

if isempty(varargin) || any(strcmp(varargin{1}, {'-h', '--help', 'help'}))
    disp(usage);
    code = 2 * isempty(varargin);
    return;
end

base = getenv('SVP_AGENT_URL');
if isempty(base)
    base = 'http://127.0.0.1:8787';
end
base = regexprep(base, '/+$', '');
token = getenv('SVP_AGENT_TOKEN');

cmd = varargin{1};
args = varargin(2:end);
code = -1;
switch cmd
    case 'health'
        if isempty(args)
            code = request(base, token, 'GET', '/api/health', false, []);
        end
    case {'status', 'peers', 'logs'}
        if isempty(args)
            code = request(base, token, 'GET', ['/api/' cmd], true, []);
        end
    case 'add-peer'
        if numel(args) == 2 || numel(args) == 3
            payload = struct('public_key', args{1}, ...
                             'allowed_ips', args{2});
            if numel(args) == 3
                payload.name = args{3};
            end
            code = request(base, token, 'POST', '/api/peers', true, payload);
        end
    case 'remove-peer'
        if numel(args) == 1
            code = request(base, token, 'DELETE', ...
                ['/api/peers/' urlencode(args{1})], true, []);
        end
    case 'sub'
        if numel(args) == 1 || numel(args) == 2
            fmt = 'plain';
            if numel(args) == 2
                fmt = args{2};
            end
            if ~any(strcmp(fmt, {'plain', 'clash', 'singbox'}))
                fprintf(2, 'error: format must be plain, clash or singbox\n');
                code = 2;
                return;
            end
            code = request(base, token, 'GET', ...
                ['/sub/' urlencode(args{1}) '?format=' fmt], false, []);
        end
end
if code < 0
    fprintf(2, '%s\n', usage);
    code = 2;
end
end

function code = request(base, token, method, path, auth, payload)
if auth && isempty(token)
    fprintf(2, ['error: SVP_AGENT_TOKEN is not set ' ...
                '(required for this command)\n']);
    code = 2;
    return;
end
import matlab.net.http.*
headers = HeaderField('Accept', 'application/json');
if auth
    headers(end + 1) = HeaderField('Authorization', ['Bearer ' token]);
end
body = MessageBody.empty;
if ~isempty(payload)
    headers(end + 1) = HeaderField('Content-Type', 'application/json');
    body = MessageBody(jsonencode(payload));
end
req = RequestMessage(method, headers, body);
try
    resp = send(req, matlab.net.URI([base path]));
catch err
    fprintf(2, 'error: cannot reach agent at %s: %s\n', base, err.message);
    code = 1;
    return;
end
httpCode = double(resp.StatusCode);
data = resp.Body.Data;
if ischar(data) || isstring(data)
    shown = regexprep(char(data), '\n$', '');
elseif isempty(data)
    shown = '';
else
    % JSON bodies arrive already decoded into structs/arrays.
    shown = jsonencode(data, 'PrettyPrint', true);
end
if httpCode >= 200 && httpCode < 300
    if ~isempty(shown)
        disp(shown);
    end
    code = 0;
else
    clean = strtok(path, '?');
    fprintf(2, 'error: %s %s -> HTTP %d\n', method, clean, httpCode);
    if ~isempty(shown)
        fprintf(2, '%s\n', shown);
    end
    code = 1;
end
end

function out = urlencode(s)
% Percent-encode one path segment (RFC 3986 unreserved chars pass).
bytes = uint8(unicode2native(s, 'UTF-8'));
out = '';
for b = bytes
    c = char(b);
    if (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || ...
            (c >= '0' && c <= '9') || any(c == '-_.~')
        out(end + 1) = c; %#ok<AGROW>
    else
        out = [out sprintf('%%%02X', b)]; %#ok<AGROW>
    end
end
end
