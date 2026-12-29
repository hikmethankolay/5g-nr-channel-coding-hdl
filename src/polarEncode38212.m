function d = polarEncode38212(c, E, nMax)
%polarEncode38212 Polar encoding of one code block, TS 38.212 clause 5.3.1
%   c: K-by-1 bits including CRC.  E: rate matching output length.
%   nMax: 9 for downlink and sidelink (I_IL = 1), 10 for uplink (I_IL = 0, parity check bits).
%   d: N-by-1 bits.
K = numel(c);
if nMax == 9                                           % 5.3.1.1
    p = polarTable('interleaver');
    c = c(p(p >= 164-K) - (164-K) + 1);
end
[N, info, pc] = polarConstruct38212(K, E, nMax);

u = zeros(N,1);
u(info+1) = c;
y = zeros(1,5);                                        % 5.3.1.2, five-stage cyclic register
for n = 0:N-1
    if isempty(pc), break, end
    y = y([2:5 1]);
    if ismember(n, pc)
        u(n+1) = y(1);
    else
        y(1) = xor(y(1), u(n+1));                      % frozen positions add 0
    end
end

d = u;                                                 % d = u*G_N, one Kronecker factor per pass
for s = 2.^(0:log2(N)-1)
    i = find(bitand(0:N-1, s) == 0);
    d(i) = xor(d(i), d(i+s));
end
end
