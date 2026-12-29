function fields = dciCsRnti38212(csFields, cFields)
%dciCsRnti38212 Field list of a DCI with CRC scrambled by CS-RNTI (TS 38.212 clauses 7.3.1.1.2 to 7.3.1.2.3)
%   csFields: list from the configuration that applies with CS-RNTI, cFields: the one for C-RNTI
%   Every field gets zeros in front up to its width with C-RNTI. packFields38212 does that when it is given the wider
%   list, so the result has the widths of cFields. A field that is wider with CS-RNTI is an error.
assert(isequal(csFields(:,1), cFields(:,1)), 'dci:config', 'the lists must be of the same format');
info = ~strcmp(cFields(:,1), 'padding');
bad = csFields(info & [csFields{:,2}].' > [cFields{:,2}].', 1);
assert(isempty(bad), 'dci:config', 'wider with CS-RNTI than with C-RNTI: %s', strjoin(bad, ', '));
fields = cFields;
end
