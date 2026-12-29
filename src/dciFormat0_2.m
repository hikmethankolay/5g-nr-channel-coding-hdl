function [fields, cfg] = dciFormat0_2(cfg)
%dciFormat0_2 DCI format 0_2 (scheduling of PUSCH in one cell, configurable widths), TS 38.212 clause 7.3.1.1.3
%   fields: n-by-2 cell {name, width} for packFields38212, ending with the zero padding
%   cfg   : struct, also returned with the default values filled in.
%           The parameters shared with the other formats are explained in dciWidthDefaults (groups bwp,
%           common, access, srs, frequency, granularity, uplink, panels), the HARQ-ACK codebook in dciWidthUlDai.
%           Names stand for the DCI-0-2 variant where RRC has one. For ul_AccessConfigList that is
%           ul-AccessConfigListDCI-0-2 in frequency range 1 and ul-AccessConfigListDCI-0-1 in range 2-2.
%           Required: resourceAllocation, nRB, numberOfBitsForRV (0..2), harq_ProcessNumberSize (0..5). Further:
%     carrierIndicatorSize       0..3
%     nPUSCH_Carriers            UL carriers with PUSCH, only relevant with supplementaryUplink
%     nTimeDomainAllocation      entries of the list that applies. Default 16, the default table
%     frequencyHopping           frequencyHoppingDCI-0-2 configured
%     downlinkAssignmentIndex, antennaPortsFieldPresence, dmrs_SequenceInitialization
%                                the optional fields are configured
%     SecondTPCField, reportTriggerSize (0..6), p0_PUSCH_SetList, olpc_ParameterSet (1, 2)
%     srs_Request                0 (not configured), 1 or 2
%     betaOffsets                number of offset indexes in the DCI for each HARQ-ACK codebook: 0
%                                (semiStatic), 2 or 4
%     invalidSymbolPatternIndicator
cfg = dciConfig38212(cfg, dciWidthDefaults({'bwp','common','access','srs','frequency','granularity','uplink', ...
    'panels'}, struct('carrierIndicatorSize',0, 'nPUSCH_Carriers',2, 'nTimeDomainAllocation',16, ...
    'frequencyHopping',false, 'numberOfBitsForRV',[], 'harq_ProcessNumberSize',[], ...
    'downlinkAssignmentIndex',false, 'pdsch_HARQ_ACK_Codebook','semiStatic', 'twoSubCodebooks',false, ...
    'UL_TotalDAI_Included',false, 'pdsch_HARQ_ACK_Codebook_Multicast','none', 'fdmed_ReceptionMulticast',false, ...
    'SecondTPCField',false, 'antennaPortsFieldPresence',false, 'srs_Request',0, 'reportTriggerSize',0, ...
    'betaOffsets',0, 'dmrs_SequenceInitialization',false, 'p0_PUSCH_SetList',false, 'olpc_ParameterSet',1, ...
    'invalidSymbolPatternIndicator',false)));
dciWidthCheck(cfg, 'carrierIndicatorSize',0:3, 'nTimeDomainAllocation',1:64, 'numberOfBitsForRV',0:2, ...
    'harq_ProcessNumberSize',0:5, 'srs_Request',0:2, 'reportTriggerSize',0:6, 'betaOffsets',[0 2 4], ...
    'maxRank',0:4, 'maxMIMO_Layers',0:4);
assert(~cfg.downlinkAssignmentIndex || ~any(strcmp(cfg.pdsch_HARQ_ACK_Codebook,'enhancedDynamic')), 'dci:config', ...
    'the clause defines no downlink assignment index for the enhanced dynamic codebook in format 0_2');
w = dciWidthCommon(cfg);  a = dciWidthMimo(cfg);  dai = dciWidthUlDai(cfg) * cfg.downlinkAssignmentIndex;
fields = dciPad38212({
    'identifierForDciFormats', 1                       % always 0
    'carrierIndicator', cfg.carrierIndicatorSize
    'ulSulIndicator', double(cfg.supplementaryUplink && cfg.nPUSCH_Carriers > 1)
    'bandwidthPartIndicator', w.bwp
    'frequencyDomainResourceAssignment', dciWidthFrequency(cfg)
    'timeDomainResourceAssignment', nextpow2(cfg.nTimeDomainAllocation)
    'frequencyHoppingFlag', double(cfg.frequencyHopping)
    'modulationAndCodingScheme', 5
    'newDataIndicator', 1
    'redundancyVersion', cfg.numberOfBitsForRV
    'transformPrecoderIndicator', a.tpIndicator
    'harqProcessNumber', cfg.harq_ProcessNumberSize
    'firstDownlinkAssignmentIndex', dai(1)
    'secondDownlinkAssignmentIndex', dai(2)
    'thirdDownlinkAssignmentIndex', dai(3)
    'tpcCommandForScheduledPusch', 2
    'secondTpcCommandForScheduledPusch', 2*cfg.SecondTPCField
    'srsResourceSetIndicator', a.srsSet
    'srsResourceIndicator', a.sri
    'secondSrsResourceIndicator', a.sri2
    'precodingInformationAndNumberOfLayers', a.precoding
    'secondPrecodingInformation', a.precoding2
    'antennaPorts', a.antennaPorts*cfg.antennaPortsFieldPresence
    'srsRequest', cfg.srs_Request + (cfg.srs_Request > 0 && cfg.supplementaryUplink)
    'srsOffsetIndicator', w.srsOffset
    'csiRequest', cfg.reportTriggerSize
    'ptrsDmrsAssociation', a.ptrs
    'secondPtrsDmrsAssociation', a.ptrs2
    'betaOffsetIndicator', dciWidthPerCodebook(nextpow2(cfg.betaOffsets), cfg.priorityIndicator)
    'dmrsSequenceInitialization', a.dmrsInit*cfg.dmrs_SequenceInitialization
    'ulSchIndicator', 1
    'channelAccessCPextCAPC', w.channelAccess
    'openLoopPowerControlParameterSetIndication', a.olpc
    'priorityIndicator', double(cfg.priorityIndicator)
    'invalidSymbolPatternIndicator', double(cfg.invalidSymbolPatternIndicator)
    'pdcchMonitoringAdaptationIndication', w.pdcchMonitoring
    'measurementGapCancellation', double(cfg.mg_Cancellation)});
end
