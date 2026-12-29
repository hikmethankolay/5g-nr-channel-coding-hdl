function rep = csiReportedValues38212(cfg, v)
%csiReportedValues38212 The rep input of csiFieldsReport38212, from field values that were received
%   cfg: see csiFieldsReport38212.  v: field values (unpackFields38212), names without the prefix "n1_".
%   Fields that are missing in v count as 0, so csiReportedValues38212(cfg, struct) gives rep for a first look
%   at CSI part 1, whose size does not depend on rep.
%   With csiReportMode 2 the last nPairs values of the CRI mean resource pairs (TS 38.214 clause 5.2.1.4.2).
%   An indicator value without a meaning (possible after a decoding error) gives the error csi:reserved.
if isfield(cfg, 'sub')
    n = numel(cfg.sub);  c = rmfield(cfg, 'sub');
    for k = n:-1:1, rep(k) = single1(merge(c, cfg.sub(k)), v, sprintf('_s%d',k)); end
    return
end
if isfield(cfg, 'csiReportMode') && cfg.csiReportMode > 0
    combos = opt(cfg, 'allowedRankCombinations', [1 1; 1 2; 2 1; 2 2]);
    if cfg.csiReportMode == 1
        rep.rank = pick(combos, field(v, 'RI'));
        for k = 1:opt(cfg, 'numberOfSingleTRP', 0)
            rep.rankSingle(k) = pick(allowed(cfg), field(v, sprintf('RI_c%d',k)));
        end
    else
        w = csiFieldWidths38212(cfg, 1, 'single');         % M single resources come first
        rep.isPair = pick((1:w.nCri).' > w.nCri - cfg.nPairs, field(v, 'CRI'));
        if rep.isPair, rep.rank = pick(combos, field(v, 'RI')); else, rep.rank = pick(allowed(cfg), field(v, 'RI')); end
    end
elseif isfield(cfg, 'valueOfM')
    res = opt(cfg, 'resource', struct());
    for k = 1:cfg.valueOfM
        rep.cri(k) = field(v, sprintf('CRI_m%d',k));  c = cfg;
        if ~isscalar(res), c = merge(cfg, pick(res(:), rep.cri(k))); elseif isfield(cfg,'resource'), c = merge(cfg, res); end
        rep.rank(k) = pick(allowed(c), field(v, sprintf('RI_m%d',k)));
    end
else
    rep = single1(cfg, v, '');
end
end
function rep = single1(cfg, v, x)
rep = struct('rank', pick(allowed(cfg), field(v, ['RI' x])), 'i13', field(v, ['i13' x]));
end
function r = allowed(cfg)
% The rank indicator counts the allowed ranks in increasing order; without a PMI it counts all ranks
r = 1:min(opt(cfg,'nPorts',1), 8);
if ~strcmp(cfg.reportQuantity, 'cri-RI-CQI') || opt(cfg,'csiReportMode',0) > 0, r = sort(opt(cfg, 'allowedRanks', r)); end
r = r(:);
end
function x = pick(list, i)
assert(i < size(list,1), 'csi:reserved', 'an indicator has the value %d, but only %d values have a meaning', i, size(list,1));
x = list(i+1,:);
end
function x = field(v, name)
x = 0;
if isfield(v, name), x = v.(name); end
end
function a = merge(a, b)
for n = fieldnames(b).', if ~isempty(b.(n{1})), a.(n{1}) = b.(n{1}); end, end
end
function v = opt(s, name, default)
v = default;
if isfield(s, name) && ~isempty(s.(name)), v = s.(name); end
end
