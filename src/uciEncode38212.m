function g = uciEncode38212(a, E, Qm)
%uciEncode38212 One UCI bit sequence to E coded bits, TS 38.212 clauses 6.3.1.2, 6.3.1.3, 6.3.1.4, 6.3.1.5
%   a: 1 to 1706 bits.  E: E_UCI.  Qm: modulation order, only used for 1 or 2 bits.
%   g: E-by-1 bits (placeholders -1 and -2 for 1 or 2 bits, see smallBlockEncode38212)
if numel(a) <= 11
    g = smallBlockEncode38212(a(:), E, Qm);
    return
end
c = segmentUci38212(a, E);
[K, C] = size(c);  Er = floor(E/C);
f = cell(1,C);
for r = 1:C
    f{r} = rateMatchPolar38212(polarEncode38212(c(:,r), Er, 10), K, Er, true);
end
g = [concatenate38212(f); zeros(mod(E,C), 1)];         % E odd and two blocks: one 0 at the end
end
