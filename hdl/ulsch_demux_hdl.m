function [idle, in_ready, out_soft, ulsch_valid, csi1_valid, csi2_valid, ack_soft, ack_valid, out_last] = ulsch_demux_hdl( ...
    start, nlqm, ulsch_en, m, rvd_d, rvd_m, ack_d, ack_m, csi1_d, csi1_m, csi2_d, csi2_m, in_soft, in_valid)
%ulsch_demux_hdl Receive side of TS 38.212 clause 6.2.7: splits soft values into UL-SCH and UCI streams
%   start    : with idle=1, samples the same configuration as ulsch_mux_hdl, one row of ulschMuxConfig38212
%   in_soft  : m*nlqm soft values, taken when in_valid && in_ready
%   out_soft : belongs to the stream whose *_valid is 1. It is 0 where HARQ-ACK overwrote the bit
%   ack_soft : HARQ-ACK stream. ack_valid can be 1 together with ulsch_valid or csi2_valid
%   out_last : one cycle after the last value of the row was taken
%#codegen
persistent busy q ue pun re b dR mR dA mA d1 m1 d2 m2 cR cA c1 c2 so sa vu v1 v2 va sl
if isempty(busy)
    busy = false; q = uint8(1); ue = false; pun = false; re = uint16(1); b = uint8(0);
    dR = uint16(1); mR = uint16(0); dA = uint16(1); mA = uint16(0);
    d1 = uint16(1); m1 = uint16(0); d2 = uint16(1); m2 = uint16(0);
    cR = uint16(0); cA = uint16(0); c1 = uint16(0); c2 = uint16(0);
    so = fi(0,1,6,0,hdlfimath); sa = fi(0,1,6,0,hdlfimath);
    vu = false; v1 = false; v2 = false; va = false; sl = false;
end
idle = ~busy;  in_ready = busy;
out_soft = so;  ulsch_valid = vu;  csi1_valid = v1;  csi2_valid = v2;
ack_soft = sa;  ack_valid = va;  out_last = sl;

% Owner of this resource element, same rules as in ulsch_mux_hdl
isR = mR ~= 0 && cR == 0;
avA = ~pun || isR;
isA = avA && mA ~= 0 && cA == 0;
free = pun || ~isA;
av1 = free && ~isR;
is1 = av1 && m1 ~= 0 && c1 == 0;
av2 = free && ~is1;
is2 = av2 && m2 ~= 0 && c2 == 0;
isU = free && ~is1 && ~is2;

take = busy && in_valid;
sa(:) = in_soft;
if isA, so(:) = 0; else, so(:) = in_soft; end
vu = take && isU && ue;  v1 = take && is1;  v2 = take && is2;  va = take && isA;
sl = take && b == q-1 && re == 1;

if ~busy
    if start
        busy = true;  q = nlqm;  ue = ulsch_en;  pun = rvd_m ~= 0;  re = m;
        dR = rvd_d;  mR = rvd_m;  dA = ack_d;  mA = ack_m;
        d1 = csi1_d; m1 = csi1_m; d2 = csi2_d; m2 = csi2_m;
        cR = uint16(0);  cA = uint16(0);  c1 = uint16(0);  c2 = uint16(0);
    end
elseif take
    if b ~= q-1
        b = b + 1;
    else
        b = uint8(0);
        if isR, mR = mR - 1;  cR = dR - 1; elseif cR ~= 0, cR = cR - 1; end
        if isA, mA = mA - 1;  cA = dA - 1; elseif avA && cA ~= 0, cA = cA - 1; end
        if is1, m1 = m1 - 1;  c1 = d1 - 1; elseif av1 && c1 ~= 0, c1 = c1 - 1; end
        if is2, m2 = m2 - 1;  c2 = d2 - 1; elseif av2 && c2 ~= 0, c2 = c2 - 1; end
        if re == 1, busy = false; end
        re = re - 1;
    end
end
end
