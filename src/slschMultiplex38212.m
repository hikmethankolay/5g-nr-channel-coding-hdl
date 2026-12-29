function g = slschMultiplex38212(gSlsch, gSci2, nLayers, qmSci2)
%slschMultiplex38212 SL-SCH and second-stage SCI multiplexing, TS 38.212 clauses 8.2.1 and 8.4.5
%   gSlsch, gSci2: coded bits (columns).  nLayers: 1 or 2.  qmSci2: modulation order of the SCI
%   g: multiplexed bits, placeholder "x" = -1 (second layer of the SCI symbols)
assert(ismember(nLayers, [1 2]), 'slsch:layers', 'sidelink has 1 or 2 layers');
assert(mod(numel(gSci2), qmSci2) == 0, 'slsch:length', 'G^SCI2 must be a multiple of its modulation order');
if nLayers == 2
    s = reshape(gSci2, qmSci2, []);
    gSci2 = reshape([s; -ones(size(s))], [], 1);
end
g = [gSci2; gSlsch];
end
