function [idle, in_ready, out_sym, out_valid, out_last] = small_block_encoder_hdl(start, k, qm, e, in_bit, in_valid)
%small_block_encoder_hdl TS 38.212 clauses 5.3.3 and 5.4.3: small block code with rate matching
%   start   : with idle=1, samples k (1..11 bits), qm (1,2,4,6,8, used for k <= 2) and e (output length)
%   in_bit  : c_0..c_{k-1}, taken when in_valid && in_ready
%   out_sym : f_0..f_{e-1} on consecutive cycles, 0/1 = bit, 2 = placeholder "x", 3 = placeholder "y"
%#codegen
IDLE = uint8(0); LOAD = uint8(1); OUT = uint8(2);
persistent st K Q c i v left so sv sl
if isempty(st)
    st = IDLE; K = uint8(1); Q = uint8(1); c = uint16(0); i = uint8(0); v = uint8(0);
    left = fi(0,0,21,0,hdlfimath); so = fi(0,0,2,0,hdlfimath); sv = false; sl = false;
end
idle = st == IDLE;  in_ready = st == LOAD;
out_sym = so;  out_valid = sv;  out_last = sl;

% One code bit per cycle: row i of the basis for k >= 3, table position i (0..2) and v (0..qm-1) otherwise
M = smallBlockRom();
row = M(bitand(i,uint8(31)) + 1);
if K <= 2, row = uint16(min(i,uint8(2)) + 1); end           % c_0, c_1, c_0+c_1
if K == 1, row = uint16(1); end
w = bitand(c, row);
b = false;
for n = 1:11, b = xor(b, bitget(w,n) == 1); end
if K <= 2 && v >= 2
    so(:) = 2;
elseif K == 1 && v == 1
    so(:) = 3;
else
    so(:) = b;
end
sv = st == OUT;  sl = st == OUT && left == 1;

switch st
    case IDLE
        if start
            st = LOAD;  K = k;  Q = qm;  left(:) = e;  c = uint16(0);  i = uint8(0);  v = uint8(0);
        end
    case LOAD
        if in_valid
            if in_bit, c = bitor(c, bitshift(uint16(1), i)); end
            i = i + 1;
            if i == K, i = uint8(0);  st = OUT; end
        end
    otherwise
        if K <= 2
            if v < 2                                        % x positions do not advance the table
                if i == 2, i = uint8(0); else, i = i + 1; end
            end
            if v == Q-1, v = uint8(0); else, v = v + 1; end
        else
            i = bitand(i + 1, uint8(31));
        end
        if left == 1, st = IDLE; end
        left(:) = left - 1;
end
end
