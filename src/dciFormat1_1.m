function [fields, cfg] = dciFormat1_1(cfg)
%dciFormat1_1 DCI format 1_1 (scheduling of one or multiple PDSCH in one cell), TS 38.212 clause 7.3.1.2.2
%   fields: n-by-2 cell {name, width} for packFields38212, ending with the zero padding
%   cfg   : struct, also returned with the default values filled in.
%           The parameters shared with the other formats are explained in dciWidthDefaults (groups bwp,
%           common, access, dormancy, srs, frequency, dlHarq). Required: resourceAllocation, nRB. Further:
%     cif                        carrier indicator field configured (TS 38.213 clause 10.1)
%     nTimeDomainAllocation      entries of the list that applies. Default 16, the default table
%     maxScheduledPDSCH          largest number of PDSCH over all entries of the ForMultiPDSCH list
%     multiplePDSCH              the entry that this DCI indicates schedules more than one PDSCH
%     vrb_ToPRB_Interleaver, prb_BundlingType ('staticBundling', the default, or 'dynamicBundling')
%     rateMatchPatternGroups     number of configured groups, 0..2
%     aperiodicZP_CSI_RS_ResourceSets   number of sets, 0..3
%     maxNrofCodeWordsScheduledByDCI    1 or 2
%     harq_ProcessNumberSize     4, or 5 if harq-ProcessNumberSizeDCI-1-1(-Ext) is configured
%     pdsch_HARQ_ACK_Codebook    {'semiStatic'}, {'dynamic'} or {'enhancedDynamic'}, two elements for two codebooks
%     nfi_TotalDAI_Included, nServingCells (DL cells in the PUCCH group)
%     jointFeedback              CORESETs with coresetPoolIndex 0 and 1, ackNackFeedbackMode = joint
%     SecondTPCField, tci_PresentInDCI, tci_SelectionPresentInDCI
%     dmrs                       as in dciWidthDefaults, for the PDSCH
%     maxCodeBlockGroupsPerTransportBlock   for each HARQ-ACK codebook, 0 = no code block group transmission
%     codeBlockGroupFlushIndicator          for each HARQ-ACK codebook
%     minimumSchedulingOffsetK0, advReceiver_MU_MIMO, tpc_OfSRS_ClosedLoopIndexInDCI
%     srs_ClosedLoopIndexIndicatorInDCI    together with srs-TwoSeparatePowerControlAdjustmentStates
cfg = dciConfig38212(cfg, dciWidthDefaults({'bwp','common','access','dormancy','srs','frequency','dlHarq'}, struct( ...
    'cif',false, 'nTimeDomainAllocation',16, 'maxScheduledPDSCH',1, 'multiplePDSCH',false, ...
    'vrb_ToPRB_Interleaver',false, 'prb_BundlingType','staticBundling', 'rateMatchPatternGroups',0, ...
    'aperiodicZP_CSI_RS_ResourceSets',0, 'maxNrofCodeWordsScheduledByDCI',1, 'harq_ProcessNumberSize',4, ...
    'pdsch_HARQ_ACK_Codebook','semiStatic', 'nfi_TotalDAI_Included',false, 'nServingCells',1, 'jointFeedback',false, ...
    'SecondTPCField',false, 'dmrs',struct, 'tci_PresentInDCI',false, 'tci_SelectionPresentInDCI',false, ...
    'maxCodeBlockGroupsPerTransportBlock',0, 'codeBlockGroupFlushIndicator',false, 'minimumSchedulingOffsetK0',false, ...
    'advReceiver_MU_MIMO',false, 'tpc_OfSRS_ClosedLoopIndexInDCI',false, 'srs_ClosedLoopIndexIndicatorInDCI',false)));
dciWidthCheck(cfg, 'prb_BundlingType',{'staticBundling','dynamicBundling'}, 'nTimeDomainAllocation',1:64, 'maxScheduledPDSCH',1:8, 'rateMatchPatternGroups',0:2, ...
    'aperiodicZP_CSI_RS_ResourceSets',0:3, 'maxNrofCodeWordsScheduledByDCI',1:2, 'harq_ProcessNumberSize',4:5, ...
    'maxCodeBlockGroupsPerTransportBlock',0:2:8);
assert(~cfg.multiplePDSCH || cfg.maxScheduledPDSCH > 1, 'dci:config', 'multiplePDSCH needs maxScheduledPDSCH > 1');
% The layouts for one and for several PDSCH are padded to the same size
bits = @(f) sum([f{:,2}]);
n = bits(layout(cfg, 1, 2));
if cfg.maxScheduledPDSCH > 1, n = max(n, bits(layout(cfg, cfg.maxScheduledPDSCH, cfg.maxScheduledPDSCH))); end
if cfg.multiplePDSCH
    fields = layout(cfg, cfg.maxScheduledPDSCH, cfg.maxScheduledPDSCH);
