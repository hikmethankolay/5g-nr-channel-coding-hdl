function [g0, f1] = wusEncode38212(c, E, L1)
%wusEncode38212 Wake-up information coding, TS 38.212 clauses 7.4.1 to 7.4.3
%   c : K-by-1 information bits, K = 1..5, c_0 first
%   E : E_WUS = N_OS*M_LP/2 (7.4.2.1)
%   L1: number of overlaid sequences, a power of two. 1 = no sequence modulation
%   g0: 2*E bits of the first bit block (OOK).  f1: E*log2(L1) bits of the second (sequence modulation)
K = numel(c);  q = log2(L1);
assert(K >= 1 && K <= 5, 'wus:K', 'K must be 1..5');
assert(q >= 0 && q == round(q), 'wus:L1', 'L1 must be a power of two');
f0 = smallBlockEncode38212(c, E, 1);                    % 7.4.1 and 7.4.2.1
g0 = reshape([1-f0, f0].', [], 1);                      % 7.4.3
f1 = zeros(0,1);
if q > 0
    d1 = [zeros(mod(-K,q),1); c];                       % 7.4.2.2
    f1 = d1(mod((0:E*q-1).', numel(d1)) + 1);
end
end
