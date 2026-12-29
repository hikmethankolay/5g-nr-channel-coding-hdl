function [idle, in_ready, out_bit, out_valid, out_last] = dci_crc_hdl(start, rnti, in_bit, in_valid, in_last)
%dci_crc_hdl TS 38.212 clause 7.3.2: CRC24C attachment for DCI with RNTI scrambling
%   start    : with idle=1, samples rnti
%   in_bit   : A payload bits, taken when in_valid && in_ready, in_last marks the last one.
%              in_ready stays 1 until then, so field_packer_hdl can drive this port directly
%   out_bit  : K = A+24 bits c_0.., the polar encoder input, out_last marks the last one
%   The output is stalled with the generated clk_enable.
%#codegen
IDLE = uint8(0); DATA = uint8(1); PAR = uint8(2);
persistent st x n crc bo bv bl
if isempty(st)
    st = IDLE; x = uint16(0); n = uint8(0); crc = uint32(0); bo = false; bv = false; bl = false;
end
idle = st == IDLE;  in_ready = st == DATA;
out_bit = bo;  out_valid = bv;  out_last = bl;

bo = false;  bv = false;  bl = false;
switch st
    case IDLE
        if start
            st = DATA;  x = rnti;  n = uint8(0);
            crc = uint32(3334721);                       % CRC24C of the 24 leading ones
        end
    case DATA
        if in_valid
            crc = crcStep(crc, in_bit, uint32(11710743));
            bo = in_bit;  bv = true;
            if in_last
                crc = bitxor(crc, uint32(x));            % p_8..p_23 with x_rnti,0..15
                st = PAR;
            end
        end
    otherwise
        bo = bitget(crc,24) == 1;  bv = true;
        crc = bitshift(crc,1);
        n = n + 1;
        if n == 24, st = IDLE;  bl = true; end
end
end
