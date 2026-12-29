function [idle, in_ready, out_bit, out_valid, out_last, parity_ok, iters] = ...
    ldpc_decoder_hdl(start, bg2, zc, max_iter, llr, in_valid)
%ldpc_decoder_hdl Layered normalized min-sum decoder for the TS 38.212 LDPC codes, all BG/Zc
%   start    : with idle=1, samples bg2 (0: base graph 1, 1: base graph 2), zc and max_iter
%   llr      : N = 66*Zc / 50*Zc soft values of d_0.. (sfix6, positive = 0; fillers +31,
%              punctured 0), taken when in_valid && in_ready
%   out_bit  : K = 22*Zc / 10*Zc decoded bits on consecutive cycles, out_last marks the end
%   parity_ok: all parity checks held with stable decisions through one whole iteration
%   Bit-exact with src/decode38212.m.
%#codegen
IDLE = uint8(0); ZERO = uint8(1); LOAD = uint8(2); DEC = uint8(3); OUT = uint8(4);
fm = hdlfimath;
z8 = fi(zeros(384,1),1,8,0,fm);  z6 = fi(zeros(384,1),1,6,0,fm);
z9 = fi(zeros(384,1),1,9,0,fm);  u5 = fi(zeros(384,1),0,5,0,fm);
f1 = false(384,1);
persistent st bg z a c b cr push pushc mask off maxit iter allok okOut
persistent e e0 kc rd colbuf                                 % edge issue
persistent pv pl pc pe r0 r1 r2 r3 r4 r5 sh                  % shift computation
persistent qv ql qp qe sv sl sP sL se rA lA rB lB rC lC      % rotator
persistent lv ll Lr dv dl Q nL kq gv gl gk mg ng nG          % check node input
persistent m1 m2 ix sp sy rowEnd synEnd                      % check node state
persistent wb wk x1v x1l x1k x1e x2v x2l x2k x2e Q2 g2 s2 n2 % write back
persistent weL waL wdL weR waR wdR n3 x3v x3l x4v x4l chg
persistent appRam rRam qRam
persistent ov ol ob word w2v w2l w2b bo bv bl rp
if isempty(st)
    st = IDLE; bg = false; z = uint16(2); a = uint16(1); c = uint8(0); b = uint16(0);
    cr = z8; push = false; pushc = uint8(0); mask = f1; off = zeros(68,1,'uint16');
    maxit = uint8(1); iter = uint8(0); allok = true; okOut = false;
    e = uint16(0); e0 = uint16(0); kc = uint8(0); rd = false; colbuf = zeros(19,1,'uint8');
    pv = false(6,1); pl = false(6,1); pc = zeros(6,1,'uint8'); pe = zeros(6,1,'uint16');
    r0 = uint16(0); r1 = uint16(0); r2 = uint16(0); r3 = uint16(0); r4 = uint16(0);
    r5 = uint16(0); sh = uint16(0);
    qv = false; ql = false; qp = uint16(0); qe = uint16(0);
    sv = false(3,1); sl = false(3,1); sP = zeros(2,1,'uint16'); sL = zeros(2,1,'uint16');
    se = zeros(3,1,'uint16'); rA = z8; lA = z8; rB = z8; lB = z8; rC = z8; lC = z8;
    lv = false; ll = false; Lr = z8; dv = false; dl = false; Q = z9; nL = f1; kq = uint8(0);
    gv = false; gl = false; gk = uint8(0); mg = u5; ng = f1; nG = f1;
    m1 = u5; m2 = u5; ix = fi(zeros(384,1),0,5,0,fm); sp = f1; sy = f1; rowEnd = false; synEnd = false;
    wb = false; wk = uint8(0); x1v = false; x1l = false; x1k = uint8(0); x1e = uint16(0);
    x2v = false; x2l = false; x2k = uint8(0); x2e = uint16(0); Q2 = z9; g2 = u5; s2 = f1; n2 = f1;
    weL = false; waL = uint8(0); wdL = z8; weR = false; waR = uint16(0); wdR = z6; n3 = f1;
    x3v = false; x3l = false; x4v = false; x4l = false; chg = f1;
    appRam = hdl.RAM('RAMType','Simple dual port');
    rRam = hdl.RAM('RAMType','Simple dual port');
    qRam = hdl.RAM('RAMType','Simple dual port');
    ov = false; ol = false; ob = uint16(0); word = false(32,1);
    w2v = false; w2l = false; w2b = uint8(0); bo = false; bv = false; bl = false; rp = uint16(0);
end
idle = st == IDLE;  in_ready = st == LOAD;
out_bit = bo;  out_valid = bv;  out_last = bl;  parity_ok = okOut;  iters = iter;
if bg
    kb = uint8(10); n = uint8(52); ebase = uint16(316); ne = uint16(197);
