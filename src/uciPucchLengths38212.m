function [E, Etot] = uciPucchLengths38212(A, p)
%uciPucchLengths38212 Rate matching output lengths on PUCCH, TS 38.212 clause 6.3.1.4
%   A: sequence lengths, A1 or [A1 A2] (numel of each cell of uciPucchBits38212/uciPucchPriority38212).
%   p.format : PUCCH format 2, 3 or 4         p.Qm : 2 for QPSK, 1 for pi/2-BPSK
%   p.nSymbUci : symbols that carry UCI       p.nPrb : resource blocks    p.sf : spreading factor (default 1)
%   p.maxCodeRate : only for two sequences. The configured maximum code rate, for different priority
%              indexes the one of priority index 1. A multiple of 0.01, as all values of TS 38.213.
%   E: E_UCI for each sequence (Tables 6.3.1.4.1-1 and 6.3.1.4.3-1).  Etot: Table 6.3.1.4-1.
sf = 1;  if isfield(p, 'sf'), sf = p.sf; end
assert(ismember(p.format, 2:4) && ismember(p.Qm, 1:2) && ~(p.format == 2 && p.Qm == 1), 'pucch:format', ...
    'formats 2, 3, 4 with QPSK, formats 3, 4 with pi/2-BPSK');
if p.format == 2, perPrb = 16; else, perPrb = 12*p.Qm; end
Etot = perPrb*p.nSymbUci*p.nPrb/sf;
assert(Etot == round(Etot), 'pucch:format', 'the spreading factor does not divide the resource elements');
if isscalar(A), E = Etot;  return, end
if A(1) <= 11, L = 0; elseif A(1) <= 19, L = 6; else, L = 11; end
R = round(100*p.maxCodeRate);                          % hundredths, so that the rounding below is exact
assert(abs(R/100 - p.maxCodeRate) < 1e-9 && R > 0, 'pucch:rate', 'maxCodeRate must be a multiple of 0.01');
E = min(Etot, ceil(100*(A(1)+L) / (R*p.Qm)) * p.Qm);
E(2) = Etot - E(1);
end
