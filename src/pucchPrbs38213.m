function [nPrb, fits] = pucchPrbs38213(A, p)
%pucchPrbs38213 Number of resource blocks of a PUCCH, TS 38.213 V20.0.0 clauses 9.2.3 and 9.2.5.1 to 9.2.5.3
%   A: number of UCI bits without CRC: [first], or [first second] with two sequences
%   p: as for uciPucchLengths38212, with
%   p.nPrb        : resource blocks of the PUCCH resource (nrofPRBs). The UE uses as few of them as it can
%   p.maxCodeRate : code rate for maxCodeRate, Table 9.2.5.2-1
%   p.maxCodeRateLP : optional, for HARQ-ACK of two priorities: the rate of the second sequence
%   p.interlace   : optional, instead of p.nPrb: blocks of interlace0, or [interlace0 interlace1]
%   nPrb: smallest allowed number with a code rate not above the maximum, or all blocks if fits is false
if isfield(p, 'interlace')
    list = cumsum(p.interlace);
elseif p.format == 2
    list = 1:p.nPrb;
elseif p.format == 3                                   % sizes 2^a*3^b*5^c only, TS 38.211 clause 6.3.2.6.3
    list = 1:p.nPrb;  list = list(arrayfun(@(n) max(factor(n)) <= 5, list));
else
    list = p.nPrb;
end
r = round(100*p.maxCodeRate);  if isfield(p, 'maxCodeRateLP'), r(2) = round(100*p.maxCodeRateLP); end
if isscalar(A), r = r(1); else, r(end:2) = r(end); end
for nPrb = list
    p.nPrb = nPrb;  [E, tot] = uciPucchLengths38212(A, p);
    need = 100*(A + arrayfun(@uciCrcBits38212, A, E));  % bits / rate, with a common denominator
    fits = sum(need .* (prod(r)./r)) <= tot*prod(r);
    if fits, return, end
end
end
