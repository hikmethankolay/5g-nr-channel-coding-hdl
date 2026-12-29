function [w, table, column] = dciWidthPrecoding(c, second, enabled)
%dciWidthPrecoding Width of the (second) precoding information field, with the table that defines it
%   c      : fields 'uplink' of dciWidthDefaults, with 'panels' for formats 0_1 and 0_2
%   second : true for the field 'Second Precoding information'
%   enabled: transform precoder enabled. Without this argument: as configured, or the larger of both
%            cases if the DCI has the transform precoder indicator
%   table, column: position in data/dci_precoding.csv, '' for a field of 0 bits
if nargin < 3
    enabled = c.transformPrecoder;
    if isfield(c, 'dynamicTransformPrecoderFieldPresence') && c.dynamicTransformPrecoderFieldPresence && ...
            ~c.monitorOnlySP_CSI_RNTI
        w = max(dciWidthPrecoding(c, second, true), dciWidthPrecoding(c, second, false));
        return
    end
end
w = 0;  table = '';  column = 0;
scheme = 'none';  two = false;
if isfield(c, 'multipanelScheme')
    scheme = c.multipanelScheme;  two = numel(c.nSRS) == 2 && ~c.twoCoresetPools;
end
ports = max(c.nrofSRS_Ports);
if second, ports = c.nrofSRS_Ports(end); end
if ~strcmp(c.txConfig,'codebook') || ports == 1 || (second && ~two), return, end

rank = c.maxRank;
dciWidthCheck(c, 'ul_FullPowerTransmission', {'none','fullpower','fullpowerMode1','fullpowerMode2'});
switch scheme
    case 'SDM', if second, rank = c.maxRankSDM; else, rank = max(rank, c.maxRankSDM); end
    case 'SFN', if second, rank = c.maxRankSFN; else, rank = max(rank, c.maxRankSFN); end
end
if ports == 3, rank = c.maxRank; end
assert(rank >= 1 && rank <= ports, 'dci:config', 'rank %d is not possible with %d ports', rank, ports);
if enabled, rank = 1; end
mode1 = strcmp(c.ul_FullPowerTransmission, 'fullpowerMode1');
sameLayers = second && ~strcmp(scheme,'SDM');          % number of layers known from the first field

if ports == 8
    assert(~second, 'dci:config', 'the clause has no second precoding table for 8 antenna ports');
    [table, W] = eightPorts(c.CodebookTypeUL, rank, mode1);
    column = rank;
    if rank > 4, column = rank - 4; end
    if ismember(table, {'5B','5C','5H','5N'}), column = 1; end  % 5B, 5C: columns for ng1n4n1 and ng1n2n2
    if strcmp(table,'5D'), column = rank - 3; end
    if ismember(table, {'5G','5M'}), column = rank - 1; end
    w = W(column);
else
    % Widths for codebookSubset fully-, partial-, non-coherent. NaN: the table has no such column
    n = NaN;
    if ports == 2
        T = {'5',[3 n 1], '5A',[n n 2]; '4',[4 n 2], '4A',[n n 2]; '4B',[3 n 1], '4C',[n n 2]};
        row = 1 + (rank > 1)*(1 + sameLayers);
    elseif ports == 4
        T = {'3',[5 4 2], '3A',[n 4 3]; '2',[6 5 4], '2A',[n 5 4]; '2C',[5 4 3], '2D',[n 4 3]
             '2',[6 5 4], '2B',[n 6 4]; '2C',[5 4 3], '2E',[n 4 3]};
        row = 1 + (rank > 1)*(1 + sameLayers + 2*(rank > 2));
    elseif ports == 3
        assert(ismember(c.ul_FullPowerTransmission, {'none','fullpower'}), 'dci:config', ...
            '3 antenna ports have no table for %s', c.ul_FullPowerTransmission);
        T = {'5U',[n n 2]; '5T',[n n 3]; '5V',[n n 2]};
        row = 1 + (rank > 1)*(1 + second);
    else
        error('dci:config', 'nrofSRS_Ports must be 1, 2, 3, 4 or 8');
    end
    k = find(strcmp(c.codebookSubset, {'fullyAndPartialAndNonCoherent','partialAndNonCoherent','nonCoherent'}));
    assert(~isempty(k), 'dci:config', 'unknown codebookSubset %s', c.codebookSubset);
    table = T{row, 1 + 2*mode1};  W = T{row, 2 + 2*mode1};
    w = W(k);  column = nnz(~isnan(W(1:k)));
    assert(~isnan(w), 'dci:config', 'Table 7.3.1.1.2-%s has no column for %s', table, c.codebookSubset);
end
end
function [table, W] = eightPorts(type, rank, mode1)
% One width per printed column. Codebook 1 does not depend on ul-FullPowerTransmission
high = rank > 4;
switch type
    case 'codebook1'
        if rank <= 3,     table = '5E';  W = [4 6 7];
        elseif rank <= 6, table = '5D';  W = [7 7 7];
        elseif rank == 7, table = '5C';  W = 7;
        else,             table = '5B';  W = 7;
        end
    case 'codebook2'
        T = {'5J',[5 9 10 10], '5I',[10 10 10 10]; '5O',[6 9 10 10], '5R',[10 10 10 10]};
        table = T{1+mode1, 1+2*high};  W = T{1+mode1, 2+2*high};
    case 'codebook3'
        T = {'5L',[4 7 9 10], '5K',[10 10 10 10]; '5P',[5 7 9 10], '5S',[10 10 10 10]};
        table = T{1+mode1, 1+2*high};  W = T{1+mode1, 2+2*high};
    case 'codebook4'
        T = {'5H',3, '5G',[6 7 8], '5F',[8 8 8 8]; '5N',4, '5M',[6 7 8], '5Q',[8 8 9 9]};
        k = 1 + (rank > 1) + high;
        table = T{1+mode1, 2*k-1};  W = T{1+mode1, 2*k};
    otherwise, error('dci:config', '8 antenna ports need CodebookTypeUL codebook1 to codebook4');
end
end
