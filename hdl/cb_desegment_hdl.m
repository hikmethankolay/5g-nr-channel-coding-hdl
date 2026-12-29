function [idle, in_ready, out_bit, out_valid, out_last, cb_done, cb_err, tb_done, tb_err] = ...
    cb_desegment_hdl(start, c, k, kp, tb24, in_bit, in_valid)
%cb_desegment_hdl Receive side of TS 38.212 clause 5.2.2: strips fillers and CRCs, checks both CRCs
%   start    : with idle=1, samples c, k, kp and tb24 (same values as cb_segment_hdl)
%   in_bit   : C*K decoded bits, code block after code block, taken when in_valid && in_ready.
%              in_ready stays 1 until the whole transport block is in
%   out_bit  : A transport block bits, out_last marks the last one
%   cb_done  : one-cycle pulse per code block when C > 1; cb_err is its CRC24B result (1: error)
%   tb_done  : one-cycle pulse after the transport block CRC; tb_err is its result (1: error)
%#codegen
IDLE = uint8(0); RUN = uint8(1);
persistent st nc nk nkp t24 r n tb cb bo bv bl cd ce td te
if isempty(st)
    st = IDLE; nc = uint8(1); nk = uint16(0); nkp = uint16(0); t24 = false;
    r = uint8(0); n = uint16(0); tb = uint32(0); cb = uint32(0);
    bo = false; bv = false; bl = false; cd = false; ce = false; td = false; te = false;
end
idle = st == IDLE;  in_ready = st == RUN;
out_bit = bo;  out_valid = bv;  out_last = bl;
cb_done = cd;  cb_err = ce;  tb_done = td;  tb_err = te;

multi = nc ~= 1;  last = r == nc-1;
if t24, gtb = uint32(8801531); else, gtb = uint32(1057024); end     % CRC24A / CRC16
ltb = uint16(16);  if t24, ltb = uint16(24); end
lcb = uint16(0);   if multi, lcb = uint16(24); end
tbEnd = nkp - lcb;                                   % end of the bits covered by the TB CRC
dataEnd = tbEnd;  if last, dataEnd = tbEnd - ltb; end

bo = false;  bv = false;  bl = false;  cd = false;  ce = false;  td = false;  te = false;
if st == IDLE
    if start
        st = RUN;  nc = c;  nk = k;  nkp = kp;  t24 = tb24;
        r = uint8(0);  n = uint16(0);  tb = uint32(0);  cb = uint32(0);
    end
elseif in_valid
    if n < dataEnd, bo = in_bit;  bv = true; end
    if n < tbEnd,   tb = crcStep(tb, in_bit, gtb); end
    if n < nkp,     cb = crcStep(cb, in_bit, uint32(8388707)); end
    n = n + 1;
    bl = last && n == dataEnd;
    if n == nkp && multi, cd = true;  ce = cb ~= 0; end
    if n == tbEnd && last, td = true;  te = tb ~= 0; end
    if n == nk
        n = uint16(0);  cb = uint32(0);
        if last, st = IDLE; else, r = r + 1; end
    end
end
end
