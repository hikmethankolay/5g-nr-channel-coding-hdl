function g = pucchMultiplex38212(g1, g2, p)
%pucchMultiplex38212 Multiplexing of two coded UCI sequences to PUCCH, TS 38.212 clause 6.3.1.6
%   Needed for CSI of two parts and for UCI with different priority indexes; one sequence is sent as it is.
%   g1, g2: coded bits of the first and the second sequence.
%   p.format 2, 3 or 4; for formats 3 and 4 also
%   p.nSymb: PUCCH duration, 4 to 14   p.dmrs: 0-based DM-RS symbols, a row of Table 6.3.1.6-1
%   p.nPrb, p.sf (default 1), p.Qm: as in uciPucchLengths38212
%   g: bits in transmission order: symbol by symbol, in each symbol by increasing frequency index.
if p.format == 2, g = [g1(:); g2(:)];  return, end
[set, nRe] = pucchSymbolSets38212(p);
Qm = p.Qm;  G1 = numel(g1);
assert(numel(g1)+numel(g2) == numel(set)*nRe*Qm, 'pucch:length', 'g1 and g2 must fill the PUCCH');
nSet = arrayfun(@(i) sum(set == i), 1:3);
j = find(cumsum(nSet)*nRe*Qm >= G1, 1);                % the set where the first sequence ends
rest = G1 - sum(nSet(1:j-1))*nRe*Qm;
nBar = floor(rest/(nSet(j)*Qm));                       % its elements per symbol of set j
M = mod(rest/Qm, nSet(j));                             % the first M symbols of set j get one more
gb = zeros(Qm, nRe, numel(set));  n1 = 0;  n2 = 0;
for l = 1:numel(set)
    if set(l) < j
        n = nRe;
    elseif set(l) == j
        n = nBar + (M > 0);  M = M - 1;
    else
        n = 0;
    end
    gb(:,1:n,l) = reshape(g1(n1+(1:n*Qm)), Qm, n);  n1 = n1 + n*Qm;
    m = nRe - n;
    gb(:,n+1:nRe,l) = reshape(g2(n2+(1:m*Qm)), Qm, m);  n2 = n2 + m*Qm;
end
g = gb(:);
end
