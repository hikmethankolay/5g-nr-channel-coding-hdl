function [idle, in_ready, out_bit, out_valid, out_last] = pbch_payload_hdl(start, sfn, hrf, ext, nssb, ncellid, in_bit, in_valid)
%pbch_payload_hdl TS 38.212 clauses 7.1.1 to 7.1.3: PBCH payload, interleaving, scrambling, CRC24C
%   start    : with idle=1, samples all configuration ports
%   sfn      : system frame number (only the 4 LSBs are used).  hrf: half frame bit
%   ext      : payload bits A+5, A+6, A+7 as a 3-bit number, A+5 is the MSB
%   nssb     : how many of these are SS/PBCH block index bits: 0 for Lmax 4 and 8, 1 for 10,
%              2 for 20, 3 for 64
%   in_bit   : 24 bits of BCCH-BCH-Message, taken when in_valid && in_ready
%   out_bit  : 56 bits, the polar encoder input, on consecutive cycles
%#codegen
IDLE = uint8(0); LOAD = uint8(1); SKIP = uint8(2); PAY = uint8(3); PAR = uint8(4);
persistent st ab ns n x1 x2 crc bo bv bl
if isempty(st)
    st = IDLE; ab = false(32,1); ns = uint8(0); n = uint16(0);
    x1 = uint32(1); x2 = uint32(0); crc = uint32(0);
    bo = false; bv = false; bl = false;
end
idle = st == IDLE;  in_ready = st == LOAD;
out_bit = bo;  out_valid = bv;  out_last = bl;

bo = false;  bv = false;  bl = false;
adv = false;
switch st
    case IDLE
        if start
            st = LOAD;  n = uint16(0);  crc = uint32(0);
            for i = 1:4, ab(24+i) = bitget(sfn, 5-i) == 1; end
            ab(29) = hrf;
            for i = 1:3, ab(29+i) = bitget(ext, 4-i) == 1; end
            ns = bitand(nssb, uint8(3));
            x1 = uint32(1);  x2 = uint32(ncellid);
        end
    case LOAD
        if in_valid
            ab(n+1) = in_bit;
            n = n + 1;
            if n == 24, st = SKIP;  n = uint16(0); end
        end
    case SKIP                                        % to c(v*M), 1600 = Nc of TS 38.211
        adv = true;
        n = n + 1;
        if n == pbchSkip(ab(26), ab(27), ns), st = PAY;  n = uint16(0); end
    case PAY
        s = pbchSource(n);
        clr = s == 25 || s == 26 || s == 28 || s >= 32 - ns;
        adv = ~clr;
        bo = xor(ab(s+1), adv && bitget(bitxor(x1,x2),1) == 1);  bv = true;
        crc = crcStep(crc, bo, uint32(11710743));    % CRC24C
        n = n + 1;
        if n == 32, st = PAR;  n = uint16(0); end
    otherwise
        bo = bitget(crc,24) == 1;  bv = true;
        crc = bitshift(crc,1);
        n = n + 1;
        if n == 24, st = IDLE;  bl = true; end
end
if adv, [x1, x2] = goldStep(x1, x2); end            % sequence bit in bit 1
end
