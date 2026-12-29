function [lg, n, punct, short, off] = polarSetup(k, e, nmax10)
%polarSetup Code length of TS 38.212 clause 5.3.1 and rate matching mode of clause 5.4.1.2
%   lg = log2(n), punct/short: E < N with puncturing/shortening, off = N-E when puncturing else 0
%   Pipelined: call it every cycle, the outputs are valid 3 calls after k, e, nmax10 are stable.
%#codegen
persistent n1 n2 fits below low lgr nr pr sr or
if isempty(n1)
    n1 = uint8(5); n2 = uint8(5); fits = false; below = false; low = false;
    lgr = uint8(5); nr = uint16(32); pr = false; sr = false; or = uint16(0);
end
lg = lgr;  n = nr;  punct = pr;  short = sr;  off = or;
% Stage 3: rate matching mode
pr = e < nr && low;
sr = e < nr && ~low;
if e < nr && low, or = nr - e; else, or = uint16(0); end
% Stage 2: n = max(min(n1, n2, nmax), 5)
NT = uint16([32 64 128 256 512 1024]);
m = n1;
if fits && below, m = m - 1; end
m = min(m, n2);
if ~nmax10 && m > 9, m = uint8(9); end
if m < 5, m = uint8(5); end
lgr = m;  nr = NT(m-4);
% Stage 1: comparisons
e16 = bitshift(uint32(e),4);  k16 = bitshift(uint32(k),4);  e8 = bitshift(uint32(e),3);
below = k16 < e8 + uint32(e);                      % K/E < 9/16
low = k16 <= e8 - uint32(e);                       % K/E <= 7/16
n1 = uint8(13);  n2 = uint8(10);  fits = false;
for i = coder.unroll(13:-1:1)                      % n1 = ceil(log2(E)), fits: E <= 9/8*2^(n1-1)
    if uint32(e) <= coder.const(uint32(2^i))
        n1 = uint8(i);  fits = e16 <= coder.const(uint32(9*2^i));
    end
end
for i = coder.unroll(9:-1:5)                       % n2 = ceil(log2(8*K)), 10 and above are equal here
    if k <= coder.const(uint16(2^(i-3))), n2 = uint8(i); end
end
end
