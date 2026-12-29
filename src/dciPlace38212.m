function fields = dciPlace38212(fields, start)
%dciPlace38212 Puts the fields of a group DCI format at the positions given by higher layers
%   start: 0-based first bit of each field (positionInDCI and similar), any order; NaN: one after the other.
%          Gaps become fields named gap<b>, b counts in the order of the positions.
if isnan(start(1)), return, end
assert(numel(start) == size(fields,1), 'dci:blocks', 'one position per field is needed');
[start, k] = sort(start);  fields = fields(k,:);
blocks = arrayfun(@(b) fields(b,:), 1:numel(k), 'UniformOutput', false);
names = fields(:,1);
fields = dciBlocks38212(blocks, start);
own = ~startsWith(fields(:,1), 'gap');
fields(own,1) = names;                                   % without the block number
end
