function [idle, in_ready, out_bit, out_valid, out_last] = polar_encoder_hdl(start, k, e, nmax10, in_bit, in_valid)
%polar_encoder_hdl TS 38.212 clause 5.3.1 polar encoder, one code block at a time
%   start    : with idle=1, samples k (K, bits including CRC), e (E, rate matching output length)
%              and nmax10 (1: uplink, nmax = 10, parity check bits for K = 18..25, no interleaving
%              0: downlink and sidelink, nmax = 9, interleaving of 5.3.1.1, K <= 164)
%   in_bit   : K bits c_0.., taken when in_valid && in_ready
%   out_bit  : N bits d_0.. on consecutive cycles, out_last marks d_{N-1}
%   The information, parity check and frozen positions are derived here from k and e.
%#codegen
IDLE = uint8(0); SETUP = uint8(1); MARK = uint8(2); SCAN = uint8(3); WAIT = uint8(4); ENC = uint8(5); FLUSH = uint8(6);
LOAD = uint8(1); PERM = uint8(2); DONE = uint8(3);
FROZEN = fi(0,0,2,0); INFO = fi(1,0,2,0); PC = fi(2,0,2,0); FREE = fi(3,0,2,0);
persistent st kr er n10 c tot nwm m tram twa twd twe j1 f1 v1
persistent q1 vs1 q2 w2 vs2 cnt bw ba wm
persistent ls lc cram cwa cwd cwe pm pv pa pv2 kk kw
persistent ve te vt u y xr tr vr D bo bv bl
if isempty(st)
    st = IDLE; kr = uint16(1); er = uint16(1); n10 = false; c = uint16(0);
    tot = uint16(0); nwm = uint16(0); m = uint16(0);
    tram = hdl.RAM('RAMType','Simple dual port');
    twa = uint16(0); twd = FROZEN; twe = false; j1 = uint16(0); f1 = false; v1 = false;
    q1 = uint16(0); vs1 = false; q2 = uint16(0); w2 = uint8(0); vs2 = false;
    cnt = uint16(0); bw = uint8(15); ba = uint16(0); wm = false;
    ls = IDLE; lc = uint16(0);
    cram = hdl.RAM('RAMType','Simple dual port');
    cwa = uint16(0); cwd = false; cwe = false;
    pm = uint16(0); pv = false; pa = uint16(0); pv2 = false; kk = uint16(0); kw = uint16(0);
    ve = false; te = uint16(0); vt = false; u = false; y = false(5,1);
    xr = false(11,1); tr = zeros(11,1,'uint16'); vr = false(11,1); D = false(1023,1);
    bo = false; bv = false; bl = false;
end
[lg, n, punct, short, off] = polarSetup(kr, er, n10);
idle = st == IDLE;  in_ready = ls == LOAD;
out_bit = bo;  out_valid = bv;  out_last = bl;

% Transform d = u*G_N: ten serial stages, the one for distance 2^s holds 2^s bits in D.
% In the first half of each 2^(s+1) group the stage emits the delayed second half of the
% previous group, in the second half the sum of both halves. t counts from u_0.
bo = xr(1);  bv = vr(1) && tr(1) >= n - 1;  bl = vr(1) && tr(1) == bitshift(n,1) - 2;
Dn = [false; D(1:1022)];
for s = coder.unroll(0:9)
    x = xr(s+2);  old = D(coder.const(2^(s+1)-1));
    Dn(coder.const(2^s)) = x;
    if s >= lg
        xr(s+1) = x;
    else
        xr(s+1) = xor(old, x && bitget(tr(s+2), s+1) == 1);
    end
    tr(s+1) = tr(s+2);  vr(s+1) = vr(s+2);
end
D = Dn;

% Memories: position types (address = bit index) and information bits
if st == SCAN, tra = q1; else, tra = c; end
tq = tram(twd, addr10(twa), twe, addr10(tra));
isInfo = vt && tq == INFO;  isPc = vt && tq == PC;
if isInfo, kn = kk + 1; else, kn = kk; end
if ls == PERM, cra = pa - (uint16(164) - kr);
elseif n10,    cra = kn;
else,          cra = kn + 512;                     % interleaved copy
end
cq = cram(cwd, addr10(cwa), cwe, addr10(cra));
kk = kn;

