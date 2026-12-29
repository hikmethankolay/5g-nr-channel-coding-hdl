function [idle, done, err, cause, nlqm, q_ack, q_cg, q_csi1, q_csi2, q_rvd, e_ack, e_cg, e_csi1, e_csi2, ...
    c_ack, c_cg, c_csi1, c_csi2, er_ack, er_cg, er_csi1, er_csi2, g_rvd, g_ulsch, csi2_fits] = uci_pusch_setup_hdl( ...
    start, m_we, m_addr, m_data, n_sym, dmrs, n_hop1, ulsch, layers, qm, alpha20, sum_kr, r2048, n_slots, m_nom, ...
    o_ack, o_cg, o_csi1, o_csi2, b_ack, b_cg, b_csi1, b_csi2)
%uci_pusch_setup_hdl TS 38.212 clause 6.3.2.4: coded symbols and rate matching lengths of UCI on PUSCH
%   Same results as uciPuschLengths38212, in exact integer arithmetic. One start per PUSCH (or slot, or repetition).
%   Resource elements (RE) per symbol, the same write port as in ulsch_mux_setup_hdl:
%   m_we     : with idle=1, writes m_data to symbol m_addr. A write together with start still counts. Values stay until overwritten
%   m_addr   : 0..13, 0 = first symbol of the PUSCH
%   m_data   : 0..4095, RE for data in this symbol, without DM-RS and PT-RS (p.mUlsch)
%   Sampled with start && idle:
%   n_sym    : symbols of the PUSCH, 1..14
%   dmrs     : bit l is 1 if symbol l carries DM-RS
%   n_hop1   : symbols in the first hop, 0 = no frequency hopping
%   ulsch    : 1 if UL-SCH data is present
%   layers   : 1..4, layers of the codeword that carries UCI.  qm: its modulation order 1, 2, 4, 6, 8
%   alpha20  : 20 * scaling: 10, 13, 16, 20 for 0.5, 0.65, 0.8, 1 (exact for 1..20)
%   sum_kr   : with UL-SCH: sum of the code block sizes K_r, > 0
%   r2048    : without UL-SCH: 2048 * target code rate = 2 * the value in the MCS table, > 0
%   n_slots  : numberOfSlotsTBoMS: 1, 2, 4 or 8. Used only with UL-SCH
%   m_nom    : repetition type B with UL-SCH: UCI RE of the whole nominal repetition, sum(p.mUciNominal). Otherwise 0
%   o_*      : payload bits 0..1706 of HARQ-ACK, CG-UCI/UTO-UCI/UEIRI, CSI part 1, CSI part 2. o_ack + o_cg <= 1706
%   b_*      : 40 * beta offset, 0..8191. Exact for every value of TS 38.213 Tables 9.3-1 and 9.3-2 (2..5040)
%   Outputs, valid with done, stable until the next start:
%   err, cause : 1 if there is no result. 1 parameter out of range, 2 a hop without DM-RS, 3 CG-UCI without UL-SCH.
%              The other outputs are then not valid
%   nlqm     : layers * qm, coded bits per RE
%   q_*      : Q', coded symbols per layer. 0 = the type is not sent. HARQ-ACK coded with CG-UCI is in *_ack, *_cg is 0
%   e_*      : E_UCI = nlqm * q.  c_*: code blocks 0..2.  er_*: E_r = floor(e / c)
%   q_rvd, g_rvd : RE and coded bits reserved for up to 2 HARQ-ACK bits
%   g_ulsch  : coded bits left for UL-SCH in this slot, G of clause 6.2.5. 0 without UL-SCH
%   csi2_fits: 0 if some of CSI part 2 has to be omitted (TS 38.214 clause 5.2.3)
%   Latency from start to done: about 320 cycles, up to about 600. More, about one cycle per reserved RE, only if the
%   reserved elements of the first hop run over into a symbol that both hops fill partly
%#codegen
IDLE = uint8(0); RD = uint8(1); SUM = uint8(2); OP = uint8(3); M1 = uint8(4); M2 = uint8(5); DV = uint8(6); DVW = uint8(7);
WB = uint8(8); LIM = uint8(9); RRD = uint8(10); RCNT = uint8(11); RADD = uint8(12); RD1 = uint8(13); RD2 = uint8(14);
RCMP = uint8(15); OUT = uint8(16); FIN = uint8(17); PM = uint8(18); PW = uint8(19); CHK = uint8(20); SAV = uint8(21);
% Operations of the shared multiplier and divider, in this order
NLQM = uint8(0); RQ = uint8(1); LIMA = uint8(2); LIMT = uint8(3); DRVD = uint8(4); DACK = uint8(5); DC1 = uint8(6); DC2 = uint8(7);
ERVD = uint8(8); EACK = uint8(9); ECG = uint8(10); EC1 = uint8(11); EC2 = uint8(12); EUL = uint8(13); FIT = uint8(14);
u = @(w) fi(0,0,w,0,hdlfimath);  s18 = fi(0,1,18,0,hdlfimath);
persistent st op m ns dm nh ul nl q0 al sk r nsl nom oa og o1 o2 ba bg b1 b2 ...
    l mr dr h2 seen1 seen2 last tot aft all few joint typeB ...
    ma mb mp num den go rq p x lim lima ackMax csiMax bef1 bef2 dem ...
    w1 w2 c1 c2 nr d1 p1 p2 n1 n2 same ...
    nq qa qg q1 q2 qr ea eg e1 e2 gr gu fits er cs dn
