function llr = harqCombine38212(prev, new)
%harqCombine38212 Adds a rate recovered code block to the stored one, bit-exact model of harq_buffer_hdl
%   new : result of rateRecoverLdpc38212(..., []) for this transmission alone
%   prev: stored block, [] for a new transport block
if isempty(prev), llr = new; else, llr = max(min(prev + new, 31), -31); end
end
