function [idle, in_ready, out_bit, out_valid, out_last] = cb_segment_hdl(start, c, k, kp, tb24, in_bit, in_valid)
%cb_segment_hdl TS 38.212 transport block CRC (6.2.1, 7.2.1) and code block segmentation (5.2.2)
%   start    : with idle=1, samples c (code blocks), k (K), kp (K') and tb24 (1: CRC24A, 0: CRC16),
%              all computed by src/segmentConfig38212.m
%   in_bit   : A transport block bits, taken when in_valid && in_ready
%   out_bit  : C*K bits c_rk, code block after code block, fillers as 0, out_last marks c_r(K-1)
%   The output is stalled with the generated clk_enable.
%#codegen
IDLE = uint8(0); DATA = uint8(1); TBCRC = uint8(2); CBCRC = uint8(3); FILL = uint8(4);
persistent st nc nk nkp t24 r n tb cb bo bv bl
if isempty(st)
    st = IDLE; nc = uint8(1); nk = uint16(0); nkp = uint16(0); t24 = false;
    r = uint8(0); n = uint16(0); tb = uint32(0); cb = uint32(0);
    bo = false; bv = false; bl = false;
end
idle = st == IDLE;  in_ready = st == DATA;
out_bit = bo;  out_valid = bv;  out_last = bl;

multi = nc ~= 1;  last = r == nc-1;
if t24, gtb = uint32(8801531); else, gtb = uint32(1057024); end     % CRC24A / CRC16
ltb = uint16(16);  if t24, ltb = uint16(24); end
lcb = uint16(0);   if multi, lcb = uint16(24); end

bo = false;  bv = false;  bl = false;
switch st
    case IDLE
        if start
            st = DATA;  nc = c;  nk = k;  nkp = kp;  t24 = tb24;
            r = uint8(0);  n = uint16(0);  tb = uint32(0);  cb = uint32(0);
        end
    case DATA
        if in_valid, bo = in_bit;  bv = true;  tb = crcStep(tb, in_bit, gtb); end
    case TBCRC
        bo = bitget(tb,24) == 1;  bv = true;  tb = bitshift(tb,1);
    case CBCRC
        bo = bitget(cb,24) == 1;  bv = true;
    otherwise
        bv = true;
end

if bv
    n = n + 1;                                       % bits of this code block sent so far
    if st == CBCRC, cb = bitshift(cb,1); else, cb = crcStep(cb, bo, uint32(8388707)); end
    dataEnd = nkp - lcb;
    if last, dataEnd = dataEnd - ltb; end
    if n == nk
        bl = true;  n = uint16(0);  cb = uint32(0);
        if last, st = IDLE; else, st = DATA;  r = r + 1; end
    elseif n == nkp
        st = FILL;
    elseif n == nkp - lcb                            % not reached with lcb = 0: n == nkp above
        st = CBCRC;
    elseif st == DATA && n == dataEnd
        st = TBCRC;
    end
end
end
