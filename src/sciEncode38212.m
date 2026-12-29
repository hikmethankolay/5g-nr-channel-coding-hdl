function g = sciEncode38212(a, E, stage)
%sciEncode38212 CRC, polar coding and rate matching of SCI, TS 38.212 clauses 8.3.2-8.3.4 and 8.4.2-8.4.4
%   a: payload bits (at most 140).  E: output length.  stage: 1 (PSCCH) or 2 (PSSCH)
%   Same as DCI without RNTI scrambling. Only the second stage interleaves the coded bits (I_BIL = 1).
c = crc38212(a, '24C', true);
g = rateMatchPolar38212(polarEncode38212(c, E, 9), numel(c), E, stage == 2);
end
