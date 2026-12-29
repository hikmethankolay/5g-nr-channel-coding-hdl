function w = dciWidthUlDai(c)
%dciWidthUlDai Widths of the 1st, 2nd and 3rd downlink assignment index of formats 0_1, 0_2 and 0_3
%   c.pdsch_HARQ_ACK_Codebook            {'semiStatic'}, {'dynamic'} or {'enhancedDynamic'}, two elements for
%                                        two codebooks (pdsch-HARQ-ACK-CodebookList)
%    .twoSubCodebooks                    dynamic codebook with two sub-codebooks (TS 38.213 clause 9.1.3)
%    .UL_TotalDAI_Included               enhanced dynamic codebook only
%    .pdsch_HARQ_ACK_Codebook_Multicast  as the first one, or {'none'}
%    .fdmed_ReceptionMulticast
%    .priorityIndicator
uni = cellstr(c.pdsch_HARQ_ACK_Codebook);  multi = cellstr(c.pdsch_HARQ_ACK_Codebook_Multicast);
assert(all(ismember(uni, {'semiStatic','dynamic','enhancedDynamic'})) && ...
    all(ismember(multi, {'none','semiStatic','dynamic'})), 'dci:config', 'unknown HARQ-ACK codebook');
dyn = 2*strcmp(uni,'dynamic') + (2 + 2*c.UL_TotalDAI_Included)*strcmp(uni,'enhancedDynamic');
w = [dciWidthPerCodebook(max(dyn, 1), c.priorityIndicator), ...
     dciWidthPerCodebook(dyn*c.twoSubCodebooks, c.priorityIndicator), ...
     dciWidthPerCodebook(2*strcmp(multi,'dynamic') + c.fdmed_ReceptionMulticast*strcmp(multi,'semiStatic'), ...
        c.priorityIndicator)];
end
