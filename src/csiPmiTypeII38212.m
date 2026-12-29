function [X1, X2, g2] = csiPmiTypeII38212(cfg, v, rep)
%csiPmiTypeII38212 PMI fields of the type II codebooks, TS 38.212 V20.0.0 Tables 6.3.2.1.2-1 to 6.3.2.1.2-2D
%   [X1, X2] = csiPmiTypeII38212(cfg, v, rep)      typeII, typeII-PortSelection: v = rank, X2 is for
%                                                  wideband PMI or for one subband
%   [X1, g1, g2] = csiPmiTypeII38212(cfg, v, rep)  all other codebooks: X1 is group 0 of CSI part 2, g1 and
%                                                  g2 are the shares of X2 in groups 1 and 2 (Tables -5A to -5J)
%   Outputs are n-by-2 cells {name, width}. i24, i25 and i17 are sent in the priority order of TS 38.214
%   clause 5.2.3, not in index order, see csiCoefficientOrder38214. They have one field per amplitude (i24, 3 bits), per phase (i25,
%   4 bits) and per bitmap bit (i17): number 1 has the highest priority.
%
%   cfg, all values from TS 38.214 clause 5.2.2.2.x, csiCodebook38214 computes most of them:
%   codebookType  : see the switch below
%   N1 N2 O1 O2   : antenna layout, for the codebooks without port selection
%   nPorts        : CSI-RS ports, for the codebooks with port selection
%   numberOfBeams : L. For typeII-CJT a matrix with one row per configured combination and one column
%                   per CSI-RS resource (L_n)
%   d             : portSelectionSamplingSize, for typeII-PortSelection and typeII-PortSelection-r16
%   NPSK, subbandAmplitude, K2                     : typeII and typeII-PortSelection
%   N3, M         : M(v) is M_v, for r16, r19, CJT and Doppler. For the r17 family M is a scalar
%   N4, Q         : typeII-Doppler, default 1
%   K1, N         : r17 family. For typeII-CJT-PortSelection K1 is a matrix like numberOfBeams
%   O3, codebookMode : i_1,9 of the CJT codebooks (sent in mode 1)
%   rep, the reported values that the widths depend on:
%   M             : typeII and typeII-PortSelection, [M_1 M_2] nonzero coefficients per layer
%   kNZ           : all others, total number of nonzero coefficients
%   selected, combination : CJT, logical per CSI-RS resource (default all) and row number (default 1)
type = cfg.codebookType;  clog2 = @(x) nextpow2(x);  X2 = cell(0,2);  g2 = cell(0,2);
layers = @(name, w) [compose([name '%d'], 1:v); repmat({w},1,v)].';
switch type                                             % beam or port selection
    case {'typeII','typeII-r16','eTypeII-r19','etypeII-r19','typeII-Doppler','typeII-Doppler-r19'}
        X1 = {'i11', clog2(cfg.O1*cfg.O2); 'i12', clog2(nchoosek(cfg.N1*cfg.N2, cfg.numberOfBeams))};
        beams = cfg.numberOfBeams;
    case 'typeII-CJT'
        beams = combination(cfg.numberOfBeams);  s = compose('_%d', 1:numel(beams)).';
        X1 = [strcat('i11', s), repmat({clog2(cfg.O1*cfg.O2)}, numel(s), 1); ...
              strcat('i12', s), num2cell(arrayfun(@(L) clog2(nchoosek(cfg.N1*cfg.N2, L)), beams(:)))];
    case {'typeII-PortSelection','typeII-PortSelection-r16'}
        X1 = {'i11', clog2(ceil(cfg.nPorts/(2*cfg.d)))};  beams = cfg.numberOfBeams;
    case {'typeII-PortSelection-r17','typeII-FePortSelection-r19','typeII-Doppler-PortSelection','typeII-CJT-PortSelection'}
        beams = combination(cfg.K1);  s = compose('_%d', 1:numel(beams)).';
        if isscalar(beams), s = {''}; end
        X1 = [strcat('i12', s), num2cell(arrayfun(@(K) clog2(nchoosek(cfg.nPorts/2, K/2)), beams(:)))];
        if cfg.N > cfg.M && cfg.M == 2, X1(end+1,:) = {'i16', clog2(cfg.N-1)}; end
    otherwise, error('csi:codebook', 'codebookType %s is not a type II codebook', type);
