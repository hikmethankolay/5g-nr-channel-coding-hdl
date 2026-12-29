function fields = dciFormat2_8(cfg)
%dciFormat2_8 DCI format 2_8 (aperiodic beam indication for repeaters), TS 38.212 clause 7.3.1.3.9
%   cfg.numberOfFields: N.  cfg.aperiodicBeamFieldWidth: bits per beam index
%   cfg.nTimeResources: I, number of time domain resources in aperiodicFwdConfig
cfg = dciConfig38212(cfg, struct('numberOfFields',[], 'aperiodicBeamFieldWidth',[], 'nTimeResources',[]));
N = cfg.numberOfFields;
fields = [compose('beamIndex%d', (1:N).'), repmat({cfg.aperiodicBeamFieldWidth}, N, 1)
    compose('timeResourceIndication%d', (1:N).'), repmat({max(ceil(log2(cfg.nTimeResources)),1)}, N, 1)];
fields = dciPad38212(fields);
assert(sum([fields{:,2}]) <= 128, 'dci:size', 'format 2_8 is limited to 128 bits');
end
