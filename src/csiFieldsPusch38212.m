function r = csiFieldsPusch38212(cfg, rep)
%csiFieldsPusch38212 Fields of one CSI report on PUSCH, TS 38.212 V20.0.0 clause 6.3.2.1.2
%   r.twoPart : true if the report has a CSI part 2
%   r.part1   : CSI part 1, Tables 6.3.2.1.2-3 to -3L and 6.3.1.1.2-7 to -8H
%   r.wideband: CSI part 2 wideband (Tables -4 to -4C) or group 0
%   r.subband : CSI part 2 subband (Tables -5, -5C, -5D, -5H, -5I) or groups 1 and 2 (-5A -5B -5E -5F -5G -5J -5K)
%   r.levels  : the same as r.subband, as a cell of lists by falling priority, see csiPart2Omit38214
%   Fields are n-by-2 cells {name, width}. Join several reports with uciPucchFields38212: the order of
%   Tables 6.3.2.1.2-6 and -7 is the same as on PUCCH.
%
%   Reports with a codebook: cfg and rep as in csiFieldsReport38212 (type I, resource pairs, valueOfM,
%   sub-reports). Leave codebookType out for Early-CSI-MeasConfig. For the type II codebooks also the fields of
%   csiPmiTypeII38212 (csiCodebook38214 computes most of them), and
%   beta         : beta of TS 38.214, codebooks after typeII and typeII-PortSelection
%   secondTdCQI  : typeII-Doppler, true if a second time-domain CQI is reported
%   restrictedCMRSelection : CJT codebooks, true if ON (default false)
%   mrSelectedResources    : with valueOfM, 0-based CSI-RS resources that are always reported. rep.rank
%                  (and rep.kNZ) lists these first, then those of rep.cri. rep.cri counts the others only
%   codebookType 'pairingID-r20' stands for codebookConfig-r20 (Tables -2F, -3L, -5K, -8E). It needs paramCombination
%                  or dQ, see csiCodebook38214. Its PMI has one field per real value of z_l, for example i2_31 for
%                  z_31 of layer 2. reportQuantity is 'RI-PMI-CQI' or 'RI-PMI-CQI-RelInd'
%   mobilityReport : true for L1/L2-triggered mobility and handover (one part, Table 6.3.1.1.2-7)
%
%   Reports of one part, by cfg.reportQuantity:
%   the ones of csiFieldsBeam38212. 'cri-RSRP' and 'ssb-Index-RSRP' with cfg.eventTypeUEInitiated use Table -3I:
%                  eventTypeUEInitiated ('event1','event2','event7'), nReported (default 1), nCsiConfig (configurations
%                  on the same PUCCH resource, default 1), conditionFulfillmentIndicator,
%                  currentBeamReport, nMaxPayload (largest report size among these configurations)
%   'tdcp'       : nDelays, phaseReporting
%   'cjtc-Dd' 'cjtc-F' 'cjtc-Dd-F' 'cjtc-P' : nTRP, valueOfMD, valueOfMFO, valueOfMPhi, nSubbands (0 = wideband)
%   'cli-SRS-RSRP' : nSrsRsrp resources, nrofReportedRS (default 1)
%   'csi-PAI'    : maxRank
q = cfg.reportQuantity;  none = cell(0,2);  clog2 = @(x) nextpow2(x);
if strcmp(get(cfg,'codebookType',''), 'pairingID-r20'), r = pairingReport(cfg, rep.rank);  return, end
if startsWith(q, 'cri-RI')
    if get(cfg, 'mobilityReport', false)
        r = csiFieldsReport38212(cfg, rep);
        assert(~r.twoPart, 'csi:mobility', 'a mobility report has one part');
    elseif isfield(cfg, 'sub'), r = subReports(cfg, rep);
    elseif isfield(cfg, 'valueOfM'), r = severalCri(cfg, rep);
    else, r = codebookReport(cfg, rep);
    end
    return
