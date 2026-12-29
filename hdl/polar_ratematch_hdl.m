function [idle, in_ready, out_bit, out_valid, out_last] = polar_ratematch_hdl(start, k, e, nmax10, ibil, in_bit, in_valid)
%polar_ratematch_hdl TS 38.212 clause 5.4.1 rate matching for polar codes, one code block at a time
%   start    : with idle=1, samples k (K, bits before encoding with CRC), e (E, 1..8192),
%              nmax10 (1: nmax = 10, 0: nmax = 9) and ibil (I_BIL)
%   in_bit   : N bits d_0.., taken when in_valid && in_ready. N follows from k, e and nmax10
%   out_bit  : E bits f_0.. on consecutive cycles, out_last marks f_{E-1}
%#codegen
IDLE = uint8(0); SETUP = uint8(1); LOAD = uint8(2); RUN = uint8(3);
persistent st kr er n10 ib c ld ram ar av al qv ql bo bv bl
if isempty(st)
    st = IDLE; kr = uint16(0); er = uint16(1); n10 = false; ib = false;
    c = uint16(0); ld = false;
    ram = hdl.RAM('RAMType','Simple dual port');
    ar = uint16(0); av = false; al = false; qv = false; ql = false;
    bo = false; bv = false; bl = false;
end
idle = st == IDLE;  in_ready = st == LOAD && ~ld;
out_bit = bo;  out_valid = bv;  out_last = bl;

[lg, n, ~, ~, off] = polarSetup(kr, er, n10);
take = in_ready && in_valid;
q = ram(in_bit, addr10(c), take, addr10(ar));
bo = q;  bv = qv;  bl = ql;
qv = av;  ql = al;

[a, last, ready] = polarRmIndex(st == SETUP, st == RUN, lg, n, er, off, ib);
ar = a;  av = st == RUN;  al = av && last;

switch st
    case IDLE
        if start
            st = SETUP;  kr = k;  er = e;  n10 = nmax10;  ib = ibil;  c = uint16(0);
        end
    case SETUP
        c = c + 1;  ld = false;
        if c == 3, st = LOAD;  c = uint16(0); end
    case LOAD
        if ld
            if ready, st = RUN; end
        elseif take
            ld = c == n - 1;
            c = c + 1;
        end
    otherwise
        if last, st = IDLE; end
end
end
