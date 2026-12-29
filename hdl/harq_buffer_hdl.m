function [idle, out_llr, out_valid, out_last] = harq_buffer_hdl(start, keep, base, n, llr, in_valid)
%harq_buffer_hdl Soft buffer for many code blocks and HARQ processes, behind ldpc_raterecover_hdl
%   start  : with idle=1, samples keep, base and n
%   keep   : 0 stores the block, 1 adds it to the stored one (saturated to +-31) and stores the sum
%   base   : address of the block. Its word length sets the depth: ufix18 = 2^18 values
%   n      : number of values of the block, at least 3
%   llr    : out_llr of ldpc_raterecover_hdl running with keep = 0 (sfix6), taken when in_valid
%   out_llr: the stored result in the same order, for ldpc_decoder_hdl
%   Bit-exact with src/harqCombine38212.m.
%#codegen
fm = hdlfimath;  z6 = fi(0,1,6,0,fm);
persistent busy kp a c ram v1 a1 x1 l1 v2 a2 d2 l2
if isempty(busy)
    busy = false;  kp = false;  a = fi(zeros(1,1,'like',base),fm);  c = uint16(0);
    ram = hdl.RAM('RAMType','Simple dual port');
    v1 = false;  a1 = a;  x1 = z6;  l1 = false;  v2 = false;  a2 = a;  d2 = z6;  l2 = false;
end
idle = ~busy;
out_llr = d2;  out_valid = v2;  out_last = l2;
take = busy && in_valid;
q = ram(d2, a2, v2, a);                               % the address only counts up: no read meets a pending write
s = fi(q + x1, 1,7,0,fm);
if ~kp,          d2(:) = x1;
elseif s > 31,   d2(:) = 31;
elseif s < -31,  d2(:) = -31;
else,            d2(:) = s;
end
v2 = v1;  a2 = a1;  l2 = l1;
v1 = take;  a1 = a;  x1(:) = llr;  l1 = take && c == 1;
if take
    a(:) = a + 1;  c = c - 1;
    if c == 0, busy = false; end
elseif start && ~busy
    busy = true;  kp = keep;  a(:) = base;  c = n;
end
end