end
switch q
    case 'tdcp'                                         % Tables -3C, -10
        f = list('Amplitude', 4, cfg.nDelays);
        if cfg.phaseReporting, f = [f; list('Phase', 4, cfg.nDelays)]; end
    case {'cjtc-Dd','cjtc-F','cjtc-Dd-F'}               % Tables -3E to -3G, -11, -12
        n = cfg.nTRP - 1;  ref = clog2(cfg.nTRP);  f = none;  F = none;
        if contains(q, 'Dd')
            f = {'RefDelay', ref};
            F = [list('Delay', clog2(cfg.valueOfMD), n); list('OutsideCP', 1, n)];
        end
        if endsWith(q, 'F')
            f = [f; {'RefFrequency', ref}];  F = [F; list('Frequency', clog2(cfg.valueOfMFO), n)];
        end
        f = [f; F];
    case 'cjtc-P'                                       % Tables -3H, -13
        f = {'RefResource', clog2(cfg.nTRP)};
        for k = 1:cfg.nTRP-1
            f = [f; list(sprintf('Phase%d_',k), clog2(cfg.valueOfMPhi), max(get(cfg,'nSubbands',0), 1))]; %#ok<AGROW>
        end
    case 'cli-SRS-RSRP'                                 % Tables -3J, -2E
        n = get(cfg, 'nrofReportedRS', 1);  d = list('dSRSRSRP', 4, n);
        f = [list('MRI', clog2(cfg.nSrsRsrp), n); {'SRSRSRP1', 7}; d(2:end,:)];
    case 'csi-PAI'                                      % Tables -3K, -15
        f = [list('SGCS1_', 4, cfg.maxRank); list('SGCS2_', 4, cfg.maxRank)];
    otherwise
        if ~isfield(cfg, 'eventTypeUEInitiated'), f = csiFieldsBeam38212(cfg);
        else                                            % Tables -3I, -14
            assert(ismember(q, {'cri-RSRP','ssb-Index-RSRP'}), 'csi:quantity', 'an event report is for RSRP');
            assert(ismember(cfg.eventTypeUEInitiated, {'event1','event2','event7'}), 'csi:event', 'unknown eventTypeUEInitiated');
            c = cfg;  c.nrofReportedRS = get(cfg, 'nReported', 1);
            f = [{'ReportConfig', clog2(get(cfg,'nCsiConfig',1))}; csiFieldsBeam38212(c)];
            if get(cfg,'conditionFulfillmentIndicator',false), f = [f; list('ConditionMet', 1, c.nrofReportedRS)]; end
            if get(cfg,'currentBeamReport',false)
                f(end+1,:) = {'CurrentBeamRSRP', 4 + 3*strcmp(cfg.eventTypeUEInitiated,'event1')};
            end
            f(end+1,:) = {'pad', max(0, get(cfg,'nMaxPayload',0) - sum([f{:,2}]))};
        end
end
r = struct('twoPart', false, 'part1', {f}, 'wideband', {none}, 'subband', {none}, 'levels', {{}});
end

function r = pairingReport(cfg, v)
% Tables -2F, -3L, -5K, -8E: no group 0; group 1 has the layers up to ceil(v/2)
if ~isfield(cfg, 'dQ'), cfg = csiCodebook38214(cfg); end
ranks = get(cfg, 'allowedRanks', 1:4);  dQ = cfg.dQ{v};
assert(~isempty(dQ), 'csi:rank', 'paramCombination %d has no rank %d', cfg.paramCombination, v);
f = {'RI', min(2, nextpow2(numel(ranks))); 'CQI1', 4};
if strcmp(get(cfg,'cqiFormatIndicator',''), 'subbandCQI'), f = [f; list('SBCQI1_sb', 2, cfg.nSubbands, 0)]; end
if endsWith(cfg.reportQuantity, 'RelInd'), f(end+1,:) = {'ReliabilityIndicator', 1}; end
L = cell(1, v);
for l = 1:v, L{l} = list(sprintf('i%d_',l), dQ(l,2), dQ(l,1), 0); end
h = ceil(v/2);  g = {vertcat(L{1:h}), vertcat(cell(0,2), L{h+1:end})};
r = struct('twoPart', true, 'part1', {f}, 'wideband', {cell(0,2)}, 'subband', {vertcat(g{:})}, 'levels', {g});
end

