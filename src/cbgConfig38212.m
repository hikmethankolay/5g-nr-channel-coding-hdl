function [sched, ports] = cbgConfig38212(C, N, cbgti)
%cbgConfig38212 Code blocks selected by the CBG transmission information field (CBGTI)
%   C: code blocks of the transport block.  N: maxCodeBlockGroupsPerTransportBlock, 2 4 6 8
%   cbgti: value of the N-bit field, its MSB is group 0
%   sched: C-by-1 logical, true = transmitted. Input of ldpcRateMatchLengths (clause 5.4.2.1)
%   ports: {c, k1, k2, m1, cbgti} for cbg_select_hdl and cbg_merge_hdl
%   Groups from TS 38.214 V20.0.0 clauses 5.1.7.1 and 6.1.5.1: M = min(N,C) groups, the first mod(C,M) have
%   ceil(C/M) code blocks and the others floor(C/M)
assert(ismember(N, [2 4 6 8]) && cbgti >= 0 && cbgti < 2^N, 'cbg:N', 'N must be 2, 4, 6 or 8 and cbgti fit in N bits');
sched = cbgScheduled38214(bitget(cbgti, N:-1:1), C);
M = min(N, C);
ports = {uint8(C), uint8(ceil(C/M)), uint8(floor(C/M)), uint8(mod(C,M)), uint8(cbgti*2^(8-N))};
end
