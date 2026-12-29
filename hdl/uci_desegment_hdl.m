function [idle, in_ready, out_bit, out_valid, out_last, cb_done, cb_err] = uci_desegment_hdl(start, a, e, in_bit, in_valid)
%uci_desegment_hdl Receive side of uci_segment_hdl: strips CRC and the leading zero, checks the CRC
%   start    : with idle=1, samples a (A) and e (total rate matching output length)
%   in_bit   : C*K decoded bits, code block after code block, taken when in_valid && in_ready.
%              in_ready stays 1 until the last one
%   out_bit  : A payload bits, out_last marks the last one
%   cb_done  : one-cycle pulse after each code block, cb_err is its CRC result (1: error)
%#codegen
persistent run two crc11 odd second kd n crc bo bv bl cd ce
if isempty(run)
    run = false; two = false; crc11 = false; odd = false; second = false; kd = uint16(0); n = uint16(0);
    crc = uint32(0); bo = false; bv = false; bl = false; cd = false; ce = false;
end
idle = ~run;  in_ready = run;
out_bit = bo;  out_valid = bv;  out_last = bl;  cb_done = cd;  cb_err = ce;

if crc11, L = uint16(11); g = uint32(12853248); else, L = uint16(6); g = uint32(8650752); end
bo = false;  bv = false;  bl = false;  cd = false;  ce = false;
if ~run
    if start
        run = true;  n = uint16(0);  crc = uint32(0);  second = false;
        crc11 = a >= 20;
        two = a >= 1013 || (a >= 360 && e >= 1088);
        odd = two && bitget(a,1) == 1;
        if two, kd = bitshift(a + 1, -1); else, kd = a; end
    end
elseif in_valid
    crc = crcStep(crc, in_bit, g);
    bv = n < kd && ~(odd && ~second && n == 0);
    bo = bv && in_bit;
    n = n + 1;
    bl = n == kd && (second || ~two);
    if n == kd + L
        cd = true;  ce = crc ~= 0;  n = uint16(0);  crc = uint32(0);
        run = two && ~second;  second = true;
    end
end
end
