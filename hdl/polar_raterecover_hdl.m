function [idle, in_ready, out_soft, out_valid, out_last] = polar_raterecover_hdl(start, k, e, nmax10, ibil, in_soft, in_valid)
%polar_raterecover_hdl Receiver side of TS 38.212 clause 5.4.1, one code block at a time
%   start    : with idle=1, samples k (K, bits before encoding with CRC), e (E, 1..8192),
%              nmax10 (1: nmax = 10, 0: nmax = 9) and ibil (I_BIL)
%   in_soft  : E soft values (sfix6, positive = bit 0), taken when in_valid && in_ready
%   out_soft : N soft values d_0.. on consecutive cycles, out_last marks d_{N-1}
%              punctured = 0, shortened = +31, repetitions added with clipping in arrival order
%#codegen
IDLE = uint8(0); SETUP = uint8(1); INIT = uint8(2); LOAD = uint8(3); DRAIN = uint8(4); OUT = uint8(5);
persistent st kr er n10 ib c ram a1 x1 v1 a2 x2 v2 wa wd we pa pd pv ov ol so sv sl
if isempty(st)
    st = IDLE; kr = uint16(0); er = uint16(1); n10 = false; ib = false;
    c = uint16(0);
    ram = hdl.RAM('RAMType','Simple dual port');
    a1 = uint16(0); x1 = fi(0,1,6,0,hdlfimath); v1 = false;
    a2 = uint16(0); x2 = fi(0,1,6,0,hdlfimath); v2 = false;
    wa = uint16(0); wd = fi(0,1,6,0,hdlfimath); we = false;
    pa = uint16(0); pd = fi(0,1,6,0,hdlfimath); pv = false;
    ov = false; ol = false; so = fi(0,1,6,0,hdlfimath); sv = false; sl = false;
end
[lg, n, ~, sh, off] = polarSetup(kr, er, n10);
[a, last, ready] = polarRmIndex(st == SETUP, st == LOAD && in_valid, lg, n, er, off, ib);
idle = st == IDLE;  in_ready = st == LOAD;
out_soft = fi(so,1,6,0);  out_valid = sv;  out_last = sl;

if st == OUT, ra = c; else, ra = a1; end
q = fi(ram(wd, addr10(wa), we, addr10(ra)), hdlfimath);
so(:) = q;  sv = ov;  sl = ol;
ov = st == OUT;  ol = ov && c == n - 1;

% Accumulate. The two previous sums may not be readable yet, so take them from the registers.
old = q;
if we && wa == a2, old = wd;
elseif pv && pa == a2, old = pd;
end
sum = fi(old + x2, 1, 7, 0, hdlfimath);
pa = wa;  pd(:) = wd;  pv = we;
we = v2;  wa = a2;
if sum > 31, wd(:) = 31; elseif sum < -32, wd(:) = -32; else, wd(:) = sum; end
if st == INIT                                      % 0, or +31 for the shortened positions
    we = true;  wa = polarSubblock(c, lg);
    if sh && c >= er, wd(:) = 31; else, wd(:) = 0; end
end
a2 = a1;  x2(:) = x1;  v2 = v1;
a1 = a;  x1(:) = in_soft;  v1 = st == LOAD && in_valid;

switch st
    case IDLE
        if start
            st = SETUP;  kr = k;  er = e;  n10 = nmax10;  ib = ibil;  c = uint16(0);
        end
    case SETUP
        c = c + 1;
        if c == 3, st = INIT;  c = uint16(0); end
    case INIT
        if c == n - 1
            if ready, st = LOAD; end               % rewriting the last address is harmless
        else
            c = c + 1;
        end
    case LOAD
        c = uint16(0);
        if in_valid && last, st = DRAIN; end
    case DRAIN                                     % let the last sum reach the memory
        c = c + 1;
        if c == 4, st = OUT;  c = uint16(0); end
    otherwise
        if c == n - 1, st = IDLE; else, c = c + 1; end
end
end
