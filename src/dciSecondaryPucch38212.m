function cfg = dciSecondaryPucch38212(cfg, secondary)
%dciSecondaryPucch38212 Configuration of format 1_1, 1_2 or 1_3 for a cell of the secondary PUCCH group
%   secondary: struct with the values of the ..SecondaryPUCCHgroup parameters under the name of the parameter that
%   they replace. Only the parameters that TS 38.212 clauses 7.3.1.2.2 to 7.3.1.2.4 replace are accepted.
known = {'pdsch_HARQ_ACK_Codebook','pucch_sSCellDyn','pucch_sSCellPattern','pdsch_HARQ_ACK_EnhType3ToAddModList', ...
    'pdsch_HARQ_ACK_EnhType3DCI_Field','pdsch_HARQ_ACK_Retx'};
for n = fieldnames(secondary).'
    assert(ismember(n{1}, known), 'dci:config', '%s has no variant for the secondary PUCCH group', n{1});
    cfg.(n{1}) = secondary.(n{1});
end
end
