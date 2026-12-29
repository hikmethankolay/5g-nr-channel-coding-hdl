function s = psschScramblingSequence38211(nId, gSci2, gSlsch, nLayers)
%psschScramblingSequence38211 Scrambling bit of every PSSCH codeword position, TS 38.211 clause 8.3.1.1
%   nId: sciNid38211.  gSci2, gSlsch: coded bits of the second-stage SCI (without placeholders) and of SL-SCH
%   Placeholders repeat the scrambled bit of the first layer, so their positions repeat its scrambling bit:
%   transmitter: xor(x,s) with x(h) = x(h-2) at the placeholders h. Receiver: y.*(1-2*s)
cinit = 2^15*nId + 1010;                                 % the same for both parts, each starts at c(0)
c = reshape(goldSequence38211(gSci2, cinit), 2, []);     % second-stage SCI is always QPSK
s = [reshape(repmat(c, nLayers, 1), [], 1); goldSequence38211(gSlsch, cinit)];
end
