function [a, ok] = desegmentUci38212(c, A)
%desegmentUci38212 Receive side of segmentUci38212 (TS 38.212 clauses 5.2.1, 6.3.1.2.1)
%   c: K-by-C decoded bits including CRC.  A: payload size, 12..1706
%   a: A-by-1 bits.  ok: 1-by-C, true where the CRC of the code block matches
C = size(c,2);
if A <= 19, poly = '6'; else, poly = '11'; end
ok = false(1,C);
for r = 1:C
    [~, p] = crc38212(c(:,r), poly);
    ok(r) = ~any(p);
end
a = reshape(double(c(1:end-str2double(poly),:)), [], 1);
a = a(end-A+1:end);                                       % without the leading 0 of an odd A
end
