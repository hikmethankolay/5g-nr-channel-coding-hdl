function [idle, done, err, bg2, zc, k, kp, c, tb24, k1, k2, m1, cbg_ti, c_sched, out_valid, out_last, ...
    row_block, row_n, row_fs, row_fe, row_nn, row_first, row_step, row_qm, row_e] = ...
    sch_setup_hdl(start, a, r2048, g, nl, qm, rv, tbs_lbrm, cbg_n, cbgti, use_k0, k0, next)
%sch_setup_hdl Configuration ports of the whole LDPC data chain for one transport block
%   TS 38.212 clauses 5.2.2, 5.4.2.1, 6.2.1-6.2.5, 7.2.1-7.2.5. Bit-exact with src/selectBaseGraph38212.m,
%   segmentConfig38212.m, cbgConfig38212.m, ldpcRateMatchLengths.m, ldpcRateMatchConfig.m and N_ref of ldpcNref38212.m
%   start    : with idle=1, samples all ports below
%   a        : A, transport block bits without CRC, >= 1
%   r2048    : code rate x 2048 = 2 x the value in the MCS tables of TS 38.214 (some end in .5), 1..2048
%   g        : G, coded bits for the transport block, a multiple of nl*qm
%   nl       : N_L 1..4.  qm: Q_m 1, 2, 4, 6, 8, 10.  rv: redundancy version 0..3
%   tbs_lbrm : TBS_LBRM, 0 = no limited buffer (I_LBRM = 0)
%   cbg_n    : maxCodeBlockGroupsPerTransportBlock 2, 4, 6, 8, or 0 = no code block groups
%   cbgti    : CBGTI field, a cbg_n-bit number whose MSB is group 0. Not used if cbg_n = 0
%   use_k0   : 1 takes the starting position k0 (< N_cb) from the port instead of from rv (TBoMS, ldpcTbomsStart38212)
%   done     : one cycle, all configuration outputs are valid from here to the next start if err = 0
%   err      : with done, configuration not possible or not supported. No rows follow, ignore the other outputs
%   bg2, zc, k, kp, c, tb24    : ports of cb_segment, cb_desegment, ldpc_encoder and ldpc_decoder
%   c, k1, k2, m1, cbg_ti      : ports of cbg_select and cbg_merge (they pass all blocks if cbg_n = 0)
%   c_sched  : number of scheduled code blocks, 1..255
%   out_valid: a row is shown, one row per scheduled code block. next = 1 takes it, out_last marks the last one
%   row_block: 0-based index of the code block.  row_n .. row_e: ports of ldpc_ratematch and ldpc_raterecover
%   idle comes back after done with err = 1, or when the last row is taken. From start to done: 170 to 301 cycles.
%#codegen
IDLE = uint8(0); CHECK = uint8(1); BLOCKS = uint8(2); COUNT = uint8(3); KPRIME = uint8(4); LIFTINIT = uint8(5);
LIFT = uint8(6); SIZE = uint8(7); FILL = uint8(8); BUF = uint8(9); BUFW = uint8(10); GROUPS = uint8(11);
GROUPSW = uint8(12); SCHED = uint8(13); LEN = uint8(14); SHARE = uint8(15); LENL = uint8(16); LENE = uint8(17);
STEPLO = uint8(18); STEPHI = uint8(19); START = uint8(20); STARTDIV = uint8(21); STARTZ = uint8(22);
OVERRIDE = uint8(23); FIRST = uint8(24); READY = uint8(25); ROWS = uint8(26); FAIL = uint8(27);
persistent st ra rr rg rnl rqm rrv rt rcn rti rsk rk0
persistent rbg rtb b rkp rc rzc zs acc kb rk rn rfs rfe f nref ncb nn
persistent rk1 rk2 rm1 rcti m gi cs nf nq elo ehi slo shi k0r fst
persistent r grp left j hi dgo dnum dden mgo mdn ma mb mp nlqm
if isempty(st)
    st = IDLE;  ra = u21(0);  rr = uint16(0);  rg = u21(0);  rnl = uint8(1);  rqm = uint8(1);  rrv = fi(0,0,2,0,hdlfimath);
    rt = u21(0);  rcn = uint8(0);  rti = uint8(0);  rsk = false;  rk0 = uint16(0);
    rbg = false;  rtb = false;  b = u23(0);  rkp = uint16(0);  rc = uint8(0);  rzc = uint16(0);  zs = uint16(0);
    acc = uint16(0);  kb = uint16(0);  rk = uint16(0);  rn = uint16(0);  rfs = uint16(0);  rfe = uint16(0);
    f = uint16(0);  nref = u23(0);  ncb = uint16(0);  nn = uint16(0);
    rk1 = uint8(0);  rk2 = uint8(0);  rm1 = uint8(0);  rcti = uint8(0);  m = uint8(0);  gi = uint8(0);  cs = uint8(0);
    nf = uint8(0);  nq = u23(0);  elo = u23(0);  ehi = u23(0);  slo = uint16(0);  shi = uint16(0);  k0r = uint16(0);
    fst = uint16(0);  r = uint8(0);  grp = uint8(0);  left = uint8(0);  j = uint8(0);  hi = false;
    dgo = false;  dnum = u23(0);  dden = fi(0,0,15,0,hdlfimath);
    mgo = false;  mdn = false;  ma = u21(0);  mb = fi(0,0,6,0,hdlfimath);  mp = fi(0,0,27,0,hdlfimath);  nlqm = uint8(0);
