function [p, G, pusch, tcr, tbs, n] = ulschCase(oAck, oCsi1, oCsi2, data, maxPrb)
%ulschCase Random PUSCH allocation and its 5G Toolbox resource counts, for the multiplexer tests
%   p: input of ulschMuxConfig38212 and uciPuschLengths38212.  G: coded bits of [UL-SCH, HARQ-ACK, CSI part 1, CSI part 2]
%   n: codeword that carries the UCI (two codewords with more than 4 layers)
mods = {'pi/2-BPSK','QPSK','16QAM','64QAM','256QAM'};  qms = [1 2 4 6 8];
pusch = nrPUSCHConfig;
carrier = nrCarrierConfig;  carrier.NSizeGrid = 106;
nPrb = randi([8 maxPrb]);
pusch.TransformPrecoding = rand < 0.25;
if pusch.TransformPrecoding
    v = [8 9 10 16 20 24 30 40 50];  nPrb = pick(v(v <= maxPrb));
    pusch.NumLayers = 1;  im = randi(5);
else
    pusch.NumLayers = pick([1 2 3 4 5 8]);
    if ~data, pusch.NumLayers = min(pusch.NumLayers, 4); end
     im = randi([2 5]);
end
pusch.PRBSet = 0:nPrb-1;  pusch.SecondHopStartPRB = 53;
pusch.MappingType = pick('AB');
if pusch.MappingType == 'A', pusch.SymbolAllocation = [0 randi([8 14])];
else, L = randi([6 12]);  pusch.SymbolAllocation = [randi([0 14-L]) L]; end
if pusch.NumLayers <= 4 && rand < 0.5, pusch.FrequencyHopping = 'intraSlot'; end
pusch.DMRS.DMRSTypeAPosition = randi([2 3]);
pusch.DMRS.DMRSAdditionalPosition = randi([0 1]);
if pusch.NumLayers > 4, pusch.DMRS.DMRSLength = 2; end
if ~pusch.TransformPrecoding && pusch.NumLayers <= 2, pusch.DMRS.NumCDMGroupsWithoutData = randi(2); end
pusch.EnablePTRS = rand < 0.4 && pusch.NumLayers <= 4;
pusch.PTRS.TimeDensity = pick([1 2 4]);
pusch.BetaOffsetACK = pick([2 5 12.625 20]);
pusch.BetaOffsetCSI1 = pick([1.125 2 6.25]);  pusch.BetaOffsetCSI2 = pick([1.125 2 6.25]);
pusch.UCIScaling = pick([0.5 0.65 0.8 1]);
tcr = 0.3 + 0.5*rand;  nCw = 1 + (pusch.NumLayers > 4);
if nCw == 2
    pusch.Modulation = mods([im randi([2 5])]);  tcr = [tcr 0.3 + 0.5*rand];
else
    pusch.Modulation = mods{im};
end
[ind, info, ptrs] = nrPUSCHIndices(carrier, pusch);
sym = pusch.SymbolAllocation(1) + (0:pusch.SymbolAllocation(2)-1);
nsc = 12*carrier.NSizeGrid;
M = histcounts(floor(mod(double(ind(:,1))-1, nsc*14)/nsc), [sym sym(end)+1]-0.5);
if pusch.TransformPrecoding && pusch.EnablePTRS       % these samples sit inside the PUSCH allocation
    M = M - histcounts(floor(mod(double(ptrs(:,1))-1, nsc*14)/nsc), [sym sym(end)+1]-0.5);
end
tbs = zeros(1,nCw);
if data, tbs = nrTBS(pusch.Modulation, pusch.NumLayers, nPrb, info.NREPerPRB, tcr); end
r = nrULSCHInfo(pusch, tcr, tbs, oAck, oCsi1, oCsi2);
if nCw == 2
    qm = [qms(strcmp(mods, pusch.Modulation{1})), qms(strcmp(mods, pusch.Modulation{2}))];
    nl = [floor(pusch.NumLayers/2) ceil(pusch.NumLayers/2)];
    [~, n] = max(qm + tcr);                           % UCI goes on the codeword with the highest MCS
else
    qm = qms(im);  nl = pusch.NumLayers;  n = 1;
end
p = struct('mUlsch', M, 'dmrs', ismember(sym, info.DMRSSymbolSet), 'nlqm', nl(n)*qm(n), ...
    'nHop1', strcmp(pusch.FrequencyHopping,'intraSlot')*floor(numel(sym)/2), ...
    'oAck', oAck, 'gAckRvd', r.GACKRvd(n), 'ulsch', data, ...
    'nLayers', nl(n), 'Qm', qm(n), 'alpha', pusch.UCIScaling, 'R', tcr(n), 'sumKr', r.C(n)*r.K(n));
G = [r.GULSCH(n) r.GACK(n) r.GCSI1(n) r.GCSI2(n)];
end
function v = pick(s)
if iscell(s), v = s{randi(numel(s))}; else, v = s(randi(numel(s))); end
end
