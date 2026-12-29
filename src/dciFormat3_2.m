function fields = dciFormat3_2(cfg)
%dciFormat3_2 DCI format 3_2 (NR sidelink PRS scheduling), TS 38.212 clause 7.3.1.4.3
%   cfg.nResourcePools       dedicated SL PRS pools in sl-PRS-TxPoolScheduling
%      .nSlPrs               N_SL-PRS, resources per slot in sl-PRS-ResourcesDedicatedSL-PRS-RP
%      .sl_MaxNumPerReserve  sl-MaxNumPerReserveDedicatedSL-PRS-RP, 2 or 3
%      .slPrsCsRnti          the UE monitors format 3_2 with SL-PRS-CS-RNTI (default false)
%      .sizeLargestPool      size of format 3_2 for the pool with the most bits (0: this one)
%   Padding to the size of formats 3_0 and 3_1 is done by dciSizeAlign38212.
cfg = dciConfig38212(cfg, struct('nResourcePools',[], 'nSlPrs',[], 'sl_MaxNumPerReserve',[], ...
    'slPrsCsRnti',false, 'sizeLargestPool',0));
assert(ismember(cfg.sl_MaxNumPerReserve, [2 3]), 'dci:config', 'sl_MaxNumPerReserve must be 2 or 3');
three = cfg.sl_MaxNumPerReserve == 3;
fields = {
    'resourcePoolIndex', ceil(log2(cfg.nResourcePools))
    'timeGap', 3
    'firstSlPrsIndicator', ceil(log2(cfg.nSlPrs))
    'timeResourceAssignment', 5 + 4*three                 % clause 8.3.1.2
    'resourceIdIndication', ceil(log2(cfg.nSlPrs^(1+three)))
    'configurationIndex', 3*cfg.slPrsCsRnti
    'activationReleaseIndication', double(cfg.slPrsCsRnti)};
fields = dciPad38212(fields, cfg.sizeLargestPool);
end
