function r = csiFieldsReport38212(cfg, rep)
%csiFieldsReport38212 Fields of one RI/LI/PMI/CQI report on PUCCH, TS 38.212 clause 6.3.1.1.2
%   r.twoPart  : true if the report is of two parts
%   r.part1    : fields of the whole report (Tables 6.3.1.1.2-7/7A/7B) or of CSI part 1 (-9/9A/9B/9C)
%   r.wideband : fields of CSI part 2 wideband (-10/10A/10B/10C), r.subband: part 2 subband (-11 to -11D)
%   r.levels   : the same as r.subband, as a cell of lists by falling priority (TS 38.214 Table 5.2.3-1), see
%                pucchSelectCsi38213
%   Fields are n-by-2 cells {name, width}; fields called pad.. are the zero padding bits.
%
%   cfg: everything csiFieldWidths38212 needs, and
%   reportQuantity     : 'cri-RI-PMI-CQI' 'cri-RI-LI-PMI-CQI' 'cri-RI-i1' 'cri-RI-i1-CQI' 'cri-RI-CQI'
%   pmiFormatIndicator : 'widebandPMI' (default) or 'subbandPMI'
%   cqiFormatIndicator : 'widebandCQI' (default) or 'subbandCQI'
%   nSubbands          : number of ones in csi-ReportingBand
%   part2              : false if this report has no CSI part 2. Default true, false for typeII:
%                        the clause has no PMI fields for typeII on PUCCH
%   csiReportMode      : 1 or 2 for reports on CSI-RS resource pairs, with numberOfSingleTRP etc.
%   valueOfM           : number of reported CRIs, and optionally resource, a struct array with the
%                        settings that differ between the CSI-RS resources (default: all equal)
%   sub                : CSI-ReportSubConfig, a struct array with the settings of each sub-report
%
%   rep: the reported values that fields depend on
%   rank : rank; [v1 v2] for a resource pair; one value per reported CRI with valueOfM
%   i13  : i_1,3 when typeI-SinglePanel-r19 ModeA has rank above 4 (default 0)
%   cri  : with valueOfM and resource, the reported CRIs (0-based)
%   rankSingle : with csiReportMode 1, rank of each of the numberOfSingleTRP single-resource reports
%   isPair     : with csiReportMode 2, true if the reported CRI is a resource pair
%   With sub, rep is a struct array with one element per sub-report.
if isfield(cfg, 'sub')
    c = rmfield(cfg, 'sub');  n = numel(cfg.sub);
    assert(numel(rep) == n, 'csi:sub', 'one rep per sub-report');
    s = cell(1,n);
    for k = 1:n
        ck = merge(c, cfg.sub(k));
        assert(~startsWith(get(ck,'codebookType',''), 'typeII') && ~isfield(ck,'csiReportMode') && ~isfield(ck,'valueOfM'), ...
            'csi:sub', 'sub-reports use Tables 7, 9 and 10 only');
        s{k} = suffix(oneReport(ck, rep(k)), sprintf('_s%d',k));
    end
    s = [s{:}];
    assert(all([s.twoPart] == s(1).twoPart), 'csi:sub', 'all sub-reports have one part or all have two');
    s = struct('twoPart', s(1).twoPart, 'part1', {vertcat(s.part1)}, 'wideband', {vertcat(s.wideband)}, ...
        'levels', {[{s.even} {s.odd}]});
else
    s = oneReport(cfg, rep);
    if isempty(s.perCri), s.levels = {s.even, s.odd}; else, s.levels = s.perCri; end
end
r = struct('twoPart', s.twoPart, 'part1', {s.part1}, 'wideband', {s.wideband}, 'subband', {vertcat(s.levels{:})}, ...
    'levels', {s.levels});
end

function s = oneReport(cfg, rep)
q = cfg.reportQuantity;  type = get(cfg, 'codebookType', 'typeI-SinglePanel');
assert(ismember(q, {'cri-RI-PMI-CQI','cri-RI-LI-PMI-CQI','cri-RI-i1','cri-RI-i1-CQI','cri-RI-CQI'}), ...
    'csi:quantity', '%s is not an RI/PMI/CQI report', q);