function r = codebookReport(cfg, rep)
type = get(cfg, 'codebookType', 'typeI-SinglePanel');
pmiSb = strcmp(get(cfg,'pmiFormatIndicator',''), 'subbandPMI');
n = get(cfg, 'nSubbands', 0);
if startsWith(type, 'typeI-') || ismember(type, {'typeII','typeII-PortSelection'})
    c = cfg;  wb = ~pmiSb && ~strcmp(get(cfg,'cqiFormatIndicator',''), 'subbandCQI');
    if wb, c.cqiFormatIndicator = 'subbandCQI';  c.nSubbands = 1; end    % on PUSCH always two parts
    c.part2 = true;
    r = csiFieldsReport38212(c, rep);
    if wb
        r.part1 = r.part1(~startsWith(r.part1(:,1), 'SBCQI'), :);
        r.subband = r.subband(~startsWith(r.subband(:,1), 'SBCQI'), :);  r.levels = {};
    end
    if startsWith(type, 'typeII')
        [X1, X2] = csiPmiTypeII38212(cfg, rep.rank, rep);
        r.wideband = [r.wideband; X1];
        if ~pmiSb, r.wideband = [r.wideband; X2]; end
        r.levels = {};                                  % rank 1 or 2: no second transport block
        if pmiSb
            r.levels = {cell(0,2), cell(0,2)};
            for s = 0:n-1, k = 1 + mod(s,2);  r.levels{k} = [r.levels{k}; suffix(X2, sprintf('_sb%d',s))]; end
        end
        r.subband = vertcat(cell(0,2), r.levels{:});
    end
    return
end
% Type II codebooks from Release 16 on: Tables -3, -8 to -9A and groups 0 to 2
clog2 = @(x) nextpow2(x);  sb = 2 + 2*get(cfg,'cqiBitsPerSubband',false);
ranks = get(cfg, 'allowedRanks', 1:4);  subCqi = strcmp(get(cfg,'cqiFormatIndicator',''), 'subbandCQI');
[X1, g1, g2] = csiPmiTypeII38212(cfg, rep.rank, rep);
f = {'RI', min(2, clog2(numel(ranks))); 'CQI1', 4};
if subCqi, f = [f; list('SBCQI1_sb', sb, n, 0)]; end
if isfield(cfg, 'K1'), all = cfg.K1;  K0 = cfg.M; else, all = cfg.numberOfBeams;  K0 = 2*cfg.M(1); end
if contains(type, 'CJT')
    if size(all,2) > 1 && ~get(cfg,'restrictedCMRSelection',false), f(end+1,:) = {'ResourceBitmap', size(all,2)}; end
    if size(all,1) > 1, f(end+1,:) = {'CombinationIndicator', clog2(size(all,1))}; end
end
if startsWith(type, 'typeII-Doppler') && ~isfield(cfg,'K1'), K0 = K0*get(cfg,'Q',1); end
K0 = ceil(K0*max(sum(all,2))*cfg.beta);
f(end+1,:) = {'KNZ', clog2(K0*(1 + (max(ranks) > 1)))};
if get(cfg, 'secondTdCQI', false)                       % Table -5F
    X1(end+1,:) = {'CQI1_td2', 4};
    if subCqi
        e = list('SBCQI1_td2_sb', sb, n, 0);  g1 = [g1; e(1:2:end,:)];  g2 = [g2; e(2:2:end,:)];
    end
end
r = struct('twoPart', true, 'part1', {f}, 'wideband', {X1}, 'subband', {[g1; g2]}, 'levels', {{g1, g2}});
end

