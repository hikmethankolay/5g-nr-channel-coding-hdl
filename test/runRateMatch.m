function [out, X, Y, cyc] = runRateMatch(f, cfg, in, zero, pValid)
%runRateMatch Drives code blocks back to back through ldpc_ratematch_hdl / ldpc_raterecover_hdl
%   cfg, in: one cell per block, configuration ports and input values. zero: input port type
%   pValid : probability of in_valid. start is raised as soon as idle allows, so a new block
%   begins while the last outputs of the previous one are still in the pipeline
%   out: one output vector per block, X/Y: one row of port values per cycle (for rtlCheck)
%   cyc: [start, first input, last input, first output, last output] cycle of every block
nb = numel(cfg);  nc = numel(cfg{1});  cap = 0;
for b = 1:nb, cap = cap + ceil(3*numel(in{b})/pValid) + 3*double(cfg{b}{end-7}) + 1000; end
X = zeros(cap, nc+3);  Y = zeros(cap, 5);
cfgd = cellfun(@(c) cellfun(@double, c), cfg, 'UniformOutput', false);
cyc = zeros(nb,5);  out = cell(1,nb);  y = cell(1,5);
tab = arrayfun(@(k) cast(k,'like',zero), -32:31, 'UniformOutput', false);   % fi construction is slow
b = 0;  idx = 1;  done = 0;  o = 0;  s = 1;            % b: block in the core, s: block on the ports
for t = 1:cap
    v = b > 0 && idx <= numel(in{b}) && rand < pValid;
    xd = 0;
    if v, xd = in{b}(idx); end
    x = tab{xd+33};
    st = b < nb;  s = min(b+1, nb);
    [y{:}] = f(st, cfg{s}{:}, x, v);
    X(t,:) = [st, cfgd{s}, xd, v];
    for k = 1:5, Y(t,k) = double(y{k}); end
    if v && y{2}
        if idx == 1, cyc(b,2) = t; end
        cyc(b,3) = t;  idx = idx + 1;
    end
    if y{4} && o == 0, cyc(done+1,4) = t;  o = t; end
    if y{5}
        done = done + 1;  cyc(done,5) = t;
        assert(all(Y(o:t,4) == 1), 'rm:gap', 'output of block %d is not contiguous', done);
        out{done} = Y(o:t,3);  o = 0;
        if done == nb, break, end
    end
    if st && y{1}, b = b + 1;  idx = 1;  cyc(b,1) = t; end
end
assert(done == nb, 'rm:hang', 'core finished %d of %d blocks', done, nb);
X = X(1:t,:);  Y = Y(1:t,:);
end
