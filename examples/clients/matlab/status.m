function status()
%STATUS Check the secure-vpn-panel agent health and status from MATLAB.
%   Reads SVP_AGENT_URL (default http://127.0.0.1:8787) and
%   SVP_AGENT_TOKEN from the environment, calls GET /api/health
%   (no auth) and GET /api/status (Bearer token), and prints the
%   JSON responses.
%
%   Run interactively:  status
%   Run in batch:       matlab -batch "status"

base = getenv('SVP_AGENT_URL');
if isempty(base)
    base = 'http://127.0.0.1:8787';
end
base = regexprep(base, '/+$', '');   % strip trailing slashes
token = getenv('SVP_AGENT_TOKEN');

% --- Liveness check (public endpoint) -----------------------------------
try
    health = webread([base '/api/health'], weboptions('Timeout', 15));
    fprintf('health: %s\n', jsonencode(health));
catch err
    fprintf(2, 'health check failed: %s\n', err.message);
    return
end

% --- Authenticated status -----------------------------------------------
if isempty(token)
    fprintf(2, 'SVP_AGENT_TOKEN is not set; skipping /api/status.\n');
    return
end

opts = weboptions('Timeout', 15, ...
    'HeaderFields', {'Authorization', ['Bearer ' token]});
try
    s = webread([base '/api/status'], opts);
    fprintf('status: %s\n', jsonencode(s));
catch err
    % webread raises on HTTP errors too (e.g. 401 for a wrong token).
    fprintf(2, 'status check failed: %s\n', err.message);
end
end
