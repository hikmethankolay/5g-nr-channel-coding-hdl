function [idle, in_ready, out_bit, out_valid, out_last] = ...
    ldpc_ratematch_hdl(start, n, fs, fe, nn, first, step, qm, e, in_bit, in_valid)
%ldpc_ratematch_hdl TS 38.212 clause 5.4.2 LDPC rate matching, one code block at a time
%   start  : with idle=1, samples the configuration n..e (src/ldpcRateMatchConfig.m computes it)
%   in_bit : N bits d_0.. (any value at filler positions), taken when in_valid && in_ready
%   out_bit: E bits f_0.. on consecutive cycles, out_last marks f_{E-1}
%#codegen
IDLE = uint8(0); LOAD = uint8(1); OUT = uint8(2);
persistent st cn cfs cfe cnn cstep cqm ce t w ic pv ring k ram ov ol bo bv bl
if isempty(st)
    st = IDLE; cn = uint16(0); cfs = uint16(0); cfe = uint16(0); cnn = uint16(0);
    cstep = uint16(0); cqm = uint8(1); ce = uint32(0);
    t = uint16(0); w = uint16(0); ic = uint8(0); pv = uint16(0); ring = zeros(10,1,'uint16');
    k = uint32(0); ram = hdl.RAM('RAMType','Simple dual port');
    ov = false; ol = false; bo = false; bv = false; bl = false;
end
idle = st == IDLE;  in_ready = st == LOAD;
out_bit = bo;  out_valid = bv;  out_last = bl;

% d without its fillers; bits at or above nn (outside Ncb) are stored but never read
take = st == LOAD && in_valid;
we = take && ~(t >= cfs && t < cfe);
bo = ram(in_bit, fi(w,0,15,0), we, fi(ring(1),0,15,0));
bv = ov;  bl = ol;
ov = st == OUT;  ol = st == OUT && k == ce;

switch st
    case IDLE
        if start
            st = LOAD;  cn = n;  cfs = fs;  cfe = fe;  cnn = nn;  cstep = step;  cqm = qm;  ce = e;
            t = uint16(0);  w = uint16(0);  ic = uint8(0);  pv = first;  k = uint32(1);
        end
    case LOAD
        if ic < cqm                                 % row i of the interleaver starts at e(i*E/Qm)
            ring = rmRing(ring, cqm, pv);
            pv = pv + cstep;
            if pv >= cnn, pv = pv - cnn; end
            ic = ic + 1;
        end
        if we, w = w + 1; end
        if take
            t = t + 1;
            if t == cn, st = OUT; end
        end
    otherwise
        nx = ring(1) + 1;
        if nx == cnn, nx = uint16(0); end
        ring = rmRing(ring, cqm, nx);
        if k == ce, st = IDLE; end
        k = k + 1;
end
end
