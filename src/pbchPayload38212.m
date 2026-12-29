function b = pbchPayload38212(mib, sfn, hrf, ext, Lmax, ncellid)
%pbchPayload38212 PBCH payload generation, scrambling and CRC, TS 38.212 clauses 7.1.1 to 7.1.3
%   mib: 24 bits of BCCH-BCH-Message.  sfn: system frame number.  hrf: half frame bit
%   ext: the three payload bits A+5, A+6, A+7 (A = 24) as a vector; their meaning depends on Lmax
%   Lmax: candidate SS/PBCH blocks in a half frame, 4 8 10 20 64.  ncellid: 0..1007
%   b: 56 bits, the input of the polar encoder
nssb = [0 0 1 2 3];  nssb = nssb([4 8 10 20 64] == Lmax);   % how many of ext are SSB index bits
ab = [double(mib(:)); bitget(sfn, 4:-1:1).'; hrf; ext(:)];

% 7.1.1. Bits 1..6 of the message are the 6 SFN MSBs (TS 38.331)
G = [16 23 18 17 8 30 10 6 24 7 0 5 3 2 1 4 9 11 12 13 14 15 19 20 21 22 25 26 27 28 29 31];
src = [1:6 24:27, 28, 29:31, 0 7:23];               % input index i taken by j = 0..31
a = zeros(32,1);  idx = zeros(32,1);
a(G+1) = ab(src+1);  idx(G+1) = src;

% 7.1.2. SFN bits 3 and 2, HRF and the SSB index bits stay clear, the receiver needs them first
clear_ = ismember(idx, [25 26 28 32-nssb:31]);
M = sum(~clear_);
v = 2*bitget(sfn,3) + bitget(sfn,2);
c = goldSequence38211((v+1)*M, ncellid);
a(~clear_) = xor(a(~clear_), c(v*M+1:end));

b = crc38212(a, '24C');                             % 7.1.3
end
