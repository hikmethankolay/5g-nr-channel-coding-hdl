function [idle, sci2_ready, slsch_ready, out_sym, out_valid, out_last] = slsch_mux_hdl( ...
    start, two_layers, qm_sci2, g_sci2, g_slsch, sci2_bit, sci2_valid, slsch_bit, slsch_valid)
%slsch_mux_hdl TS 38.212 clauses 8.2.1 and 8.4.5: second-stage SCI and SL-SCH multiplexing
%   start      : with idle=1, samples two_layers (0: N_L = 1, 1: N_L = 2), qm_sci2 (modulation order
%                of the SCI), g_sci2 (coded SCI bits, a multiple of qm_sci2) and g_slsch (>= 1)
%   *_bit      : coded bits, taken when valid && ready
%   out_sym    : 0/1 = bit, 2 = placeholder "x", out_last marks the last value
%#codegen
persistent busy two q b v ls ld so sv sl
if isempty(busy)
    busy = false; two = false; q = uint8(1); b = uint8(0); v = false;
    ls = uint16(0); ld = fi(0,0,21,0,hdlfimath); so = fi(0,0,2,0,hdlfimath); sv = false; sl = false;
end
sci = ls ~= 0 || v;                                 % v: sending the second layer
idle = ~busy;
sci2_ready = busy && sci && ~v;  slsch_ready = busy && ~sci;
out_sym = so;  out_valid = sv;  out_last = sl;

if v,       so(:) = 2;          go = busy;
elseif sci, so(:) = sci2_bit;   go = busy && sci2_valid;
else,       so(:) = slsch_bit;  go = busy && slsch_valid;
end
sv = go;  sl = go && ~sci && ld == 1;

if ~busy
    if start
        busy = true;  two = two_layers;  q = qm_sci2;  ls = g_sci2;  ld(:) = g_slsch;
        b = uint8(0);  v = false;
    end
elseif go
    if sci
        if ~v, ls = ls - 1; end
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
