function [idle, in_ready, out_llr, out_valid, out_last] = ...
    ldpc_raterecover_hdl(start, keep, n, fs, fe, nn, first, step, qm, e, llr, in_valid)
%ldpc_raterecover_hdl Inverse of TS 38.212 clause 5.4.2 with soft combining, one code block at a time
%   start  : with idle=1, samples keep and n..e (src/ldpcRateMatchConfig.m computes n..e)
%   keep   : 1 adds to the soft buffer of the previous block (HARQ retransmission), 0 clears it
%   llr    : E soft values of f_0.. (sfix6, positive = 0), taken when in_valid && in_ready
%   out_llr: N soft values of d_0.. on consecutive cycles for ldpc_decoder_hdl, out_last marks the end
%   Bit-exact with src/rateRecoverLdpc38212.m.
%#codegen
IDLE = uint8(0); PREP = uint8(1); ACC = uint8(2); OUT = uint8(3);
fm = hdlfimath;  z6 = fi(0,1,6,0,fm);
persistent st kp cn cfs cfe cnn cstep cqm ce pc pv ring k t oa ram
persistent v1 a1 x1 o1 l1 f1 u1 w1v w1a w1d w2v w2a w2d bo bv bl
if isempty(st)
    st = IDLE; kp = false; cn = uint16(0); cfs = uint16(0); cfe = uint16(0); cnn = uint16(0);
    cstep = uint16(0); cqm = uint8(1); ce = uint32(0); pc = uint16(0); pv = uint16(0);
    ring = zeros(10,1,'uint16'); k = uint32(0); t = uint16(0); oa = uint16(0);
    ram = hdl.RAM('RAMType','Simple dual port');
    v1 = false; a1 = uint16(0); x1 = z6; o1 = false; l1 = false; f1 = false; u1 = false;
    w1v = false; w1a = uint16(0); w1d = z6; w2v = false; w2a = uint16(0); w2d = z6;
    bo = z6; bv = false; bl = false;
end
idle = st == IDLE;  in_ready = st == ACC;
out_llr = bo;  out_valid = bv;  out_last = bl;

% Soft buffer: 8 banks of 4096x6, so that clearing takes nn/8 cycles
if st == OUT, ra = oa; else, ra = ring(1); end
wd = fi(zeros(8,1),1,6,0,fm);  we = false(8,1);
if st == PREP
    wa = pc;  we(:) = ~kp;
else
    wa = bitshift(w1a,-3);
    for i = 1:8
        wd(i) = w1d;  we(i) = w1v && bitand(w1a,uint16(7)) == i-1;
    end
end
q = ram(wd, repmat(fi(wa,0,12,0,fm),8,1), we, repmat(fi(bitshift(ra,-3),0,12,0,fm),8,1));

% The last two writes are not in q yet: one is being written now, the other was during the read
if w1v && w1a == a1,     cur = w1d;
elseif w2v && w2a == a1, cur = w2d;
else,                    cur = q(bitand(a1,uint16(7))+1);
end
bv = o1;  bl = l1;
if f1, bo(:) = 31; elseif u1, bo(:) = 0; else, bo(:) = cur; end
w2v = w1v;  w2a = w1a;  w2d = w1d;
w1v = v1;  w1a = a1;
s = fi(cur + x1,1,7,0,fm);
if s > 31, w1d(:) = 31; elseif s < -31, w1d(:) = -31; else, w1d(:) = s; end

take = st == ACC && in_valid;
v1 = take;  a1 = ra;  x1(:) = llr;
filler = t >= cfs && t < cfe;
o1 = st == OUT;  l1 = st == OUT && t == cn-1;  f1 = filler;  u1 = oa >= cnn;

switch st
    case IDLE
        if start
            st = PREP;  kp = keep;  cn = n;  cfs = fs;  cfe = fe;  cnn = nn;  cstep = step;
            cqm = qm;  ce = e;  pv = first;  pc = uint16(0);  k = uint32(1);
            t = uint16(0);  oa = uint16(0);
        end
    case PREP                                       % clear the buffer, set the row pointers
        if pc < uint16(cqm)
            ring = rmRing(ring, cqm, pv);
            pv = pv + cstep;
            if pv >= cnn, pv = pv - cnn; end
        end
        if pc >= uint16(cqm)-1 && (kp || pc >= bitshift(cnn-1,-3)), st = ACC; end
        pc = pc + 1;
    case ACC
        if take
            nx = ring(1) + 1;
            if nx == cnn, nx = uint16(0); end
            ring = rmRing(ring, cqm, nx);
            if k == ce, st = OUT; end
            k = k + 1;
        end
    otherwise
        if ~filler, oa = oa + 1; end
        if t == cn-1, st = IDLE; end
        t = t + 1;
end
end
