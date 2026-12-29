function c = wusCodepoint38213(iPO, iSubgroup, nPO, nSubgroup)
%wusCodepoint38213 Wake-up information bits that address a device, TS 38.213 clause 10.4C (idle and inactive state)
%   iPO      : paging occasion, 0..nPO-1.  nPO: lpwus-PO-NumPerLO
%   iSubgroup: 0..nSubgroup-1, or nSubgroup for all subgroups of the paging occasion.  nSubgroup: lp-SubgroupsNumPerPO
%   c        : wusInfoBits38212(nPO, nSubgroup) bits, c_0 (most significant) first
if nSubgroup > 1
    assert(iSubgroup >= 0 && iSubgroup <= nSubgroup, 'wus:subgroup', 'iSubgroup must be 0..%d', nSubgroup);
    v = iPO*(nSubgroup + 1) + iSubgroup;
else
    v = iPO;
end
assert(iPO >= 0 && iPO < nPO, 'wus:iPO', 'iPO must be 0..%d', nPO-1);
K = wusInfoBits38212(nPO, nSubgroup);
c = bitget(v, K:-1:1).';
end
