function [idle, in_ready, out_bit, out_valid, out_last, crc_ok] = polar_decoder_hdl( ...
    start, n, k, crc_sel, rnti, in_llr, in_kind, in_pos, in_valid)
%polar_decoder_hdl CRC-aided SC list decoder (list size 4) for the polar codes of TS 38.212 clause 5.3.1
%   start   : with idle=1, samples n (log2 N, 5..10), k (K including CRC), crc_sel and rnti
%   crc_sel : 0 CRC6, 1 CRC11, 2 CRC24C, 3 CRC24C with 24 ones in front and rnti mask (DCI)
%   in_llr  : N LLRs of d_0.., positive = bit 0, taken when in_valid && in_ready, together with
%   in_kind : role of u_i (0 frozen, 1 information, 2 parity check) and
%   in_pos  : index of the output bit carried by u_i, both from src/polarDecodeConfig38212.m
%   out_bit : c_0..c_{K-1} on consecutive cycles, out_last marks c_{K-1}, crc_ok holds with out_valid
%   Bit-exact model: src/polarDecode38212.m
%#codegen
IDLE = uint8(0); LOAD = uint8(1); CALC = uint8(2); LEAF = uint8(3); COMB = uint8(4); NEXT = uint8(5);
SETUP = uint8(6); PICK = uint8(7); TRACE = uint8(8); CHECK = uint8(9); OUT = uint8(10);
fm = hdlfimath;
persistent st nr kr sel rn i s h j w isG toLeaf
persistent chRam lrRam btRam inRam tbRam obRam
persistent chWe chWa chWd inWe inWa inWd
persistent v1 g1 c1 t1 a1 o1 s1 v2 g2 a2 t2 o2 v3 a3 t3 o3 A B U R lam
persistent ptrL ptrB pm cand le rnk par v npm mn y u0 ur
persistent d1 dt1 do1 da1 dl1 ds1 d2 da2 dl2 btD
persistent tbWe tbWa tbD
persistent k1 cur tried final tv obWe obWa obD crc rs cv cl cw ov ol bo bv bl okr
if isempty(st)
    st = IDLE; nr = uint8(5); kr = uint16(32); sel = fi(0,0,2,0,fm); rn = fi(0,0,16,0,fm);
    i = uint16(0); s = uint8(1); h = uint16(1); j = uint16(0); w = uint8(0); isG = false; toLeaf = false;
    chRam = hdl.RAM('RAMType','Simple dual port');  lrRam = hdl.RAM('RAMType','Simple dual port');
    btRam = hdl.RAM('RAMType','Simple dual port');  inRam = hdl.RAM('RAMType','Simple dual port');
    tbRam = hdl.RAM('RAMType','Simple dual port');  obRam = hdl.RAM('RAMType','Simple dual port');
    chWe = false(2,1); chWa = fi(0,0,9,0,fm); chWd = fi(0,1,6,0,fm);
    inWe = false; inWa = fi(0,0,10,0,fm); inWd = fi(0,0,12,0,fm);
    v1 = false; g1 = false; c1 = false; t1 = false; a1 = fi(0,0,9,0,fm); o1 = false; s1 = uint8(1);
    v2 = false; g2 = false; t2 = false; a2 = fi(0,0,9,0,fm); o2 = false;
    v3 = false; t3 = false; a3 = fi(0,0,9,0,fm); o3 = false;
    A = fi(zeros(4,1),1,8,0,fm); B = A; R = A; lam = A; U = false(4,1);
    ptrL = fi(zeros(4,10),0,2,0,fm); ptrB = ptrL;
    pm = fi(zeros(4,1),0,11,0,fm); npm = pm; mn = fi(0,0,11,0,fm); cand = fi(zeros(8,1),0,11,0,fm);
    le = false(8,8); rnk = fi(zeros(8,1),0,3,0,fm); par = fi(zeros(4,1),0,2,0,fm); v = false(4,1);
    y = false(4,5); u0 = false(4,1); ur = false(4,1);
    d1 = false; dt1 = false; do1 = false; da1 = fi(0,0,9,0,fm); dl1 = false; ds1 = uint8(1);
    d2 = false; da2 = fi(0,0,9,0,fm); dl2 = false; btD = fi(0,0,8,0,fm);
    tbWe = false; tbWa = fi(0,0,10,0,fm); tbD = fi(0,0,12,0,fm);
    k1 = fi(2047,0,11,0,fm); cur = fi(0,0,2,0,fm); tried = false(4,1); final = false; tv = false;
    obWe = false; obWa = fi(0,0,10,0,fm); obD = false; crc = fi(0,0,24,0,fm); rs = rn;
    cv = false; cl = false; cw = false; ov = false; ol = false; bo = false; bv = false; bl = false; okr = false;
