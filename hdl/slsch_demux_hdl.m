function [idle, in_ready, out_llr, sci2_valid, sci2_last, slsch_valid, slsch_last] = slsch_demux_hdl( ...
    start, two_layers, qm_sci2, g_sci2, g_slsch, in_llr, in_valid)
%slsch_demux_hdl Inverse of slsch_mux_hdl for soft values: splits a codeword into SCI and SL-SCH
%   start    : with idle=1, samples the same four values as slsch_mux_hdl (qm_sci2 <= 8, g_slsch >= 1)
%   in_llr   : g_sci2*layers + g_slsch soft values, positive = 0, taken when in_valid && in_ready
%   out_llr  : belongs to the second-stage SCI with sci2_valid, to the SL-SCH with slsch_valid
%              with two layers, the two copies of every SCI value are added and clipped to [-32,31]
%   *_last   : last value of each stream
%   Bit-exact with src/slschDemultiplex38212.m.
%#codegen
fm = hdlfimath;
persistent busy two q b v ls ld first o sv sl dv dl
if isempty(busy)
    busy = false; two = false; q = uint8(1); b = uint8(0); v = false; ls = uint16(0); ld = fi(0,0,21,0,fm);
    first = fi(zeros(8,1),1,6,0,fm); o = fi(0,1,6,0,fm); sv = false; sl = false; dv = false; dl = false;
end
idle = ~busy;  in_ready = busy;
out_llr = o;  sci2_valid = sv;  sci2_last = sl;  slsch_valid = dv;  slsch_last = dl;

take = busy && in_valid;
sci = ls ~= 0;
hold = two && ~v;                                   % first copy: store it, nothing to send yet
i = bitand(b, uint8(7)) + 1;
s = fi(in_llr, 1, 7, 0, fm);
if sci && two, s = fi(s + first(i), 1, 7, 0, fm); end
if s > 31, o(:) = 31; elseif s < -32, o(:) = -32; else, o(:) = s; end
sv = take && sci && ~hold;  sl = take && sci && ~hold && ls == 1;
dv = take && ~sci;          dl = take && ~sci && ld == 1;

if ~busy
    if start
        busy = true;  two = two_layers;  q = qm_sci2;  ls = g_sci2;  ld(:) = g_slsch;
        b = uint8(0);  v = false;
    end
elseif take
    if sci
        if hold, first(i) = in_llr; else, ls = ls - 1; end
        if b == q-1
            b = uint8(0);  v = two && ~v;
        else
            b = b + 1;
        end
    else
        if ld == 1, busy = false; end
        ld(:) = ld - 1;
    end
end
end
