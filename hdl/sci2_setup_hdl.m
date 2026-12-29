function [idle, done, err, q_sci2, g_sci2, g_slsch] = sci2_setup_hdl(start, o_sci2, beta8, r2048, alpha100, ...
    n_prb, n_sh, psfch_period, psfch_ind, n_prs, ld, n_dmrs, t_pscch, n_pscch, pscch_first, ...
    ptrs_l, ptrs_k, n_id, two_layers, qm, g_pssch)
%sci2_setup_hdl TS 38.212 clause 8.4.4: coded length of the second-stage SCI, and the ports of slsch_mux/demux_hdl
%   Bit-exact with src/sci2CodedSymbols38212.m and src/psschResourceMap38211.m for QPSK (TS 38.211 clause 8.3.1.2)
%   start      : with idle=1, samples all ports below
%   o_sci2     : payload bits of the second-stage SCI without CRC, >= 1
%   beta8      : beta_offset x 8, 9..160 (every value of TS 38.213 table 9.3-2 is a multiple of 1/8)
%   r2048      : code rate of the MCS in SCI format 1-A x 2048 = 2 x the value in the MCS tables, 1..2048
%   alpha100   : sl-Scaling x 100: 50, 65, 80 or 100 (1..100 accepted)
%   n_prb      : resource blocks of PSSCH, 1..275
%   n_sh       : N_symb^sh = sl-LengthSymbols - 2 (or sl-NumRefSymbolLength - 2), 5..12
%   psfch_period, psfch_ind: sl-PSFCH-Period 0, 1, 2, 4 and the field "PSFCH overhead indication"
%   n_prs      : numSym-SL-PRS-2ndStageSCI for SCI format 2-D, otherwise 0
%   ld         : PSSCH symbols of this slot with the duplicated first one, 6..13. 0 = n_sh + 1 - PSFCH symbols
%   n_dmrs     : PSSCH DM-RS symbols 2..4.  t_pscch: PSCCH symbols 2 or 3
%   n_pscch, pscch_first: PSCCH blocks (sl-FreqResourcePSCCH) and position of the lowest one inside PSSCH.
%                The PSCCH blocks must be contiguous
%   ptrs_l     : one PT-RS every ptrs_l symbols (1, 2, 4), 0 = no PT-RS. ptrs_k: every ptrs_k blocks (2, 4)
%   n_id       : N_ID for PT-RS (src/sciNid38211.m), not used if ptrs_l = 0
%   two_layers : 0: N_L = 1, 1: N_L = 2, also the number of PT-RS ports.  qm: Q_m of the SL-SCH, 2, 4, 6, 8
%   g_pssch    : N_L * qm * (resource elements of PSSCH for second-stage SCI and SL-SCH together)
%   done       : one cycle, the outputs are valid from here to the next start if err = 0
%   err        : with done, configuration not possible or not supported (also G^SCI2 > 4096 or no room for SL-SCH)
%   q_sci2     : Q'_SCI2.  g_sci2: G^SCI2 = 2 Q', also E of the polar rate matching
%   g_slsch    : G^SL-SCH = g_pssch - N_L * qm * Q', also g of sch_setup_hdl.  With g_sci2, two_layers and
%                qm_sci2 = 2 these are the ports of slsch_mux_hdl and slsch_demux_hdl
%   From start to done: 97 to 441 cycles measured, one of them per resource block that the search visits
%#codegen
IDLE = uint8(0); CHECK = uint8(1); CHECK2 = uint8(2); BETA = uint8(3); RATE = uint8(4); PSSCH = uint8(5);
PSCCH = uint8(6); ALPHA = uint8(7); CAP = uint8(8); LIMIT = uint8(9); PTRS = uint8(10); LAYERS = uint8(11);
SYMBOL = uint8(12); BLOCKS = uint8(13); TOTAL = uint8(14); READY = uint8(15); FAIL = uint8(16);
persistent st rb rr ra np nsh ns rl nd three nc pf pl nk nid two rqm rg nprs per ind o24
persistent qn re pat ptl since isp isd l sym pscch on nextp acc nb gs dgo dnum dden mgo mdn ma mb mp nlqm
if isempty(st)
    st = IDLE;  rb = uint8(0);  rr = uint16(0);  ra = uint8(0);  np = uint16(0);  nsh = uint8(0);  ns = uint8(0);
    rl = uint8(0);  nd = uint8(0);  three = false;  nc = uint16(0);  pf = uint16(0);  pl = uint16(0);
    nk = uint8(0);  nid = uint16(0);  two = false;  rqm = uint8(0);  rg = fi(0,0,21,0,hdlfimath);
    nprs = uint8(0);  per = uint8(0);  ind = false;  o24 = uint16(0);
    qn = u24(0);  re = uint16(0);  pat = fi(0,0,13,0,hdlfimath);  ptl = uint8(0);  since = uint8(0);
    isp = false;  isd = false;  l = uint8(0);  sym = uint16(0);  pscch = false;  on = false;  nextp = uint16(0);
    acc = uint16(0);  nb = uint16(0);  gs = fi(0,0,21,0,hdlfimath);
    dgo = false;  dnum = u24(0);  dden = fi(0,0,12,0,hdlfimath);  mgo = false;  mdn = false;
    ma = uint16(0);  mb = uint8(0);  mp = u24(0);  nlqm = uint8(0);
