function [fields, cfg] = dciFormat1_2(cfg)
%dciFormat1_2 DCI format 1_2 (scheduling of PDSCH in one cell, configurable widths), TS 38.212 clause 7.3.1.2.3
%   fields: n-by-2 cell {name, width} for packFields38212, ending with the zero padding
%   cfg   : struct, also returned with the default values filled in.
%           The parameters shared with the other formats are explained in dciWidthDefaults (groups bwp,
%           common, access, srs, frequency, granularity, dlHarq). Names stand for the DCI-1-2 variant where RRC has
%           one. For ul_AccessConfigList that is ul-AccessConfigListDCI-1-2 in frequency range 1 and
%           ul-AccessConfigListDCI-1-1 in range 2-2. Required: resourceAllocation, nRB, numberOfBitsForRV (0..2),
%           harq_ProcessNumberSize (0..5), numberOfBitsForPUCCH_ResourceIndicator (0..3). Further:
%     numberOfBitsForPUCCH_ResourceIndicator   second element for the second cell for PUCCH
%     pucch_sSCellPattern        configured
%     carrierIndicatorSize       0..3
%     nTimeDomainAllocation      entries of the list that applies. Default 16, the default table
%     vrb_ToPRB_Interleaver, prb_BundlingType ('staticBundling', the default, or 'dynamicBundling')
%     rateMatchPatternGroups     number of configured groups, 0..2
%     aperiodicZP_CSI_RS_ResourceSets   number of sets, 0..3
%     downlinkAssignmentIndex    0 (not configured), 1, 2 or 4, for each HARQ-ACK codebook
%     pdsch_HARQ_ACK_EnhType3DCI pdsch-HARQ-ACK-EnhType3DCI-1-2 configured
%     SecondTPCField, antennaPortsFieldPresence, dmrs_SequenceInitialization, tci_SelectionPresentInDCI
%     dmrs                       as in dciWidthDefaults, for the PDSCH
%     tci_Present                0 (not configured) to 3
%     srs_Request                0 (not configured), 1 or 2
cfg = dciConfig38212(cfg, dciWidthDefaults({'bwp','common','access','srs','frequency','granularity','dlHarq'}, struct( ...
    'carrierIndicatorSize',0, 'nTimeDomainAllocation',16, 'vrb_ToPRB_Interleaver',false, ...
    'prb_BundlingType','staticBundling', 'rateMatchPatternGroups',0, 'aperiodicZP_CSI_RS_ResourceSets',0, ...
    'numberOfBitsForRV',[], 'harq_ProcessNumberSize',[], 'downlinkAssignmentIndex',0, 'SecondTPCField',false, ...
    'numberOfBitsForPUCCH_ResourceIndicator',[], 'pucch_sSCellPattern',false, 'pdsch_HARQ_ACK_EnhType3DCI',false, ...
    'antennaPortsFieldPresence',false, 'dmrs',struct, 'tci_Present',0, 'tci_SelectionPresentInDCI',false, ...
    'srs_Request',0, 'dmrs_SequenceInitialization',false)));
dciWidthCheck(cfg, 'prb_BundlingType',{'staticBundling','dynamicBundling'}, 'carrierIndicatorSize',0:3, 'nTimeDomainAllocation',1:16, 'rateMatchPatternGroups',0:2, ...
    'aperiodicZP_CSI_RS_ResourceSets',0:3, 'numberOfBitsForRV',0:2, 'harq_ProcessNumberSize',0:5, ...
    'downlinkAssignmentIndex',[0 1 2 4], 'numberOfBitsForPUCCH_ResourceIndicator',0:3, 'tci_Present',0:3, 'srs_Request',0:2);
w = dciWidthCommon(cfg);  h = dciWidthDlHarq(cfg);
pri = cfg.numberOfBitsForPUCCH_ResourceIndicator;
if cfg.pucch_sSCellPattern || cfg.pucch_sSCellDyn, pri = max(pri); else, pri = pri(1); end
fields = dciPad38212({
    'identifierForDciFormats', 1                       % always 1
    'carrierIndicator', cfg.carrierIndicatorSize
    'bandwidthPartIndicator', w.bwp
    'frequencyDomainResourceAssignment', dciWidthFrequency(cfg)
    'timeDomainResourceAssignment', nextpow2(cfg.nTimeDomainAllocation)
    'vrbToPrbMapping', double(cfg.vrb_ToPRB_Interleaver)
    'prbBundlingSizeIndicator', double(strcmp(cfg.prb_BundlingType,'dynamicBundling'))
    'rateMatchingIndicator', cfg.rateMatchPatternGroups
    'zpCsiRsTrigger', nextpow2(cfg.aperiodicZP_CSI_RS_ResourceSets + 1)
    'modulationAndCodingScheme', 5
    'newDataIndicator', 1
    'redundancyVersion', cfg.numberOfBitsForRV
    'harqProcessNumber', cfg.harq_ProcessNumberSize
    'downlinkAssignmentIndex', dciWidthPerCodebook(cfg.downlinkAssignmentIndex, cfg.priorityIndicator)
    'tpcCommandForScheduledPucch', 2
    'secondTpcCommandForScheduledPucch', 2*cfg.SecondTPCField
    'pucchResourceIndicator', pri
    'pdschToHarqFeedbackTimingIndicator', h.timing
    'oneShotHarqAckRequest', h.oneShot
    'enhancedType3CodebookIndicator', h.type3
    'harqAckRetransmissionIndicator', double(cfg.pdsch_HARQ_ACK_Retx)
    'antennaPorts', dciWidthAntennaPorts(cfg.dmrs, 'DL')*cfg.antennaPortsFieldPresence
    'transmissionConfigurationIndication', cfg.tci_Present
    'tciSelection', 2*cfg.tci_SelectionPresentInDCI
    'srsRequest', cfg.srs_Request + (cfg.srs_Request > 0 && cfg.supplementaryUplink)
    'srsOffsetIndicator', w.srsOffset
    'dmrsSequenceInitialization', double(cfg.dmrs_SequenceInitialization)
    'priorityIndicator', double(cfg.priorityIndicator)
    'pdcchMonitoringAdaptationIndication', w.pdcchMonitoring
    'channelAccessCPext', w.channelAccess
    'pucchCellIndicator', double(cfg.pucch_sSCellDyn)
    'measurementGapCancellation', double(cfg.mg_Cancellation)});
end
