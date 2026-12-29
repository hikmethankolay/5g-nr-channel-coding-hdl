function [idle, in_ready, out_bit, out_seq, out_valid, out_last] = wus_decoder_hdl(start, k, e, seq_bits, in_llr, in_valid)
%wus_decoder_hdl Receiver for wus_encoder_hdl: line decoding, small block decoding, sequence bits
%   start    : with idle=1, samples k (1..5 bits), e (E_WUS) and seq_bits (0..5) as in wus_encoder_hdl
%   in_llr   : 2*e soft values of the OOK bits, then e*seq_bits of the sequence modulation bits,
%              positive = 0, taken when in_valid && in_ready
%   out_bit  : k bits decoded from the OOK block with out_seq = 0, then, if seq_bits > 0, k bits
%              decoded from the second block with out_seq = 1. out_last marks the end of each
%   Bit-exact with src/wusDecode38212.m.
%#codegen
IDLE = uint8(0); OOK = uint8(1); SEQ = uint8(2); WAIT = uint8(3); OUT = uint8(4);
fm = hdlfimath;
persistent st K E q n1 left half t i a d dv acc done bo bs bv bl
if isempty(st)
    st = IDLE; K = uint8(1); E = uint16(1); q = uint8(0); n1 = uint8(0); left = uint16(0); half = false;
    t = uint8(0); i = uint8(0); a = fi(0,1,6,0,fm); d = fi(0,1,6,0,fm); dv = false;
    acc = fi(zeros(8,1),1,12,0,fm); done = false; bo = false; bs = false; bv = false; bl = false;
end
idle = st == IDLE;  in_ready = st == OOK || st == SEQ;
out_bit = bo;  out_seq = bs;  out_valid = bv;  out_last = bl;

% OOK block: the pair differences go to the small block decoder with Q_m = 1
[~, ~, sb, sv, sl] = small_block_decoder_hdl(start && st == IDLE, k, uint8(1), fi(e,0,21,0), fi(d,1,6,0), dv);
if sl, done = true; end
x = fi(in_llr, 1, 6, 0, fm);
s = fi(x - a, 1, 7, 0, fm);
if s > 31, d(:) = 31; elseif s < -31, d(:) = -31; else, d(:) = s; end
dv = st == OOK && in_valid && half;

j = bitand(i, uint8(7)) + 1;
bo = (sv && sb) || (st == OUT && acc(j) < 0);
bs = st == OUT;
bv = sv || st == OUT;
bl = sl || (st == OUT && i == n1-1);

if st ~= IDLE && n1 < K, n1 = n1 + q; end           % smallest multiple of seq_bits that holds k
switch st
    case IDLE
        if start
            st = OOK;  K = k;  E = e;  q = seq_bits;  n1 = seq_bits;  left = e;  half = false;  done = false;
            i = uint8(0);  t = uint8(0);
            for n = 1:8, acc(n) = 0; end
        end
    case OOK
        if in_valid
            if half
                left = left - 1;
                if left == 0
                    left = E;
                    if q == 0, st = WAIT; else, st = SEQ; end
                end
            else
                a(:) = x;
            end
            half = ~half;
        end
    case SEQ
        if in_valid
            r = fi(acc(j) + x, 1, 13, 0, fm);
            if r > 2047, acc(j) = 2047; elseif r < -2047, acc(j) = -2047; else, acc(j) = r; end
            if i == n1-1, i = uint8(0); else, i = i + 1; end
            if t == q-1
                t = uint8(0);  left = left - 1;
                if left == 0, st = WAIT; end
            else
                t = t + 1;
            end
        end
    case WAIT                                       % the OOK bits leave first
        if done
            i = n1 - K;                             % skip the padding
            if q == 0, st = IDLE; else, st = OUT; end
        end
    otherwise
        if i == n1-1, st = IDLE; else, i = i + 1; end
end
end