end
idle = st == IDLE;  done = st == READY || st == FAIL;  err = st == FAIL;
bg2 = rbg;  zc = rzc;  k = rk;  kp = rkp;  c = rc;  tb24 = rtb;
k1 = rk1;  k2 = rk2;  m1 = rm1;  cbg_ti = rcti;  c_sched = cs;
sel = bitget(rcti, 8 - bitand(grp, uint8(7))) == 1;
out_valid = st == ROWS && sel;  out_last = out_valid && j == cs;
row_block = r;  row_n = rn;  row_fs = rfs;  row_fe = rfe;  row_nn = nn;  row_first = fst;  row_qm = rqm;
if hi, row_step = shi;  row_e = uint32(ehi); else, row_step = slo;  row_e = uint32(elo); end

[dd, q, rmd] = serialDiv(dgo, dnum, dden);
dgo = false;
md = mdn;  p = mp;                                         % product of the operands set two cycles ago
mdn = mgo;  mp(:) = ma * mb;  mgo = false;

switch st
    case IDLE
        if start
            ra(:) = a;  rr = r2048;  rg(:) = g;  rnl = nl;  rqm = qm;  rrv(:) = rv;  rt(:) = tbs_lbrm;
            rcn = cbg_n;  rti = cbgti;  rsk = use_k0;  rk0 = k0;
            st = CHECK;
        end
    case CHECK
        rtb = ra > 3824;
        rbg = ra <= 292 || (ra <= 3824 && rr <= 1372) || rr <= 512;      % R <= 0.67, R <= 0.25
        okq = rqm == 1 || rqm == 2 || rqm == 4 || rqm == 6 || rqm == 8 || rqm == 10;
        switch rcn
            case 0,    okn = true;           rcti = uint8(128);          % one group with all code blocks
            case 2,    okn = rti < 4;        rcti = bitshift(rti, 6);
            case 4,    okn = rti < 16;       rcti = bitshift(rti, 4);
            case 6,    okn = rti < 64;       rcti = bitshift(rti, 2);
            case 8,    okn = true;           rcti = rti;
            otherwise, okn = false;          rcti = uint8(0);
        end
        if ra ~= 0 && rr ~= 0 && rr <= 2048 && rg ~= 0 && rnl >= 1 && rnl <= 4 && okq && okn
            st = BLOCKS;
        else
            st = FAIL;
        end
        if rtb, b(:) = ra + fi(24,0,5,0); else, b(:) = ra + fi(16,0,5,0); end
    case BLOCKS                                             % 5.2.2: C = ceil(B/(K_cb-24))
        dnum(:) = b;  if rbg, dden(:) = 3816; else, dden(:) = 8424; end
        if (rbg && b <= 3840) || (~rbg && b <= 8448)
            rc = uint8(1);  rkp = uint16(b);  st = LIFTINIT;
        else
            dgo = true;  st = COUNT;
        end
    case COUNT
        if dd
            ce = fi(q + fi(rmd ~= 0,0,1,0), 0, 23, 0, hdlfimath);
            rc = uint8(bitsliceget(ce, 8, 1));
            dnum(:) = b;  dden(:) = bitsliceget(ce, 15, 1);  dgo = ce <= 255;
            if ce <= 255, st = KPRIME; else, st = FAIL; end
        end
    case KPRIME                                             % K' = B'/C = B/C + 24
        if dd
            rkp = uint16(bitsliceget(q, 14, 1)) + 24;
            if rmd == 0, st = LIFTINIT; else, st = FAIL; end
        end
    case LIFTINIT
        if ~rbg,         kb = uint16(22);
        elseif b > 640,  kb = uint16(10);
        elseif b > 560,  kb = uint16(9);
        elseif b > 192,  kb = uint16(8);
        else,            kb = uint16(6);
        end
        rzc = uint16(2);  zs = uint16(1);  acc = bitshift(kb, 1);  st = LIFT;
    case LIFT                                               % table 5.3.2-1 in rising order: 2..16, 18..32, 36..64, ..
        if acc >= rkp
            st = SIZE;
        else
            acc = acc + kb;  rzc = rzc + zs;
            if rzc == bitshift(zs, 4), zs = bitshift(zs, 1);  kb = bitshift(kb, 1); end
        end
    case SIZE
        if rbg                                              % K = 10 Zc, N = 50 Zc, (K_b - 2) Zc = 8 Zc
            rk = bitshift(rzc, 3) + bitshift(rzc, 1);  rfe = bitshift(rzc, 3);
            rn = bitshift(rzc, 5) + bitshift(rzc, 4) + bitshift(rzc, 1);
        else                                                % 22 Zc, 66 Zc, 20 Zc
            rk = bitshift(rzc, 4) + bitshift(rzc, 2) + bitshift(rzc, 1);  rfe = bitshift(rzc, 4) + bitshift(rzc, 2);
            rn = bitshift(rzc, 6) + bitshift(rzc, 1);
        end
        st = FILL;
    case FILL
        f = rk - rkp;  st = BUF;
    case BUF                                                % N_ref = floor(3*TBS_LBRM/(2*C))
        rfs = rfe - f;
        dnum(:) = bitshift(u23(rt), 1) + rt;  dden(:) = bitshift(uint16(rc), 1);
        nref(:) = rn;
        if rt == 0, st = GROUPS; else, dgo = true;  st = BUFW; end
    case BUFW
        if dd
            nref(:) = q;
            if q == 0, st = FAIL; else, st = GROUPS; end
        end
    case GROUPS                                             % M = min(N,C) groups
        if nref < rn, ncb = uint16(bitsliceget(nref, 16, 1)); else, ncb = rn; end
        if rcn == 0, m = uint8(1); elseif rcn < rc, m = rcn; else, m = rc; end
        dnum(:) = rc;  dden(:) = m;  dgo = true;
        ma(:) = rnl;  mb(:) = rqm;  mgo = true;  st = GROUPSW;
    case GROUPSW
        nn = skipFillers(ncb, rfs, rfe, f);
        if md, nlqm = uint8(bitsliceget(p, 8, 1)); end
        if dd
            rk2 = uint8(bitsliceget(q, 8, 1));  rm1 = uint8(bitsliceget(rmd, 8, 1));
            rk1 = rk2 + uint8(rmd ~= 0);
            gi = uint8(0);  cs = uint8(0);  st = SCHED;
        end
    case SCHED                                              % C', number of scheduled code blocks
        if gi == m
            dnum(:) = rg;  dden(:) = nlqm;
            if cs == 0, st = FAIL; else, dgo = true;  st = LEN; end
        else
            if bitget(rcti, 8 - bitand(gi, uint8(7))) == 1
                if gi < rm1, cs = cs + rk1; else, cs = cs + rk2; end
            end
            gi = gi + 1;
        end
    case LEN                                                % 5.4.2.1: G/(N_L Q_m) shared by C' blocks
        if dd
            dnum(:) = q;  dden(:) = cs;
            if rmd == 0, dgo = true;  st = SHARE; else, st = FAIL; end
        end
    case SHARE
        if dd
            nf = cs - uint8(bitsliceget(rmd, 8, 1));        % the first nf blocks get floor(), the others ceil()
            ma(:) = q;  mb(:) = rnl;  mgo = true;
            if q == 0, st = FAIL; else, st = LENL; end      % a block without bits
        end
    case LENL
        if md
            nq(:) = p;  ma(:) = p;  mb(:) = rqm;  mgo = true;  st = LENE;
            dnum(:) = p;  dden(:) = nn;  dgo = true;
        end
    case LENE
        if md, elo(:) = p;  st = STEPLO; end
    case STEPLO                                             % mod(E/Q_m, nn)
        ehi(:) = elo + nlqm;
        if dd
            slo = uint16(rmd);
            dnum(:) = nq + rnl;  dgo = true;  st = STEPHI;
        end
    case STEPHI
        if dd, shi = uint16(rmd);  st = START; end
    case START                                              % table 5.4.2.1-2
        ma(:) = ncb;
        switch rrv
            case 0,    mb(:) = 0;
            case 1,    if rbg, mb(:) = 13; else, mb(:) = 17; end
            case 2,    if rbg, mb(:) = 25; else, mb(:) = 33; end
            otherwise, if rbg, mb(:) = 43; else, mb(:) = 56; end
        end
        mgo = true;  st = STARTDIV;
    case STARTDIV
        if md, dnum(:) = p;  dden(:) = rn;  dgo = true;  st = STARTZ; end
    case STARTZ
        if dd, ma(:) = rzc;  mb(:) = q;  mgo = true;  st = OVERRIDE; end
    case OVERRIDE
        if md
            k0r = uint16(bitsliceget(p, 16, 1));  if rsk, k0r = rk0; end
            st = FIRST;
        end
    case FIRST
        fst = skipFillers(k0r, rfs, rfe, f);
        if fst == nn, fst = uint16(0); end                  % k0 in the fillers at the end of a limited buffer
        r = uint8(0);  grp = uint8(0);  left = rk1;  j = uint8(1);  hi = false;
        if k0r < ncb, st = READY; else, st = FAIL; end
    case READY
        st = ROWS;
    case ROWS
        if ~sel || next
            if sel
                hi = j >= nf;  j = j + 1;
                if out_last, st = IDLE; end
            end
            r = r + 1;
            [grp, left] = cbgNext(grp, left, rk1, rk2, rm1);
        end
    otherwise
        st = IDLE;
end
end
function y = skipFillers(x, fs, fe, f)
% Position x of d as a position in d without its fillers fs..fe-1
if x <= fs, y = x; elseif x >= fe, y = x - f; else, y = fs; end
end
function y = u21(x), y = fi(x,0,21,0,hdlfimath); end
function y = u23(x), y = fi(x,0,23,0,hdlfimath); end
