function fields = dciFormat3_1(cfg)
%dciFormat3_1 DCI format 3_1 (LTE sidelink scheduling), TS 38.212 clause 7.3.1.4.2
%   cfg.nSubchannel                    N_subchannel^SL of the LTE pool
%      .frequencyResourceLocationBits  width of that field, from TS 36.212 clause 5.3.3.1.9A
%      .timeGapBits                    width of "Time gap between initial transmission and
%                                      retransmission", from the same clause
%   Padding to the size of formats 3_0 and 3_2 is done by dciSizeAlign38212.
cfg = dciConfig38212(cfg, struct('nSubchannel',[], 'frequencyResourceLocationBits',[], 'timeGapBits',[]));
fields = {
    'timingOffset', 3
    'carrierIndicator', 3
    'lowestSubchannelIndex', ceil(log2(cfg.nSubchannel))
    'frequencyResourceLocation', cfg.frequencyResourceLocationBits
    'timeGap', cfg.timeGapBits
    'slIndex', 2
    'slSpsConfigurationIndex', 3
    'activationReleaseIndication', 1
    'padding', 0};
end
