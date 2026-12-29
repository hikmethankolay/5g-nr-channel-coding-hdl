function [idle, done, err, cause, out_valid, out_last, m, rvd_d, rvd_m, ack_d, ack_m, csi1_d, csi1_m, csi2_d, csi2_m] = ...
    ulsch_mux_setup_hdl(start, m_we, m_addr, m_data, n_sym, dmrs, n_hop1, ulsch, o_ack, cg, q_rvd, q_ack, q_csi1, q_csi2, next)
%ulsch_mux_setup_hdl TS 38.212 clause 6.2.7: configuration rows of ulsch_mux_hdl and ulsch_demux_hdl for one PUSCH codeword
%   Same rows as ulschMuxConfig38212, without the empty ones. Resource elements (RE) per symbol, the same write port as in uci_pusch_setup_hdl:
%   m_we     : with idle=1, writes m_data to symbol m_addr. A write together with start still counts. Values stay until overwritten
%   m_addr   : 0..13, 0 = first symbol of the PUSCH
%   m_data   : 0..4095, RE for data in this symbol, without DM-RS and PT-RS (p.mUlsch)
%   Sampled with start && idle:
%   n_sym    : symbols of the PUSCH, 1..14
%   dmrs     : bit l is 1 if symbol l carries DM-RS
%   n_hop1   : symbols in the first hop, 0 = no frequency hopping
%   ulsch    : 1 if UL-SCH data is present
%   o_ack    : HARQ-ACK payload bits.  cg: 1 if CG-UCI, UTO-UCI or UEIRI is present, alone or with HARQ-ACK
%   q_*      : RE (Q', not coded bits) reserved for HARQ-ACK, and of HARQ-ACK and/or CG-UCI, CSI part 1, CSI part 2.
%              From uci_pusch_setup_hdl: q_rvd, q_ack | q_cg, q_csi1, q_csi2
%   next     : with out_valid=1, go to the next row
%   Outputs:
%   done     : high for one cycle, together with the first row or with err
%   err, cause : 1 if there are no rows. Stable until the next start
%              1 parameter out of range or no RE at all, 2 a hop without DM-RS, 3 CG-UCI with hopping but without UL-SCH,
%              4 without UL-SCH and with hopping: the clause has no split for these q_* values,
%              5 the UCI does not fit into the PUSCH,
%              6 UCI of the first hop runs over into a symbol where the second hop has the same type. This needs several
%                rows per symbol and another bit order: use ulschMuxConfig38212. A later cause 5 is not seen then
%              Also if half of q_rvd is more than all RE behind the first DM-RS, even when no UCI is sent
%   out_valid, out_last, m, *_d, *_m : the current row, stays until next=1. out_valid is 0 for one cycle between rows.
%              Connect m, *_d, *_m to the ports of ulsch_mux_hdl with the same names. With a register
%              taken <= start & idle: start = out_valid & ~taken, next = taken
%   Latency: see docs/blocks/ulsch_mux_setup.md
%#codegen
IDLE = uint8(0); RD = uint8(1); SUM = uint8(2); HALF = uint8(3); SPL1 = uint8(4); SPL2 = uint8(5); SPL3 = uint8(6); SPL4 = uint8(7);
SPL5 = uint8(8); CHK = uint8(9); SYM = uint8(10); LOAD = uint8(11); PICK = uint8(12); CMP = uint8(13); DIV = uint8(14); PUT = uint8(15);
STEP = uint8(16); ROW = uint8(17); FIN = uint8(18); WR = uint8(19); GET = uint8(20); SHOW = uint8(21);
u = @(w) fi(0,0,w,0,hdlfimath);  s18 = fi(0,1,18,0,hdlfimath);
persistent ram st mem ns dm nh ul few qr qa q1 q2 l mr dr h2 seen1 seen2 last big1 big2 big3 base ...
    x1 x2 r t h a w c go free rv dd mm wa we wd ra nrow er cs dn ov
if isempty(st)
    ram = hdl.RAM('RAMType','Simple dual port');
    st = IDLE;  mem = fi(zeros(1,16),0,12,0,hdlfimath);  ns = uint8(0);  dm = u(14);  nh = uint8(0);  ul = false;  few = false;
    qr = u(16);  qa = u(16);  q1 = u(16);  q2 = u(16);
    l = uint8(0);  mr = u(12);  dr = false;  h2 = false;  seen1 = false;  seen2 = false;  last = false;
    big1 = s18;  big2 = s18;  big3 = s18;  base = s18;  x1 = s18;  x2 = s18;
    r = fi(zeros(1,8),1,18,0,hdlfimath);                 % RE still to place: reserved, HARQ-ACK, CSI 1, CSI 2, hop 1 then 2
    t = uint8(0);  h = false;  a = u(12);  w = s18;  c = u(12);  go = false;  free = u(12);  rv = u(12);
    dd = fi(ones(1,4),0,12,0,hdlfimath);  mm = fi(zeros(1,4),0,12,0,hdlfimath);
    wa = u(4);  we = false;  wd = u(108);  ra = u(4);  nrow = u(4);
    er = false;  cs = uint8(0);  dn = false;  ov = false;
end
y = fi(step(ram, wd, wa, we, ra),0,108,0,hdlfimath);  we = false;
idle = st == IDLE;  done = dn;  err = er;  cause = cs;  out_valid = ov;  out_last = ov && ra == nrow-1;
m = uint16(bitsliceget(y,12,1));
rvd_d = uint16(bitsliceget(y,24,13));  rvd_m = uint16(bitsliceget(y,36,25));  ack_d = uint16(bitsliceget(y,48,37));  ack_m = uint16(bitsliceget(y,60,49));
csi1_d = uint16(bitsliceget(y,72,61));  csi1_m = uint16(bitsliceget(y,84,73));  csi2_d = uint16(bitsliceget(y,96,85));  csi2_m = uint16(bitsliceget(y,108,97));

[dvd, dq] = serialDiv(go, a, c);
go = false;  dn = false;
ix = 2*t + uint8(h) + 1;                                 % element of r
if st == IDLE && m_we, mem(uint8(m_addr)+1) = m_data; end
switch st
    case IDLE
        if start
            ns = n_sym;  dm(:) = dmrs;  nh = n_hop1;  ul = ulsch;  few = o_ack <= 2 && ~cg;
            qr(:) = q_rvd;  qa(:) = q_ack;  q1(:) = q_csi1;  q2(:) = q_csi2;
            l = uint8(0);  seen1 = false;  seen2 = false;  big1(:) = 0;  big2(:) = 0;  big3(:) = 0;
            nrow(:) = 0;  ra(:) = 0;  er = false;  cs = uint8(0);  st = RD;
            if n_sym == 0 || n_sym > 14 || n_hop1 >= n_sym
                cs = uint8(1);  st = FIN;
            elseif cg && ~ulsch && n_hop1 ~= 0
                cs = uint8(3);  st = FIN;
            end
        end
    case {RD, SYM}
        mr(:) = mem(l+1);  dr = bitget(dm, l+1) == 1;  h2 = nh ~= 0 && l >= nh;  last = l == ns-1;
        if st == RD, st = SUM; else, st = LOAD; end
    case SUM                                             % M1, M2, M3 of the clause
        if dr
            if h2, seen2 = true; else, seen1 = true; end
        elseif h2
            big2(:) = big2 + mr;
        else
            big1(:) = big1 + mr;
            if seen1, big3(:) = big3 + mr; end
        end
        l = l + 1;  st = RD;
        if last
            st = HALF;
            if ~seen1 || (nh ~= 0 && ~seen2), cs = uint8(2);  st = FIN; end
        end
    case HALF
        if ~few, qr(:) = 0; end
        if nh ~= 0
            r(1) = bitshift(qr,-1);  r(3) = bitshift(qa,-1);  r(5) = bitshift(q1,-1);  r(7) = bitshift(q2,-1);
            r(2) = qr - bitshift(qr,-1);  r(4) = qa - bitshift(qa,-1);  r(6) = q1 - bitshift(q1,-1);  r(8) = q2 - bitshift(q2,-1);
        else
            r(:) = 0;  r(1) = qr;  r(3) = qa;  r(5) = q1;  r(7) = q2;
        end
        st = CHK;
        if nh ~= 0 && ~ul && (qa ~= 0 || q1 ~= 0 || q2 ~= 0)
            st = SPL1;
            if q1 == 0 || (qa == 0 && q2 == 0), cs = uint8(4);  st = FIN; end
        end
    case SPL1                                            % without UL-SCH, CSI part 1 or 2 takes the rest of each hop
        if r(3) > big3, r(3) = big3; end
        st = SPL2;
    case SPL2
        r(4) = qa - r(3);
        if q2 == 0 || (qa ~= 0 && ~few), base(:) = big1 - r(3); else, base(:) = big1 - r(1); end
        st = SPL3;
    case SPL3
        if q2 == 0 || r(5) > base, r(5) = base; end
        if few, x1 = big1;  x2 = big2; else, x1(:) = big1 - r(3);  x2(:) = big2 - r(4); end
        st = SPL4;
    case SPL4
        r(6) = q1 - r(5);  st = SPL5;
    case SPL5
        if q2 ~= 0, r(7) = x1 - r(5);  r(8) = x2 - r(6); end
        st = CHK;
    case CHK
        l = uint8(0);  seen1 = false;  seen2 = false;  st = SYM;
        if r(5) < 0 || r(6) < 0 || r(7) < 0 || r(8) < 0 || fi(r(7) + r(8),1,18,0,hdlfimath) ~= q2
            cs = uint8(4);  st = FIN;
        end
    case LOAD                                            % one symbol: r of each type and hop, in the order of the clause
        l = l + 1;  t = uint8(0);  h = false;  free = mr;  rv(:) = 0;  dd(:) = 1;  mm(:) = 0;  st = PICK;
        if dr
            free(:) = 0;
            if h2, seen2 = true; else, seen1 = true; end
        end
        if mr == 0, st = STEP;  t = uint8(3);  h = true; end
    case PICK
        w = r(ix);  a = free;
        if t == 1 && few, a = rv; elseif t == 2, a(:) = free - rv; end
        if t < 2, on = (~h && seen1) || (h && seen2); else, on = ~h || h2; end
        if on, st = CMP; else, st = STEP; end
    case CMP
        st = PUT;
        if w <= 0 || a == 0
            st = STEP;
        elseif mm(t+1) ~= 0
            cs = uint8(6);  st = FIN;
        elseif w >= a
            c = a;
        else
            c(:) = w;  go = true;  st = DIV;
        end
    case DIV
        if dvd, dd(t+1) = dq;  st = PUT; end
    case PUT
        mm(t+1) = c;  r(ix) = w - c;
        if t == 0, rv = c; elseif t > 1 || ~few, free(:) = free - c; end
        st = STEP;
    case STEP                                            % next hop, type, symbol
        st = PICK;
        if ~h && nh ~= 0
            h = true;
        else
            h = false;  t = t + 1;
            if t == 4, st = ROW; end
        end
    case ROW
        if mr ~= 0
            wd(:) = bitconcat(mm(4), dd(4), mm(3), dd(3), mm(2), dd(2), mm(1), dd(1), mr);
            wa = nrow;  we = true;  nrow(:) = nrow + 1;
        end
        st = SYM;
        if last
            st = WR;
            if r(3) ~= 0 || r(4) ~= 0 || r(5) ~= 0 || r(6) ~= 0 || r(7) ~= 0 || r(8) ~= 0 || ...
                    ((r(1) ~= 0 || r(2) ~= 0) && (qa ~= 0 || q1 ~= 0))
                cs = uint8(5);  st = FIN;
            elseif nrow == 0
                cs = uint8(1);  st = FIN;
            end
        end
    case FIN
        er = true;  dn = true;  st = IDLE;
    case WR                                              % the last row reaches the memory
        st = GET;
    case GET                                             % the memory is read
        ov = true;  dn = ra == 0;  st = SHOW;
    otherwise                                            % SHOW
        if next
            ov = false;
            if ra == nrow-1, st = IDLE; else, ra(:) = ra + 1;  st = GET; end
        end
end
end
