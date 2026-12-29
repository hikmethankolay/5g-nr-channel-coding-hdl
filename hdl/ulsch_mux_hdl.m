function [idle, ulsch_ready, ack_ready, csi1_ready, csi2_ready, out_sym, out_valid, out_last] = ulsch_mux_hdl( ...
    start, nlqm, ulsch_en, m, rvd_d, rvd_m, ack_d, ack_m, csi1_d, csi1_m, csi2_d, csi2_m, ...
    ulsch_bit, ulsch_valid, ack_sym, ack_valid, csi1_sym, csi1_valid, csi2_sym, csi2_valid)
%ulsch_mux_hdl TS 38.212 clause 6.2.7 multiplexing of UL-SCH and UCI, one OFDM symbol per start
%   start    : with idle=1, samples nlqm (layers * modulation order), ulsch_en (UL-SCH present) and one
%              row of ulschMuxConfig38212: m >= 1 resource elements, then spacing d and count m per type
%   *_sym    : 0/1 = bit, 2 = placeholder "x", 3 = placeholder "y"; a value is taken when valid && ready
%   out_sym  : m*nlqm values of the codeword, out_last marks the last one of the OFDM symbol
%#codegen
persistent busy q ue pun re b dR mR dA mA d1 m1 d2 m2 cR cA c1 c2 dropped so sv sl
if isempty(busy)
    busy = false; q = uint8(1); ue = false; pun = false; re = uint16(1); b = uint8(0);
    dR = uint16(1); mR = uint16(0); dA = uint16(1); mA = uint16(0);
    d1 = uint16(1); m1 = uint16(0); d2 = uint16(1); m2 = uint16(0);
    cR = uint16(0); cA = uint16(0); c1 = uint16(0); c2 = uint16(0);
    dropped = false; so = fi(0,0,2,0,hdlfimath); sv = false; sl = false;
end
% Who owns this resource element. Each counter only advances on elements available to its type.
isR = mR ~= 0 && cR == 0;
avA = ~pun || isR;                                  % up to 2 bits: HARQ-ACK sits on reserved elements
isA = avA && mA ~= 0 && cA == 0;
free = pun || ~isA;                                 % more than 2 bits: HARQ-ACK removes the element
av1 = free && ~isR;
is1 = av1 && m1 ~= 0 && c1 == 0;
av2 = free && ~is1;
is2 = av2 && m2 ~= 0 && c2 == 0;
isU = free && ~is1 && ~is2;
% A punctured element first discards the nlqm values that HARQ-ACK overwrites, then sends HARQ-ACK
drop = pun && isA && ~dropped && (is2 || ue);
takeA = isA && ~drop;
take1 = is1;
take2 = is2 && ~takeA;
takeU = isU && ue && ~takeA;

idle = ~busy;
ulsch_ready = busy && takeU;  ack_ready = busy && takeA;
csi1_ready = busy && take1;   csi2_ready = busy && take2;
out_sym = so;  out_valid = sv;  out_last = sl;

go = true;  s = fi(0,0,2,0,hdlfimath);              % an element nobody fills is sent as zeros
if takeA,     s(:) = ack_sym;   go = ack_valid;
elseif take1, s(:) = csi1_sym;  go = csi1_valid;
elseif take2, s(:) = csi2_sym;  go = csi2_valid;
elseif takeU, s(:) = ulsch_bit; go = ulsch_valid;
end
go = go && busy;
so = s;  sv = go && ~drop;  sl = go && ~drop && b == q-1 && re == 1;

if ~busy
    if start
        busy = true;  q = nlqm;  ue = ulsch_en;  pun = rvd_m ~= 0;  re = m;
        dR = rvd_d;  mR = rvd_m;  dA = ack_d;  mA = ack_m;
        d1 = csi1_d; m1 = csi1_m; d2 = csi2_d; m2 = csi2_m;
        cR = uint16(0);  cA = uint16(0);  c1 = uint16(0);  c2 = uint16(0);
    end
elseif go
    if b ~= q-1
        b = b + 1;
    else
        b = uint8(0);
        if drop
            dropped = true;
        else
            dropped = false;
            if isR, mR = mR - 1;  cR = dR - 1; elseif cR ~= 0, cR = cR - 1; end
            if isA, mA = mA - 1;  cA = dA - 1; elseif avA && cA ~= 0, cA = cA - 1; end
            if is1, m1 = m1 - 1;  c1 = d1 - 1; elseif av1 && c1 ~= 0, c1 = c1 - 1; end
            if is2, m2 = m2 - 1;  c2 = d2 - 1; elseif av2 && c2 ~= 0, c2 = c2 - 1; end
            if re == 1, busy = false; end
            re = re - 1;
        end
    end
end
end
