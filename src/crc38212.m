function [b, p] = crc38212(a, poly, dciOnes)
%crc38212 CRC calculation and attachment, TS 38.212 clause 5.1
%   a: A-by-1 bits.  poly: '24A' '24B' '24C' '16' '11' '6'
%   dciOnes (default false): 24 ones are put in front of a for the calculation (clause 7.3.2)
%   b: [a; p].  p: L parity bits. To check a received b, call it on b: p is all zero when it is good.
if nargin < 3, dciOnes = false; end
switch poly                                        % exponents of the generator polynomial
    case '24A', e = [24 23 18 17 14 11 10 7 6 5 4 3 1 0];
    case '24B', e = [24 23 6 5 1 0];
    case '24C', e = [24 23 21 20 17 15 13 12 8 4 2 1 0];
    case '16',  e = [16 12 5 0];
    case '11',  e = [11 10 9 5 0];
    case '6',   e = [6 5 0];
    otherwise,  error('crc38212:poly', 'Unknown CRC polynomial %s', poly);
end
L = e(1);
g = zeros(L,1);  g(L - e(2:end)) = 1;               % coefficients of D^(L-1) .. D^0
p = zeros(L,1);
for bit = [ones(24*dciOnes,1); double(a)].'         % long division, one input bit at a time
    p = xor([p(2:end); 0], g & xor(p(1), bit));
end
p = double(p);
b = [double(a); p];
end
