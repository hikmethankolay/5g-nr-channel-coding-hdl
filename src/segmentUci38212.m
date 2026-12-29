function c = segmentUci38212(a, E)
%segmentUci38212 UCI segmentation and CRC, TS 38.212 clauses 5.2.1 and 6.3.1.2.1
%   a: 12 to 1706 payload bits.  E: total rate matching output length.
%   c: K-by-C bits, one column per code block, each including its CRC.
A = numel(a);
C = 1 + (A >= 1013 || (A >= 360 && E >= 1088));
if A <= 19, poly = '6'; else, poly = '11'; end
a = [zeros(mod(-A,C),1); a(:)];                        % one leading 0 when A is odd and C = 2
c = zeros(numel(a)/C + str2double(poly), C);
for r = 1:C
    c(:,r) = crc38212(a((r-1)*end/C+1 : r*end/C), poly);
end
end
