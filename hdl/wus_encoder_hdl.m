function [idle, in_ready, out_bit, out_seq, out_valid, out_last] = wus_encoder_hdl(start, k, e, seq_bits, in_bit, in_valid)
%wus_encoder_hdl TS 38.212 clause 7.4: coding, rate matching and line coding of wake-up information
%   start    : with idle=1, samples k (1..5 bits), e (E_WUS) and seq_bits (log2 of the number of
%              overlaid sequences, 0: no sequence modulation)
%   in_bit   : c_0..c_{k-1}, taken when in_valid && in_ready
%   out_bit  : first the 2*e OOK bits g_00.. with out_seq = 0, then the e*seq_bits bits f_10..
%              with out_seq = 1, on consecutive cycles. out_last marks the end of each bit block
%#codegen
IDLE = uint8(0); LOAD = uint8(1); OOK = uint8(2); SEQ = uint8(3);
persistent st K E q c i n1 left half t bo bs bv bl
if isempty(st)
    st = IDLE; K = uint8(1); E = uint16(1); q = uint8(0); c = uint16(0); i = uint8(0); n1 = uint8(0);
    left = uint16(0); half = false; t = uint8(0); bo = false; bs = false; bv = false; bl = false;
end
idle = st == IDLE;  in_ready = st == LOAD;
out_bit = bo;  out_seq = bs;  out_valid = bv;  out_last = bl;

% OOK: code bit i of clause 5.3.3 with Q_m = 1
M = smallBlockRom();
row = M(bitand(i,uint8(31)) + 1);
if K <= 2, row = uint16(i) + 1; end                 % c_0, c_1, c_0+c_1
w = bitand(c, row);
f = false;
for n = 1:5, f = xor(f, bitget(w,n) == 1); end
% Sequence: position i of n1 = k + padding, the padding zeros come first
pad = n1 - K;                                       % only used once n1 >= k
s = i >= pad && bitget(bitshift(c, -int8(bitand(i-pad,uint8(7)))), 1) == 1;

bo = (st == SEQ && s) || (st == OOK && xor(f, ~half));
bs = st == SEQ;
bv = st == OOK || st == SEQ;
bl = left == 1 && ((st == OOK && half) || (st == SEQ && t == q-1));

switch st
    case IDLE
        if start
            st = LOAD;  K = k;  E = e;  q = seq_bits;  n1 = seq_bits;  c = uint16(0);  i = uint8(0);
        end
    case LOAD
        if n1 < K, n1 = n1 + q; end                 % smallest multiple of seq_bits that holds k
        if in_valid
            if in_bit, c = bitor(c, bitshift(uint16(1), i)); end
            i = i + 1;
            if i == K, st = OOK;  i = uint8(0);  left = E;  half = false; end
        end
    case OOK
        if half
            if (K == 1) || (K == 2 && i == 2) || i == 31, i = uint8(0); else, i = i + 1; end
            left = left - 1;
            if left == 0
                i = uint8(0);  t = uint8(0);  left = E;
                if q == 0, st = IDLE; else, st = SEQ; end
            end
        end
        half = ~half;
    otherwise
        if i == n1-1, i = uint8(0); else, i = i + 1; end
        if t == q-1
            t = uint8(0);  left = left - 1;
            if left == 0, st = IDLE; end
        else
            t = t + 1;
        end
end
end
