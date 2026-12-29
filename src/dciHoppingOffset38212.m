function [offset, nHop] = dciHoppingOffset38212(nRB, fdra, width, offsetLists)
%dciHoppingOffset38212 Offset of the second hop from the frequency assignment of DCI format 0_0
%   For resource allocation type 1 with frequencyHoppingFlag = 1 (TS 38.212 clause 7.3.1.1.1, V20.0.0).
%   nRB  : size of the uplink bandwidth part (initial one for TC-RNTI)
%   fdra, width: value and width of frequencyDomainResourceAssignment
%   offsetLists: the 2 or 4 values of frequencyHoppingOffsetLists. [] if not configured, and always for TC-RNTI:
%                Table 8.3-1 of TS 38.213 applies
%   offset: in resource blocks, NaN for the reserved value.  nHop: MSBs used, the other bits hold the RIV
if isempty(offsetLists)
    q = floor(nRB/4);
    if nRB < 50, offsetLists = [floor(nRB/2) q]; else, offsetLists = [floor(nRB/2) q -q NaN]; end
end
nHop = log2(numel(offsetLists));
assert(ismember(nHop, [1 2]), 'dci:config', 'frequencyHoppingOffsetLists must have 2 or 4 values');
offset = offsetLists(floor(fdra/2^(width - nHop)) + 1);
end
