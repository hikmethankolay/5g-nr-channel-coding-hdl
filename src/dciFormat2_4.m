function fields = dciFormat2_4(cfg)
%dciFormat2_4 DCI format 2_4 (uplink cancellation indication), TS 38.212 clause 7.3.1.3.5
%   cfg.N: number of indications.  cfg.ci_PayloadSize: bits of each (one value or one per indication)
%   cfg.positionInDCI: 0-based first bit of each indication (TS 38.213 clause 11.2A), default: no gaps
%   cfg.dci_PayloadSizeForCI: configured size, up to 126 bits (0: no padding)
cfg = dciConfig38212(cfg, struct('N',[], 'positionInDCI',NaN, 'ci_PayloadSize',[], 'dci_PayloadSizeForCI',0));
fields = [compose('cancellationIndication%d', (1:cfg.N).'), num2cell(cfg.ci_PayloadSize(:) .* ones(cfg.N,1))];
fields = dciPad38212(dciPlace38212(fields, cfg.positionInDCI), cfg.dci_PayloadSizeForCI);
assert(sum([fields{:,2}]) <= 126, 'dci:size', 'format 2_4 is limited to 126 bits');
end
