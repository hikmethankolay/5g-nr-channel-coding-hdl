function fields = dciWidthBlocks(name, width, cells, type)
%dciWidthBlocks Per-cell field of formats 0_3 and 1_3
%   width: width for each cell of the cell set, cells: numbers of the cells that get a block
%   type : 'type2' (default) one block name_<cell> per cell, 'type1a' one field as wide as the largest over the set
if nargin < 4, type = 'type2'; end
switch type
    case 'type1a', fields = {name, max(width)};
    case 'type2'
        fields = [arrayfun(@(c) sprintf('%s_%d', name, c), cells(:), 'UniformOutput', false), num2cell(reshape(width(cells), [], 1))];
    otherwise, error('dci:config', 'unknown type %s', type);
end
end
