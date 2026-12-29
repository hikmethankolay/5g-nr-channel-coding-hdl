function name = dciScellBwp38212(format, activated, activeIsDormant, firstActiveIsDormant, hasWithinActiveTime)
%dciScellBwp38212 Bandwidth part of an SCell that determines the DCI size (TS 38.212 clauses 7.3.1.1.2 to 7.3.1.2.4)
%   format               '0_1' .. '1_3'
%   activated            the SCell is activated.  activeIsDormant: its active DL bandwidth part is the dormant one
%   firstActiveIsDormant firstActiveDownlinkBWP-Id = dormantBWP-Id
%   hasWithinActiveTime  firstWithinActiveTimeBWP-Id is provided
%   name: RRC parameter that holds the BWP-Id, or 'active'
if activated && ~activeIsDormant
    name = 'active';
elseif ~activated && strcmp(format, '0_3')
    name = 'firstActiveUplinkBWP-Id';                  % format 0_3 depends on an uplink bandwidth part
elseif ~activated && ~firstActiveIsDormant
    name = 'firstActiveDownlinkBWP-Id';
elseif hasWithinActiveTime
    name = 'firstWithinActiveTimeBWP-Id';
else
    name = 'firstOutsideActiveTimeBWP-Id';
end
end