if isempty(st)
    st = IDLE;  op = NLQM;  m = fi(zeros(1,16),0,12,0,hdlfimath);  ns = uint8(0);  dm = u(14);  nh = uint8(0);  ul = false;
    nl = u(3);  q0 = u(4);  al = u(5);  sk = u(24);  r = u(12);  nsl = u(4);  nom = u(16);
    oa = u(11);  og = u(11);  o1 = u(11);  o2 = u(11);  ba = u(13);  bg = u(13);  b1 = u(13);  b2 = u(13);
    l = uint8(0);  mr = u(12);  dr = false;  h2 = false;  seen1 = false;  seen2 = false;  last = false;
    tot = u(16);  aft = u(16);  all = u(16);  few = false;  joint = false;  typeB = false;
    ma = u(24);  mb = u(17);  mp = u(41);  num = u(44);  den = u(30);  go = false;  rq = u(24);  p = u(24);  x = u(16);
    lim = s18;  lima = s18;  ackMax = s18;  csiMax = s18;  bef1 = s18;  bef2 = s18;  dem = s18;
    w1 = u(16);  w2 = u(16);  c1 = u(12);  c2 = u(12);  nr = u(16);  d1 = u(12);  p1 = u(13);  p2 = u(13);
    n1 = u(12);  n2 = u(12);  same = u(12);
    nq = u(6);  qa = u(16);  qg = u(16);  q1 = u(16);  q2 = u(16);  qr = u(16);
    ea = u(21);  eg = u(21);  e1 = u(21);  e2 = u(21);  gr = u(21);  gu = u(21);  fits = false;  er = false;  cs = uint8(0);  dn = false;
end
idle = st == IDLE;  done = dn;  err = er;  cause = cs;  nlqm = uint8(nq);
q_ack = uint16(qa);  q_cg = uint16(qg);  q_csi1 = uint16(q1);  q_csi2 = uint16(q2);  q_rvd = uint16(qr);
e_ack = uint32(ea);  e_cg = uint32(eg);  e_csi1 = uint32(e1);  e_csi2 = uint32(e2);
jo = fi(oa + og,0,12,0,hdlfimath);
if joint, ja = jo;  jg = u(12); else, ja = fi(oa,0,12,0,hdlfimath);  jg = fi(og,0,12,0,hdlfimath); end
[c_ack, er_ack] = blocks(ja, ea);  [c_cg, er_cg] = blocks(jg, eg);
[c_csi1, er_csi1] = blocks(fi(o1,0,12,0,hdlfimath), e1);  [c_csi2, er_csi2] = blocks(fi(o2,0,12,0,hdlfimath), e2);
g_rvd = uint32(gr);  g_ulsch = uint32(gu);  csi2_fits = fits;

