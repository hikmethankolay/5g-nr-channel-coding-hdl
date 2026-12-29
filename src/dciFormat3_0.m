function fields = dciFormat3_0(cfg)
%dciFormat3_0 DCI format 3_0 (NR sidelink scheduling), TS 38.212 clause 7.3.1.4.1
%   cfg.nResourcePools      pools in sl-TxPoolScheduling and sl-DiscTxPoolScheduling together
%      .nSubchannel         N_subChannel^SL of the pool
%      .sl_MaxNumPerReserve 2 or 3
%      .interlaceRB         sl-TransmissionStructureForPSCCHandPSSCH is 'interlaceRB' (default false)
%      .nRBset              RB sets in the pool, used with interlaceRB
%      .nPsfchToPucch       entries in sl-PSFCH-ToPUCCH
%      .slCsRnti            the UE monitors format 3_0 with SL-CS-RNTI (default false)
%      .sizeLargestPool     size of format 3_0 for the pool with the most bits (0: this one)
%   Padding to the size of formats 3_1 and 3_2 is done by dciSizeAlign38212.
cfg = dciConfig38212(cfg, struct('nResourcePools',[], 'nSubchannel',[], 'sl_MaxNumPerReserve',[], ...
    'interlaceRB',false, 'nRBset',1, 'nPsfchToPucch',[], 'slCsRnti',false, 'sizeLargestPool',0));
assert(ismember(cfg.sl_MaxNumPerReserve, [2 3]), 'dci:config', 'sl_MaxNumPerReserve must be 2 or 3');
if cfg.sl_MaxNumPerReserve == 2                          % clause 8.3.1.1
    bits = @(N) ceil(log2(N*(N+1)/2));  tra = 5;
else
    bits = @(N) ceil(log2(N*(N+1)*(2*N+1)/6));  tra = 9;
end
fra = bits(cfg.nSubchannel);  rbSet = 0;
if cfg.interlaceRB, fra = fra + bits(cfg.nRBset);  rbSet = ceil(log2(cfg.nRBset)); end
fields = {
    'resourcePoolIndex', ceil(log2(cfg.nResourcePools))
    'timeGap', 3
    'harqProcessNumber', 4
    'newDataIndicator', 1
    'lowestSubchannelIndex', ceil(log2(cfg.nSubchannel))
    'lowestRbSetIndex', rbSet
    'frequencyResourceAssignment', fra
    'timeResourceAssignment', tra
    'psfchToHarqFeedbackTimingIndicator', ceil(log2(cfg.nPsfchToPucch))
    'pucchResourceIndicator', 3
    'configurationIndex', 3*cfg.slCsRnti
    'counterSidelinkAssignmentIndex', 2};
fields = dciPad38212(fields, cfg.sizeLargestPool);
end
