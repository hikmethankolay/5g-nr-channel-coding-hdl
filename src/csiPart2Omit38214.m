function [reports, n] = csiPart2Omit38214(reports, p, o, beta)
%csiPart2Omit38214 Drops the CSI part 2 that has no room in the PUSCH, TS 38.214 V20.0.0 clause 5.2.3
%   reports : cell array of results of csiFieldsPusch38212, in increasing order of csiPriority38214
%   p, o, beta : inputs of uciPuschLengths38212. o.csi2 is ignored, it follows from the reports
%   Returned: the reports without the omitted fields, and the number n of priority levels that are kept.
%   Level 1 is the wideband part (group 0) of all reports. Then come the levels of report 1, of report 2, ...
bits = @(f) sum([f{:,2}]);
level = sum(cellfun(@(r) bits(r.wideband), reports));  own = 0;
for k = 1:numel(reports)
    level = [level, cellfun(bits, reports{k}.levels)];  own = [own, repmat(k, 1, numel(reports{k}.levels))]; %#ok<AGROW>
end
n = numel(level);
while n > 0
    o.csi2 = sum(level(1:n));  L = uciPuschLengths38212(p, o, beta);
    if L.csi2Fits, break, end
    n = n - 1;
end
for k = 1:numel(reports)
    if n == 0, reports{k}.wideband = cell(0,2); end
    reports{k}.levels = reports{k}.levels(find(own == k) <= n);
    reports{k}.subband = vertcat(cell(0,2), reports{k}.levels{:});
end
end
