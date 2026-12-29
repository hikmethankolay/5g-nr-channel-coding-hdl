function [set, nRe] = pucchSymbolSets38212(p)
%pucchSymbolSets38212 UCI symbols of PUCCH format 3/4, TS 38.212 Table 6.3.1.6-1
%   set: for every symbol that carries UCI, in time order, the number 1..3 of its UCI symbol set
%   nRe: N_UCI^symbol, elements per symbol.  numel(set) is p.nSymbUci of uciPucchLengths38212.
T = readmatrix(fullfile(fileparts(mfilename('fullpath')), '..', 'data', 'pucch_symbols.csv'));
S = T(T(:,1) == p.nSymb, 2:end);
row = arrayfun(@(k) isequal(find(S(k,:) == 0) - 1, sort(p.dmrs(:).')), 1:size(S,1));
assert(any(row), 'pucch:dmrs', 'no row of Table 6.3.1.6-1 has %d symbols and this DM-RS', p.nSymb);
set = S(row,:);  set = set(set > 0);
sf = 1;  if isfield(p, 'sf'), sf = p.sf; end
nRe = 12*p.nPrb/sf;
assert(nRe == round(nRe), 'pucch:format', 'the spreading factor does not divide the resource elements');
end
