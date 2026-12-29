function dciWidthCheck(c, varargin)
%dciWidthCheck Checks configuration values: dciWidthCheck(c, name, allowed values, name, allowed values, ...)
for k = 1:2:numel(varargin)
    assert(all(ismember(c.(varargin{k}), varargin{k+1}), 'all'), 'dci:config', '%s must be in %s', ...
        varargin{k}, strjoin(string(varargin{k+1}), ' '));
end
end
