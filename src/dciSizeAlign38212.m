function [d, info] = dciSizeAlign38212(d, otherSizes)
%dciSizeAlign38212 DCI size alignment, TS 38.212 clauses 7.3.1.0 and 7.3.1.0.1
%   d: struct of field lists, one for each monitored format of the cell. Leave out what is not monitored.
%      css0_0, css1_0   common search space
%      uss0_0, uss1_0   UE-specific search space, sizes from the active bandwidth parts
%      ini0_0, ini1_0   the same formats for the initial UL bandwidth part and CORESET 0 (or the initial
%                       DL bandwidth part), needed only if step 4A is reached
%      f0_1, f1_1, f0_2, f1_2, f0_3, f1_3     (0_3 and 1_3 only on the cell that counts their size)
%      f3_0, f3_1, f3_2                       sidelink
%      Suffix _sul (css0_0_sul, uss0_0_sul, ini0_0_sul, f0_1_sul, f0_2_sul): the supplementary uplink.
%   otherSizes: sizes of further monitored formats without C-RNTI (2_x, 4_x), default none
%   Returned d: aligned lists, uss0_0/uss1_0 are the initial variants if step 4A was done, ini* removed.
%   info.nSizes, .nSizesCRNTI  different sizes (without 3_x), with C-RNTI
%       .step4                 last step applied, '' if step 3 ended the procedure
%       .errors                violated conditions that the UE "is not expected to handle"
%       .check                 pairs of equal size that are allowed only if their PDCCH candidates never
%                              use the same resource
if nargin < 2, otherSizes = []; end
known = {'css0_0','css0_0_sul','css1_0','uss0_0','uss0_0_sul','uss1_0','ini0_0','ini0_0_sul','ini1_0', ...
    'f0_1','f0_1_sul','f1_1','f0_2','f0_2_sul','f1_2','f0_3','f1_3','f3_0','f3_1','f3_2'};
bad = setdiff(fieldnames(d), known);
assert(isempty(bad), 'dci:align', 'unknown format %s', strjoin(bad, ', '));
get = @(names) names(isfield(d, names));
ini = rmfield(d, setdiff(fieldnames(d), {'ini0_0','ini0_0_sul','ini1_0'}));
d = rmfield(d, fieldnames(ini));

% Step 0
d = fallback(d, 'css');
% Step 1
d = equalize(d, get({'uss0_0','uss0_0_sul'}));
d = equalize(d, get({'uss0_0','uss0_0_sul','uss1_0'}));
% Step 2
d = equalize(d, get({'f0_1','f0_1_sul'}));
before = d;
uss = sizes(d, get({'uss0_0','uss1_0'}));
for n = get({'f0_1','f0_1_sul','f1_1'})
    if ismember(bits(d.(n{1})), uss), d.(n{1}) = dciPad38212(d.(n{1}), bits(d.(n{1})) + 1); end
end
% Step 2A
d = equalize(d, get({'f0_2','f0_2_sul'}));
before = copy(before, d, get({'f0_2','f0_2_sul'}));

% Steps 3 and 4
info.step4 = '';
if tooMany(d, otherSizes)
    d = before;  info.step4 = '4A';                      % without the padding bit of step 2
    ussNames = get({'uss0_0','uss0_0_sul','uss1_0'});
    if ~isempty(ussNames)
        need = strrep(ussNames, 'uss', 'ini');
        assert(all(isfield(ini, need)), 'dci:align', 'step 4A needs %s', strjoin(need, ', '));
        for n = ussNames, d.(n{1}) = ini.(strrep(n{1}, 'uss', 'ini')); end
        d = fallback(d, 'uss');
    end
    steps = {'4B',{'f0_2','f0_2_sul','f1_2'}; '4C',{'f0_1','f0_1_sul','f1_1'}; '4D',{'f0_3','f1_3'}};
    for k = 1:3
        if tooMany(d, otherSizes) && ~isempty(get(steps{k,2}))
            d = equalize(d, get(steps{k,2}));  info.step4 = steps{k,1};
        end
    end
end

[~, info.nSizes, info.nSizesCRNTI] = tooMany(d, otherSizes);
info.errors = {};
if info.nSizes > 4, info.errors{end+1} = 'more than 4 DCI sizes'; end
if info.nSizesCRNTI > 3, info.errors{end+1} = 'more than 3 DCI sizes with C-RNTI'; end
same = @(p) all(isfield(d,p)) && bits(d.(p{1})) == bits(d.(p{2}));
for p = {{'uss0_0','f0_1'}, {'uss1_0','f1_1'}}
    if same(p{1}), info.errors{end+1} = strjoin([p{1} {'have the same size'}]); end
end
info.check = {};
for p = {{'uss0_0','f0_2'}, {'uss1_0','f1_2'}, {'f0_1','f0_2'}, {'f1_1','f1_2'}, {'uss0_0','f0_3'}, ...
        {'uss1_0','f1_3'}, {'f0_1','f0_3'}, {'f1_1','f1_3'}, {'f0_2','f0_3'}, {'f1_2','f1_3'}}
    if same(p{1}), info.check{end+1} = strjoin(p{1}); end
end

% 7.3.1.0.1 and the last paragraphs of 7.3.1.4.1 to 7.3.1.4.3
sl = get({'f3_0','f3_1','f3_2'});
if ~isempty(sl)
    d = equalize(d, sl);
    for n = sl, d.(n{1}) = dciPad38212(d.(n{1})); end    % at least 12 bits
    S = bits(d.(sl{1}));
    all_ = unique([sizes(d, setdiff(fieldnames(d), sl).') otherSizes(:).']);
    if numel(unique([all_ S])) > 4
        up = min(all_(all_ > S));
        if isempty(up)
            info.errors{end+1} = 'sidelink format larger than all others and more than 4 DCI sizes';
        else
            for n = sl, d.(n{1}) = dciPad38212(d.(n{1}), up); end
            if numel(all_) > 4, info.errors{end+1} = 'more than 4 DCI sizes with sidelink formats'; end
        end
    end
end
end

function n = bits(f), n = sum([f{:,2}]); end
function s = sizes(d, names), s = cellfun(@(n) bits(d.(n)), names(:).'); end
function d = copy(d, from, names)
for n = names, d.(n{1}) = from.(n{1}); end
end
function d = equalize(d, names)
% Zero padding of the smaller lists to the size of the largest
if isempty(names), return, end
m = max(sizes(d, names));
for n = names
    if bits(d.(n{1})) < m, d.(n{1}) = dciPad38212(d.(n{1}), m); end
end
end
function d = fallback(d, ss)
% Format 0_0 takes the size of 1_0: padded, or cut in the MSBs of the frequency domain assignment
if ~isfield(d, [ss '1_0']), return, end
m = bits(d.([ss '1_0']));
for n = {[ss '0_0'], [ss '0_0_sul']}
    if ~isfield(d, n{1}), continue, end
    f = d.(n{1});  over = bits(f) - m;
    if over > 0
        k = strcmp(f(:,1), 'frequencyDomainResourceAssignment');
        assert(f{k,2} >= over, 'dci:align', 'format 0_0 cannot be cut to %d bits', m);
        f{k,2} = f{k,2} - over;
    elseif over < 0
        f = dciPad38212(f, m);
    end
    d.(n{1}) = f;
end
end
function [t, n, nC] = tooMany(d, otherSizes)
c = unique(sizes(d, setdiff(fieldnames(d), {'f3_0','f3_1','f3_2'}).'));
nC = numel(c);  n = numel(unique([c otherSizes(:).']));
t = n > 4 || nC > 3;
end