function r = subReports(cfg, rep)
% One segment per sub-report in part 1 and in part 2 wideband; Table -5H: all even subbands, then all odd ones
c = rmfield(cfg, 'sub');  r = struct('twoPart', true, 'part1', {cell(0,2)}, 'wideband', {cell(0,2)}, 'subband', {cell(0,2)}, 'levels', {{}});  even = {};  odd = {};
assert(numel(rep) == numel(cfg.sub), 'csi:sub', 'one rep per sub-report');
for k = 1:numel(cfg.sub)
    ck = merge(c, cfg.sub(k));
    assert(startsWith(get(ck,'codebookType','typeI-'), 'typeI-') && ~isfield(ck,'csiReportMode') && ~isfield(ck,'valueOfM'), ...
        'csi:sub', 'sub-reports are for type I codebooks without csi-ReportMode and valueOfM');
    a = codebookReport(ck, rep(k));  r = append(r, a, sprintf('_s%d',k));
    if ~isempty(a.levels), even(end+1) = {suffix(a.levels{1}, sprintf('_s%d',k))};  odd(end+1) = {suffix(a.levels{2}, sprintf('_s%d',k))}; end %#ok<AGROW>
end
r.levels = [even odd];  r.subband = vertcat(cell(0,2), r.levels{:});
end

function r = severalCri(cfg, rep)
% Tables -3D, -4C, -5I, -5J, -8C, -8D
c = rmfield(cfg, 'valueOfM');  if isfield(c,'resource'), c = rmfield(c, 'resource'); end
assert(ismember(get(cfg,'codebookType','typeI-SinglePanel'), {'typeI-SinglePanel','typeII-r16'}), ...
    'csi:mode', 'valueOfM needs typeI-SinglePanel or typeII-r16');
if isfield(cfg,'resource') && ~isscalar(cfg.resource), res = cfg.resource;
else, res = repmat(get(cfg,'resource',struct()), 1, get(cfg,'nCsiRs',1)); end
always = get(cfg, 'mrSelectedResources', []);  free = setdiff(0:numel(res)-1, always);
use = [always(:).', free(rep.cri + 1)];
assert(numel(use) == cfg.valueOfM && numel(rep.rank) == cfg.valueOfM, 'csi:rank', 'one rank for each of the M reported resources');
ri = @(k) riWidth(merge(c, res(k+1)));  riMax = max(arrayfun(ri, free));
r = struct('twoPart', true, 'part1', {cell(0,2)}, 'wideband', {cell(0,2)}, 'subband', {cell(0,2)}, 'levels', {{}});
for k = 1:numel(use)
    p = struct('rank', rep.rank(k));  if isfield(rep,'kNZ'), p.kNZ = rep.kNZ(k); end
    a = codebookReport(merge(c, res(use(k)+1)), p);
    a.part1 = a.part1(~strcmp(a.part1(:,1), 'CRI'), :);
    if k > numel(always)
        a.part1 = [{'CRI', nextpow2(numel(free))}; a.part1(1,:); {'pad', riMax - a.part1{1,2}}; a.part1(2:end,:)];
    end
    r = append(r, a, sprintf('_m%d',k));
    r.levels = [r.levels, cellfun(@(f) suffix(f, sprintf('_m%d',k)), a.levels, 'UniformOutput', false)];
end
end
function w = riWidth(c)
if startsWith(get(c,'codebookType','typeI-'), 'typeI-'), c = csiFieldWidths38212(c, 1);  w = c.RI;
else, w = min(2, nextpow2(numel(get(c,'allowedRanks',1:4)))); end
end

function r = append(r, a, x)
for n = {'part1','wideband','subband'}, r.(n{1}) = [r.(n{1}); suffix(a.(n{1}), x)]; end
end
function f = suffix(f, x)
f(:,1) = strcat(f(:,1), x);
end
function f = list(name, w, n, first)
if nargin < 4, first = 1; end
f = [compose([name '%d'], first+(0:n-1)); repmat({w}, 1, n)].';
if n == 0, f = cell(0,2); end
end
function a = merge(a, b)
for n = fieldnames(b).', if ~isempty(b.(n{1})), a.(n{1}) = b.(n{1}); end, end
end
function v = get(s, name, default)
v = default;
if isfield(s, name) && ~isempty(s.(name)), v = s.(name); end
end
