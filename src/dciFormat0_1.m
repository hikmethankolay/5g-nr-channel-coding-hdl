function [fields, cfg] = dciFormat0_1(cfg)
%dciFormat0_1 DCI format 0_1 (scheduling of one or multiple PUSCH in one cell, CG-DFI), TS 38.212 clause 7.3.1.1.2
%   fields: n-by-2 cell {name, width} for packFields38212, ending with the zero padding
%   cfg   : struct, also returned with the default values filled in.
%           The parameters shared with the other formats are explained in dciWidthDefaults (groups bwp,
%           common, access, dormancy, srs, frequency, interlace, uplink, panels), the HARQ-ACK codebook in
%           dciWidthUlDai. Required: resourceAllocation, nRB. Further:
%     cif                        carrier indicator field configured (TS 38.213 clause 10.1)
%     cg_RetransmissionTimer     configured, shared spectrum, and monitoring with CS-RNTI: DFI flag present
%     indicateCG_DFI             true: field list of a DCI that carries downlink feedback information
%     nrofHARQ_Processes_v1700   configured: feedback for 32 instead of 16 HARQ processes
%     nPUSCH_Carriers            UL carriers with PUSCH, only relevant with supplementaryUplink
%     nTimeDomainAllocation      entries of the list that applies (DCI-0-1, ForMultiPUSCH, or the general
%                                one). Default 16, the default table
%     maxScheduledPUSCH          largest number of PUSCH over all entries of the ForMultiPUSCH list
%     multiplePUSCH              the entry that this DCI indicates schedules more than one PUSCH
%     frequencyHopping, frequencyHoppingDCI, pusch_RepTypeB
%     harq_ProcessNumberSize     4, or 5 if harq-ProcessNumberSizeDCI-0-1(-Ext) is configured
%     SecondTPCField, reportTriggerSize (0..6), p0_PUSCH_SetList, olpc_ParameterSet (1, 2)
%     maxCodeBlockGroupsPerTransportBlock   0 = no code block group transmission
%     betaOffsets                number of offset indexes in the DCI for each HARQ-ACK codebook: 0
%                                (semiStatic) or 4
%     invalidSymbolPatternIndicator, minimumSchedulingOffsetK2
%     sidelinkHarqAck            SL configured grant type 1, or format 3_0 monitored with SL-(CS-)RNTI
cfg = dciConfig38212(cfg, dciWidthDefaults({'bwp','common','access','dormancy','srs','frequency', ...
    'interlace','uplink','panels'}, struct('cif',false, 'cg_RetransmissionTimer',false, 'indicateCG_DFI',false, ...
    'nrofHARQ_Processes_v1700',false, 'nPUSCH_Carriers',2, 'nTimeDomainAllocation',16, 'maxScheduledPUSCH',1, ...
    'multiplePUSCH',false, 'frequencyHopping',false, 'frequencyHoppingDCI',false, 'pusch_RepTypeB',false, ...
    'harq_ProcessNumberSize',4, 'pdsch_HARQ_ACK_Codebook','semiStatic', 'twoSubCodebooks',false, ...
    'UL_TotalDAI_Included',false, 'pdsch_HARQ_ACK_Codebook_Multicast','none', 'fdmed_ReceptionMulticast',false, ...
    'SecondTPCField',false, 'reportTriggerSize',0, 'p0_PUSCH_SetList',false, 'olpc_ParameterSet',1, ...
    'maxCodeBlockGroupsPerTransportBlock',0, 'betaOffsets',0, 'invalidSymbolPatternIndicator',false, ...
    'minimumSchedulingOffsetK2',false, 'sidelinkHarqAck',false)));
dciWidthCheck(cfg, 'nTimeDomainAllocation',1:64, 'maxScheduledPUSCH',1:8, 'harq_ProcessNumberSize',4:5, ...
    'reportTriggerSize',0:6, 'maxCodeBlockGroupsPerTransportBlock',0:2:8, 'betaOffsets',[0 4]);
assert(~cfg.multiplePUSCH || cfg.maxScheduledPUSCH > 1, 'dci:config', 'multiplePUSCH needs maxScheduledPUSCH > 1');

