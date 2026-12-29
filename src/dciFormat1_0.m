function fields = dciFormat1_0(cfg)
%dciFormat1_0 DCI format 1_0 (PDSCH scheduling), TS 38.212 clause 7.3.1.2.1
%   cfg.nRB                N_RB^DL,BWP: size of CORESET 0, or of the initial DL bandwidth part if there is
%                          no CORESET 0; of the active DL bandwidth part in a UE-specific search space
%      .rnti               'C' (default; also CS-RNTI, MCS-C-RNTI), 'PDCCH-order' (C-RNTI, frequency
%                          assignment all ones), 'P', 'SI', 'RA', 'MsgB' or 'TC'
%      .sharedSpectrumFR1  cell with shared spectrum channel access in frequency range 1
%      .FR2_2              cell in frequency range 2-2
%      .ChannelAccessMode2_r17  provided (FR2-2)
%      .commonSearchSpace  monitored in a common search space (default false)
%   'P':              .trsIndBits  1 + highest indBitID of trs-ResourceSetConfig(-r18), 0 if not configured
%   'RA', 'MsgB':     .responseWindowOver10ms
%   'PDCCH-order':    .EarlyUL_SyncConfig  number C of candidate cells, 0 if not configured
%                     .tag2_Id, .SSB_MTC_AdditionalPCI, .prachAssociationDCI_1_0
%                     .twoCoresetPools  first CORESETs have coresetPoolIndex 0 or none, second have 1
%                     .pathlossOffsetInTciState  pathlossOffset is configured in at least one TCI state
%                     .pathlossOffsetPRACH_DCI_1_0, .rach_Config_Adapt
%                     .sbfd_RACH  sbfd-RACH-SingleConfig or sbfd-RACH-DualConfig is configured
cfg = dciConfig38212(cfg, struct('nRB',[], 'rnti','C', 'sharedSpectrumFR1',false, 'FR2_2',false, ...
    'ChannelAccessMode2_r17',false, 'commonSearchSpace',false, 'trsIndBits',0, 'responseWindowOver10ms',false, ...
    'EarlyUL_SyncConfig',0, 'tag2_Id',false, 'SSB_MTC_AdditionalPCI',false, ...
    'prachAssociationDCI_1_0',false, 'twoCoresetPools',false, 'pathlossOffsetInTciState',false, ...
    'pathlossOffsetPRACH_DCI_1_0',false, 'rach_Config_Adapt',false, 'sbfd_RACH',false));
shared = cfg.sharedSpectrumFR1 || (cfg.FR2_2 && cfg.ChannelAccessMode2_r17);
wide = cfg.sharedSpectrumFR1 || cfg.FR2_2;               % two more reserved bits
css22 = cfg.commonSearchSpace && cfg.FR2_2;
id   = {'identifierForDciFormats', 1};                   % always 1
fdra = {'frequencyDomainResourceAssignment', ceil(log2(cfg.nRB*(cfg.nRB+1)/2))};
pdsch = {'timeDomainResourceAssignment', 4; 'vrbToPrbMapping', 1; 'modulationAndCodingScheme', 5};
switch cfg.rnti
    case {'C','TC'}
        fields = [id; fdra; pdsch; {
            'newDataIndicator', 1
            'redundancyVersion', 2
            'harqProcessNumber', 4
            'downlinkAssignmentIndex', 2
            'tpcCommandForScheduledPucch', 2
            'pucchResourceIndicator', 3
            'pdschToHarqFeedbackTimingIndicator', 3
            'channelAccessCPext', 2*shared
            'reserved', 2*(css22 && ~shared)}];
    case 'PDCCH-order'
        C = cfg.EarlyUL_SyncConfig;
        cell_ = (C > 0)*ceil(log2(C+1));
        assoc = cfg.tag2_Id && (cfg.twoCoresetPools || (cfg.SSB_MTC_AdditionalPCI && ...
            cfg.prachAssociationDCI_1_0 && ~cfg.pathlossOffsetInTciState));
        opt = {
            'cellIndicator', cell_
            'prachAssociationIndicator', double(assoc)
            'prachRetransmissionIndicator', double(C > 0)
            'pathlossOffsetIndicator', double(cfg.pathlossOffsetPRACH_DCI_1_0 && cfg.pathlossOffsetInTciState)
            'prachResourceIndicator', double(cfg.rach_Config_Adapt)
            'rachOccasionIndicator', double(cfg.sbfd_RACH)};
        fields = [id; fdra; {                            % the frequency assignment must be all ones
            'randomAccessPreambleIndex', 6
            'ulSulIndicator', 1
            'ssPbchIndex', 6
            'prachMaskIndex', 4}; opt; {
            'reserved', 10 + 2*(cfg.sharedSpectrumFR1 || css22) - sum([opt{:,2}])}];
    case 'P'
        fields = [{'shortMessagesIndicator', 2; 'shortMessages', 8}; fdra; pdsch; {
            'tbScaling', 2
            'trsAvailabilityIndication', cfg.trsIndBits
            'reserved', 6 + 2*wide - cfg.trsIndBits}];
    case 'SI'
        fields = [fdra; pdsch; {
            'redundancyVersion', 2
            'systemInformationIndicator', 1
            'reserved', 15 + 2*wide}];
    case {'RA','MsgB'}
        sfn = 2*(cfg.responseWindowOver10ms && (strcmp(cfg.rnti,'MsgB') || shared));
        fields = [fdra; pdsch; {
            'tbScaling', 2
            'lsbsOfSfn', sfn
            'reserved', 16 + 2*wide - sfn}];
    otherwise
        error('dci:config', 'unknown rnti %s', cfg.rnti);
end
assert(all([fields{:,2}] >= 0), 'dci:config', 'the optional fields do not fit in the reserved bits');
end
