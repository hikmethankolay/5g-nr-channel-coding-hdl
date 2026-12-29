function [a, ok] = uciDecode38212(llr, A, Qm)
%uciDecode38212 Receive side of uciEncode38212: E_UCI soft values to the A bits of one UCI sequence
%   llr: E-by-1 integers, -31 to 31, positive = bit 0, after descrambling.  A: 1 to 1706.
%   Qm : modulation order, only used for 1 or 2 bits.
%   a  : A-by-1 bits.  ok: 1-by-C, the CRC result of each code block. Up to 11 bits have no CRC: ok is 1-by-0.
%   Clauses 5.5, 5.4.1, 5.3.1 and 5.2.1 (5.3.3 up to 11 bits) of TS 38.212, undone in reverse order.
if A <= 11
    a = smallBlockDecode38212(llr(:), A, Qm);  ok = true(1,0);
    return
end
c = segmentUci38212(zeros(A,1), numel(llr));           % only for its size
[K, C] = size(c);  Er = floor(numel(llr)/C);  L = 6 + 5*(A > 19);
N = polarConstruct38212(K, Er, 10);
ok = false(1,C);
for r = 1:C                                            % a padding bit after the last block is ignored
    d = rateRecoverPolar38212(llr((r-1)*Er + (1:Er).'), K, N, true);
    [c(:,r), ok(r)] = polarDecode38212(d, K, Er, double(L == 11));
end
a = reshape(c(1:K-L,:), [], 1);
a = a(end-A+1:end);                                    % drops the leading 0 of an odd A with two blocks
end