has.LI = contains(q, 'LI');  has.CQI = contains(q, 'CQI');
has.i2 = contains(q, 'PMI');  has.i1 = has.i2 || contains(q, 'i1');
has.cqiSb = strcmp(get(cfg, 'cqiFormatIndicator', ''), 'subbandCQI');
has.pmiSb = strcmp(get(cfg, 'pmiFormatIndicator', ''), 'subbandPMI') && has.i1;
has.nSb = get(cfg, 'nSubbands', 0);
assert(has.nSb > 0 || ~(has.cqiSb || has.pmiSb), 'csi:subbands', 'a subband report needs nSubbands');
mode = get(cfg, 'csiReportMode', 0);  nS = get(cfg, 'numberOfSingleTRP', 0);
two = has.cqiSb || has.pmiSb || mode == 2 || (mode == 1 && nS > 0) || startsWith(type, 'typeII');
none = cell(0,2);
s = struct('twoPart', two, 'part1', {none}, 'wideband', {none}, 'even', {none}, 'odd', {none}, 'perCri', {{}});
ranks = get(cfg, 'allowedRanks', 1:min(get(cfg,'nPorts',1),8));

if mode > 0                                            % resource pairs: Tables -7A, -9A/B, -10A/B, -11A/B
    assert(strcmp(type, 'typeI-SinglePanel') && ~isfield(cfg,'valueOfM'), 'csi:mode', 'csiReportMode needs typeI-SinglePanel');
    if mode == 1
        pair = pairFields(cfg, rep.rank, has);  one = cell(1,nS);
        for k = 1:nS
            w = csiFieldWidths38212(cfg, rep.rankSingle(k), 'single');  w.CRI = w.CRI(k);
            one{k} = fieldsOf(w, has, sprintf('_c%d',k));
        end
        if ~two
            combos = get(cfg, 'allowedRankCombinations', [1 1; 1 2; 2 1; 2 2]);
            B = cellfun(@(v) payload(pairFields(cfg, v, has)), num2cell(combos, 2));
            s.part1 = [pair.CRI; pair.RI; pair.LI; {'pad', max(B) - payload(pair)}; pair.PMI; pair.CQI1];
            return
        end
        legs = [{pair}, one];  legs = [legs{:}];
        for a = legs, s.part1 = [s.part1; a.CRI; a.RI; a.CQI1; a.SB1]; end
    else
        ws = csiFieldWidths38212(cfg, 1, 'single');  wp = csiFieldWidths38212(cfg, [1 1], 'pair');
        if rep.isPair
            legs = pairFields(cfg, rep.rank, has);  ri = wp.RI;
        else
            legs = fieldsOf(csiFieldWidths38212(cfg, rep.rank, 'single'), has, '');  ri = ws.RI;
        end
        s.part1 = [legs.CRI; legs.RI; {'pad', max(ws.RI, wp.RI) - ri}; legs.CQI1; legs.SB1];
    end
    for a = legs
        s.wideband = [s.wideband; a.CQI2; a.LI; a.PMI];
        s.even = [s.even; a.E];  s.odd = [s.odd; a.O];
    end
elseif isfield(cfg, 'valueOfM')                        % Tables -7B, -9C, -10C, -11D
    assert(strcmp(type, 'typeI-SinglePanel'), 'csi:mode', 'valueOfM needs typeI-SinglePanel');
    res = get(cfg, 'resource', struct());  M = cfg.valueOfM;
    assert(numel(rep.rank) == M, 'csi:rank', 'one rank per reported CRI');
    nMax = 0;  riMax = 0;
    for j = 1:numel(res)
        c = merge(cfg, res(j));
        [B, w] = rankPayloads(c, get(c, 'allowedRanks', 1:min(get(c,'nPorts',1),8)), has);
        nMax = max(nMax, w.RI + max(B));  riMax = max(riMax, w.RI);
    end
    for k = 1:M
        c = cfg;
        if ~isscalar(res), c = merge(cfg, res(rep.cri(k)+1)); elseif isfield(cfg,'resource'), c = merge(cfg, res); end
        w = csiFieldWidths38212(c, rep.rank(k));  x = sprintf('_m%d', k);
        a = fieldsOf(w, has, x);
        if ~two
            pad = {['pad' x], nMax - w.RI - payload(a)};
            s.part1 = [s.part1; a.CRI; a.RI; a.LI; pad; a.PMI; a.CQI1; a.CQI2];
        else
            s.part1 = [s.part1; a.CRI; a.RI; {['pad' x], riMax - w.RI}; a.CQI1; a.SB1];
            s.wideband = [s.wideband; a.CQI2; a.LI; a.PMI];
            s.perCri = [s.perCri, {a.E, a.O}];
        end
    end