end
idle = st == IDLE;  in_ready = st == LOAD;
out_bit = bo;  out_valid = bv;  out_last = bl;  crc_ok = okr;

% ---- Memories. A node of size 2h is stored as two halves (banks) at addresses h..2h-1.
hh = bitshift(h,-1);
ca = fi(bitor(j,hh),0,9,0,fm);                       % entry j of a size h node, bank = top bit of j
top = bitand(j,hh) ~= 0;
pa = fi(bitor(j,h),0,9,0,fm);                        % entry pair (j, j+h) of a size 2h node
ja = fi(j,0,9,0,fm);
qc = chRam([chWd;chWd], [chWa;chWa], chWe, [ja;ja]);                         % channel LLRs
lw = bitconcat(R(4),R(3),R(2),R(1));                 % one RAM word: path 4..1
ql = lrRam([lw;lw], [a3;a3], [v3 && ~o3 && ~t3; v3 && ~o3 && t3], [pa;pa]);  % internal LLRs
qb = btRam([btD;btD], [da2;da2], [d2 && dl2; d2 && ~dl2], [ca;ca]);          % bits, left / right nodes
qi = inRam(inWd, inWa, inWe, fi(i,0,10,0,fm));                               % {kind, pos}
qt = tbRam(tbD, tbWa, tbWe, fi(i,0,10,0,fm));                                % per u_i: {parent, bit} x 4
qo = obRam(obD, obWa, obWe, fi(j,0,10,0,fm));                                % decoded block
kind = bitsliceget(qi,12,11);  isInfo = kind == 1;

% ---- LLR pipeline: RAM read, path crossbar, f/g, write back
if v3 && o3, lam = R; end
v3 = v2;  a3 = a2;  t3 = t2;  o3 = o2;
for l = 1:4, R(l) = fg(A(l), B(l), U(l), g2); end
w0 = bytes(ql(1));  w1 = bytes(ql(2));
for l = 1:4
    if c1
        A(l) = fi(qc(1),1,8,0,fm);  B(l) = fi(qc(2),1,8,0,fm);
    else
        A(l) = w0(ptrL(l,s1)+1);    B(l) = w1(ptrL(l,s1)+1);
    end
    if o1, U(l) = u0(l); else, U(l) = pickBit(qb(1), ptrB(l,s1), t1); end
end
v2 = v1;  g2 = g1;  a2 = a1;  t2 = t1;  o2 = o1;
v1 = st == CALC && w == 0;
g1 = isG;  c1 = s == nr;  t1 = top;  a1 = ca;  o1 = h == 1;  s1 = s;

% ---- Partial sum pipeline: [left xor right; right]
d2 = d1;  da2 = da1;  dl2 = dl1;
xl = false(4,1);  xr = false(4,1);
for l = 1:4
    if do1
        xl(l) = xor(u0(l), ur(l));  xr(l) = ur(l);
    else
        xr(l) = pickBit(qb(2), fi(l-1,0,2,0,fm), dt1);
        xl(l) = xor(pickBit(qb(1), ptrB(l,ds1), dt1), xr(l));
    end
end
btD = bitconcat(fi(xr(4),0,1,0,fm),fi(xr(3),0,1,0,fm),fi(xr(2),0,1,0,fm),fi(xr(1),0,1,0,fm), ...
    fi(xl(4),0,1,0,fm),fi(xl(3),0,1,0,fm),fi(xl(2),0,1,0,fm),fi(xl(1),0,1,0,fm));
d1 = st == COMB && w == 0;
dt1 = top;  do1 = h == 1;  da1 = pa;  ds1 = s;  dl1 = bitand(i, bitshift(h,1)) == 0;

% ---- Output, CRC and traceback pipelines
bo = qo;  bv = ov;  bl = ol;
ov = st == OUT;  ol = st == OUT && j == kr-1;
crcEnd = cl;
if cv
    fb = xor(xor(qo, bitget(crc,24) == 1), cw && bitget(rs,16) == 1);
    crc = bitsll(crc,1);
    if fb
        switch uint8(sel)
            case 0,    crc = bitxor(crc, fi(hex2dec('840000'),0,24,0,fm));   % D^5+1, MSB aligned
            case 1,    crc = bitxor(crc, fi(hex2dec('C42000'),0,24,0,fm));   % D^10+D^9+D^5+1
            otherwise, crc = bitxor(crc, fi(hex2dec('B2B117'),0,24,0,fm));
        end
    end
    if cw, rs = bitsll(rs,1); end
