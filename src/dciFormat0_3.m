function [fields, cfg] = dciFormat0_3(cfg)
%dciFormat0_3 DCI format 0_3 (scheduling of PUSCH in several cells), TS 38.212 clause 7.3.1.1.4
%   fields: n-by-2 cell {name, width} for packFields38212, ending with the zero padding. A field with one block
%           per cell appears as name_<c>, where c is the position of the cell in cfg.cells.
%   cfg   : struct, also returned with the default values filled in.
%           The parameters shared with the other formats are explained in dciWidthDefaults (groups common
%           and dormancy). Names stand for the DCI-0-3 variant where RRC has one.
%     cells              required: cell array with one struct for each cell of scheduledCellListDCI-0-3 in the
%                        scheduled cell set, ascending serving cell index. Its parameters are the groups bwp,
%                        access, frequency, granularity, interlace, uplink of dciWidthDefaults and
%         numberOfBitsForRV       required, 0..2
%         harq_ProcessNumberSize  required, 0..5
%         maxScheduledPUSCH       largest number of PUSCH over the entries of the ForMultiPUSCH-DCI-0-3 list
%         frequencyHopping, p0_PUSCH_SetList, olpc_ParameterSet (1, 2)
%         betaOffsets             for each HARQ-ACK codebook: 0 (semiStatic) or 4
%     nCellSets          number of cell sets scheduled from this cell, 1..4
%     scheduledCellComboList      cell array, one vector of positions in cfg.cells for each entry; 0 = not
%                        configured, then all cells have blocks
%     scheduledCells     entry of that list which this DCI indicates, 1-based
%     tdra_FieldIndexList         number of entries
%     sri_Type, tpmi_Type, antennaPorts_Type   'type1a' (one field for all cells) or 'type2' (blocks)
%     pdsch_HARQ_ACK_Codebook ('semiStatic' or 'dynamic'), twoSubCodebooks    see dciWidthUlDai
%     srs_RequestList, srs_OffsetList          number of entries, 0 = not configured
%     reportTriggerSize (0..6), minimumSchedulingOffsetK0, dormancyDCI, pdcchMonAdaptDCI
cfg = dciConfig38212(cfg, dciWidthDefaults({'common','dormancy'}, struct('cells',[], 'nCellSets',1, ...
    'scheduledCellComboList',0, 'scheduledCells',1, 'tdra_FieldIndexList',1, 'pdsch_HARQ_ACK_Codebook','semiStatic', ...
    'twoSubCodebooks',false, 'sri_Type','type1a', 'tpmi_Type','type1a', 'antennaPorts_Type','type1a', ...
    'srs_RequestList',0, 'srs_OffsetList',0, 'reportTriggerSize',0, 'minimumSchedulingOffsetK0',false, ...
    'dormancyDCI',false, 'pdcchMonAdaptDCI',false)));
dciWidthCheck(cfg, 'nCellSets',1:4, 'srs_RequestList',0:16, 'srs_OffsetList',0:8, 'reportTriggerSize',0:6);
def = dciWidthDefaults({'bwp','access','frequency','granularity','interlace','uplink'}, struct( ...
    'numberOfBitsForRV',[], 'harq_ProcessNumberSize',[], 'maxScheduledPUSCH',1, 'frequencyHopping',false, ...
    'p0_PUSCH_SetList',false, 'olpc_ParameterSet',1, 'betaOffsets',0));
cells = cellfun(@(x) dciConfig38212(x, def), cfg.cells);
for c = cells(:).'
    dciWidthCheck(c, 'numberOfBitsForRV',0:2, 'harq_ProcessNumberSize',0:5, 'maxScheduledPUSCH',1:8, 'betaOffsets',[0 4]);
    assert(isscalar(c.nSRS) && max(c.nrofSRS_Ports) <= 4 && max(c.nrofSRS_Ports) ~= 3, 'dci:config', ...
        'format 0_3 uses the first SRS resource set, with 1, 2 or 4 antenna ports');
