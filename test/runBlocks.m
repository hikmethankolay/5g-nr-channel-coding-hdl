function [Y, X] = runBlocks(f, cfg, in, nout)
%runBlocks Drives a bit-serial core handle f through several blocks back to back
%   cfg: one cell row of configuration ports per block.  in{b}: input bits of block b, one row
%   per transfer; an optional second column drives a port in_last after in_valid.
%   nout: number of outputs, the first two are idle and in_ready
%   start is held high with the next configuration while the core is busy, so the next block
%   starts on the first idle cycle. Inputs carry random values whenever in_valid is 0.
%   Y/X: one row of output/input values per clock cycle (for rtlCheck)
nb = size(cfg,1);  two = size(in{1},2) == 2;
b = 0;  i = 0;  t = 0;                               % b: block accepted last, i: bits taken from it
nmax = 2*sum(cellfun(@(x) size(x,1), in)) + 2e4*nb;
X = zeros(nmax, 1+size(cfg,2)+2+two);  Y = zeros(nmax, nout);
y = cell(1,nout);
while true
    t = t + 1;
    assert(t <= nmax, 'runBlocks:hang', 'core did not finish block %d', b);
    s = b < nb;  p = min(b+1, nb);
    v = b > 0 && i < size(in{max(b,1)},1) && rand < 0.9;
    if v, d = in{b}(i+1,:) == 1; else, d = rand(1,1+two) < 0.5; end
    if two, a = {d(1), v, d(2)}; else, a = {d, v}; end
    [y{:}] = f(s, cfg{p,:}, a{:});
    X(t,:) = [s, cellfun(@double, cfg(p,:)), cellfun(@double, a)];
    Y(t,:) = cellfun(@double, y);
    i = i + (v && y{2});
    if y{1}
        if s, b = b + 1;  i = 0;
        elseif ~any(Y(t,3:end)) || (Y(t-1,1) && ~Y(t,4)), break   % the second test: a status output may stay high
        end
    end
end
X = X(1:t,:);  Y = Y(1:t,:);
end