end
cv = st == CHECK && w == 0;  cl = cv && j == kr-1;  cw = sel == 3 && j + 16 >= kr;
obWe = tv && isInfo;  obWa = bitsliceget(qi,10,1);  obD = false;
if tv
    for l = coder.unroll(1:4)
        if cur == l-1, obD = bitget(qt,3*l-2) == 1; end
    end
    c0 = cur;
    for l = coder.unroll(1:4)
        if c0 == l-1, cur = bitsliceget(qt,3*l,3*l-1); end
    end
end
tv = st == TRACE;

% ---- Control
chWe = false(2,1);  inWe = false;  tbWe = false;
N = bitshift(uint16(1), nr);
switch st
    case IDLE
        if start
            st = LOAD;  nr = n;  kr = k;  sel = fi(crc_sel,0,2,0,fm);  rn = fi(rnti,0,16,0,fm);  j = uint16(0);  i = uint16(0);
        end
    case LOAD
        if in_valid
            half = bitshift(N,-1);
            upper = bitand(j,half) ~= 0;
            chWe = [~upper; upper];  chWa = fi(bitand(j,half-1),0,9,0,fm);  chWd = fi(in_llr,1,6,0,fm);
            inWe = true;  inWa = fi(j,0,10,0,fm);  inWd = bitconcat(fi(in_kind,0,2,0,fm),fi(in_pos,0,10,0,fm));
            j = j + 1;
            if j == N
                st = CALC;  s = nr;  h = half;  j = uint16(0);  isG = false;  w = uint8(0);
                pm(:) = 1024;  pm(1) = 0;            % bit 11 set: path not in use yet
                y = false(4,5);
            end
        end
    case CALC                                        % one f or g per path and cycle
        if w ~= 0
            w = w - 1;
            if w == 0 && toLeaf, st = LEAF; end
        elseif j == h-1
            j = uint16(0);  w = uint8(3);  isG = false;  toLeaf = h == 1;
            if h ~= 1
                for l = coder.unroll(1:4), ptrL(l,s-1) = fi(l-1,0,2,0,fm); end
                s = s - 1;  h = hh;
            end
        else
            j = j + 1;
        end
    case LEAF
        w = w + 1;
        switch w
            case 1                                   % metrics of the 8 candidates (u=0, then u=1)
                for l = 1:4
                    mag = magn(lam(l));
                    if lam(l) < 0, cand(l) = addPm(pm(l),mag); cand(l+4) = pm(l);
                    else,          cand(l) = pm(l);            cand(l+4) = addPm(pm(l),mag); end
                end
            case 2                                   % le(a,b): a goes before b
                for a = 1:8
                    for b = 1:8
                        if a < b, le(a,b) = cand(a) <= cand(b); end
                    end
                end
            case 3
                for b = 1:8
                    r = fi(0,0,3,0,fm);
                    for a = 1:8
                        if a < b, r(:) = r + fi(le(a,b),0,1,0,fm);
                        elseif a > b, r(:) = r + fi(~le(b,a),0,1,0,fm); end
                    end
                    rnk(b) = r;
                end
            case 4                                   % survivors, best first
                for l = coder.unroll(1:4)
                    if isInfo
                        for a = 1:8
                            if rnk(a) == l-1
                                npm(l) = cand(a);  par(l) = mod4(a);  v(l) = a > 4;
                            end
                        end
                    else
                        par(l) = fi(l-1,0,2,0,fm);  v(l) = kind == 2 && y(l,2);
                        if v(l), npm(l) = cand(l+4); else, npm(l) = cand(l); end
                    end
                end
            case 5                                   % lazy copy: only pointers and small registers move
                pL = ptrL;  pB = ptrB;  yo = y;  uo = u0;
                for l = 1:4
                    p = par(l) + fi(1,0,1,0,fm);
                    ptrL(l,:) = pL(p,:);  ptrB(l,:) = pB(p,:);
                    y(l,:) = [xor(yo(p,2), v(l) && isInfo), yo(p,3), yo(p,4), yo(p,5), yo(p,1)];
                    if bitget(i,1) == 0, u0(l) = v(l); else, u0(l) = uo(p); end
                end
                ur = v;
                tbWe = true;  tbWa = fi(i,0,10,0,fm);
                tbD = bitconcat(par(4),fi(v(4),0,1,0,fm),par(3),fi(v(3),0,1,0,fm), ...
                    par(2),fi(v(2),0,1,0,fm),par(1),fi(v(1),0,1,0,fm));
                m1 = min2(npm(1),npm(2));  m2 = min2(npm(3),npm(4));  mn = min2(m1,m2);
            otherwise
                for l = 1:4
                    if npm(l) < 1024, pm(l) = npm(l) - mn; else, pm(l) = npm(l); end
                end
                w = uint8(0);
                if i == N-1
                    st = PICK;  tried = false(4,1);  final = false;
                elseif bitget(i,1) == 1
                    st = COMB;  h = uint16(1);  s = uint8(1);  j = uint16(0);
                else
                    st = NEXT;
                end
        end
    case COMB                                        % s-1 = log2 of the size of the two nodes being merged
        if w ~= 0
            w = w - 1;
        elseif j == h-1
            j = uint16(0);
            if dl1
                for l = coder.unroll(1:4), ptrB(l,s+1) = fi(l-1,0,2,0,fm); end
                st = NEXT;
            else
                w = uint8(2);  s = s + 1;  h = bitshift(h,1);
            end
        else
            j = j + 1;
        end
    case NEXT
        i = i + 1;  st = SETUP;
    case SETUP
        s = uint8(1);
        for b = 10:-1:1
            if bitget(i,b) == 1, s = uint8(b); end
        end
        h = bitshift(uint16(1), s-1);  j = uint16(0);  isG = true;  w = uint8(0);
        st = CALC;
    case PICK                                        % best path not tried yet, one comparison per cycle
        if w == 4
            w = uint8(0);  k1 = fi(2047,0,11,0,fm);
            tried(cur+1) = true;
            st = TRACE;
        else
            if ~tried(w+1) && pm(w+1) < k1, k1 = pm(w+1);  cur = fi(w,0,2,0,fm); end
            w = w + 1;
        end
    case TRACE                                       % follow parents from u_{N-1} back to u_0
        if i == 0
            st = CHECK;  w = uint8(2);  j = uint16(0);  rs = rn;
            crc = fi(0,0,24,0,fm);
            if sel == 3, crc = fi(hex2dec('32E241'),0,24,0,fm); end          % register after 24 ones
        else
            i = i - 1;
        end
    case CHECK
        if crcEnd                                    % w is 3 here, set when the last bit was read
            okr = crc == 0;
            j = uint16(0);  i = N - 1;
            if crc == 0 || final
                st = OUT;
            else
                st = PICK;  w = uint8(0);
                if all(tried), tried = false(4,1);  final = true; end
            end
        elseif w == 1 || w == 2                      % last traceback writes still in flight
            w = w - 1;
        elseif w == 0
            if j == kr-1, w = uint8(3); else, j = j + 1; end
        end
    otherwise
        if j == kr-1, st = IDLE; else, j = j + 1; end
