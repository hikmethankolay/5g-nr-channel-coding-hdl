function s = pbchSource(i)
%pbchSource Payload bit at PBCH position i = 0..31, inverse of TS 38.212 Table 7.1.1-1
%#codegen
SRC = uint8([28 0 31 30 7 29 25 27 5 8 24 9 10 11 12 13 1 4 3 14 15 16 17 2 26 18 19 20 21 22 6 23]);
s = SRC(bitand(i, uint16(31)) + 1);
end
