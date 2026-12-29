function s = pbchSkip(b3, b2, ns)
%pbchSkip Start of the PBCH scrambling sequence, 1600 + v*M (TS 38.212 clause 7.1.2)
%   v = {b3, b2} = {3rd, 2nd LSB of SFN}, M = 29 - ns scrambled bits
%#codegen
T = uint16(1600 + [0 29 58 87, 0 28 56 84, 0 27 54 81, 0 26 52 78]);
s = T(ns*4 + uint8(b3)*2 + uint8(b2) + 1);
end
