function [c0, c1] = wusDecode38212(y0, K, y1, L1)
%wusDecode38212 Receiver for the bit blocks of TS 38.212 clause 7.4, bit-exact with wus_decoder_hdl
%   The specification defines only the transmitter; this receiver is ours.
%   y0: 2*E integers in [-32,31] for the OOK bits g0, positive = bit 0 (OFF). A common offset cancels.
%   y1: E*log2(L1) integers for the sequence modulation bits f1, positive = bit 0 (optional)
%   c0, c1: the K information bits decoded from each block
p = reshape(y0, 2, []);                                 % line code: g = (1-f, f)
c0 = smallBlockDecode38212(max(min(p(2,:) - p(1,:), 31), -31).', K, 1);
c1 = zeros(0,1);
if nargin > 2 && L1 > 1
    N1 = K + mod(-K, log2(L1));
    acc = zeros(N1,1);                                  % soft combining, 12 bits
    for n = 0:numel(y1)-1
        i = mod(n, N1) + 1;
        acc(i) = max(min(acc(i) + y1(n+1), 2047), -2047);
    end
    c1 = double(acc(N1-K+1:end) < 0);                   % uncoded; the padding in front is dropped
end
end
