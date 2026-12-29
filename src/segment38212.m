function [c, s] = segment38212(a, bgn)
%segment38212 Transport block CRC (clauses 6.2.1, 7.2.1) and code block segmentation (5.2.2)
%   a: A-by-1 transport block bits.  bgn: base graph, 1 or 2
%   c: K-by-C, one code block per column, filler (<NULL>) = -1.  s: see segmentConfig38212
s = segmentConfig38212(numel(a), bgn);
if s.tb24, b = crc38212(a, '24A'); else, b = crc38212(a, '16'); end
c = -ones(s.K, s.C);
b = reshape(b, [], s.C);
for r = 1:s.C
    cr = b(:,r);
    if s.C > 1, cr = crc38212(cr, '24B'); end
    c(1:s.Kp,r) = cr;
end
end
