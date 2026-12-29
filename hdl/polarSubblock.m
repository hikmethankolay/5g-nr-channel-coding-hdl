function j = polarSubblock(n, lg)
%polarSubblock Sub-block interleaver J(n) of TS 38.212 clause 5.4.1.1 for N = 2^lg
%#codegen
i = uint16(0);  low = uint16(0);  j = uint16(0);
for s = coder.unroll(0:5)                          % N/32 = 2^s
    if lg == s+5
        i = bitshift(n, coder.const(-s));  low = bitand(n, coder.const(uint16(2^s-1)));
    end
end
p = polarSubRom(bitand(i, uint16(31)));
for s = coder.unroll(0:5)
    if lg == s+5, j = bitor(bitshift(p, coder.const(s)), low); end
end
end