else
    fields = layout(cfg, 1, 2);
end
fields = dciPad38212(fields, max(n, 12));
end

function fields = layout(c, ndi, rv)
w = dciWidthCommon(c);  h = dciWidthDlHarq(c);
two = c.maxNrofCodeWordsScheduledByDCI == 2;
codebook = cellstr(c.pdsch_HARQ_ACK_Codebook);
dai = cellfun(@(x) daiWidth(c, x), codebook);
enhanced = double(any(strcmp(codebook, 'enhancedDynamic')));
cbg = c.maxNrofCodeWordsScheduledByDCI * c.maxCodeBlockGroupsPerTransportBlock;
assert(all(cbg <= 8), 'dci:config', 'at most 8 bits of CBG transmission information');
fields = {
    'identifierForDciFormats', 1                       % always 1
    'carrierIndicator', 3*c.cif
    'bandwidthPartIndicator', w.bwp
    'frequencyDomainResourceAssignment', dciWidthFrequency(c)
    'timeDomainResourceAssignment', nextpow2(c.nTimeDomainAllocation)
    'vrbToPrbMapping', double(c.vrb_ToPRB_Interleaver && ~strcmp(c.resourceAllocation,'type0'))
    'prbBundlingSizeIndicator', double(strcmp(c.prb_BundlingType,'dynamicBundling'))
    'rateMatchingIndicator', c.rateMatchPatternGroups
    'zpCsiRsTrigger', nextpow2(c.aperiodicZP_CSI_RS_ResourceSets + 1)
    'modulationAndCodingScheme', 5
    'newDataIndicator', ndi
    'redundancyVersion', rv
    'modulationAndCodingScheme2', 5*two
    'newDataIndicator2', ndi*two
    'redundancyVersion2', rv*two
    'harqProcessNumber', c.harq_ProcessNumberSize
    'downlinkAssignmentIndex', dciWidthPerCodebook(dai, c.priorityIndicator)
    'tpcCommandForScheduledPucch', 2
    'secondTpcCommandForScheduledPucch', 2*c.SecondTPCField
    'pucchResourceIndicator', 3
    'pdschToHarqFeedbackTimingIndicator', h.timing
    'oneShotHarqAckRequest', h.oneShot
    'enhancedType3CodebookIndicator', h.type3
    'pdschGroupIndex', enhanced
    'newFeedbackIndicator', enhanced*(1 + c.nfi_TotalDAI_Included)
    'numberOfRequestedPdschGroups', enhanced
    'harqAckRetransmissionIndicator', double(c.pdsch_HARQ_ACK_Retx)
    'antennaPorts', dciWidthAntennaPorts(c.dmrs, 'DL')
    'transmissionConfigurationIndication', 3*c.tci_PresentInDCI
    'tciSelection', 2*c.tci_SelectionPresentInDCI
    'srsRequest', 2 + c.supplementaryUplink
    'srsOffsetIndicator', w.srsOffset
    'cbgTransmissionInformation', dciWidthPerCodebook(cbg, c.priorityIndicator)
    'cbgFlushingOutInformation', dciWidthPerCodebook(double(c.codeBlockGroupFlushIndicator), c.priorityIndicator)
    'dmrsSequenceInitialization', 1
    'priorityIndicator', double(c.priorityIndicator)
    'channelAccessCPext', w.channelAccess
    'minimumApplicableSchedulingOffsetIndicator', double(c.minimumSchedulingOffsetK0)
    'scellDormancyIndication', w.dormancy
    'pdcchMonitoringAdaptationIndication', w.pdcchMonitoring
    'pucchCellIndicator', double(c.pucch_sSCellDyn)
    'coScheduledUeInformation', 3*c.advReceiver_MU_MIMO
    'tpcCommandForSrs', 2*c.tpc_OfSRS_ClosedLoopIndexInDCI
    'closedLoopIndicatorForSrs', double(c.srs_ClosedLoopIndexIndicatorInDCI)
    'measurementGapCancellation', double(c.mg_Cancellation)};
end
function n = daiWidth(c, codebook)
switch codebook
    case 'semiStatic', n = 0;
    case 'dynamic',    n = 2 + 2*(c.nServingCells > 1 || c.jointFeedback);
    case 'enhancedDynamic'
        if c.nfi_TotalDAI_Included || c.nServingCells > 1
            n = 4 + 2*(c.nfi_TotalDAI_Included && c.nServingCells > 1);
        else
            n = 2*~c.jointFeedback;                    % the clause has no entry for one cell with joint feedback
        end
    otherwise, error('dci:config', 'unknown HARQ-ACK codebook %s', codebook);
end
end