else
    kb = uint8(22); n = uint8(68); ebase = uint16(0);   ne = uint16(316);
end

% Everything below runs from the last pipeline stage to the first, so each stage reads
% the registers its predecessor wrote in the previous cycle.
bo = word(w2b+1);  bv = w2v;  bl = w2l;

%% Memories: posteriors (48x64 bit), check messages (32x72 bit), row buffer (384x10 bit)
if st == OUT, raL = c; else, raL = pc(6); end
appQ = unpack8(appRam(pack8(wdL), repmat(waL,48,1), repmat(weL,48,1), repmat(raL,48,1)));
rQ = unpack6(rRam(pack6(wdR), repmat(fi(waR,0,9,0,fm),32,1), repmat(weR,32,1), repmat(fi(se(3),0,9,0,fm),32,1)));
qd = fi(zeros(384,1),0,10,0,fm);
for i = 1:384, qd(i) = bitconcat(fi(nL(i),0,1,0,fm), reinterpretcast(Q(i),numerictype(0,9,0))); end
qq = qRam(qd, repmat(fi(kq,0,5,0,fm),384,1), repmat(dv,384,1), repmat(fi(wk,0,5,0,fm),384,1));

%% Hard decision output
sel = bitshift(ob,-5);
for i = 1:32
    word(i) = appQ(sel*32+i) < 0;
end
w2b = uint8(bitand(ob,uint16(31)));  w2v = ov;  w2l = ol;
ov = st == OUT;  ob = rp;  ol = ov && c == kb-1 && b == z-1;

%% Write back: R = 3/4*min with sign, L = Q + R
if synEnd && any(sy & mask), allok = false; end
if x4v && any(chg), allok = false; end
layerDone = x4v && x4l;
x4v = x3v;  x4l = x3l;
for i = 1:384, chg(i) = mask(i) && ((wdL(i) < 0) ~= n3(i)); end
x3v = x2v;  x3l = x2l;  weR = x2v;  waR = x2e;  weL = x2v;  waL = colbuf(x2k+1);
for i = 1:384
    r = fi(g2(i),1,6,0,fm);
    if s2(i), r(:) = -r; end
    t = fi(Q2(i) + r,1,10,0,fm);
    if ~mask(i),     wdL(i) = 0;
    elseif t > 127,  wdL(i) = 127;
    elseif t < -127, wdL(i) = -127;
    else,            wdL(i) = t;
    end
    wdR(i) = r;
end
n3 = n2;
if push
    weL = true;  waL = pushc;  wdL = cr;
end
x2v = x1v;  x2l = x1l;  x2k = x1k;  x2e = x1e;
for i = 1:384
    Q2(i) = reinterpretcast(bitsliceget(qq(i),9,1), numerictype(1,9,0));
    n2(i) = bitget(qq(i),10) == 1;
    if ix(i) == x1k, mm = m2(i); else, mm = m1(i); end
    g2(i) = bitsrl(fi(fi(mm,0,7,0,fm) + bitsll(fi(mm,0,7,0,fm),1),0,7,0,fm), 2);
    s2(i) = xor(sp(i), bitget(qq(i),9) == 1);
end
x1v = wb;  x1l = wb && wk == kc-1;  x1k = wk;  x1e = e0 + uint16(wk);
if x1l
    wb = false;
elseif wb
    wk = wk + 1;
end
if rowEnd
    wb = true;  wk = uint8(0);
end

%% Check node: two smallest magnitudes, position of the smallest, sign product, syndrome
synEnd = rowEnd;
rowEnd = gv && gl;
if gv
    for i = 1:384
        if gk == 0
            m1(i) = mg(i);  m2(i) = 31;  ix(i) = 0;  sp(i) = ng(i);  sy(i) = nG(i);
        else
            if mg(i) < m1(i)
                m2(i) = m1(i);  m1(i) = mg(i);  ix(i) = gk;
            elseif mg(i) < m2(i)
                m2(i) = mg(i);
            end
            sp(i) = xor(sp(i), ng(i));  sy(i) = xor(sy(i), nG(i));
        end
    end
end
gv = dv;  gl = dl;  gk = kq;  nG = nL;
for i = 1:384
    ng(i) = Q(i) < 0;
    if ng(i), mag = fi(-Q(i),0,9,0,fm); else, mag = fi(Q(i),0,9,0,fm); end
    if mag > 31, mg(i) = 31; else, mg(i) = mag; end
end
if dv
    if dl, kq = uint8(0); else, kq = kq + 1; end
end
dv = lv;  dl = ll;
for i = 1:384
    nL(i) = Lr(i) < 0;
    if iter == 0, Q(i) = Lr(i); else, Q(i) = Lr(i) - rQ(i); end
