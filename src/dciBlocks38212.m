function fields = dciBlocks38212(blocks, start)
%dciBlocks38212 Joins the blocks of a group DCI format (2_3, 2_6, 2_9) into one field list
%   blocks{b}: field list of block b, the block number is appended to its field names
%   start    : 0-based position of the first bit of each block, ascending; NaN: one after the other.
%              Gaps become fields named gap<b>.
fields = cell(0,2);  p = 0;
for b = 1:numel(blocks)
    if ~isnan(start(1))
        assert(numel(start) == numel(blocks) && start(b) >= p, 'dci:blocks', 'blocks overlap or are not in order');
        fields(end+1,:) = {sprintf('gap%d',b), start(b) - p}; %#ok<AGROW>
        p = start(b);
    end
    f = blocks{b};
    f(:,1) = strcat(f(:,1), sprintf('_%d', b));
    fields = [fields; f];  p = p + sum([f{:,2}]); %#ok<AGROW>
end
end
