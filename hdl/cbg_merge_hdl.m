function [idle, new_ready, old_ready, out_bit, out_valid, out_last] = ...
    cbg_merge_hdl(start, c, k, k1, k2, m1, cbgti, new_bit, new_valid, old_bit, old_valid)
%cbg_merge_hdl Rebuilds all code blocks after a code block group retransmission
%   Scheduled code blocks come from the LDPC decoder, the others from a memory with the bits decoded
%   before. The output feeds cb_desegment_hdl and is what the memory should hold next time.
%   start    : with idle=1, samples k (K, bits per code block) and the ports of src/cbgConfig38212.m
%   new_bit  : decoder output, K bits per scheduled code block, taken when new_valid && new_ready
%   old_bit  : memory, K bits per code block that is not scheduled, taken when old_valid && old_ready
%   out_bit  : C*K bits, out_last marks the last bit of each code block
%#codegen
persistent run nc nk nk1 nk2 nm1 ti r g left n bo bv bl
if isempty(run)
    run = false; nc = uint8(1); nk = uint16(0); nk1 = uint8(1); nk2 = uint8(1); nm1 = uint8(0); ti = uint8(0);
    r = uint8(0); g = uint8(0); left = uint8(1); n = uint16(0); bo = false; bv = false; bl = false;
end
sched = bitget(ti, 8 - bitand(g,uint8(7))) == 1;
idle = ~run;  new_ready = run && sched;  old_ready = run && ~sched;
out_bit = bo;  out_valid = bv;  out_last = bl;

if sched, bv = run && new_valid;  bo = bv && new_bit; else, bv = run && old_valid;  bo = bv && old_bit; end
bl = false;
if ~run
    if start
        run = true;  nc = c;  nk = k;  nk1 = k1;  nk2 = k2;  nm1 = m1;  ti = cbgti;
        r = uint8(0);  g = uint8(0);  left = k1;  n = uint16(0);
    end
elseif bv
    n = n + 1;
    if n == nk
        bl = true;  n = uint16(0);  r = r + 1;
        [g, left] = cbgNext(g, left, nk1, nk2, nm1);
        run = r ~= nc;
    end
end
end
