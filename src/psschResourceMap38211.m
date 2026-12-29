function [rbFree, map] = psschResourceMap38211(p)
%psschResourceMap38211 Resource elements of PSSCH that are free for the second-stage SCI, TS 38.211 clause 8.3.1.5
%   p.nPrb                 : resource blocks of PSSCH
%   p.lD                   : symbols of PSSCH including the duplicated first one (l_d of table 8.4.1.1.2-1), 6..13
%   p.nDmrs                : PSSCH DM-RS symbols, 2..4 (chosen from sl-PSSCH-DMRS-TimePatternList)
%   p.sl_TimeResourcePSCCH : PSCCH symbols, 2 or 3 (TS 38.213 clause 16.4)
%   p.sl_FreqResourcePSCCH : PSCCH resource blocks, the lowest ones of PSSCH
%   p.pscchPrb             : optional, 0-based positions of the PSCCH blocks in PSSCH when they are not the lowest
%   p.ptrs                 : optional, sends PT-RS: struct with L, K (ptrsDensity38214), nId (sciNid38211),
%                            nLayers and resourceElementOffset (0..3 for offset00..offset11, default 0)
%   rbFree: free elements of each resource block, blocks first, then symbols, from the first DM-RS symbol on
%   map   : 12*nPrb-by-(lD-1), first PSSCH symbol first. 0 free, 1 DM-RS, 2 PT-RS, 3 PSCCH with its DM-RS
pat = cell(8,3,2);                                       % table 8.4.1.1.2-1: l_d = 6..13, 2..4 DM-RS, PSCCH symbols
pat(1:3,1,:) = {[1 5]};
pat(4:5,1,1) = {[3 8]};      pat(4:5,1,2) = {[4 8]};
pat(6:8,1,1) = {[3 10]};     pat(6:8,1,2) = {[4 10]};
pat(4:5,2,:) = {[1 4 7]};    pat(6:7,2,:) = {[1 5 9]};    pat(8,2,:) = {[1 6 11]};
pat(6:8,3,:) = {[1 4 7 10]};
sym = pat{p.lD-5, p.nDmrs-1, p.sl_TimeResourcePSCCH-1};
assert(~isempty(sym), 'pssch:dmrs', '%d DM-RS symbols are not defined for l_d = %d', p.nDmrs, p.lD);

map = zeros(12*p.nPrb, p.lD-1);
map(1:2:end, sym) = 1;                                   % configuration type 1, CDM group 0: even subcarriers
if isfield(p, 'pscchPrb'), rb = p.pscchPrb(:).'; else, rb = 0:p.sl_FreqResourcePSCCH-1; end
map((1:12).' + 12*rb, 1:p.sl_TimeResourcePSCCH) = 3;     % 38.214 clause 8.1.2.2: PSCCH goes before all of PSSCH
if isfield(p, 'ptrs')                                    % clause 8.4.1.2.2
    s = p.ptrs;
    if ~isfield(s, 'resourceElementOffset'), s.resourceElementOffset = 0; end
    ref = [0 2 6 8; 2 4 8 10];                           % table 8.4.1.2.2-1
    n = mod(p.nPrb, s.K);  if n == 0, n = s.K; end
    k = ref(1:s.nLayers, s.resourceElementOffset+1) + 12*(mod(s.nId, n):s.K:p.nPrb-1);
    l = ptrsSymbols(sym-1, s.L, p.lD-1);
    m = map(k(:)+1, l+1);
    m(m == 0) = 2;
    map(k(:)+1, l+1) = m;
end
first = find(any(map == 1), 1);                          % first symbol that really carries DM-RS
rbFree = reshape(sum(reshape(map(:,first:end) == 0, 12, [])), [], 1);
end
function l = ptrsSymbols(dmrs, L, n)
% Time indices of PT-RS from the start of PSSCH, steps 1 to 5 of clause 8.4.1.2.2
l = [];  i = 0;  ref = 0;
while ref + i*L < n
    d = dmrs(dmrs >= max(ref+(i-1)*L+1, ref) & dmrs <= ref+i*L);
    if isempty(d)
        l(end+1) = ref + i*L;  i = i + 1; %#ok<AGROW>
    else
        ref = d(end);  i = 1;
    end
end
end
