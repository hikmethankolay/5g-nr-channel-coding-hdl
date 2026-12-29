function t = dciNoAllocation38212(v, w, c)
%dciNoAllocation38212 True if the frequency assignment has the special value that allocates nothing
%   In formats 0_3 and 1_3 without scheduledCellComboList this means "cell not scheduled", in 1_1 and 1_3 it turns
%   other fields into an SCell dormancy bitmap (TS 38.212 clauses 7.3.1.1.4, 7.3.1.2.2, 7.3.1.2.4).
%   v, w, c: as in dciFrequency38212. Use the received value, before any change for another bandwidth part.
zero = v == 0;  ones_ = v == 2^w - 1;
if w == 0
    t = false;
elseif isfield(c, 'useInterlacePUCCH_PUSCH') && c.useInterlacePUCCH_PUSCH
    t = (zero && c.subcarrierSpacing == 30) || (ones_ && c.subcarrierSpacing == 15);
else
    t = (zero && ~strcmp(c.resourceAllocation,'type1')) || (ones_ && ~strcmp(c.resourceAllocation,'type0'));
end
end