% The layouts for one and for several PUSCH are padded to the same size
n = sizeOf(layout(cfg, false));
if cfg.maxScheduledPUSCH > 1, n = max(n, sizeOf(layout(cfg, true))); end
if cfg.indicateCG_DFI
    assert(dfiFlag(cfg) == 1, 'dci:config', 'CG-DFI needs cg_RetransmissionTimer and shared spectrum');
    fields = dciPad38212({                             % the remaining bits are zero
        'identifierForDciFormats', 1
        'carrierIndicator', 3*cfg.cif
        'dfiFlag', 1
        'harqAckBitmap', 16*(1 + cfg.nrofHARQ_Processes_v1700)
        'tpcCommandForScheduledPusch', 2}, max(n, 12));
else
    fields = dciPad38212(layout(cfg, cfg.multiplePUSCH), max(n, 12));
end
end

function fields = layout(c, multiple)
w = dciWidthCommon(c);  a = dciWidthMimo(c);  dai = dciWidthUlDai(c);
nTB = 1 + (max(c.maxRank, c.maxMIMO_Layers) > 4);
cbg = nTB * c.maxCodeBlockGroupsPerTransportBlock;
assert(cbg <= 8, 'dci:config', 'at most 8 bits of CBG transmission information');
if multiple, ndi = c.maxScheduledPUSCH;  rv = ndi; else, ndi = 1;  rv = 2; end
if c.pusch_RepTypeB, hop = c.frequencyHoppingDCI; else, hop = c.frequencyHopping; end
codebook = cellstr(c.pdsch_HARQ_ACK_Codebook);
fields = {
    'identifierForDciFormats', 1                       % always 0
    'carrierIndicator', 3*c.cif
    'dfiFlag', dfiFlag(c)
    'ulSulIndicator', double(c.supplementaryUplink && c.nPUSCH_Carriers > 1)
    'bandwidthPartIndicator', w.bwp
    'frequencyDomainResourceAssignment', dciWidthFrequency(c)
    'timeDomainResourceAssignment', nextpow2(c.nTimeDomainAllocation)
    'frequencyHoppingFlag', double(hop && ~strcmp(c.resourceAllocation,'type0') && ~c.useInterlacePUCCH_PUSCH)
    'modulationAndCodingScheme', 5
    'newDataIndicator', ndi
    'redundancyVersion', rv
    'modulationAndCodingScheme2', 5*(nTB == 2)
    'newDataIndicator2', double(nTB == 2)
    'redundancyVersion2', 2*(nTB == 2)
    'transformPrecoderIndicator', a.tpIndicator
    'harqProcessNumber', c.harq_ProcessNumberSize
    'firstDownlinkAssignmentIndex', dai(1)
    'secondDownlinkAssignmentIndex', dai(2)
    'thirdDownlinkAssignmentIndex', dai(3)
    'tpcCommandForScheduledPusch', 2
    'secondTpcCommandForScheduledPusch', 2*c.SecondTPCField
    'srsResourceSetIndicator', a.srsSet
    'srsResourceIndicator', a.sri
    'secondSrsResourceIndicator', a.sri2
    'precodingInformationAndNumberOfLayers', a.precoding
    'secondPrecodingInformation', a.precoding2
    'antennaPorts', a.antennaPorts
    'srsRequest', 2 + c.supplementaryUplink
    'srsOffsetIndicator', w.srsOffset
    'csiRequest', c.reportTriggerSize
    'cbgTransmissionInformation', cbg*~multiple
    'ptrsDmrsAssociation', a.ptrs
    'secondPtrsDmrsAssociation', a.ptrs2
    'betaOffsetIndicator', dciWidthPerCodebook(nextpow2(c.betaOffsets), c.priorityIndicator)
    'dmrsSequenceInitialization', a.dmrsInit
    'ulSchIndicator', double(~multiple)
    'channelAccessCPextCAPC', w.channelAccess
    'openLoopPowerControlParameterSetIndication', a.olpc
    'priorityIndicator', double(c.priorityIndicator)
    'invalidSymbolPatternIndicator', double(c.invalidSymbolPatternIndicator)
    'minimumApplicableSchedulingOffsetIndicator', double(c.minimumSchedulingOffsetK2)
    'scellDormancyIndication', w.dormancy
    'sidelinkAssignmentIndex', c.sidelinkHarqAck*(strcmp(codebook{1},'semiStatic') + 2*strcmp(codebook{1},'dynamic'))
    'pdcchMonitoringAdaptationIndication', w.pdcchMonitoring
    'measurementGapCancellation', double(c.mg_Cancellation)};
end
function b = dfiFlag(c)
b = double(c.cg_RetransmissionTimer && (c.sharedSpectrumFR1 || c.FR2_2) && ~c.monitorOnlySP_CSI_RNTI);
end
function n = sizeOf(f)
n = sum([f{:,2}]);
end
