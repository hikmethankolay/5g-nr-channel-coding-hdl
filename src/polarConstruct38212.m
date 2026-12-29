function [N, info, pc, frozen] = polarConstruct38212(K, E, nMax)
%polarConstruct38212 Polar code construction, TS 38.212 clauses 5.3.1, 5.3.1.2 and 5.4.1.1
%   K: bits to encode including CRC.  E: rate matching output length.
%   nMax: 9 for downlink (DCI, BCH), 10 for uplink (UCI).
%   N: code length 2^n.  All index lists are 0-based positions in u, sorted ascending:
%   info   : K positions carrying c'_0, c'_1, ... in this order
%   pc     : parity check positions, 3 for uplink with 18 <= K <= 25 (6.3.1.3.1), else empty
%   frozen : the other N-K-numel(pc) positions, u = 0
nPC = 3*(nMax == 10 && K >= 18 && K <= 25);
nPCwm = double(nPC > 0 && E - K + 3 > 192);
assert(K + nPC <= E, 'polar:rate', 'K + nPC = %d exceeds E = %d', K+nPC, E);

% Code length
L = nextpow2(E);                                       % ceil(log2(E))
n1 = L - (E <= 9/8*2^(L-1) && K/E < 9/16);
N = 2^max(min([n1, nextpow2(8*K), nMax]), 5);

% Positions that rate matching makes useless (Q_F,tmp)
drop = [];
if E < N
    J = polarSubblock38212(N);
    if K/E <= 7/16                                     % puncturing
        if E >= 3*N/4, m = ceil(3*N/4 - E/2); else, m = ceil(9*N/16 - E/4); end
        drop = [J(1:N-E); (0:m-1).'];
    else                                               % shortening
        drop = J(E+1:N);
    end
end

% The K+nPC most reliable remaining positions, least reliable first
q = polarTable('sequence');
q = q(q < N & ~ismember(q, drop));
assert(numel(q) >= K + nPC, 'polar:rate', 'K=%d E=%d leaves too few positions', K, E);
q = q(end-K-nPC+1:end);

% Parity check positions: the least reliable ones, then nPCwm of minimum row weight
pc = q(1:nPC-nPCwm);
if nPCwm
    rest = q(nPC+1:end);
    w = sum(dec2bin(rest) == '1', 2);                  % row weight of G_N is 2^(ones in index)
    pc(end+1,1) = rest(find(w == min(w), 1, 'last'));
end
pc = sort(pc);
info = setdiff(q, pc);
frozen = setdiff((0:N-1).', q);
end
