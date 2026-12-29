function [x1, x2] = goldStep(x1, x2)
%goldStep One step of the pseudo-random sequence registers of TS 38.211 clause 5.2.1
%   x(n) is bit 1 of each register, c(n) = xor of both. Start: x1 = 1, x2 = c_init, then 1600 steps.
%#codegen
f1 = bitxor(x1, bitshift(x1,-3));
f2 = bitxor(bitxor(x2, bitshift(x2,-1)), bitxor(bitshift(x2,-2), bitshift(x2,-3)));
x1 = bitor(bitshift(x1,-1), bitshift(bitand(f1,uint32(1)),30));
x2 = bitor(bitshift(x2,-1), bitshift(bitand(f2,uint32(1)),30));
end
