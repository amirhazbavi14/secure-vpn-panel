function [tf, info] = validate_cidr(cidr)
%VALIDATE_CIDR Check an IPv4 or IPv6 CIDR string.
%   tf = validate_cidr('10.8.0.2/32')        % true
%   tf = validate_cidr('0.0.0.0/0')          % true
%   tf = validate_cidr('fd00::2/128')        % true
%   tf = validate_cidr('10.8.0.300/32')      % false
%   [tf, info] = validate_cidr('10.8.0.0/24')
%       info.family = 4, info.prefix = 24, info.hosts = 254
%       (usable hosts; /31 -> 2 per RFC 3021, /32 -> 1)

info = struct('family', 0, 'prefix', -1, 'hosts', 0);
tf = false;
if ~ischar(cidr) && ~isstring(cidr)
    return;
end
parts = strsplit(strtrim(char(cidr)), '/');
if numel(parts) ~= 2
    return;
end
addr = strtrim(parts{1});
prefix = str2double(strtrim(parts{2}));
if isnan(prefix) || prefix ~= fix(prefix) || prefix < 0
    return;
end
if contains(addr, ':')
    % IPv6: hex groups separated by ':', at most one '::' compression.
    if prefix > 128
        return;
    end
    if numel(strfind(addr, '::')) > 1
        return;
    end
    groups = strsplit(addr, ':');
    nonempty = groups(~cellfun(@isempty, groups));
    if numel(nonempty) > 8
        return;
    end
    for i = 1:numel(nonempty)
        g = nonempty{i};
        if numel(g) > 4 || ~isempty(regexp(g, '[^0-9A-Fa-f]', 'once'))
            return;
        end
    end
    if ~contains(addr, '::') && numel(nonempty) ~= 8
        return;
    end
    info.family = 6;
    info.prefix = prefix;
    info.hosts = 2 ^ (128 - prefix);
    tf = true;
else
    octets = strsplit(addr, '.');
    if numel(octets) ~= 4 || prefix > 32
        return;
    end
    for i = 1:4
        n = str2double(octets{i});
        if isnan(n) || n ~= fix(n) || n < 0 || n > 255 || ...
                isempty(regexp(octets{i}, '^\d+$', 'once'))
            return;
        end
    end
    info.family = 4;
    info.prefix = prefix;
    if prefix == 32
        info.hosts = 1;
    elseif prefix == 31
        info.hosts = 2;
    else
        info.hosts = 2 ^ (32 - prefix) - 2;
    end
    tf = true;
end
end
