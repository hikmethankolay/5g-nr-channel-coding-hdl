function [done, q, r] = serialDiv(go, num, den)
%serialDiv Unsigned division, one quotient bit per call: q = floor(num/den), r = num - q*den
%   go      : 1 loads num and den (unsigned fi integers, their word lengths set the hardware size, den > 0)
%   done    : 1 for one call, W+1 calls after go (W = word length of num). q and r hold until the next go
%   For ceil(num/den) use q + (r > 0).
%#codegen
W = coder.const(num.WordLength);  V = coder.const(den.WordLength);
persistent n d m c dn
if isempty(n)
    n = fi(0,0,W,0,hdlfimath);  d = fi(0,0,V,0,hdlfimath);  m = fi(0,0,V,0,hdlfimath);  c = uint8(0);  dn = false;
end
done = dn;  q = n;  r = m;
dn = c == 1 && ~go;
if go
    n(:) = num;  d(:) = den;  m(:) = 0;  c = uint8(W);
elseif c > 0
    t = bitconcat(m, bitget(n,W));
    ge = t >= d;
    if ge, m(:) = t - d; else, m(:) = t; end
    n(:) = bitconcat(bitsliceget(n,W-1,1), fi(ge,0,1,0));
    c = c - 1;
end
end
