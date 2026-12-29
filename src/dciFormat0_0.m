function fields = dciFormat0_0(cfg)
%dciFormat0_0 DCI format 0_0 (PUSCH scheduling), TS 38.212 clause 7.3.1.1.1
%   cfg.nRB                    N_RB^UL,BWP: initial UL bandwidth part for a common search space and TC-RNTI,
%                              active UL bandwidth part for a UE-specific one (clause 7.3.1.0)
%      .rnti                   'C' (default; also CS-RNTI, MCS-C-RNTI) or 'TC'
%      .commonSearchSpace      monitored in a common search space (default false)
%      .useInterlacePUCCH_PUSCH  configured in BWP-UplinkCommon or -Dedicated (TC-RNTI: -Common)
%      .scs                    15 or 30 kHz, used with interlaces
%      .nRBset                 RB sets in the bandwidth part (TS 38.214 clause 7: intra-cell guard bands inside it + 1), used with interlaces
%      .sharedSpectrumFR1, .FR2_2, .ChannelAccessMode2_r17   see dciFormat1_0
%      .supplementaryUplink    the cell has two uplinks
%      .sizeFormat1_0          bits of DCI format 1_0 before padding, needed with supplementaryUplink
%   With frequencyHoppingFlag = 1 the MSBs of the frequency assignment hold the offset of the second hop,
%   see dciHoppingOffset38212. The width does not change.
%   The field 'padding' has width 0 here, dciSizeAlign38212 sets it.
cfg = dciConfig38212(cfg, struct('nRB',[], 'rnti','C', 'commonSearchSpace',false, ...
    'useInterlacePUCCH_PUSCH',false, 'scs',15, 'nRBset',1, 'sharedSpectrumFR1',false, 'FR2_2',false, ...
    'ChannelAccessMode2_r17',false, 'supplementaryUplink',false, 'sizeFormat1_0',NaN));
assert(ismember(cfg.rnti, {'C','TC'}), 'dci:config', 'rnti must be C or TC');
if cfg.useInterlacePUCCH_PUSCH
    assert(ismember(cfg.scs, [15 30]), 'dci:config', 'interlaces need scs 15 or 30');
    fdra = 5 + (cfg.scs == 15);
    if strcmp(cfg.rnti,'C') && ~cfg.commonSearchSpace
        fdra = fdra + ceil(log2(cfg.nRBset*(cfg.nRBset+1)/2));
    end
else
    fdra = ceil(log2(cfg.nRB*(cfg.nRB+1)/2));
end
fields = {
    'identifierForDciFormats', 1                         % always 0
    'frequencyDomainResourceAssignment', fdra
    'timeDomainResourceAssignment', 4
    'frequencyHoppingFlag', 1
    'modulationAndCodingScheme', 5
    'newDataIndicator', 1
    'redundancyVersion', 2
    'harqProcessNumber', 4
    'tpcCommandForScheduledPusch', 2
    'channelAccessCPext', 2*(cfg.sharedSpectrumFR1 || (cfg.FR2_2 && cfg.ChannelAccessMode2_r17))
    'padding', 0
    'ulSulIndicator', 0};
if cfg.supplementaryUplink
    assert(~isnan(cfg.sizeFormat1_0), 'dci:config', 'sizeFormat1_0 is required with supplementaryUplink');
    fields{end,2} = double(cfg.sizeFormat1_0 > sum([fields{:,2}]));
end
end
