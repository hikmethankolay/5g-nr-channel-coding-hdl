function [res, rows, cyc, X, Y] = runSetup(f, cfg, nout, pNext)
%runSetup Drives a setup core handle f (idle, done, err, results ..) through the configurations back to back
%   cfg  : one cell row of port values per run.  nout: number of outputs
%   pNext: probability of next = 1. [] for a core without a row stream, otherwise outputs 15 and 16 are
%          out_valid and out_last
%   res  : outputs in the done cycle, one row per run.  rows: outputs from 15 on of the rows taken, one cell per run
%   cyc  : cycles from start to done.  X/Y: one row of input/output values per clock cycle (for rtlCheck)
n = size(cfg,1);  res = zeros(n, nout);  rows = cell(n,1);  cyc = zeros(n,1);
stream = ~isempty(pNext);  y = cell(1,nout);  X = [];  Y = [];
if nargout > 3, X = zeros(1000*n, 1+size(cfg,2)+stream);  Y = zeros(1000*n, nout); end
b = 0;  t = 0;  t0 = 0;                                  % b: configuration accepted last
while true
    t = t + 1;
    assert(t - t0 < 1e5, 'runSetup:hang', 'core did not finish configuration %d', b);
    s = b < n;  p = min(b+1, n);                         % start stays high while the core is busy
    a = {};  if stream, a = {rand < pNext}; end
    [y{:}] = f(s, cfg{p,:}, a{:});
    if nargout > 3
        X(t,:) = [s, cellfun(@double, cfg(p,:)), cellfun(@double, a)];  Y(t,:) = cellfun(@double, y);
    end
    if y{2}, res(b,:) = cellfun(@double, y);  cyc(b) = t - t0; end
    if stream && y{15} && a{1}
        rows{b}(end+1,:) = cellfun(@double, y(15:end));
    end
    if stream && b > 0, assert(isequal(cellfun(@double, y(4:14)), res(b,4:14)) || cyc(b) == 0, 'outputs do not hold'); end
    if y{1}
        if ~s, break, end
        b = b + 1;  t0 = t;
    end
end
X = X(1:min(t,end),:);  Y = Y(1:min(t,end),:);
end
