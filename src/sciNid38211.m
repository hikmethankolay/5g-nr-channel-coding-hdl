function nId = sciNid38211(a)
%sciNid38211 N_ID of PSSCH scrambling, DM-RS and PT-RS, TS 38.211 clauses 8.3.1.1 and 8.4.1
%   a: first-stage SCI bits. N_ID is the CRC on the PSCCH, first bit most significant, mod 2^16
c = crc38212(a, '24C', true);
nId = 2.^(15:-1:0) * double(c(end-15:end));
end
