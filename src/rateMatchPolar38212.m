function f = rateMatchPolar38212(d, K, E, iBIL)
%rateMatchPolar38212 Rate matching for polar codes, TS 38.212 clause 5.4.1
%   d: N-by-1 coded bits.  K: bits before encoding including CRC.  f: E-by-1 bits.
%   iBIL: true for uplink and second-stage SCI, false for DCI, BCH and first-stage SCI.
f = d(rateMatchPolarIndex(numel(d), K, E, iBIL) + 1);
end
