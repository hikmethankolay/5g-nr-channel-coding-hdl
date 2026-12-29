function [bits, ok, iter] = decode38212(llr, bgn, maxIter)
%decode38212 Layered normalized min-sum decoder, bit-exact model of ldpc_decoder_hdl
%   llr : N-by-1 integers in [-31,31], positive = bit 0. Fillers: +31, punctured: 0.
%   bits: K-by-1 hard decisions, ok: H*c=0 held through one full iteration.
%   Word lengths: LLR 6 bit, posterior 8 bit (+-127), check magnitude 5 bit, scale 3/4.
Kb = 22 - 12*(bgn==2);
Zc = numel(llr) / (66 - 16*(bgn==2));
[edges, Kb, M] = ldpcBaseGraph(bgn, Zc);
assert(all(abs(llr) <= 31 & llr == round(llr)), 'ldpc:llr', 'LLRs must be integers in [-31,31]');
L = [zeros(Zc,2), reshape(llr, Zc, Kb+M-2)];
R = zeros(Zc, size(edges,1));
rows = arrayfun(@(i) find(edges(:,1)==i).', 0:M-1, 'UniformOutput', false);
for iter = 1:maxIter
    ok = true;
    for i = 1:M
        E = rows{i};  n = numel(E);
        idx = mod((0:Zc-1).' + edges(E,3).', Zc) + 1 + Zc*edges(E,2).';
        Lold = L(idx);
        Q = Lold - R(:,E);
        mag = min(abs(Q), 31);
        [m1, pos] = min(mag, [], 2);
        mag(sub2ind([Zc n], (1:Zc).', pos)) = 31;
        m2 = min(mag, [], 2);
        neg = Q < 0;
        m = repmat(m1, 1, n);
        m(sub2ind([Zc n], (1:Zc).', pos)) = m2;
        r = floor(3*m/4) .* (1 - 2*xor(neg, mod(sum(neg,2),2)));
        Lnew = max(min(Q + r, 127), -127);
        ok = ok && ~any(mod(sum(Lold<0,2),2)) && isequal(Lold<0, Lnew<0);
        R(:,E) = r;
        L(idx) = Lnew;
    end
    if ok, break, end
end
bits = double(reshape(L(:,1:Kb), [], 1) < 0);
end
