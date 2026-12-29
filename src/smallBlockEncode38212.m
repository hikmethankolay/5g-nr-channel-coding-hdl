function f = smallBlockEncode38212(c, E, Qm)
%smallBlockEncode38212 Small block code and its rate matching, TS 38.212 clauses 5.3.3 and 5.4.3
%   c: K-by-1 bits, K = 1..11 (each column is one message).  E: output length.  Qm: 1, 2, 4, 6 or 8,
%   used only for K <= 2.  f: E-by-1 bits, with the placeholders "x" = -1 and "y" = -2.
K = size(c,1);
assert(K >= 1 && K <= 11, 'smallBlock:K', 'K must be 1..11');
switch K
    case 1                                              % Table 5.3.3.1-1
        d = -ones(Qm, size(c,2));
        d(2:min(Qm,2),:) = -2;
        d(1,:) = c;
    case 2                                              % Table 5.3.3.2-1
        s = [c; mod(sum(c,1),2)];
        if Qm == 1
            d = s;
        else
            d = -ones(3*Qm, size(c,2));
            d([1 2 Qm+1 Qm+2 2*Qm+1 2*Qm+2],:) = s([1 2 3 1 2 3],:);
        end
    otherwise                                           % Table 5.3.3.3-1
        M = readmatrix(fullfile(fileparts(mfilename('fullpath')), '..', 'data', 'small_block_basis.csv'));
        d = mod(M(:,1:K)*c, 2);
end
f = d(mod(0:E-1, size(d,1)) + 1, :);
end
