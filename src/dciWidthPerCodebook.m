function w = dciWidthPerCodebook(w, priorityIndicator)
%dciWidthPerCodebook Field width with one or two HARQ-ACK codebooks (TS 38.212 clause 7.3.1)
%   w: width for each codebook. With the priority indicator the smaller one is padded to the larger one;
%   without it the format always belongs to the first codebook.
assert(numel(w) <= 2, 'dci:config', 'at most two HARQ-ACK codebooks');
if priorityIndicator, w = max(w); else, w = w(1); end
end