else                                                   % Tables -7, -9, -10, -11
    i13 = get(rep, 'i13', 0);
    w = csiFieldWidths38212(cfg, rep.rank, '', i13);
    a = fieldsOf(w, has, '');
    if ~two
        pad = {'pad', max(rankPayloads(cfg, ranks, has)) - payload(a)};
        s.part1 = [a.CRI; a.RI; a.LI; pad; a.PMI; a.CQI1; a.CQI2];
    else
        s.part1 = [a.CRI; a.RI; a.CQI1; a.SB1];
        if startsWith(type, 'typeII')
            s.part1 = [s.part1; {'M0', w.Ml}];
            if any(ranks == 2), s.part1 = [s.part1; {'M1', w.Ml}]; end
        end
        s.wideband = [a.CQI2; a.LI; a.PMI];
        s.even = a.E;  s.odd = a.O;
    end
end
if ~get(cfg, 'part2', ~startsWith(type, 'typeII')), s.wideband = none;  s.even = none;  s.odd = none;  s.perCri = {}; end
end

function a = fieldsOf(w, has, x)
% The rows of the tables for one resource. PMI: X1, and X2 if it is wideband. E/O: even/odd subbands
none = cell(0,2);
a = struct('CRI', {{['CRI' x], w.CRI}}, 'RI', {{['RI' x], w.RI}}, 'LI', {none}, 'PMI', {none}, 'CQI1', {none}, ...
    'CQI2', {none}, 'SB1', {none}, 'E', {none}, 'O', {none});
if has.LI, a.LI = {['LI' x], w.LI}; end
if has.CQI, a.CQI1 = {['CQI1' x], w.CQI1};  a.CQI2 = {['CQI2' x], w.CQI2}; end
if has.i1, a.PMI = tag(w.X1, x); end
if has.i2 && ~has.pmiSb, a.PMI = [a.PMI; tag(w.X2, x)]; end
if has.CQI && has.cqiSb, a.SB1 = subbands({'SBCQI1', w.SBCQI1}, 0:has.nSb-1, x); end
for p = 0:1
    f = none;
    if has.CQI && has.cqiSb, f = subbands({'SBCQI2', w.SBCQI2}, p:2:has.nSb-1, x); end
    if has.i2 && has.pmiSb, f = [f; subbands(w.X2, p:2:has.nSb-1, x)]; end %#ok<AGROW>
    if p == 0, a.E = f; else, a.O = f; end
end
end
function a = pairFields(cfg, rank, has)
% First and second resource of a pair; CRI, rank combination indicator and CQI are common
w = csiFieldWidths38212(cfg, rank, 'pair');
u = w;  u.X1 = w.X1{1};  u.X2 = w.X2{1};  u.LI = w.LI(1);  v = u;  v.X1 = w.X1{2};  v.X2 = w.X2{2};  v.LI = w.LI(2);
a = fieldsOf(u, has, '_r1');  b = fieldsOf(v, has, '_r2');
c = fieldsOf(u, has, '');
a.CRI = c.CRI;  a.RI = c.RI;  a.CQI1 = c.CQI1;  a.SB1 = c.SB1;  a.CQI2 = cell(0,2);
a.LI = [a.LI; b.LI];  a.PMI = [a.PMI; b.PMI];
keep = @(f) f(~startsWith(f(:,1), 'SBCQI2'), :);       % one transport block for a pair
a.E = [keep(a.E); keep(b.E)];  a.O = [keep(a.O); keep(b.O)];
end
function B = payload(a)
% B(r) of the clause: everything that can change with the rank
B = sum([a.LI{:,2} a.PMI{:,2} a.CQI1{:,2} a.CQI2{:,2}]);
end
function [B, w] = rankPayloads(cfg, ranks, has)
% i_1,3 = 0 and 1 give different widths only in typeI-SinglePanel-r19 ModeA with N2 = 1
B = zeros(1, numel(ranks));
for k = 1:numel(ranks)
    for i13 = 0:1
        w = csiFieldWidths38212(cfg, ranks(k), '', i13);
        B(k) = max(B(k), payload(fieldsOf(w, has, '')));
    end
end
end
function f = subbands(x2, list, x)
f = cell(0,2);
for n = list, f = [f; tag(x2, sprintf('_sb%d%s', n, x))]; end %#ok<AGROW>
end
function f = tag(f, x)
f(:,1) = strcat(f(:,1), x);
end
function s = suffix(s, x)
for n = {'part1','wideband','even','odd'}, s.(n{1}) = tag(s.(n{1}), x); end
end
function a = merge(a, b)
for n = fieldnames(b).', if ~isempty(b.(n{1})), a.(n{1}) = b.(n{1}); end, end
end
function v = get(s, name, default)
v = default;
if isfield(s, name) && ~isempty(s.(name)), v = s.(name); end
end