end
lv = sv(3);  ll = sl(3);
for i = 1:384
    if mask(i), Lr(i) = bitor(rC(i), lC(i)); else, Lr(i) = 0; end
end

%% Rotator
sv(3) = sv(2);  sl(3) = sl(2);  se(3) = se(2);
[rC, lC] = rotStage(rB, lB, sP(2), sL(2), 6);
sv(2) = sv(1);  sl(2) = sl(1);  se(2) = se(1);
[rB, lB] = rotStage(rA, lA, sP(1), sL(1), 3);
sP(2) = sP(1);  sL(2) = sL(1);
sv(1) = qv;  sl(1) = ql;  sP(1) = qp;  sL(1) = z - qp;  se(1) = qe;
[rA, lA] = rotStage(appQ, appQ, sP(1), sL(1), 0);
qv = pv(6);  ql = pl(6);  qp = sh;  qe = pe(6);

%% Shift = V mod Zc, relative to the rotation the column is already stored with
o = off(pc(5)+1);
if r4 >= o, sh = r4 - o; else, sh = r4 + z - o; end
if pv(5), off(pc(5)+1) = r4; end
[r1n, r2n, r3n, r4n] = modZ(r0, r1, r2, r3, z);
r1 = r1n;  r2 = r2n;  r3 = r3n;  r4 = r4n;
pv(2:6) = pv(1:5);  pl(2:6) = pl(1:5);  pc(2:6) = pc(1:5);  pe(2:6) = pe(1:5);
if pv(1), colbuf(kc) = pc(1); end

%% Edge issue: one layer at a time, the next starts after the write back
[col, last, v] = decRom(ebase + e, bitshift(a,-1));   % a is odd by now: iLS = (a-1)/2
r0 = v;  pc(1) = col;  pl(1) = last;  pv(1) = rd;  pe(1) = e;
if rd
    e = e + 1;  kc = kc + 1;
    if last, rd = false; end
end

%% Control
if push, cr = z8; end
push = false;
for i = 1:384, mask(i) = uint16(i-1) < z; end
switch st
    case IDLE
        if start
            st = ZERO;  bg = bg2;  z = zc;  a = zc;  maxit = max_iter;
            b = uint16(0);  c = uint8(0);  off = zeros(68,1,'uint16');  iter = uint8(0);
        end
    case ZERO                                       % the 2*Zc punctured systematic bits
        push = true;  pushc = c;  c = c + 1;
        if c == 2, st = LOAD; end
    case LOAD
        if bitget(a,1) == 0, a = bitshift(a,-1); end
        if in_valid
            if llr == -32, cr(b+1) = -31; else, cr(b+1) = llr; end
            if b == z-1
                b = uint16(0);  push = true;  pushc = c;  c = c + 1;
                if c == n
                    st = DEC;  e = uint16(0);  e0 = uint16(0);  kc = uint8(0);
                    rd = true;  allok = true;
                end
            else
                b = b + 1;
            end
        end
    case DEC
        if layerDone
            e0 = e;  kc = uint8(0);  rd = true;
            if e == ne
                iter = iter + 1;
                if allok || iter >= maxit
                    st = OUT;  rd = false;  okOut = allok;  c = uint8(0);  b = uint16(0);
                    rp = startPos(off(1), z);
                end
                e = uint16(0);  e0 = uint16(0);  allok = true;
            end
        end
    otherwise
        if b == z-1
            b = uint16(0);  c = c + 1;
            rp = startPos(off(c+1), z);
            if c == kb, st = IDLE; end
        else
            b = b + 1;
            if rp == z-1, rp = uint16(0); else, rp = rp + 1; end
        end
end
end

function r = startPos(o, z)
if o == 0, r = uint16(0); else, r = z - o; end
end
function w = pack8(x)
w = fi(zeros(48,1),0,64,0,hdlfimath);
for k = 1:48, w(k) = bitconcat(reinterpretcast(x(8*k:-1:8*k-7), numerictype(0,8,0))); end
end
function x = unpack8(w)
x = fi(zeros(384,1),1,8,0,hdlfimath);
for k = 1:48
    for i = coder.unroll(1:8), x(8*k-8+i) = reinterpretcast(bitsliceget(w(k),8*i,8*i-7), numerictype(1,8,0)); end
end
end
function w = pack6(x)
w = fi(zeros(32,1),0,72,0,hdlfimath);
for k = 1:32, w(k) = bitconcat(reinterpretcast(x(12*k:-1:12*k-11), numerictype(0,6,0))); end
end
function x = unpack6(w)
x = fi(zeros(384,1),1,6,0,hdlfimath);
for k = 1:32
    for i = coder.unroll(1:12), x(12*k-12+i) = reinterpretcast(bitsliceget(w(k),6*i,6*i-5), numerictype(1,6,0)); end
end
end
