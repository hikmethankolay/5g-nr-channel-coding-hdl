function [out, X, Y, cyc] = runPolarBlocks(f, cfg, in, pGap)
%runPolarBlocks Drives a polar core handle f through several blocks back to back
%   cfg: one cell row of configuration ports per block.  in{b}: column of input values, its class
%   and type are those of the port.  pGap: probability of an input gap (default 0.1).
%   out{b}: outputs of block b.  X/Y: input/output values per clock cycle (for rtlCheck)
%   cyc(b,:): cycles from start to first in_ready, start to out_last, out_valid count span
%   idle may rise before the last output: o, the block being output, is counted by out_last.
%   start stays high while the core is busy, the inputs are random whenever in_valid is 0.
if nargin < 4, pGap = 0.1; end
nb = size(cfg,1);  out = cell(nb,1);  cyc = zeros(nb,3);
nmax = 3*sum(cellfun(@numel,in)) + 2e4*nb;
X = zeros(nmax, size(cfg,2)+3);  Y = zeros(nmax,5);
b = 0;  o = 1;  i = 0;  t = 0;  y = cell(1,5);  t0 = zeros(nb,1);  tr = zeros(nb,1);  tv = 0;
while o <= nb
    t = t + 1;
    assert(t <= nmax, 'runPolarBlocks:hang', 'core did not finish block %d', b);
    p = min(b+1, nb);
    v = b > 0 && i < numel(in{max(b,1)}) && rand >= pGap;
    if v, x = in{b}(i+1); else, x = in{p}(randi(numel(in{p}))); end
    s = b < nb;
    [y{:}] = f(s, cfg{p,:}, x, v);
    X(t,:) = [s, cellfun(@double, cfg(p,:)), double(x), v];
    Y(t,:) = cellfun(@double, y);
    i = i + (v && y{2});
    if y{2} && ~tr(b), tr(b) = t; end
    if y{4}
        if ~tv, tv = t; end
        out{o}(end+1,1) = double(y{3});
    end
    if y{5}
        cyc(o,:) = [tr(o)-t0(o), t-t0(o), t-tv+1];
        o = o + 1;  tv = 0;
    end
    if y{1} && s, b = b + 1;  i = 0;  t0(b) = t; end
end
X = X(1:t,:);  Y = Y(1:t,:);
end
