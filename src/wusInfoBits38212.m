function K = wusInfoBits38212(nPO, nSubgroup)
%wusInfoBits38212 Size K of the wake-up information in RRC_IDLE/INACTIVE, TS 38.212 clause 7.4
%   nPO: lpwus-PO-NumPerLO.  nSubgroup: lp-SubgroupsNumPerPO
%   (in RRC_CONNECTED, K is the parameter lpwus-NumOfBits itself)
if nSubgroup == 1
    K = max(log2(nPO), 1);                              % the clause has no rounding here
    assert(K == round(K), 'wus:nPO', 'N_PO must be a power of two for one subgroup');
else
    K = nextpow2(nPO*(nSubgroup + 1));
end
assert(K <= 5, 'wus:K', 'K = %d, clause 7.4.1 allows at most 5', K);
end
