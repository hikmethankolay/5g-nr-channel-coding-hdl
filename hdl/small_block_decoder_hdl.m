function [idle, in_ready, out_bit, out_valid, out_last, out_peak, out_energy] = small_block_decoder_hdl(start, k, qm, e, in_llr, in_valid)
%small_block_decoder_hdl Maximum-likelihood decoder for small_block_encoder_hdl
%   start   : with idle=1, samples k (1..11 bits), qm (1,2,4,6,8, used for k <= 2) and e (input length)
%   in_llr  : e soft bits after descrambling, positive = 0, taken when in_valid && in_ready
%   out_bit : c_0..c_{k-1} on consecutive cycles
%   out_peak: correlation of the chosen codeword, out_energy: sum of the squared soft bits that were used.
%             Both are valid with out_valid. peak^2/energy is small if nothing was sent.
%   All 2^k codewords are tried, one per cycle, in a pipelined correlator.
%#codegen
IDLE = uint8(0); LOAD = uint8(1); SEARCH = uint8(2); OUT = uint8(3);
persistent st K Q i v left acc cand run sgn x0 x1 x2 x3 x4 x5 pv best bestMsg n bo bv bl rd rl ri rv sq rv2 energy
if isempty(st)
    st = IDLE; K = uint8(1); Q = uint8(1); i = uint8(0); v = uint8(0);
    left = fi(0,0,21,0,hdlfimath);
    acc = fi(zeros(32,1),1,12,0,hdlfimath);
    cand = uint16(0); run = false; sgn = false(32,1);
    x0 = fi(zeros(32,1),1,12,0,hdlfimath);  x1 = fi(zeros(16,1),1,13,0,hdlfimath);
    x2 = fi(zeros(8,1),1,14,0,hdlfimath);   x3 = fi(zeros(4,1),1,15,0,hdlfimath);
    x4 = fi(zeros(2,1),1,16,0,hdlfimath);   x5 = fi(0,1,17,0,hdlfimath);
    pv = false(7,1); best = fi(0,1,17,0,hdlfimath); bestMsg = uint16(0); n = uint16(0);
    bo = false; bv = false; bl = false;
    rd = fi(0,1,12,0,hdlfimath); rl = fi(0,1,6,0,hdlfimath); ri = uint8(0); rv = false;
    sq = fi(0,0,11,0,hdlfimath); rv2 = false; energy = fi(0,0,32,0,hdlfimath);
end
idle = st == IDLE;  in_ready = st == LOAD;
out_bit = bo;  out_valid = bv;  out_last = bl;
out_peak = best;  out_energy = energy;                                     % both are finished long before OUT

% Last stage: keep the best candidate; n counts the results, so n is the candidate number
searchDone = false;
if pv(7)
    if n == 0 || x5 > best, best = x5;  bestMsg = n; end
    n = n + 1;
    searchDone = ~pv(6);
end
% Adder tree
x5(:) = x4(1) + x4(2);
for a = 1:2,  x4(a) = x3(2*a-1) + x3(2*a); end
for a = 1:4,  x3(a) = x2(2*a-1) + x2(2*a); end
for a = 1:8,  x2(a) = x1(2*a-1) + x1(2*a); end
for a = 1:16, x1(a) = x0(2*a-1) + x0(2*a); end
for a = 1:32
    if sgn(a), x0(a) = -acc(a); else, x0(a) = acc(a); end       % acc never holds -2048
end
pv(2:7) = pv(1:6);  pv(1) = run;
% Code bits of the candidate; accumulators 4..32 are zero for k <= 2
M = smallBlockRom();
for a = 1:32
    w = bitand(cand, M(a));
    p = false;
    for b = 1:11, p = xor(p, bitget(w,b) == 1); end
    if K <= 2 && a <= 3
        w = bitand(cand, uint16(a));
        p = xor(bitget(w,1) == 1, bitget(w,2) == 1);
    end
    sgn(a) = p;
end

% Accumulate in two steps, read then add and write; k = 1 may read what is being written
s = fi(rd + rl, 1, 13, 0, hdlfimath);
if s > 2047, s(:) = 2047; elseif s < -2047, s(:) = -2047; end
if rv && ri == i, rd(:) = s; else, rd = acc(bitand(i,uint8(31))+1); end
if rv, acc(bitand(ri,uint8(31))+1) = s; end
if rv2, energy(:) = energy + sq; end
sq(:) = rl*rl;  rv2 = rv;
ri = i;  rl(:) = in_llr;  rv = st == LOAD && in_valid && (K > 2 || v < 2);     % "x" carries nothing

bo = bitget(bestMsg,1) == 1;  bv = st == OUT;  bl = st == OUT && i == K-1;

switch st
    case IDLE
        if start
            st = LOAD;  K = k;  Q = qm;  left(:) = e;  i = uint8(0);  v = uint8(0);
            for a = 1:32, acc(a) = 0; end
            energy(:) = 0;
            cand = uint16(0);  n = uint16(0);
        end
    case LOAD
        if in_valid
            if K > 2
                i = bitand(i + 1, uint8(31));
            else
                if K == 2 && v < 2
                    if i == 2, i = uint8(0); else, i = i + 1; end
                end
                if v == Q-1, v = uint8(0); else, v = v + 1; end
            end
            if left == 1, st = SEARCH;  run = true; end
            left(:) = left - 1;
        end
    case SEARCH
        cand = cand + 1;
        if cand == bitshift(uint16(1), K), run = false; end
        if searchDone, st = OUT;  i = uint8(0); end
    otherwise
        bestMsg = bitshift(bestMsg, -1);
        i = i + 1;
        if i == K, st = IDLE; end
end
end
