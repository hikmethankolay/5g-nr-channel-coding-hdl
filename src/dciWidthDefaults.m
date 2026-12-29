function d = dciWidthDefaults(kind, d)
%dciWidthDefaults Default configuration shared by the DCI formats 0_1, 0_2, 0_3, 1_1, 1_2 and 1_3
%   kind: group names from the list below, d: struct with the parameters of the format itself
%   Names are the RRC parameter names with '-' replaced by '_' and without the format suffix: maxRank in
%   dciFormat0_2 is maxRankDCI-0-2. List parameters are given as their number of entries, 0 = not configured.
%   'bwp', per scheduled cell:
%     nBWP_RRC                 number of configured bandwidth parts without the initial one, 0..4
%   'common', every format:
%     priorityIndicator        priorityIndicatorDCI-x-y configured
%     searchSpaceGroupIdList   group indices in use: 0 (not configured), [0 1] or [0 1 2]
%     pdcch_SkippingDurationList  number of durations
%     mg_Cancellation
%   'access', per scheduled cell in format 0_3:
%     sharedSpectrumFR1        cell with shared spectrum channel access in frequency range 1
%     channelAccessMode        'dynamic' or 'semiStatic' (channelAccessMode-r16)
%     FR2_2, ChannelAccessMode2   cell in frequency range 2-2, ChannelAccessMode2-r17 provided
%     ul_AccessConfigList      number of entries of the list that applies to the format
%   'dormancy' (0_1, 0_3, 1_1, 1_3):
%     dormancyGroupWithinActiveTime  number of different DormancyGroupIDs, 0..5
%     dormancyFieldApplicable  false unless on the primary cell, within DRX active time and with at least two
%                              DL bandwidth parts for an SCell. Default true
%   'srs', per scheduled cell:
%     supplementaryUplink      configured in ServingCellConfig
%     availableSlotOffsetList  largest number of entries over the aperiodic SRS resource sets, 0..4
%   'frequency', per scheduled cell:
%     resourceAllocation       'type0', 'type1' or 'dynamicSwitch', required
%     nRB                      size of the active bandwidth part, required
%     nRBG                     N_RBG of TS 38.214 clause 6.1.2.2.1 or 5.1.2.2.1, needed unless 'type1'
%   'granularity' (0_2, 0_3, 1_2, 1_3), per scheduled cell:
%     resourceAllocationType1Granularity  K1 or K2, nStart: N^start_BWP of TS 38.211 clause 4.4.4.4
%   'interlace' (0_1, 0_3), per scheduled cell:
%     useInterlacePUCCH_PUSCH, subcarrierSpacing (15 or 30), nRBset (RB sets in the active UL bandwidth part)
%   'dlHarq' (1_1, 1_2, 1_3), use the secondary PUCCH group variants for a cell of that group:
%     dl_DataToUL_ACK          number of entries. Row = HARQ-ACK codebook, column = cell for PUCCH (second
%                              column only if pucch_sSCellDyn is configured)
%     pucch_sSCellDyn, pdsch_HARQ_ACK_OneShotFeedback, pdsch_HARQ_ACK_Retx, pdsch_HARQ_ACK_EnhType3DCI_Field
%     pdsch_HARQ_ACK_EnhType3ToAddModList   number of entries, 0..8
%   'uplink' (0_1, 0_2 and the cells of 0_3), multiple antenna configuration:
%     txConfig                 'codebook', 'nonCodebook', 'none'
%     nSRS                     N_SRS, one number for each SRS resource set with the usage of txConfig
%     nrofSRS_Ports            largest number of ports in the resources of each set, 1 2 3 4 8
%     maxRank, maxMIMO_Layers  0 = not configured
%     maxLayersUE              layers supported by the UE for non-codebook PUSCH, used without maxMIMO_Layers
%     codebookSubset           'fullyAndPartialAndNonCoherent', 'partialAndNonCoherent' or 'nonCoherent'
%     ul_FullPowerTransmission 'none', 'fullpower', 'fullpowerMode1' or 'fullpowerMode2'
%     CodebookTypeUL           'codebook1'..'codebook4', 8 ports only
%     transformPrecoder        true = enabled by higher layers
%     dmrs                     struct with dmrs_Type (1, 2), maxLength (1, 2) and dmrs_TypeEnh; two elements
%                              if both mapping types A and B are configured. Missing fields: 1, 1, false
%     PTRS_UplinkConfig        maxNrofPorts (1 or 2), 0 = not configured for either mapping type
%   'panels' (0_1, 0_2):
%     multipanelScheme         'none', 'SDM' or 'SFN'
%     maxRankSDM, maxRankSFN, maxMIMO_LayersforSDM, maxMIMO_LayersforSFN, maxNrofPorts_SDM
%     twoCoresetPools          CORESETs with coresetPoolIndex 0 and others with 1
%     sTx_2Panel, coresetPoolIndex   index of the CORESET that carries this DCI
%     dynamicTransformPrecoderFieldPresence
%     monitorOnlySP_CSI_RNTI   the format is not monitored with C-, CS- or MCS-C-RNTI
persistent D
if isempty(D)
    D.common = struct('priorityIndicator',false, 'searchSpaceGroupIdList',0, ...
        'pdcch_SkippingDurationList',0, 'mg_Cancellation',false);
    D.bwp = struct('nBWP_RRC',0);
    D.access = struct('sharedSpectrumFR1',false, 'channelAccessMode','dynamic', 'FR2_2',false, 'ChannelAccessMode2',false, 'ul_AccessConfigList',0);
    D.dormancy = struct('dormancyGroupWithinActiveTime',0, 'dormancyFieldApplicable',true);
    D.srs = struct('supplementaryUplink',false, 'availableSlotOffsetList',0);
    D.frequency = struct('resourceAllocation',[], 'nRB',[], 'nRBG',0);
    D.granularity = struct('resourceAllocationType1Granularity',1, 'nStart',0);
    D.interlace = struct('useInterlacePUCCH_PUSCH',false, 'subcarrierSpacing',30, 'nRBset',1);
    D.dlHarq = struct('dl_DataToUL_ACK',0, 'pucch_sSCellDyn',false, 'pdsch_HARQ_ACK_OneShotFeedback',false, ...
        'pdsch_HARQ_ACK_Retx',false, 'pdsch_HARQ_ACK_EnhType3DCI_Field',false, ...
        'pdsch_HARQ_ACK_EnhType3ToAddModList',0);
    D.uplink = struct('txConfig','none', 'nSRS',1, 'nrofSRS_Ports',1, 'maxRank',0, 'maxMIMO_Layers',0, ...
        'maxLayersUE',1, 'codebookSubset','nonCoherent', 'ul_FullPowerTransmission','none', ...
        'CodebookTypeUL','none', 'transformPrecoder',false, 'dmrs',struct, 'PTRS_UplinkConfig',0);
    D.panels = struct('multipanelScheme','none', 'maxRankSDM',0, 'maxRankSFN',0, 'maxMIMO_LayersforSDM',0, ...
        'maxMIMO_LayersforSFN',0, 'maxNrofPorts_SDM',0, 'twoCoresetPools',false, 'sTx_2Panel',false, ...
        'coresetPoolIndex',0, 'dynamicTransformPrecoderFieldPresence',false, 'monitorOnlySP_CSI_RNTI',false);
end
if nargin < 2, d = struct; end
for k = string(kind)
    for n = fieldnames(D.(k)).', d.(n{1}) = D.(k).(n{1}); end
end
end
