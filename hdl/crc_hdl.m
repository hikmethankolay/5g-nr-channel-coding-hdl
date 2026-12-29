function [idle, in_ready, out_bit, out_valid, out_last, out_err] = crc_hdl(start, poly, check, in_bit, in_valid, in_last)
%crc_hdl TS 38.212 clause 5.1 CRC generator and checker, one bit per cycle
%   start    : with idle=1, samples poly and check
%   poly     : 0 CRC24A, 1 CRC24B, 2 CRC24C, 3 CRC16, 4 CRC11, 5 CRC6,
%              6 CRC24C over 24 ones followed by the input (DCI, clause 7.3.2)
%   check    : 0 generate: output is the input followed by the parity bits
%              1 check: input is data followed by parity, output is the same bits
%   in_last  : marks the last input bit
%   out_err  : with out_last in check mode, 1 when the CRC does not match
%#codegen
IDLE = uint8(0); DATA = uint8(1); PAR = uint8(2);
P = uint32([8801531 8388707 11710743 1057024 12853248 8650752 11710743]);  % left aligned
L = uint8([24 24 24 16 11 6 24]);
persistent st g n chk crc bo bv bl be
if isempty(st)
    st = IDLE; g = uint32(0); n = uint8(0); chk = false; crc = uint32(0);
    bo = false; bv = false; bl = false; be = false;
end
idle = st == IDLE;  in_ready = st == DATA;
out_bit = bo;  out_valid = bv;  out_last = bl;  out_err = be;

bo = false;  bv = false;  bl = false;  be = false;
switch st
    case IDLE
        if start
            st = DATA;  chk = check;
            i = min(poly, uint8(6)) + 1;
            g = P(i);  n = L(i);
            if i == 7, crc = uint32(3334721); else, crc = uint32(0); end   % CRC24C of 24 ones
        end
    case DATA
        if in_valid
            crc = crcStep(crc, in_bit, g);
            bo = in_bit;  bv = true;
            if in_last
                if chk
                    bl = true;  be = crc ~= 0;  st = IDLE;
                else
                    st = PAR;
                end
            end
        end
    otherwise
        bo = bitget(crc,24) == 1;  bv = true;  bl = n == 1;
        crc = bitshift(crc,1);
        n = n - 1;
        if bl, st = IDLE; end
end
end
