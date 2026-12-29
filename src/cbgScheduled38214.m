function sched = cbgScheduled38214(cbgti, C)
%cbgScheduled38214 Code blocks that the CBG transmission information schedules
%   cbgti: the bits of one transport block, first bit first. Its length is maxCodeBlockGroupsPerTransportBlock.
%          With two transport blocks the first half of the DCI field belongs to transport block 1.
%   C    : number of code blocks
%   sched: C-by-1 logical, for ldpcRateMatchLengths
%   Grouping of TS 38.214 clauses 5.1.7.1 and 6.1.5.1 (V20.0.0), group 0 in the first bit. Bits beyond the number of code block groups are ignored.
M = min(numel(cbgti), C);
size_ = floor(C/M) + ((1:M) <= mod(C,M));              % the first mod(C,M) groups have one code block more
sched = logical(repelem(reshape(cbgti(1:M),[],1), size_(:)));
end
