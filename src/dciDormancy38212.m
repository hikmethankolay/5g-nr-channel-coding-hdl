function b = dciDormancy38212(format, fields, v, cfg, nScell)
%dciDormancy38212 SCell dormancy bitmap that replaces scheduling fields (TS 38.212 clauses 7.3.1.2.2 and 7.3.1.2.4)
%   format: '1_1' or '1_3', carried on the primary cell with C-RNTI or MCS-C-RNTI
%   fields, v, cfg: field list, received values, configuration with defaults
%   nScell: number of configured SCells
%   b: one bit for each SCell, lowest SCell index first. 0 = dormant bandwidth part, 1 = not dormant (TS 38.213
%      clause 10.3). [] if the condition for this use of the fields is not met.
b = [];
w = containers.Map(fields(:,1), fields(:,2));
zero = @(name) ~isKey(w, name) || w(name) == 0 || v.(name) == 0;
if ~zero('oneShotHarqAckRequest') || ~zero('carrierIndicator'), return, end
names = {'modulationAndCodingScheme','newDataIndicator','redundancyVersion','harqProcessNumber'};
fdra = 'frequencyDomainResourceAssignment';
if strcmp(format, '1_1')
    if ~dciNoAllocation38212(v.(fdra), w(fdra), cfg), return, end
    names = [names {'antennaPorts','dmrsSequenceInitialization'}];
else
    if ~zero('harqAckRetransmissionIndicator'), return, end
    cells = find(arrayfun(@(k) isKey(w, sprintf('%s_%d',fdra,k)), 1:numel(cfg.cells)));
    hit = cells(arrayfun(@(k) dciNoAllocation38212(v.(sprintf('%s_%d',fdra,k)), w(sprintf('%s_%d',fdra,k)), ...
        cfg.cells(k)), cells));
    if isempty(hit), return, end
    if strcmp(cfg.antennaPorts_Type, 'type2'), names{end+1} = 'antennaPorts'; end
    names = strcat(names, sprintf('_%d', hit(1)));
end
b = cellfun(@(n) bitget(v.(n), w(n):-1:1), names, 'UniformOutput', false);
b = [b{:}];
assert(numel(b) >= nScell, 'dci:config', 'the fields have %d bits for %d SCells', numel(b), nScell);
b = b(1:nScell);
end
