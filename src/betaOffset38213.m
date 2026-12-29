function b = betaOffset38213(kind, index, nBits)
%betaOffset38213 Beta offset values for UCI on PUSCH, TS 38.213 V20.0.0 clause 9.3, Tables 9.3-1 and 9.3-2
%   b = betaOffset38213('ack', index, nBits)   HARQ-ACK of any priority. index = [betaOffsetACK-Index1 Index2 Index3]
%   b = betaOffset38213('joint', index, nBits) HARQ-ACK coded together with CG-UCI or UTO-UCI, and UEIRI with or
%                                              without HARQ-ACK: same index vector, nBits counts all of them
%   b = betaOffset38213('cg', index)           CG-UCI or UTO-UCI alone
%   b = betaOffset38213('csi', index, nBits)   CSI part 1 or part 2. index = [Index1 Index2] of that part
%   If the offsets are signalled with a beta_offset indicator, take the indexes that belong to its value.
ack = [1 2 2.5 3.125 4 5 6.25 8 10 12.625 15.875 20 31 50 80 126 0.6 0.4 0.2 0.1 0.05];
csi = [1.125 1.25 1.375 1.625 1.75 2 2.25 2.5 2.875 3.125 3.5 4 5 6.25 8 10 12.625 15.875 20];
switch kind
    case 'ack',   t = ack;  i = index(1 + (nBits > 2) + (nBits > 11));
    case 'joint', t = ack;  i = index(2 + (nBits > 11));
    case 'cg',    t = ack;  i = index;
    case 'csi',   t = csi;  i = index(1 + (nBits > 11));
end
assert(i >= 0 && i < numel(t), 'uciPusch:beta', 'index %d is reserved', i);
b = t(i+1);
end