% u_n, with the five-stage parity register of 5.3.1.2
xr(11) = false;  tr(11) = te;  vr(11) = ve;
if ve, y = y([2 3 4 5 1]); end
if isPc
    xr(11) = y(1);
elseif isInfo
    xr(11) = cq;  y(1) = xor(y(1), cq);
end
ve = st == ENC;  te = c;  vt = st == ENC && c < n;

% Construction, second pass: from the most reliable index down, take the first K+nPC free ones
twe = false;
if vs2 && q2 < n && tq == FREE && cnt < tot
    twe = true;  twa = q2;
    if cnt >= kr + nwm, twd = PC; else, twd = INFO; end
    if cnt < kr && w2 < bw, bw = w2;  ba = q2; end  % minimum row weight, most reliable first
    cnt = cnt + 1;
elseif wm
    twe = true;  twa = ba;  twd = PC;
end
wm = false;
vs2 = vs1;  q2 = q1;  w2 = ones10(q1);
vs1 = st == SCAN && c >= 2 && c < 1026;            % starts at 2: the first pass is still writing
q1 = polarSeqRom(bitand(1025 - c, uint16(1023)));

% Construction, first pass: mark every index as free or as useless after rate matching
if v1
    twe = true;  twa = j1;
    if f1 || (punct && j1 < m), twd = FROZEN; else, twd = FREE; end
end
v1 = st == MARK;  j1 = polarSubblock(c, lg);
f1 = (punct && c < off) || (short && c >= er);
if bitshift(er,2) >= bitshift(n,1) + n             % E >= 3N/4
    m = bitshift(bitshift(n,1) + n + 3 - bitshift(er,1), -2);
else
    m = bitshift(bitshift(n,3) + n + 15 - bitshift(er,2), -4);
end

% Information bits: load c, then for the downlink write c'_k = c_PI(k) to the upper half
cwe = false;
if pv2, cwe = true;  cwa = kw + 512;  cwd = cq;  kw = kw + 1; end
pv2 = pv && ls == PERM && pa >= uint16(164) - kr;
if ls == PERM && lc == 166, ls = DONE; end
pv = ls == PERM && lc < 164;  pa = polarIlRom(bitand(lc, uint16(255)));
if ls == PERM
    lc = lc + 1;
elseif ls == LOAD && in_valid
    cwe = true;  cwa = lc;  cwd = in_bit;
    lc = lc + 1;
    if lc == kr
        lc = uint16(0);
        if n10, ls = DONE; else, ls = PERM; end
    end
end

switch st
    case IDLE
        if start
            st = SETUP;  kr = k;  er = e;  n10 = nmax10;  c = uint16(0);
            ls = LOAD;  lc = uint16(0);  kw = uint16(0);  kk = uint16(0);  y = false(5,1);
            cnt = uint16(0);  bw = uint8(15);
        end
    case SETUP
        tot = kr;  nwm = uint16(0);
        if n10 && kr >= 18 && kr <= 25             % n_PC = 3, one by row weight if E-K+3 > 192
            tot = kr + 3;
            if er > kr + 189, nwm = uint16(1); end
        end
        c = c + 1;
        if c == 5, st = MARK;  c = uint16(0); end
    case MARK
        c = c + 1;
        if c == n, st = SCAN;  c = uint16(0); end
    case SCAN
        c = c + 1;
        if cnt == tot || c == 1032
            st = WAIT;  c = uint16(0);  wm = nwm == 1;
        end
    case WAIT
        if c < 4, c = c + 1;
        elseif ls == DONE, st = ENC;  c = uint16(0);
        end
    case ENC                                       % N indices, then N-1 zeros push the result out
        if c == bitshift(n,1) - 2, st = FLUSH; end
        c = c + 1;
    otherwise
        if bl, st = IDLE; end
end
end
function w = ones10(x)
w = uint8(0);
for i = 1:10
    w = w + uint8(bitget(x,i));
end
end