end
shared = dciWidthCommon(cfg);
W = arrayfun(@(c) cellWidths(c, cfg.priorityIndicator), cells(:).');
fields = dciWidthCells(@(s) layout(cfg, shared, W, s), numel(W), cfg.scheduledCellComboList, cfg.scheduledCells);
cfg.cells = cells;
end

function w = cellWidths(c, priorityIndicator)
w = dciWidthCommon(c);
w.frequency = dciWidthFrequency(c);
w.hopping = double(c.frequencyHopping);
w.ndi = c.maxScheduledPUSCH;
w.rv = c.maxScheduledPUSCH * c.numberOfBitsForRV;
w.harq = c.harq_ProcessNumberSize;
w.sri = dciWidthSri(c);
w.precoding = dciWidthPrecoding(c, false);
link = {'UL','UL-TP'};
w.antennaPorts = dciWidthAntennaPorts(c.dmrs, link{1 + c.transformPrecoder});
w.ptrs = 2*(c.PTRS_UplinkConfig > 0 && ~c.transformPrecoder && c.maxRank ~= 1);
w.beta = dciWidthPerCodebook(nextpow2(c.betaOffsets), priorityIndicator);
w.dmrsInit = double(~c.transformPrecoder);
w.olpc = dciWidthOlpc(c, w.sri);
end

function fields = layout(c, w, W, s)
% s: cells with a block. The width of a field for all cells is the largest one over the whole cell set
blk = @(name, width) dciWidthBlocks(name, width, s);
sel = @(name, width, type) dciWidthBlocks(name, width, s, type);
dai = dciWidthUlDai(struct('pdsch_HARQ_ACK_Codebook',{cellstr(c.pdsch_HARQ_ACK_Codebook)}, ...
    'twoSubCodebooks',c.twoSubCodebooks, 'UL_TotalDAI_Included',false, 'pdsch_HARQ_ACK_Codebook_Multicast','none', ...
    'fdmed_ReceptionMulticast',false, 'priorityIndicator',c.priorityIndicator));
fields = [{
    'identifierForDciFormats', 1                       % always 0
    'scheduledCellSetIndicator', nextpow2(c.nCellSets)
    'scheduledCellsIndicator', iscell(c.scheduledCellComboList)*nextpow2(numel(c.scheduledCellComboList))
    'bandwidthPartIndicator', max([W.bwp])}
    blk('frequencyDomainResourceAssignment', [W.frequency]); {
    'timeDomainResourceAssignment', nextpow2(c.tdra_FieldIndexList)
    'frequencyHoppingFlag', max([W.hopping])}
    blk('modulationAndCodingScheme', repmat(5, 1, numel(W)))
    blk('newDataIndicator', [W.ndi])
    blk('redundancyVersion', [W.rv])
    blk('harqProcessNumber', [W.harq]); {
    'firstDownlinkAssignmentIndex', dai(1)
    'secondDownlinkAssignmentIndex', dai(2)}
    blk('tpcCommandForScheduledPusch', repmat(2, 1, numel(W)))
    sel('srsResourceIndicator', [W.sri], c.sri_Type)
    sel('precodingInformationAndNumberOfLayers', [W.precoding], c.tpmi_Type)
    sel('antennaPorts', [W.antennaPorts], c.antennaPorts_Type); {
    'srsRequest', nextpow2(c.srs_RequestList)
    'srsOffsetIndicator', nextpow2(c.srs_OffsetList)
    'csiRequest', c.reportTriggerSize}
    blk('ptrsDmrsAssociation', [W.ptrs]); {
    'betaOffsetIndicator', max([W.beta])
    'dmrsSequenceInitialization', max([W.dmrsInit])
    'ulSchIndicator', 1
    'channelAccessCPextCAPC', max([W.channelAccess])
    'openLoopPowerControlParameterSetIndication', max([W.olpc])
    'priorityIndicator', double(c.priorityIndicator)
    'minimumApplicableSchedulingOffsetIndicator', double(c.minimumSchedulingOffsetK0)
    'scellDormancyIndication', w.dormancy*c.dormancyDCI
    'pdcchMonitoringAdaptationIndication', w.pdcchMonitoring*c.pdcchMonAdaptDCI
    'measurementGapCancellation', double(c.mg_Cancellation)}];
end
