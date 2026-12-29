function w = dciWidthDlHarq(c)
%dciWidthDlHarq Widths of the HARQ-ACK feedback fields that formats 1_1, 1_2 and 1_3 share
%   c: fields 'dlHarq' of dciWidthDefaults and priorityIndicator. Formats 1_2 and 1_3 have their own parameter
%      pdsch_HARQ_ACK_EnhType3DCI for the one-shot request, format 1_1 looks at the list itself.
dciWidthCheck(c, 'dl_DataToUL_ACK', 0:8, 'pdsch_HARQ_ACK_EnhType3ToAddModList', 0:8);
t = nextpow2(c.dl_DataToUL_ACK);
if ~c.pucch_sSCellDyn, t = t(:,1); end
w.timing = dciWidthPerCodebook(max(t,[],2), c.priorityIndicator);
type3 = c.pdsch_HARQ_ACK_EnhType3ToAddModList > 0;
if isfield(c, 'pdsch_HARQ_ACK_EnhType3DCI'), type3 = c.pdsch_HARQ_ACK_EnhType3DCI; end
w.oneShot = double(c.pdsch_HARQ_ACK_OneShotFeedback || type3);
w.type3 = c.pdsch_HARQ_ACK_EnhType3DCI_Field * nextpow2(c.pdsch_HARQ_ACK_EnhType3ToAddModList);
end
