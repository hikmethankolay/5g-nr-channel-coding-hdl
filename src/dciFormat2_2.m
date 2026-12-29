function fields = dciFormat2_2(cfg)
%dciFormat2_2 DCI format 2_2 (TPC commands for PUCCH and PUSCH), TS 38.212 clause 7.3.1.3.3
%   cfg.N              number of blocks
%      .twoPC_AdjustmentStates  twoPUSCH-PC-AdjustmentStates (TPC-PUSCH-RNTI) or
%                      twoPUCCH-PC-AdjustmentStates (TPC-PUCCH-RNTI) is configured (default false)
%      .sizeFormat1_0  payload size of format 1_0 in the common search space, the result is padded to it
cfg = dciConfig38212(cfg, struct('N',[], 'twoPC_AdjustmentStates',false, 'sizeFormat1_0',[]));
block = {'closedLoopIndicator', double(cfg.twoPC_AdjustmentStates); 'tpcCommand', 2};
fields = dciPad38212(dciBlocks38212(repmat({block}, 1, cfg.N), NaN), cfg.sizeFormat1_0);
end
