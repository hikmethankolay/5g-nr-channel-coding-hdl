function p = pbchPayloadDecode38212(b, Lmax, ncellid)
%pbchPayloadDecode38212 Receive side of pbchPayload38212 (TS 38.212 clauses 7.1.1 to 7.1.3)
%   b: 56 hard bits from the polar decoder.  Lmax: 4 8 10 20 64.  ncellid: 0..1007
%   p.crcOk, p.mib (24 bits), p.sfn (0..1023), p.hrf, p.ext (payload bits A+5..A+7)
%   p.ssbIndexMsb  bits of the candidate SS/PBCH block index above the 3 LSBs, 0 for Lmax 4 and 8.
%                  The index is 8*ssbIndexMsb + the 3 bits found with the PBCH DM-RS
%   p.kssbMsb      MSB of k_SSB, NaN for Lmax 64
nssb = [0 0 1 2 3];  nssb = nssb([4 8 10 20 64] == Lmax);
[~, r] = crc38212(b, '24C');
p.crcOk = ~any(r);

G = [16 23 18 17 8 30 10 6 24 7 0 5 3 2 1 4 9 11 12 13 14 15 19 20 21 22 25 26 27 28 29 31];
src = [1:6 24:27, 28, 29:31, 0 7:23];
idx = zeros(32,1);  idx(G+1) = src;                     % payload bit at each position
clear_ = ismember(idx, [25 26 28 32-nssb:31]);
a = double(b(1:32));  a = a(:);
v = 2*a(idx == 25) + a(idx == 26);                      % 3rd and 2nd LSB of the SFN, never scrambled
M = sum(~clear_);
c = goldSequence38211((v+1)*M, ncellid);
a(~clear_) = xor(a(~clear_), c(v*M+1:end));
ab = zeros(32,1);  ab(idx+1) = a;

p.mib = ab(1:24);
p.sfn = 2.^(9:-1:0) * ab([2:7 25:28]);
p.hrf = ab(29);
p.ext = ab(30:32).';
p.ssbIndexMsb = 2.^(nssb-1:-1:0) * ab(33-nssb:32);
p.kssbMsb = NaN;  if Lmax ~= 64, p.kssbMsb = ab(30); end
end