end
idle = st == IDLE;  done = st == READY || st == FAIL;  err = st == FAIL;
q_sci2 = acc;  g_sci2 = bitshift(acc, 1);  g_slsch = gs;

[dd, q, rmd] = serialDiv(dgo, dnum, dden);
dgo = false;
md = mdn;  p = mp;                                         % product of the operands set two cycles ago
mdn = mgo;  mp(:) = fi(ma,0,16,0,hdlfimath) * fi(mb,0,8,0,hdlfimath);  mgo = false;

switch st
    case IDLE
        if start
            o24 = uint16(o_sci2) + 24;  rb = beta8;  rr = r2048;  ra = alpha100;  np = n_prb;  nsh = n_sh;
            per = psfch_period;  ind = psfch_ind;  nprs = n_prs;  rl = ld;  nd = n_dmrs;  three = t_pscch == 3;
            nc = n_pscch;  pf = pscch_first;  ptl = ptrs_l;  nk = ptrs_k;  nid = n_id;  two = two_layers;
            rqm = qm;  rg(:) = g_pssch;
            if t_pscch == 2 || t_pscch == 3, st = CHECK; else, st = FAIL; end
        end
    case CHECK
        ok = o24 ~= 24 && rb ~= 0 && rr ~= 0 && rr <= 2048 && ra ~= 0 && ra <= 100 && np ~= 0 && np <= 275 && ...
            nsh >= 5 && nsh <= 12 && (per <= 2 || per == 4) && nprs <= 12 && nc <= np && pf <= np && ...
            (ptl <= 2 || ptl == 4) && (ptl == 0 || nk == 2 || nk == 4) && (rqm == 2 || rqm == 4 || rqm == 6 || rqm == 8);
        three_ = uint8(0);  if per == 1 || (ind && per ~= 0), three_ = uint8(3); end
        ns = nsh - three_;
        if rl == 0, rl = nsh + 1 - three_; end
        pl = pf + nc;
        if two, nlqm = bitshift(rqm, 1); else, nlqm = rqm; end
        if ok, st = CHECK2; else, st = FAIL; end
    case CHECK2
        pat(:) = dmrsSymbols(rl, nd, three);
        if ns > nprs && pl <= np && rl >= 6 && rl <= 13, st = BETA; else, st = FAIL; end
        ns = ns - nprs;                                     % N_symbol^PSSCH, 0 only together with FAIL
        ma = o24;  mb = rb;  mgo = true;
    case BETA                                               % ceil((O+24)*beta/(2*R)), numerator x 128
        if pat == 0
            st = FAIL;
        elseif md
            dnum(:) = bitshift(p, 7);  dden(:) = rr;  dgo = true;
            ma = np;  mb = ns;  mgo = true;  st = RATE;
        end
    case RATE
        if md, re = uint16(bitsliceget(p, 16, 1)); end
        if dd
            qn(:) = q + fi(rmd ~= 0,0,1,0);
            ma = nc;  mb = uint8(2) + uint8(three);  if ns < mb, mb = ns; end
            mgo = true;  st = PSSCH;
        end
    case PSSCH
        if md
            re = re - uint16(bitsliceget(p, 16, 1));  st = PSCCH;
        end
    case PSCCH                                              % subcarriers x alpha
        ma = bitshift(re, 3) + bitshift(re, 2);  mb = ra;  mgo = true;
        if re == 0, st = FAIL; else, st = ALPHA; end
    case ALPHA
        if md, dnum(:) = p;  dden(:) = 100;  dgo = true;  st = CAP; end
    case CAP
        if dd
            cap = fi(q + fi(rmd ~= 0,0,1,0), 0, 24, 0, hdlfimath);
            if cap < qn, qn(:) = cap; end
            st = LIMIT;
        end
    case LIMIT                                              % G^SCI2 <= 4096 cannot hold any more
        dnum(:) = rg;  dden(:) = nlqm;  dgo = qn <= 2048;
        if qn > 2048, st = FAIL; else, st = LAYERS; end
    case LAYERS
        if dd
            dnum(:) = nid;
            dden(:) = bitand(np, uint16(nk) - 1);           % TS 38.211 clause 8.4.1.2.2: N_RB mod K, or K if that is 0
            if dden == 0, dden(:) = nk; end
            dgo = ptl ~= 0;
            if rmd ~= 0, st = FAIL; elseif ptl ~= 0, st = PTRS; else, st = SYMBOL; end
        end
        acc = uint16(0);  l = uint8(0);  on = false;  since = ptl - 1;  if ptl == 0, since = uint8(0); end
    case PTRS                                               % k_ref^RB = N_ID mod (..)
        if dd, sym = uint16(rmd);  st = SYMBOL; end
    case SYMBOL                                             % next symbol: DM-RS, PT-RS or neither
        isd = bitget(pat, 1) == 1;  pat(:) = bitsrl(pat, 1);
        pscch = l < 2 || (three && l == 2);
        isp = false;
        if isd
            since = uint8(0);
        elseif ptl ~= 0
            since = since + 1;
            if since == ptl, isp = true;  since = uint8(0); end
        end
        % The first symbol that carries DM-RS. PSCCH in all blocks leaves none in its symbols
        on = on || (isd && ~(pscch && nc == np));
        nb = uint16(0);  nextp = sym;  l = l + 1;
        if acc >= qn, st = BLOCKS; elseif l == rl, st = FAIL; elseif on, st = BLOCKS; end
    case BLOCKS
        if acc >= qn
            ma = acc;  mb = nlqm;  mgo = true;  st = TOTAL;
        else
            free = uint16(12);
            if isd, free = uint16(6); end
            if isp && nb == nextp, free = uint16(11) - uint16(two); end
            if nb == nextp, nextp = nextp + uint16(nk); end
            if pscch && nb >= pf && nb < pl, free = uint16(0); end
            acc = acc + free;
            nb = nb + 1;
            if nb == np, st = SYMBOL; end
        end
    case TOTAL                                              % gamma is included in acc
        gs(:) = rg - fi(p, 0, 21, 0, hdlfimath);
        if md
            if acc > 2048 || p >= rg, st = FAIL; else, st = READY; end
        end
    otherwise
        st = IDLE;
end
end
function m = dmrsSymbols(ld, n, three)
% TS 38.211 table 8.4.1.1.2-1, bit i = symbol i counted from the duplicated first symbol + 1. 0 = not defined
m = uint16(0);
if n == 2
    if ld <= 8,         m = uint16(2^0 + 2^4);
    elseif ld <= 10 && ~three, m = uint16(2^2 + 2^7);
    elseif ld <= 10,    m = uint16(2^3 + 2^7);
    elseif ~three,      m = uint16(2^2 + 2^9);
    else,               m = uint16(2^3 + 2^9);
    end
elseif n == 3
    if ld >= 13,        m = uint16(2^0 + 2^5 + 2^10);
    elseif ld >= 11,    m = uint16(2^0 + 2^4 + 2^8);
    elseif ld >= 9,     m = uint16(2^0 + 2^3 + 2^6);
    end
elseif n == 4 && ld >= 11
    m = uint16(2^0 + 2^3 + 2^6 + 2^9);
end
end
function y = u24(x), y = fi(x,0,24,0,hdlfimath); end
