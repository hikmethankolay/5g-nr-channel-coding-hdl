function fields = dciWidthCells(build, nCells, combos, entry)
%dciWidthCells Field list of format 0_3 or 1_3 for one entry of the scheduled cell combinations
%   build : function that returns the field list for a vector of scheduled cell numbers
%   combos: scheduledCellComboListDCI-0-3/1-3 as a cell array of cell number vectors, 0 = not configured
%   entry : the entry that this DCI indicates. All entries are padded to the size of the largest one.
if ~iscell(combos)
    fields = dciPad38212(build(1:nCells));
    return
end
assert(numel(combos) <= 16 && all(cellfun(@(s) issorted(s,'strictascend') && all(ismember(s,1:nCells)), combos)), ...
    'dci:config', 'a combination is an ascending vector of cell numbers, at most 16 combinations');
bits = @(f) sum([f{:,2}]);
fields = dciPad38212(build(combos{entry}), max(cellfun(@(s) bits(build(s)), combos)));
end
