function [idle, in_ready, out_bit, out_valid, out_last] = cbg_select_hdl(start, c, k1, k2, m1, cbgti, in_bit, in_valid, in_last)
%cbg_select_hdl Passes only the code blocks whose code block group is signalled in CBGTI
%   Sits between cb_segment_hdl and ldpc_encoder_hdl for a code block group retransmission.
%   start    : with idle=1, samples the configuration, all from src/cbgConfig38212.m
%   in_bit   : all C code blocks, in_last marks the last bit of each
%   out_bit  : the scheduled code blocks, out_last marks the last bit of each
%#codegen
persistent run nc nk1 nk2 nm1 ti r g left bo bv bl
if isempty(run)
    run = false; nc = uint8(1); nk1 = uint8(1); nk2 = uint8(1); nm1 = uint8(0); ti = uint8(0);
    r = uint8(0); g = uint8(0); left = uint8(1); bo = false; bv = false; bl = false;
end
idle = ~run;  in_ready = run;
out_bit = bo;  out_valid = bv;  out_last = bl;

bv = run && in_valid && bitget(ti, 8 - bitand(g,uint8(7))) == 1;
bo = bv && in_bit;  bl = bv && in_last;
if ~run
    if start
        run = true;  nc = c;  nk1 = k1;  nk2 = k2;  nm1 = m1;  ti = cbgti;
        r = uint8(0);  g = uint8(0);  left = k1;                                       % k1 = k2 when m1 = 0
    end
elseif in_valid && in_last
    r = r + 1;
    [g, left] = cbgNext(g, left, nk1, nk2, nm1);
    run = r ~= nc;
end
end
