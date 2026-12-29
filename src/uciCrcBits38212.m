function L = uciCrcBits38212(A, E)
%uciCrcBits38212 Number of CRC bits, over all code blocks, of A UCI bits sent with E coded bits (6.3.1.2.1)
if A <= 11, L = 0; elseif A <= 19, L = 6; else, L = 11*(1 + (A >= 1013 || (A >= 360 && E >= 1088))); end
end
