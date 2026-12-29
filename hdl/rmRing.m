function r = rmRing(r, qm, v)
%rmRing Drops r(1) and inserts v at position qm: a ring of qm interleaver row pointers
%#codegen
for k = 1:9
    if k == qm, r(k) = v; else, r(k) = r(k+1); end
end
r(10) = v;
end
