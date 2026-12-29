%smallBlockDtx False alarm and miss rates of "nothing sent" detection with the metric peak^2/energy
%   QPSK over AWGN with scrambling, 6-bit soft bits. The receiver scales its soft bits for the listed Es/N0 in
%   both cases. The threshold is the 99% point of the metric for noise alone, taken from other random blocks.
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src'));  rng(3,'twister');
n = 40000;
fprintf(' K    E  EsN0(dB)  threshold  false alarm  missed   wrong message, not missed\n');
for cfg = [1 1 1 2 2 2 3 3 3 6 6 6 11 11 11 11; 12 12 48 12 12 48 32 32 96 32 32 96 32 32 32 96; -2 1 -8 0 3 -6 -4 -1 -9 -2 1 -7 -2 1 3 -4]
    K = cfg(1);  E = cfg(2);  s = 10^(-cfg(3)/20);
    [m0, ~] = blocks(K, E, s, n, false);  T = sort(m0);  T = T(ceil(0.99*n));
    [m0, ~] = blocks(K, E, s, n, false);  [m1, wrong] = blocks(K, E, s, n, true);
    fprintf('%2d  %3d   %5.1f    %6.2f     %.4f      %.4f    %.4f\n', K, E, cfg(3), T, mean(m0 > T), mean(m1 <= T), mean(m1 > T & wrong));
end
function [metric, wrong] = blocks(K, E, s, n, sent)
metric = zeros(1,n);  wrong = false(1,n);
for k = 1:4000:n                                        % parts, because K = 11 correlates with 2048 codewords
    j = k:k+3999;  c = randi([0 1], K, 4000);
    f = smallBlockEncode38212(c, E, 2);  scr = randi([0 1], E, 4000);
    y = f == -2;  yPrev = [y(2:end,:); false(1,4000)];
    b = mod(max(f,0) + scr, 2);  b(y) = b(yPrev);  scr(y) = scr(yPrev);    % TS 38.211 clause 6.3.1.1
    llr = 2*(sent*(1 - 2*b) + s*randn(E,4000))/s^2 .* (1 - 2*scr);
    [d, peak, energy] = smallBlockDecode38212(max(min(round(4*llr), 31), -31), K, 2);
    metric(j) = peak.^2 ./ max(energy, 1);  wrong(j) = any(d ~= c, 1);
end
end