end
old = ismember(type, {'typeII','typeII-PortSelection'});
assert(v >= 1 && v <= 4 - 2*old, 'csi:rank', 'rank %d is not in the table of %s', v, type);
if old                                                  % Tables -1, -2
    for l = 1:v, X1 = [X1; {sprintf('i13%d',l), clog2(2*beams); sprintf('i14%d',l), 3*(2*beams-1)}]; end %#ok<AGROW>
    M = rep.M(1:v);  b = log2(cfg.NPSK);  w = (M-1)*b;
    if cfg.subbandAmplitude, K = min(M, cfg.K2);  w = K*b - b + 2*(M-K); end
    X2 = [compose('i21%d', 1:v); num2cell(w)].';
    if cfg.subbandAmplitude, X2 = [X2; [compose('i22%d', 1:v); num2cell(K-1)].']; end
    return
end

r17 = isfield(cfg, 'K1');                               % Tables -2B, -2C, -2D: no i_1,5 and i_1,6,l
Q = 1;  if startsWith(type, 'typeII-Doppler') && ~r17 && isfield(cfg,'Q'), Q = cfg.Q; end
if r17, perLayer = sum(beams)*cfg.M; else, perLayer = 2*sum(beams)*Q; end
if v == 1 && ~r17, X1(end+1,:) = {'i181', clog2(rep.kNZ)}; else, X1 = [X1; layers('i18', clog2(perLayer))]; end
X2 = layers('i23', 4);
if ~r17
    Mv = cfg.M(v);  perLayer = perLayer*Mv;  n = cfg.N3 - 1;
    if cfg.N3 > 19, X2(end+1,:) = {'i15', clog2(2*Mv)};  n = 2*Mv - 1; end
    X2 = [X2; layers('i16', clog2(nchoosek(n, Mv-1)))];
    if Q == 2 && cfg.N4 > 2, X2 = [X2; layers('i110', clog2(cfg.N4-1))]; end
end
i19 = cell(0,2);
if contains(type, 'CJT') && cfg.codebookMode == 1
    i19 = [compose('i19_%d', 1:numel(beams)-1); repmat({clog2(cfg.O3*cfg.N3)}, 1, numel(beams)-1)].';
end
if ~r17, X2 = [X2; i19];  i19 = cell(0,2); end          % Table -5E sends it here, Table -5G before i17
K = rep.kNZ;  B = v*perLayer;
assert(K >= v && K <= B, 'csi:kNZ', 'kNZ must be from %d to %d', v, B);
n1 = max(0, ceil(K/2) - v);  nMap = [B-floor(K/2), floor(K/2)];
if r17 && v <= 2 && K == B, nMap = [0 0]; end           % every coefficient is nonzero: no bitmap
X2 = [X2; elements('i24', 1:n1, 3); elements('i25', 1:n1, 4); i19; elements('i17', 1:nMap(1), 1)];
g2 = [elements('i24', n1+1:K-v, 3); elements('i25', n1+1:K-v, 4); elements('i17', nMap(1)+(1:nMap(2)), 1)];

    function b = combination(all)
        sel = true(1, size(all,2));  row = 1;
        if isfield(rep,'selected') && ~isempty(rep.selected), sel = logical(rep.selected); end
        if isfield(rep,'combination') && ~isempty(rep.combination), row = rep.combination; end
        b = all(row, sel);
    end
end
function f = elements(name, k, w)
f = [compose([name '_%d'], k); repmat({w}, 1, numel(k))].';
if isempty(k), f = cell(0,2); end
end
