function w = dciWidthCommon(c)
%dciWidthCommon Widths of the DCI fields whose rule is the same in formats 0_1 to 1_3 (TS 38.212 clause 7.3.1)
%   c: configuration with fields of dciWidthDefaults. Only the widths that c has the parameters for are set.
if isfield(c, 'nBWP_RRC')
    dciWidthCheck(c, 'nBWP_RRC', 0:4);
    w.bwp = nextpow2(c.nBWP_RRC + (c.nBWP_RRC <= 3));
end
if isfield(c, 'searchSpaceGroupIdList')                % PDCCH monitoring adaptation indication
    groups = c.searchSpaceGroupIdList;  skips = c.pdcch_SkippingDurationList;
    assert(isequal(groups,0) || isequal(groups,[0 1]) || isequal(groups,[0 1 2]), 'dci:config', ...
        'searchSpaceGroupIdList must be 0, [0 1] or [0 1 2]');
    if skips > 0 && numel(groups) > 1
        w.pdcchMonitoring = 2;
    else
        w.pdcchMonitoring = min(skips, 2) + numel(groups) - 1;
    end
end
if isfield(c, 'ul_AccessConfigList')                   % channel access
    dciWidthCheck(c, 'channelAccessMode', {'dynamic','semiStatic'}, 'ul_AccessConfigList', 0:64);
    if c.sharedSpectrumFR1 && strcmp(c.channelAccessMode, 'semiStatic')
        w.channelAccess = 2;                           % Table 7.3.1.1.1-4A has 4 entries
    else
        w.channelAccess = (c.sharedSpectrumFR1 || (c.FR2_2 && c.ChannelAccessMode2)) * nextpow2(c.ul_AccessConfigList);
    end
end
if isfield(c, 'dormancyGroupWithinActiveTime')
    dciWidthCheck(c, 'dormancyGroupWithinActiveTime', 0:5);
    w.dormancy = c.dormancyGroupWithinActiveTime * c.dormancyFieldApplicable;
end
if isfield(c, 'availableSlotOffsetList')
    dciWidthCheck(c, 'availableSlotOffsetList', 0:4);
    w.srsOffset = nextpow2(c.availableSlotOffsetList);
end
end
