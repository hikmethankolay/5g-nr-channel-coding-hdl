function [idle, in_ready, out_bit, out_valid, out_last, out_k] = uci_segment_hdl(start, a, e, in_bit, in_valid)
%uci_segment_hdl TS 38.212 clauses 5.2.1, 6.3.1.2.1: UCI code block segmentation and CRC, A = 12..1706
%   start    : with idle=1, samples a (A) and e (total rate matching output length E_UCI)
%   in_bit   : A payload bits, taken when in_valid && in_ready
%   out_bit  : C*K bits c_rk, code block after code block, out_last marks c_r(K-1)
%   out_k    : K, bits per code block including CRC, stable from the first out_valid to the last
%   The output is stalled with the generated clk_enable.
%#codegen
IDLE = uint8(0); PAD = uint8(1); DATA = uint8(2); PAR = uint8(3);
persistent st two crc11 second kd n crc bo bv bl
if isempty(st)
    st = IDLE; two = false; crc11 = false; second = false; kd = uint16(0); n = uint16(0);
    crc = uint32(0); bo = false; bv = false; bl = false;
end
if crc11, L = uint16(11); g = uint32(12853248); else, L = uint16(6); g = uint32(8650752); end
k = kd + L;
idle = st == IDLE;  in_ready = st == DATA;
out_bit = bo;  out_valid = bv;  out_last = bl;  out_k = k;

bo = false;  bv = false;  bl = false;
switch st
    case IDLE
        if start
            n = uint16(0);  crc = uint32(0);  second = false;
            crc11 = a >= 20;
            two = a >= 1013 || (a >= 360 && e >= 1088);
            if two, kd = bitshift(a + 1, -1); else, kd = a; end
            if two && bitget(a,1) == 1, st = PAD; else, st = DATA; end
        end
    case PAD                                             % a'_0 = 0 when A is odd and C = 2
        bv = true;  st = DATA;
    case DATA
        if in_valid, bo = in_bit;  bv = true; end
    otherwise
        bo = bitget(crc,24) == 1;  bv = true;
end
if bv
    n = n + 1;
    if n > kd
        crc = bitshift(crc,1);
    else
        crc = crcStep(crc, bo, g);
    end
    if n == k
        bl = true;  n = uint16(0);  crc = uint32(0);
        if two && ~second, second = true;  st = DATA; else, st = IDLE; end
    elseif n == kd
        st = PAR;
    end
end
end
