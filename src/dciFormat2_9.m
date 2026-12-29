function fields = dciFormat2_9(cfg)
%dciFormat2_9 DCI format 2_9 (cell DTX/DRX, NES mode, SSB periodicity), TS 38.212 clause 7.3.1.3.10
%   cfg.rnti        'cellDTRX' or 'adaptSSB_PeriodicityIndication'
%      .blockStart  0-based first bit of each block (positionInDCI-cellDTRX, posInDCI-SSB-PeriodicityIndicationForScell), default: no gaps
%      .sizeDCI_2_9 sizeDCI-2-9, or adaptSSB-SizeDCI-2-9 for the second RNTI; the remaining bits are reserved
%   'cellDTRX', one entry per block:
%      .cellDTX_DRX  cell array with cellDTX-DRX-ConfigType 'dtx', 'drx' or 'dtxdrx', or 'none' if
%                    cellDTX-DRX-L1activation is not configured
%      .nesMode      true if nesEvent is configured and the cell of the block is the primary cell
%   'adaptSSB_PeriodicityIndication', one entry per block:
%      .nSsbBurstPeriodicity  number of periodicities in ssb-BurstPeriodicityList, 0..2
cfg = dciConfig38212(cfg, struct('rnti',[], 'blockStart',NaN, 'sizeDCI_2_9',[], 'cellDTX_DRX',{{'none'}}, ...
    'nesMode',false, 'nSsbBurstPeriodicity',0));
switch cfg.rnti
    case 'cellDTRX'
        N = numel(cfg.cellDTX_DRX);  nes = cfg.nesMode & true(1,N);  blocks = cell(1,N);
        for b = 1:N
            type = find(strcmp(cfg.cellDTX_DRX{b}, {'none','dtx','drx','dtxdrx'}));
            assert(~isempty(type), 'dci:config', 'unknown cellDTX_DRX %s', cfg.cellDTX_DRX{b});
            w = [0 1 1 2];
            blocks{b} = {'cellDtxDrxIndication', w(type); 'nesModeIndication', double(nes(b))};
        end
    case 'adaptSSB_PeriodicityIndication'
        assert(all(ismember(cfg.nSsbBurstPeriodicity, 0:2)), 'dci:config', 'nSsbBurstPeriodicity must be 0..2');
        blocks = arrayfun(@(n) {'ssbPeriodicityIndication', n}, cfg.nSsbBurstPeriodicity, 'UniformOutput', false);
    otherwise
        error('dci:config', 'unknown rnti %s', cfg.rnti);
end
fields = dciPad38212(dciBlocks38212(blocks, cfg.blockStart), cfg.sizeDCI_2_9);
end
