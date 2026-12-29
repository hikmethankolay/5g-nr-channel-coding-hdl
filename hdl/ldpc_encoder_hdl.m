function [idle, in_ready, out_bit, out_valid, out_last] = ldpc_encoder_hdl(start, bg2, zc, in_bit, in_valid)
%ldpc_encoder_hdl TS 38.212 clause 5.3.2 LDPC encoder: one code block at a time, all BG/Zc
%   start    : with idle=1, samples bg2 (0: base graph 1, 1: base graph 2) and zc
%   in_bit   : K = 22*Zc / 10*Zc bits c_0.., fillers as 0, taken when in_valid && in_ready
%   out_bit  : N = 66*Zc / 50*Zc bits d_0.. on consecutive cycles, out_last marks d_{N-1}
%   The output is stalled with the generated clk_enable.
%#codegen
IDLE = uint8(0); LOAD = uint8(1); ENC = uint8(2); OUT = uint8(3);
persistent st bg z a c b cr push pushc e rown wrow issued
persistent pv pl pc r0 r1 r2 r3 r4 qv ql qp
persistent sv sl sP sL rA lA rB lB rC lC mask acc we wa wd ram
persistent ov ol ob word w2v w2l w2b bo bv bl
if isempty(st)
    st = IDLE; bg = false; z = uint16(2); a = uint16(1); c = uint8(0); b = uint16(0);
    cr = false(384,1); push = false; pushc = uint8(0);
    e = uint16(0); rown = uint8(0); wrow = uint8(0); issued = false;
    pv = false(5,1); pl = false(5,1); pc = zeros(5,1,'uint8');
    r0 = uint16(0); r1 = uint16(0); r2 = uint16(0); r3 = uint16(0); r4 = uint16(0);
    qv = false; ql = false; qp = uint16(0);
    sv = false(3,1); sl = false(3,1); sP = zeros(2,1,'uint16'); sL = zeros(2,1,'uint16');
    rA = false(384,1); lA = false(384,1); rB = false(384,1); lB = false(384,1);
    rC = false(384,1); lC = false(384,1); mask = false(384,1);
    acc = false(384,1); we = false; wa = uint8(0); wd = false(384,1);
    ram = hdl.RAM('RAMType','Simple dual port');
    ov = false; ol = false; ob = uint16(0); word = false(32,1);
    w2v = false; w2l = false; w2b = uint8(0); bo = false; bv = false; bl = false;
end
idle = st == IDLE;  in_ready = st == LOAD;
out_bit = bo;  out_valid = bv;  out_last = bl;
if bg, kb = uint8(10); m = uint8(42); else, kb = uint8(22); m = uint8(46); end

% Everything below runs from the last pipeline stage to the first, so each stage reads
% the registers its predecessor wrote in the previous cycle.
bo = word(w2b+1);  bv = w2v;  bl = w2l;

% Column memory: 12 banks of 32 bits, address = base graph column
if st == OUT, ra = c; else, ra = pc(5); end
q = unpackBits(ram(packBits(wd), repmat(wa,12,1), repmat(we,12,1), repmat(ra,12,1)));
sel = bitshift(ob,-5);
for i = 1:32
    word(i) = q(sel*32+i);
end
w2b = uint8(bitand(ob,uint16(31)));  w2v = ov;  w2l = ol;
ov = st == OUT;  ob = b;  ol = c == kb+m-1 && b == z-1;

% Row accumulator; row n of the schedule produces column kb+n
sum1 = xor(acc, (rC | lC) & mask);
we = false;
if sv(3)
    if sl(3)
        we = true;  wa = kb + wrow;  wd = sum1;
        wrow = wrow + 1;
        acc = false(384,1);
    else
        acc = sum1;
    end
end
if push
    we = true;  wa = pushc;  wd = cr;
end

% Rotator
sv(3) = sv(2);  sl(3) = sl(2);
[rC, lC] = rotStage(rB, lB, sP(2), sL(2), 6);
sv(2) = sv(1);  sl(2) = sl(1);
[rB, lB] = rotStage(rA, lA, sP(1), sL(1), 3);
sP(2) = sP(1);  sL(2) = sL(1);
sv(1) = qv;  sl(1) = ql;  sP(1) = qp;  sL(1) = z - qp;
[rA, lA] = rotStage(q, q, sP(1), sL(1), 0);
qv = pv(5);  ql = pl(5);  qp = r4;

% Shift = V mod Zc
[r1n, r2n, r3n, r4n] = modZ(r0, r1, r2, r3, z);
r1 = r1n;  r2 = r2n;  r3 = r3n;  r4 = r4n;
pv(2:5) = pv(1:4);  pl(2:5) = pl(1:4);  pc(2:5) = pc(1:4);

% Edge issue; the first four rows feed later ones, so wait for each to be written back
stall = rown ~= 0 && rown <= 4 && wrow ~= rown;
go = st == ENC && ~issued && ~stall;
[col, last, v] = encRom(e, bitshift(a,-1));      % a is odd by now: iLS = (a-1)/2
r0 = v;  pc(1) = col;  pl(1) = last;  pv(1) = go;
if go
    e = e + 1;
    if last
        rown = rown + 1;
        issued = rown == m;
    end
end

% Control
if push, cr = false(384,1); end
push = false;
for i = 1:384, mask(i) = uint16(i-1) < z; end
switch st
    case IDLE
        if start
            st = LOAD;  bg = bg2;  z = zc;  a = zc;  b = uint16(0);  c = uint8(0);
            if bg2, e = uint16(319); else, e = uint16(0); end
            rown = uint8(0);  wrow = uint8(0);  issued = false;
        end
    case LOAD
        if bitget(a,1) == 0, a = bitshift(a,-1); end
        if in_valid
            cr(b+1) = in_bit;
            if b == z-1
                b = uint16(0);  push = true;  pushc = c;  c = c + 1;
                if c == kb, st = ENC; end
            else
                b = b + 1;
            end
        end
    case ENC
        if issued && wrow == m
            st = OUT;  c = uint8(2);  b = uint16(0);
        end
    otherwise
        if b == z-1
            b = uint16(0);  c = c + 1;
            if c == kb+m, st = IDLE; end
        else
            b = b + 1;
        end
end
end

function w = packBits(x)
w = fi(zeros(12,1), 0, 32, 0);
for k = 1:12
    w(k) = bitconcat(fi(x(32*k:-1:32*k-31), 0, 1, 0));
end
end
function x = unpackBits(w)
x = false(384,1);
for k = 1:12
    for i = 1:32
        x(32*k-32+i) = bitget(w(k), i) == 1;
    end
end
end
