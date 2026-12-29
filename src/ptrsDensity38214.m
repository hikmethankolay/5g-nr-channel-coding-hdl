function [L, K] = ptrsDensity38214(iMcs, nPrb, table2, timeDensity, frequencyDensity)
%ptrsDensity38214 PT-RS density in time and frequency, TS 38.214 clauses 6.2.3.1 and 8.2.3
%   iMcs            : MCS index of the initial transmission.  table2: true if MCS table 5.1.3.1-2 is used
%   timeDensity     : thresholds ptrs-MCS1..3, [] = not configured
%   frequencyDensity: thresholds N_RB0 and N_RB1, [] = not configured
%   L, K: one PT-RS every L symbols and K resource blocks. Both are [] when PT-RS is not present
last = 28 - table2;
assert(iMcs <= last, 'ptrs:mcs', 'use the MCS index of the initial transmission');
L = 1;  K = 2;
if ~isempty(timeDensity)
    d = [4 2 1];  t = [timeDensity(:).' last+1];
    L = d(iMcs >= t(1:3) & iMcs < t(2:4));
end
if ~isempty(frequencyDensity)
    d = [2 4];  t = [frequencyDensity(:).' Inf];
    K = d(nPrb >= t(1:2) & nPrb < t(2:3));
end
if isempty(L) || isempty(K), L = [];  K = []; end
end
