function T = dciTables38212(name)
%dciTables38212 Table read from data/dci_<name>.csv: 'precoding', 'antenna_ports', 'sri' or 'meanings'
%   The files come from tools/extract_dci_tables.py, which also explains their columns.
persistent S
if isempty(S), S = struct; end
if ~isfield(S, name)
    file = fullfile(fileparts(mfilename('fullpath')), '..', 'data', ['dci_' name '.csv']);
    assert(isfile(file), 'dci:data', ['%s is missing. Create it from the 3GPP document with ' ...
        'tools/extract_dci_tables.py, see step 7 of docs/getting-started.md.'], file);
    o = detectImportOptions(file, 'TextType','string', 'Delimiter',',');
    o = setvartype(o, intersect(o.VariableNames, {'ports','sris','meaning'}), 'string');    % also if only one number
    S.(name) = readtable(file, o);
end
T = S.(name);
end
