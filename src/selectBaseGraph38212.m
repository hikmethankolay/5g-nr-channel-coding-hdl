function bgn = selectBaseGraph38212(A, R)
%selectBaseGraph38212 LDPC base graph (1 or 2), TS 38.212 clauses 6.2.2 and 7.2.2
%   A: transport block size without CRC.  R: code rate indicated by the MCS index (0..1)
bgn = 1 + (A <= 292 || (A <= 3824 && R <= 0.67) || R <= 0.25);
end
