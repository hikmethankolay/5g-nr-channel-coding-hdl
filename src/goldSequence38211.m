function c = goldSequence38211(n, cinit)
%goldSequence38211 First n bits of the pseudo-random sequence of TS 38.211 clause 5.2.1
Nc = 1600;
x1 = zeros(Nc+n+31,1);  x1(1) = 1;
x2 = zeros(Nc+n+31,1);  x2(1:31) = bitget(cinit, 1:31);
for i = 1:Nc+n
    x1(i+31) = mod(x1(i+3) + x1(i), 2);
    x2(i+31) = mod(x2(i+3) + x2(i+2) + x2(i+1) + x2(i), 2);
end
c = mod(x1(Nc+(1:n)) + x2(Nc+(1:n)), 2);
end
