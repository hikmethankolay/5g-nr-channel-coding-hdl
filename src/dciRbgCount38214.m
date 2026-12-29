function n = dciRbgCount38214(nRB, startRB, config)
%dciRbgCount38214 N_RBG, resource block groups of a bandwidth part (TS 38.214 clauses 5.1.2.2.1 and 6.1.2.2.1)
%   nRB: size of the bandwidth part.  startRB: its first resource block, counted from common resource block 0
%   config: column of the table, 1 to 3 (rbg-Size config1, config2, config3; config1 if not configured)
assert(nRB >= 1 && nRB <= 275 && ismember(config, 1:3), 'dci:config', 'nRB must be 1..275 and config 1..3');
T = [2 4 8; 4 8 16; 8 16 32; 16 16 32];
P = T(1 + sum(nRB > [36 72 144]), config);
n = ceil((nRB + mod(startRB, P))/P);
end
