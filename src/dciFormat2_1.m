function fields = dciFormat2_1(cfg)
%dciFormat2_1 DCI format 2_1 (pre-emption indication), TS 38.212 clause 7.3.1.3.2
%   cfg.positionInDCI: 0-based first bit of each indication (TS 38.213 clause 11.2), default: no gaps
%   cfg.N: number of 14-bit indications.  cfg.payloadSize: configured size, up to 126 bits (0: no padding)
cfg = dciConfig38212(cfg, struct('N',[], 'positionInDCI',NaN, 'payloadSize',0));
fields = [compose('preemptionIndication%d', (1:cfg.N).'), repmat({14}, cfg.N, 1)];
fields = dciPad38212(dciPlace38212(fields, cfg.positionInDCI), cfg.payloadSize);
assert(sum([fields{:,2}]) <= 126, 'dci:size', 'format 2_1 is limited to 126 bits');
end
