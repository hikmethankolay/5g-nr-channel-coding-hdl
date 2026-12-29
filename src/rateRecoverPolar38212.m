function d = rateRecoverPolar38212(f, K, N, iBIL, lim)
%rateRecoverPolar38212 Receiver side of TS 38.212 clause 5.4.1
%   f: E-by-1 soft values, positive means bit 0.  d: N-by-1 soft values for the decoder.
%   Punctured positions are 0 (unknown), shortened ones are +lim (known to be bit 0).
%   Repetitions are added in arrival order, clipping to [-lim-1, lim] after every addition.
%   lim: 31 by default, the range of the sfix6 hardware.
if nargin < 5, lim = 31; end
E = numel(f);
d = zeros(N,1);
if E < N && K/E > 7/16, d(:) = lim; end
a = rateMatchPolarIndex(N, K, E, iBIL) + 1;
if E < N
    d(a) = f;
else
    for k = 1:E
        d(a(k)) = min(max(d(a(k)) + f(k), -lim-1), lim);
    end
end
end
