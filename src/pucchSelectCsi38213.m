function [p, reports, n] = pucchSelectCsi38213(p, nAck, nSr, reports)
%pucchSelectCsi38213 Which CSI fits on a PUCCH, and how many resource blocks it takes. TS 38.213 V20.0.0
%   clause 9.2.5.2, with the omission order of TS 38.214 V20.0.0 clause 5.2.4 and Table 5.2.3-1
%   p       : one resource, indicated by a DCI, see pucchPrbs38213. Or a struct array with the resources of
%             multi-CSI-PUCCH-ResourceList: the smallest one that holds everything is used, with all its blocks
%   nAck, nSr : number of HARQ-ACK and SR bits.  They are never dropped
%   reports : cell array in increasing order of csiPriority38214, as for uciPucchFields38212
%   Returned: p of the chosen resource with nPrb set, the reports without what is dropped, and
%   n = [reports in part 1, priority levels in part 2] that are kept. Level 1 is the wideband part 2 of all reports,
%   then come the even and the odd subbands of report 1, of report 2, ...
for k = 1:numel(reports)
    if iscell(reports{k}), reports{k} = struct('twoPart',false,'part1',{reports{k}},'wideband',{cell(0,2)}, ...
            'subband',{cell(0,2)},'levels',{{}}); end
end
two = any(cellfun(@(r) r.twoPart, reports));
bits = @(f) sum([f{:,2}]);
part1 = nAck + nSr + cumsum([0, cellfun(@(r) bits(r.part1), reports)]);
level = sum(cellfun(@(r) bits(r.wideband), reports));  own = 0;
for k = 1:numel(reports)
    level = [level, cellfun(bits, reports{k}.levels)];  own = [own, repmat(k, 1, numel(reports{k}.levels))]; %#ok<AGROW>
end
A = max(part1(end), 3*(~isempty(reports)));            % zeros up to 3 bits, TS 38.212 clause 6.3.1.1.2
part2 = cumsum([0 level]);
if two, A(2) = max(part2(end), 3); end
list = numel(p) > 1;
if list
    cap = arrayfun(@(q) capacity(q), p);  [~, i] = sort(cap);  p = p(i);
    for k = 1:numel(p), [~, fits] = pucchPrbs38213(A, whole(p(k)));  if fits, break, end, end
    p = p(k);
else
    [nPrb, fits] = pucchPrbs38213(A, p);  p.nPrb = nPrb;
end
n = [numel(reports), numel(level)*two];
if fits, return, end

% Too much: first drop levels of part 2 from the end, then all of part 2 and reports from the end
fit1 = arrayfun(@(a) 100*(a + uciCrcBits38212(a, first(a, two, p))) <= capacity(p), part1);
n(2) = 0;
if two && fit1(end)
    m = find(arrayfun(@(a) rest(A(1), a, p), part2(2:end)), 1, 'last');
    if ~isempty(m), n(2) = m; end
end
if n(2) == 0
    n(1) = max([find(fit1, 1, 'last') - 1, 0]);
end
reports = reports(1:n(1));
for k = 1:n(1)
    keep = find(own(2:end) == k) + 1 <= n(2);
    if n(2) == 0, reports{k}.wideband = cell(0,2); end
    reports{k}.levels = reports{k}.levels(keep);
    reports{k}.subband = vertcat(cell(0,2), reports{k}.levels{:});
end
end
function c = capacity(p)
% 100 * (resource elements * Q_m * r)
[~, tot] = uciPucchLengths38212(1, whole(p));  c = tot*round(100*p.maxCodeRate);
end
function p = whole(p)
if isfield(p, 'interlace') && ~isempty(p.interlace), p.nPrb = sum(p.interlace); end
p = rmfield(p, intersect(fieldnames(p), {'interlace'}));
end
function E = first(A, two, p)
E = uciPucchLengths38212([A ones(1,two)], p);  E = E(1);
end
function ok = rest(A1, A2, p)
% Part 2 has at most the maximum code rate on the elements that part 1 leaves
E = uciPucchLengths38212([A1 1], p);
ok = 100*(A2 + uciCrcBits38212(A2, E(2))) <= E(2)*round(100*p.maxCodeRate);
end
