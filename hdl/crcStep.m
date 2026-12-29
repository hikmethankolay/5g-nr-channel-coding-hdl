function crc = crcStep(crc, b, poly)
%crcStep One bit of CRC division. crc and poly are left aligned in 24 bits, so the bit that
%   leaves is bit 24 for every CRC length and parity p_0 is read from bit 24.
%#codegen
fb = xor(bitget(crc,24) == 1, b);
crc = bitand(bitshift(crc,1), uint32(16777215));
if fb, crc = bitxor(crc, poly); end
end
