function [Y, X] = runSoft(f, cfg, in, nout, valid, pValid)
%runSoft Drives a core with a 6-bit soft input through several blocks back to back
%   cfg: one cell row of configuration ports per block.  in{b}: soft values of block b (integers)
%   nout: number of outputs, the first two are idle and in_ready.  valid: columns of the valid outputs
%   pValid: probability of in_valid. Inputs carry random values whenever in_valid is 0.
%   Y/X: one row of output/input values per clock cycle (for rtlCheck)
nb = size(cfg,1);  b = 0;  i = 0;  t = 0;
cap = ceil(3*sum(cellfun(@numel, in))/pValid) + 1000*nb;
X = zeros(cap, size(cfg,2)+3);  Y = zeros(cap, nout);  y = cell(1,nout);
tab = arrayfun(@(k) fi(k,1,6,0), -32:31, 'UniformOutput', false);      % fi construction is slow
cfgd = cellfun(@double, cfg);
while true
    t = t + 1;
    assert(t <= cap, 'runSoft:hang', 'core did not finish block %d', b);
    s = b < nb;  p = min(b+1, nb);
    v = b > 0 && i < numel(in{max(b,1)}) && rand < pValid;
    if v, x = in{b}(i+1); else, x = randi([-32 31]); end
    [y{:}] = f(s, cfg{p,:}, tab{x+33}, v);
    X(t,:) = [s, cfgd(p,:), x, v];
    for k = 1:nout, Y(t,k) = double(y{k}); end
    i = i + (v && y{2});
    if y{1}
        if s, b = b + 1;  i = 0;
        elseif ~any(Y(t,valid)), break
        end
    end
end
X = X(1:t,:);  Y = Y(1:t,:);
end
