function fields = dciFormat2_0(cfg)
%dciFormat2_0 DCI format 2_0 (slot format, RB sets, COT duration, search space switching), 7.3.1.3.1
%   Widths by the rules of TS 38.213 clause 11.1.1. Each parameter has one entry per indicator:
%   cfg.maxSFIindex         highest slotFormatCombinationId of the serving cell
%      .nRBsets             RB sets of the serving cell, 1 if intraCellGuardBandsDL-List indicates no guard bands
%      .coDurationListSize  number of values in co-DurationList
%      .nSwitchTriggers     number of search space set group switching flags (a single number)
%      .positionInDCI       0-based first bit of every indicator, in the order above (default: no gaps)
%      .payloadSize         dci-PayloadSize, up to 128 bits (0: no padding)
% NaN: indicator not configured
cfg = dciConfig38212(cfg, struct('maxSFIindex',NaN, 'nRBsets',NaN, 'coDurationListSize',NaN, ...
    'nSwitchTriggers',0, 'positionInDCI',NaN, 'payloadSize',0));
on = @(x) reshape(x(~isnan(x)), [], 1);
width = {'slotFormatIndicator', max(ceil(log2(on(cfg.maxSFIindex) + 1)), 1)
         'availableRbSetIndicator', on(cfg.nRBsets)
         'cotDurationIndicator', max(ceil(log2(on(cfg.coDurationListSize))), 1)
         'searchSpaceSwitchingFlag', ones(cfg.nSwitchTriggers, 1)};
fields = cell(0,2);
for n = width.'
    fields = [fields; compose([n{1} '%d'], (1:numel(n{2})).'), num2cell(n{2})]; %#ok<AGROW>
end
fields = dciPad38212(dciPlace38212(fields, cfg.positionInDCI), cfg.payloadSize);
assert(sum([fields{:,2}]) <= 128, 'dci:size', 'format 2_0 is limited to 128 bits');
end