end
end

function r = fg(a, b, u, g)
% g: b +- a saturated to +-127, f: sign(a)sign(b)min(|a|,|b|)
fm = hdlfimath;
if u, t = fi(b - a,1,9,0,fm); else, t = fi(b + a,1,9,0,fm); end
ma = magn(a);  mb = magn(b);
if ma < mb, m = ma; else, m = mb; end
if ~g
    if xor(a < 0, b < 0), r = fi(-fi(m,1,8,0,fm),1,8,0,fm); else, r = fi(m,1,8,0,fm); end
elseif t > 127
    r = fi(127,1,8,0,fm);
elseif t < -127
    r = fi(-127,1,8,0,fm);
else
    r = fi(t,1,8,0,fm);
end
end
function m = magn(x)
if x < 0, m = fi(-x,0,7,0,hdlfimath); else, m = fi(x,0,7,0,hdlfimath); end
end
function r = addPm(p, m)
% 10 bit saturating sum, bit 11 (path not in use) is kept
fm = hdlfimath;
t = fi(bitsliceget(p,10,1) + m,0,11,0,fm);
if bitget(p,11) == 1, r = p;
elseif t > 1023, r = fi(1023,0,11,0,fm);
else, r = t; end
end
function r = min2(a, b)
if b < a, r = b; else, r = a; end
end
function r = mod4(a)
r = fi(bitand(uint8(a-1),uint8(3)),0,2,0,hdlfimath);
end
function b = pickBit(q, p, t)
% bit of path p in half t of a partial sum word
b = false;
for x = coder.unroll(1:4)
    if p == x-1
        if t, b = bitget(q,x+4) == 1; else, b = bitget(q,x) == 1; end
    end
end
end
function x = bytes(q)
fm = hdlfimath;
x = fi(zeros(4,1),1,8,0,fm);
for l = coder.unroll(1:4), x(l) = reinterpretcast(bitsliceget(q,8*l,8*l-7), numerictype(1,8,0)); end
end
