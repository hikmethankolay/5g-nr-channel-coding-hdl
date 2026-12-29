%smallBlockBler Block error rate of the 6-bit integer decoder and of nrUCIDecode with floating-point LLRs
%   QPSK over AWGN, scrambling included, E = 32 coded bits (K >= 3) or 12 coded bits (K <= 2)
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src'));  rng(2,'twister');
n = 20000;
fprintf(' K   E  EsN0(dB)  integer   nrUCIDecode\n');
for cfg = [1 2 3 6 11 11 11; 12 12 32 32 32 32 32; -2 0 -4 -2 -2 0 1]
    K = cfg(1);  E = cfg(2);  s = 10^(-cfg(3)/20);                  % noise standard deviation per bit
    c = randi([0 1], K, n);
    f = smallBlockEncode38212(c, E, 2);
    scr = randi([0 1], E, n);
    y = f == -2;  yPrev = [y(2:end,:); false(1,n)];
    b = mod(max(f,0) + scr, 2);  b(y) = b(yPrev);  scr(y) = scr(yPrev);   % TS 38.211 clause 6.3.1.1
    llr = 2*(1 - 2*b + s*randn(E,n))/s^2 .* (1 - 2*scr);
    q = max(min(round(4*llr), 31), -31);
    err = any(smallBlockDecode38212(q, K, 2) ~= c, 1);
    ref = false(1,n);
    for k = 1:n
        d = nrUCIDecode(llr(:,k), K, 'QPSK');  ref(k) = any(double(d(:,1)) ~= c(:,k));
    end
    fprintf('%2d  %2d   %5.1f    %.5f    %.5f\n', K, E, cfg(3), mean(err), mean(ref));
end
