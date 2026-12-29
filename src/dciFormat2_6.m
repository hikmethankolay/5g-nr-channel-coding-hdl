function fields = dciFormat2_6(cfg)
%dciFormat2_6 DCI format 2_6 (power saving information), TS 38.212 clause 7.3.1.3.7
%   cfg.nDormancyGroups  per block: number of DormancyGroupIDs in dormancyGroupOutsideActiveTime, 0..5
%      .blockStart       0-based first bit of each block (ps-PositionDCI-2-6), default: no gaps
%      .sizeDCI_2_6      configured size
cfg = dciConfig38212(cfg, struct('nDormancyGroups',[], 'blockStart',NaN, 'sizeDCI_2_6',[]));
assert(all(ismember(cfg.nDormancyGroups, 0:5)), 'dci:config', 'nDormancyGroups must be 0..5');
blocks = arrayfun(@(n) {'wakeUpIndication', 1; 'scellDormancyIndication', n}, cfg.nDormancyGroups, 'UniformOutput', false);
fields = dciPad38212(dciBlocks38212(blocks, cfg.blockStart), cfg.sizeDCI_2_6);
end
