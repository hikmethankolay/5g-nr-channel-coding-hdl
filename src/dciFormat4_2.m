function fields = dciFormat4_2(cfg)
%dciFormat4_2 DCI format 4_2 (multicast PDSCH, configurable), TS 38.212 clause 7.3.1.5.3
%   Parameters of pdsch-ConfigMulticast unless noted otherwise:
%   cfg.resourceAllocation      'type0', 'type1' or 'dynamicSwitch'
%      .nRB                     size of the common frequency resource (TS 38.213 clause 18)
%      .nRBG                    from dciRbgCount38214, for type0 and dynamicSwitch
%      .nTimeDomainAllocations  entries in pdsch-TimeDomainAllocationList or the default table (default 16)
%      .vrb_ToPRB_Interleaver   configured (default false)
%      .prb_BundlingType        'none' (default), 'staticBundling' or 'dynamicBundling'
%      .nRateMatchPatternGroups 0, 1 or 2
%      .nZpCsiRs                number of aperiodic ZP CSI-RS resource sets, 0..3
%      .maxNrofCodeWordsScheduledByDCI  1 (default) or 2
%      .dynamicCodebook         pdsch-HARQ-ACK-Codebook = dynamic for multicast (default false)
%      .nDlDataToUL_ACK         entries in the applicable dl-DataToUL-ACK
%      .dmrs                    rows [dmrs-Type, maxLength, dmrs-TypeEnh configured], one for each of
%                               mapping type A and B that is configured (default [1 1 0])
%      .tci_PresentInDCI        in pdcch-ConfigMulticast (default false)
%      .priorityIndicatorDCI_4_2, .harqFeedbackDciEnabler   (default false)
%      .sizeDCI_4_2             configured size, 20..140, the remaining bits are reserved
%   With priorityIndicatorDCI_4_2, dynamicCodebook and nDlDataToUL_ACK may have two entries, one per
%   HARQ-ACK codebook. The wider one sets the width, a smaller value gets zeros in front.
cfg = dciConfig38212(cfg, struct('resourceAllocation',[], 'nRB',[], 'nRBG',NaN, 'nTimeDomainAllocations',16, ...
    'vrb_ToPRB_Interleaver',false, 'prb_BundlingType','none', 'nRateMatchPatternGroups',0, 'nZpCsiRs',0, ...
    'maxNrofCodeWordsScheduledByDCI',1, 'dynamicCodebook',false, 'nDlDataToUL_ACK',[], 'dmrs',[1 1 0], ...
    'tci_PresentInDCI',false, 'priorityIndicatorDCI_4_2',false, 'harqFeedbackDciEnabler',false, 'sizeDCI_4_2',[]));
assert(ismember(cfg.prb_BundlingType, {'none','staticBundling','dynamicBundling'}), 'dci:config', 'unknown prb_BundlingType');
assert(cfg.sizeDCI_4_2 >= 20 && cfg.sizeDCI_4_2 <= 140, 'dci:config', 'sizeDCI_4_2 must be 20..140');
assert(cfg.priorityIndicatorDCI_4_2 || (isscalar(cfg.dynamicCodebook) && isscalar(cfg.nDlDataToUL_ACK)), ...
    'dci:config', 'two codebooks need priorityIndicatorDCI_4_2');
type1 = ceil(log2(cfg.nRB*(cfg.nRB+1)/2));
switch cfg.resourceAllocation
    case 'type0',         fdra = cfg.nRBG;
    case 'type1',         fdra = type1;
    case 'dynamicSwitch', fdra = max(type1, cfg.nRBG) + 1;
    otherwise,            error('dci:config', 'unknown resourceAllocation %s', cfg.resourceAllocation);
end
assert(strcmp(cfg.resourceAllocation,'type1') || ~isnan(cfg.nRBG), 'dci:config', 'nRBG is required');
two = cfg.maxNrofCodeWordsScheduledByDCI == 2;
D = cfg.dmrs;                                            % code points of Tables 7.3.1.2.2-1/2/3/4/7/8/9/10
antenna = max(4 + (D(:,1) == 2) + (D(:,2) == 2).*(1 + D(:,3)) + D(:,3));
fields = {
    'frequencyDomainResourceAssignment', fdra
    'timeDomainResourceAssignment', ceil(log2(cfg.nTimeDomainAllocations))
    'vrbToPrbMapping', double(~strcmp(cfg.resourceAllocation,'type0') && cfg.vrb_ToPRB_Interleaver)
    'prbBundlingSizeIndicator', double(strcmp(cfg.prb_BundlingType,'dynamicBundling'))
    'rateMatchingIndicator', cfg.nRateMatchPatternGroups
    'zpCsiRsTrigger', ceil(log2(cfg.nZpCsiRs + 1))
    'modulationAndCodingScheme1', 5
    'newDataIndicator1', 1
    'redundancyVersion1', 2
    'modulationAndCodingScheme2', 5*two
    'newDataIndicator2', 1*two
    'redundancyVersion2', 2*two
    'harqProcessNumber', 4
    'downlinkAssignmentIndex', 2*any(cfg.dynamicCodebook)
    'pucchResourceIndicator', 3
    'pdschToHarqFeedbackTimingIndicator', max(ceil(log2(cfg.nDlDataToUL_ACK)))
    'antennaPorts', antenna
    'transmissionConfigurationIndication', 3*cfg.tci_PresentInDCI
    'dmrsSequenceInitialization', 1
    'priorityIndicator', double(cfg.priorityIndicatorDCI_4_2)
    'harqAckFeedbackEnabling', double(cfg.harqFeedbackDciEnabler)};
fields = dciPad38212(fields, cfg.sizeDCI_4_2);
end
