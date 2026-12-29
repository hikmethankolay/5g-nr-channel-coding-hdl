function [out, info, X, Y] = runCore(f, cfg, in)
%runCore Drives one block through an LDPC core handle f, with random input gaps
%   cfg: {bg2, zc} for the encoder, {bg2, zc, max_iter} for the decoder
%   out: output bits, X/Y: one row of input/output values per clock cycle (for rtlCheck)
enc = numel(cfg) == 2;  nc = numel(cfg);  idx = 1;  started = false;
X = zeros(2e5, nc+3);  Y = zeros(2e5, 5 + 2*~enc);
if enc, z = false; else, z = fi(0,1,6,0); end
for t = 1:4e6
    v = idx <= numel(in) && rand < 0.95;
    x = z;
    if v, x(:) = in(idx); end
    y = cell(1, size(Y,2));
    [y{:}] = f(~started, cfg{:}, x, v);
    X(t,:) = [~started, cellfun(@double,cfg), double(x), v];
    Y(t,:) = cellfun(@double, y);
    started = started || y{1};
    idx = idx + double(v && y{2});
    if y{5}, break, end
end
assert(y{5} == 1, 'ldpc:hang', 'core did not finish');
X = X(1:t,:);  Y = Y(1:t,:);
out = Y(Y(:,4) == 1, 3);
info.cycles = t;
if ~enc, info.ok = Y(t,6); info.iter = Y(t,7); end
end
