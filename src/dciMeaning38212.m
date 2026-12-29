function s = dciMeaning38212(table, value, group)
%dciMeaning38212 Text of a table of TS 38.212 clause 7.3.1 for a field value, from data/dci_meanings.csv
%   table: number after "Table 7.3.", such as '1.1.2-36'
%   group: position of the value column if the table has several lists side by side, default 1
%   Columns of the table are joined by ' | '. A value outside the table gives 'reserved'.
if nargin < 3, group = 1; end
T = dciTables38212('meanings');
T = T(T.table == "7.3." + table & T.group == group, :);
assert(~isempty(T), 'dci:table', 'no table 7.3.%s with list %d', table, group);
k = find(T.value == value, 1);
if ~isempty(k)
    s = char(T.meaning(k));
elseif ismember(table, {'1.1.4-3','1.2.4-2'})          % printed with an open end: "The (i+1)th entry in .."
    s = regexprep(char(T.meaning(end)), '\d+rd', sprintf('%dth', value+1));
else
    s = 'reserved';
end
end