[dvd, dq, drem] = serialDiv(go, num, den);
go = false;  dn = false;
mpNew = fi(ma*mb,0,41,0,hdlfimath);                      % multiplier: registers in front and behind

if st == IDLE && m_we, m(uint8(m_addr)+1) = m_data; end
switch st
    case IDLE
        if start
            ns = n_sym;  dm(:) = dmrs;  nh = n_hop1;  ul = ulsch;  nl(:) = layers;  q0(:) = qm;  al(:) = alpha20;  sk(:) = sum_kr;
            r(:) = r2048;  nsl(:) = n_slots;  nom(:) = m_nom;
            oa(:) = o_ack;  og(:) = o_cg;  o1(:) = o_csi1;  o2(:) = o_csi2;
            ba(:) = b_ack;  bg(:) = b_cg;  b1(:) = b_csi1;  b2(:) = b_csi2;
            few = o_ack <= 2 && o_cg == 0;  joint = o_ack ~= 0 && o_cg ~= 0;  typeB = ulsch && m_nom ~= 0;
            l = uint8(0);  seen1 = false;  seen2 = false;  tot(:) = 0;  aft(:) = 0;  all(:) = 0;
            er = false;  cs = uint8(0);
            % Ranges that the narrower registers above cannot show any more
            if n_sym == 0 || n_sym > 14 || n_hop1 >= n_sym || layers == 0 || layers > 4 || ...
                    ~(qm == 1 || qm == 2 || qm == 4 || qm == 6 || qm == 8) || alpha20 == 0 || alpha20 > 20 || ...
                    o_ack > 1706 || o_cg > 1706 || o_csi1 > 1706 || o_csi2 > 1706
                er = true;  cs = uint8(1);
            end
            st = CHK;
        end
    case CHK
        if jo > 1706 || (ul && (sk == 0 || ~(nsl == 1 || nsl == 2 || nsl == 4 || nsl == 8))) || (~ul && r == 0)
            er = true;  cs = uint8(1);
        elseif ~er && og ~= 0 && ~ul
            er = true;  cs = uint8(3);
        end
        st = RD;
    case RD                                              % sums over the symbols
        if er
            dn = true;  st = IDLE;
        else
            mr(:) = m(l+1);  dr = bitget(dm, l+1) == 1;  h2 = nh ~= 0 && l >= nh;  last = l == ns-1;  st = SUM;
        end
    case SUM
        all(:) = all + mr;
        if dr
            if h2, seen2 = true; else, seen1 = true; end
        else
            tot(:) = tot + mr;
            if seen1 || seen2, aft(:) = aft + mr; end
        end
        l = l + 1;  st = RD;
        if last
            op = NLQM;  st = OP;
            if ~seen1 || (nh ~= 0 && ~seen2), er = true;  cs = uint8(2);  st = RD; end
        end
    case OP                                              % operands
        if typeB, x = nom; else, x = tot; end            % RE in the first terms of the minimum
        switch op
            case NLQM, ma(:) = nl;   mb(:) = q0;
            case RQ,   ma(:) = r;    mb(:) = q0;
            case LIMA, ma(:) = aft;  mb(:) = al;
            case LIMT, ma(:) = x;    mb(:) = al;
            case DRVD, ma(:) = 2;    mb(:) = ba;
            case DACK
                if joint, ma(:) = addCrc(jo);  mb(:) = ba;
                elseif og ~= 0, ma(:) = addCrc(jg);  mb(:) = bg;
                else, ma(:) = addCrc(ja);  mb(:) = ba;
                end
                if og ~= 0, x = tot; end                 % no variant for repetition type B with CG-UCI
            case DC1,  ma(:) = addCrc(fi(o1,0,12,0,hdlfimath));  mb(:) = b1;
            case DC2,  ma(:) = addCrc(fi(o2,0,12,0,hdlfimath));  mb(:) = b2;
            case ERVD, ma(:) = qr;   mb(:) = nq;
            case EACK, ma(:) = qa;   mb(:) = nq;
            case ECG,  ma(:) = qg;   mb(:) = nq;
            case EC1,  ma(:) = q1;   mb(:) = nq;
            case EC2,  ma(:) = q2;   mb(:) = nq;
            case EUL,  ma(:) = nr;   mb(:) = nq;
            otherwise, ma(:) = e2;   mb(:) = r;
        end
        st = M1;
    case M1
        mp(:) = mpNew;  st = M2;
    case M2
        if op >= DRVD && op <= DC2                       % demand: payload * beta, then * RE * slots
            p(:) = mp;  ma(:) = mp;  mb(:) = x;  st = PM;
        elseif op == LIMA || op == LIMT
            num(:) = mp;  den(:) = 20;  go = true;  st = DVW;
        else
            st = WB;
        end
    case PM
        mp(:) = mpNew;  st = PW;
    case PW
        if ~ul,           num(:) = bitshift(fi(p,0,44,0,hdlfimath), 11);
        elseif nsl == 8,  num(:) = bitshift(fi(mp,0,44,0,hdlfimath), 3);
        elseif nsl == 4,  num(:) = bitshift(fi(mp,0,44,0,hdlfimath), 2);
        elseif nsl == 2,  num(:) = bitshift(fi(mp,0,44,0,hdlfimath), 1);
        else,             num(:) = mp;
        end
        st = DV;
    case DV
        den(:) = bitshift(fi(rq,0,30,0,hdlfimath),5) + bitshift(fi(rq,0,30,0,hdlfimath),3);  go = true;  st = DVW;
    case DVW                                             % dem = ceil(num/den), limited to 2^17-1
        if dvd
            if bitsliceget(dq,44,17) ~= 0, dem(:) = 131071; else, dem(:) = fi(dq,0,17,0,hdlfimath) + (drem ~= 0); end
            st = WB;
        end
    case WB
        st = OP;
        switch op
            case NLQM
                nq(:) = mp;  op = LIMA;
                if ul, rq(:) = sk; else, op = RQ; end
            case RQ,   rq(:) = mp;  op = LIMA;
            case LIMA, lima = dem;  op = LIMT;
            case LIMT
                if typeB
                    if dem > tot, dem(:) = tot; end
                    ackMax = dem;  csiMax = dem;
                else
                    ackMax = lima;
                    if ul, csiMax = dem; else, csiMax(:) = tot; end
                end
                qa(:) = 0;  qg(:) = 0;  q1(:) = 0;  q2(:) = 0;  qr(:) = 0;  bef1(:) = 0;  bef2(:) = 0;  fits = true;
                if few, op = DRVD; else, op = DACK; end
            case DRVD
                if dem < ackMax, qr(:) = dem; else, qr(:) = ackMax; end
                nr(:) = 0;  l = uint8(0);  st = LIM;
            case {DACK, DC1, DC2}
                if op == DACK && og ~= 0,  lim = lima;
                elseif op == DACK,         lim = ackMax;
                elseif op == DC1,          lim(:) = csiMax - bef1;
                else,                      lim(:) = csiMax - bef2;
                end
                st = SAV;
            case ERVD, gr(:) = mp;  op = EACK;
            case EACK, ea(:) = mp;  op = ECG;
            case ECG,  eg(:) = mp;  op = EC1;
            case EC1,  e1(:) = mp;  op = EC2;
            case EC2
                e2(:) = mp;  op = EUL;
                % HARQ-ACK of up to 2 bits overwrites data, everything else takes its place
                nr(:) = all - q1 - q2 - qg;
                if ~few, nr(:) = nr - qa; end
            case EUL
                if ul, gu(:) = mp; else, gu(:) = 0; end
                op = FIT;
            otherwise                                    % code rate of CSI part 2 below R/beta
                if ~ul && o2 ~= 0
                    fits = bitshift(fi(p,0,44,0,hdlfimath),8) < fi(bitshift(fi(mp,0,44,0,hdlfimath),2) + mp,0,44,0,hdlfimath);
                end
                st = FIN;
        end
    case LIM                                             % split of the reserved elements into hops
        w1 = qr;  w2(:) = 0;  seen1 = false;  seen2 = false;
        if nh ~= 0, w1(:) = bitshift(qr,-1);  w2(:) = qr - bitshift(qr,-1); end
        if o1 == 0, op = DACK;  st = OP; else, st = RRD; end   % their number per symbol matters only for CSI part 1
    case RRD
        mr(:) = m(l+1);  dr = bitget(dm, l+1) == 1;  h2 = nh ~= 0 && l >= nh;  last = l == ns-1;  st = RCNT;
    case RCNT
        c1(:) = 0;  c2(:) = 0;
        if dr
            if h2, seen2 = true; else, seen1 = true; end
        else
            if seen1, if w1 >= mr, c1 = mr; else, c1(:) = w1; end, end
            if seen2, if w2 >= mr, c2 = mr; else, c2(:) = w2; end, end
        end
        st = RADD;
    case RADD
        w1(:) = w1 - c1;  w2(:) = w2 - c2;
        l = l + 1;  st = RRD;
        if last, st = OUT; end
        if ~dr && (c1 == mr || c2 == mr)
            nr(:) = nr + mr;
        else
            nr(:) = nr + c1 + c2;
            if c1 ~= 0 && c2 ~= 0                        % the first hop ran over into elements reserved by the second
                num(:) = mr;  den(:) = c1;  go = true;  st = RD1;
            end
        end
    case RD1
        if dvd
            d1(:) = dq;  num(:) = mr;  den(:) = c2;  go = true;  st = RD2;
        end
    case RD2
        if dvd
            p1(:) = 0;  p2(:) = 0;  n1 = c1;  n2 = c2;  same(:) = 0;  st = RCMP;
        end
    case RCMP                                            % elements in both sets {0, d1, 2 d1, ..}, {0, d2, 2 d2, ..}
        if n1 == 0 || n2 == 0
            nr(:) = nr - same;
            if last, st = OUT; else, st = RRD; end
        else
            le = p1 <= p2;  ge = p1 >= p2;
            if le && ge, same(:) = same + 1; end
            if le, p1(:) = p1 + d1;  n1(:) = n1 - 1; end
            if ge, p2(:) = p2 + fi(dq,0,12,0,hdlfimath);  n2(:) = n2 - 1; end
        end
    case OUT
        bef1(:) = nr;  op = DACK;  st = OP;
    case SAV                                             % Q' = min(demand, limit), not below 0
        st = OP;
        v = dem;
        if op == DC1
            if (~ul && o2 == 0) || dem > lim, v = lim; end
        elseif op == DC2
            if ul, fits = o2 == 0 || dem <= lim; end
            if ~ul || dem > lim, v = lim; end
        elseif dem > lim
            v = lim;
        end
        pos = v;  if v < 0, pos(:) = 0; end
        if op == DACK
            if og ~= 0 && ~joint, qg(:) = pos; elseif oa ~= 0, qa(:) = pos; end
            if ~few, bef1 = pos;  bef2 = pos; end
            op = DC1;
        elseif op == DC1
            if o1 ~= 0, q1(:) = pos;  bef2(:) = bef2 + v; end
            op = DC2;
        else
            if o2 ~= 0, q2(:) = pos; end
            op = ERVD;
        end
    otherwise                                            % FIN
        dn = true;  st = IDLE;
end
end
function y = addCrc(o)
% Payload plus CRC bits, clause 6.3.1.2.1. No CRC with the small block codes
y = o;
if o >= 20, y(:) = o + 11; elseif o >= 12, y(:) = o + 6; end
end
function [c, er] = blocks(o, e)
% Clause 5.2.1
two = o >= 1013 || (o >= 360 && e >= 1088);
if two, c = uint8(2);  er = uint32(bitshift(e,-1)); else, c = uint8(o ~= 0);  er = uint32(e); end
end
