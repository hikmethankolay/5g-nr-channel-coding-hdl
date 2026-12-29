function [fields, cfg] = dciFormat1_3(cfg)
%dciFormat1_3 DCI format 1_3 (scheduling of PDSCH in several cells), TS 38.212 clause 7.3.1.2.4
%   fields: n-by-2 cell {name, width} for packFields38212, ending with the zero padding. A field with one block
%           per cell appears as name_<c>, where c is the position of the cell in cfg.cells.
%   cfg   : struct, also returned with the default values filled in.
%           The parameters shared with the other formats are explained in dciWidthDefaults (groups common,
%           access, dormancy, dlHarq). Names stand for the DCI-1-3 variant where RRC has one.
%     cells              required: cell array with one struct for each cell of scheduledCellListDCI-1-3 in the
%                        scheduled cell set, ascending serving cell index. Its parameters are the groups bwp,
%                        frequency, granularity of dciWidthDefaults and
%         numberOfBitsForRV       required, 0..2
%         harq_ProcessNumberSize  required, 0..5
%         maxScheduledPDSCH       largest number of PDSCH over the entries of the ForMultiPDSCH-DCI-1-3 list
%         vrb_ToPRB_Interleaver, prb_BundlingType ('staticBundling', the default, or 'dynamicBundling')
%         maxNrofCodeWordsScheduledByDCI   1 or 2
%         dmrs                    as in dciWidthDefaults, for the PDSCH
%     nCellSets, scheduledCellComboList, scheduledCells     as in dciFormat0_3
%     tdra_FieldIndexList         number of entries
%     rateMatchList, zp_CSI_RSList, tci_List, srs_RequestList, srs_OffsetList   number of entries, 0 = not configured
%     tci_PresentInDCI, antennaPorts_Type ('type1a' one field for all cells, 'type2' blocks)
%     pdsch_HARQ_ACK_Codebook     {'semiStatic'} or {'dynamic'}, two elements for two codebooks
%     pdsch_HARQ_ACK_EnhType3DCI, minimumSchedulingOffsetK0, dormancyDCI, pdcchMonAdaptDCI
cfg = dciConfig38212(cfg, dciWidthDefaults({'common','access','dormancy','dlHarq'}, struct('cells',[], 'nCellSets',1, ...
    'scheduledCellComboList',0, 'scheduledCells',1, 'tdra_FieldIndexList',1, 'rateMatchList',0, 'zp_CSI_RSList',0, ...
    'pdsch_HARQ_ACK_Codebook','semiStatic', 'pdsch_HARQ_ACK_EnhType3DCI',false, 'antennaPorts_Type','type1a', ...
    'tci_PresentInDCI',false, 'tci_List',0, 'srs_RequestList',0, 'srs_OffsetList',0, ...
    'minimumSchedulingOffsetK0',false, 'dormancyDCI',false, 'pdcchMonAdaptDCI',false)));
dciWidthCheck(cfg, 'nCellSets',1:4, 'srs_RequestList',0:16, 'srs_OffsetList',0:8);
assert(all(ismember(cfg.pdsch_HARQ_ACK_Codebook, {'semiStatic','dynamic'})), 'dci:config', 'unknown HARQ-ACK codebook');
def = dciWidthDefaults({'bwp','frequency','granularity'}, struct('numberOfBitsForRV',[], 'harq_ProcessNumberSize',[], ...
    'maxScheduledPDSCH',1, 'vrb_ToPRB_Interleaver',false, 'prb_BundlingType','staticBundling', ...
    'maxNrofCodeWordsScheduledByDCI',1, 'dmrs',struct));
cells = cellfun(@(x) dciConfig38212(x, def), cfg.cells);
for c = cells(:).'
    dciWidthCheck(c, 'prb_BundlingType',{'staticBundling','dynamicBundling'}, 'numberOfBitsForRV',0:2, 'harq_ProcessNumberSize',0:5, 'maxScheduledPDSCH',1:8, ...
        'maxNrofCodeWordsScheduledByDCI',1:2);
end
fields = dciWidthCells(@(s) layout(cfg, cells(:).', s), numel(cells), cfg.scheduledCellComboList, cfg.scheduledCells);
cfg.cells = cells;
end

function fields = layout(c, cells, s)
% s: cells with a block. The width of a field for all cells is the largest one over the whole cell set
w = dciWidthCommon(c);  h = dciWidthDlHarq(c);
bwp = arrayfun(@dciWidthCommon, cells);
ndi = [cells.maxScheduledPDSCH];  rv = ndi .* [cells.numberOfBitsForRV];  five = repmat(5, 1, numel(cells));
s2 = s([cells(s).maxNrofCodeWordsScheduledByDCI] == 2);
blk = @(name, width) dciWidthBlocks(name, width, s);
fields = [{
    'identifierForDciFormats', 1                       % always 1
    'scheduledCellSetIndicator', nextpow2(c.nCellSets)
    'scheduledCellsIndicator', iscell(c.scheduledCellComboList)*nextpow2(numel(c.scheduledCellComboList))
    'bandwidthPartIndicator', max([bwp.bwp])}
    blk('frequencyDomainResourceAssignment', arrayfun(@dciWidthFrequency, cells)); {
    'timeDomainResourceAssignment', nextpow2(c.tdra_FieldIndexList)
    'vrbToPrbMapping', double(any([cells.vrb_ToPRB_Interleaver]))
    'prbBundlingSizeIndicator', double(any(strcmp({cells.prb_BundlingType}, 'dynamicBundling')))
    'rateMatchingIndicator', nextpow2(c.rateMatchList)
    'zpCsiRsTrigger', nextpow2(c.zp_CSI_RSList)}
    blk('modulationAndCodingScheme', five)
    blk('newDataIndicator', ndi)
    blk('redundancyVersion', rv)
    dciWidthBlocks('modulationAndCodingScheme2', five, s2)
    dciWidthBlocks('newDataIndicator2', ndi, s2)
    dciWidthBlocks('redundancyVersion2', rv, s2)
    blk('harqProcessNumber', [cells.harq_ProcessNumberSize]); {
    'downlinkAssignmentIndex', dciWidthPerCodebook(4*strcmp(cellstr(c.pdsch_HARQ_ACK_Codebook),'dynamic'), c.priorityIndicator)
    'tpcCommandForScheduledPucch', 2
    'pucchResourceIndicator', 3
    'pdschToHarqFeedbackTimingIndicator', h.timing
    'oneShotHarqAckRequest', h.oneShot
    'enhancedType3CodebookIndicator', h.type3
    'harqAckRetransmissionIndicator', double(c.pdsch_HARQ_ACK_Retx)}
    dciWidthBlocks('antennaPorts', arrayfun(@(x) dciWidthAntennaPorts(x.dmrs,'DL'), cells), s, c.antennaPorts_Type); {
    'transmissionConfigurationIndication', c.tci_PresentInDCI*nextpow2(c.tci_List)
    'srsRequest', nextpow2(c.srs_RequestList)
    'srsOffsetIndicator', nextpow2(c.srs_OffsetList)
    'dmrsSequenceInitialization', 1
    'priorityIndicator', double(c.priorityIndicator)
    'channelAccessCPext', w.channelAccess
    'minimumApplicableSchedulingOffsetIndicator', double(c.minimumSchedulingOffsetK0)
    'scellDormancyIndication', w.dormancy*c.dormancyDCI
    'pdcchMonitoringAdaptationIndication', w.pdcchMonitoring*c.pdcchMonAdaptDCI
    'pucchCellIndicator', double(c.pucch_sSCellDyn)
    'measurementGapCancellation', double(c.mg_Cancellation)}];
end
