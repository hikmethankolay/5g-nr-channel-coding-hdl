function fields = dciFormat2_3(cfg)
%dciFormat2_3 DCI format 2_3 (TPC commands for SRS), TS 38.212 clause 7.3.1.3.4
%   cfg.srs_TPC_PDCCH_Group  'typeA' or 'typeB'
%      .srsRequest     per block: value of fieldTypeFormat2-3, 1: the field is present (TS 38.213 clause 11.4)
%      .nTpc           typeA, per block: N, number of TPC commands
%      .nClosedLoop    per block: number of closed loop indicators, that is carriers with
%                      srs-TwoSeparatePowerControlAdjustmentStates (typeB: 0 or 1); default 0
%      .blockStart     0-based first bit of each block (startingBitOfFormat2-3), default: no gaps
%      .sizeFormat1_0  payload size of format 1_0 in the common search space, the result is padded to it
cfg = dciConfig38212(cfg, struct('srs_TPC_PDCCH_Group',[], 'srsRequest',[], 'nTpc',NaN, 'nClosedLoop',0, ...
    'blockStart',NaN, 'sizeFormat1_0',[]));
B = numel(cfg.srsRequest);  typeA = strcmp(cfg.srs_TPC_PDCCH_Group, 'typeA');
nCl = cfg.nClosedLoop .* ones(1,B);
if typeA
    assert(~any(isnan(cfg.nTpc)), 'dci:config', 'nTpc is required for typeA');
    nTpc = cfg.nTpc .* ones(1,B);
else
    assert(strcmp(cfg.srs_TPC_PDCCH_Group,'typeB') && all(nCl <= 1), 'dci:config', 'typeA, or typeB with nClosedLoop 0 or 1');
    nTpc = ones(1,B);
end
blocks = cell(1,B);
for b = 1:B
    blocks{b} = [{'srsRequest', 2*cfg.srsRequest(b)}
        compose('tpcCommand%d', (1:nTpc(b)).'), repmat({2}, nTpc(b), 1)
        compose('closedLoopIndicator%d', (1:nCl(b)).'), repmat({1}, nCl(b), 1)];
end
fields = dciPad38212(dciBlocks38212(blocks, cfg.blockStart), cfg.sizeFormat1_0);
end
