function [v1, v2, v3, v4] = modZ(v0, p1, p2, p3, zc)
%modZ v mod Zc for v < 384: four pipeline stages of restoring subtraction, two bits per stage
%#codegen
v1 = subZ(subZ(v0, zc, 7), zc, 6);
v2 = subZ(subZ(p1, zc, 5), zc, 4);
v3 = subZ(subZ(p2, zc, 3), zc, 2);
v4 = subZ(subZ(p3, zc, 1), zc, 0);
end
function r = subZ(v, zc, s)
coder.inline('always');
t = bitshift(uint16(zc), s);          % zc <= 384 and s <= 7: fits 16 bits
if v >= t
    r = uint16(v - t);
else
    r = v;
end
end
