function fields = dciFormat2_5(cfg)
%dciFormat2_5 DCI format 2_5 (availability of soft resources), TS 38.212 clause 7.3.1.3.6
%   cfg.maxAIindex:    per indicator, highest availabilityCombinationId (width: TS 38.213 clause 14)
%   cfg.positionInDCI: 0-based first bit of each indicator (positionInDCI-AI), default: no gaps
%   cfg.payloadSize:   configured size, up to 128 bits (0: no padding)
cfg = dciConfig38212(cfg, struct('maxAIindex',[], 'positionInDCI',NaN, 'payloadSize',0));
w = max(ceil(log2(cfg.maxAIindex(:) + 1)), 1);
fields = [compose('availabilityIndicator%d', (1:numel(w)).'), num2cell(w)];
fields = dciPad38212(dciPlace38212(fields, cfg.positionInDCI), cfg.payloadSize);
assert(sum([fields{:,2}]) <= 128, 'dci:size', 'format 2_5 is limited to 128 bits');
end
