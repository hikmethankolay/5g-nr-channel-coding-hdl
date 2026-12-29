function [n, kind, pos] = polarDecodeConfig38212(K, E, nMax)
%polarDecodeConfig38212 Per-bit side information that polar_decoder_hdl loads with the LLRs
%   K: coded block size including CRC.  E: rate matching output length.  nMax: 9 downlink, 10 uplink.
%   n   : log2 of the code length N
%   kind: N-by-1, role of u_i: 0 frozen, 1 information, 2 parity check
%   pos : N-by-1, for information bits the index k of c_k it carries, else 0. Downlink
%         positions include the deinterleaving of clause 5.3.1.1 (c'_k = c_PI(k)).
[N, info, pc] = polarConstruct38212(K, E, nMax);
n = log2(N);
order = (0:K-1).';
if nMax == 9
    P = polarTable('interleaver');
    order = P(P >= numel(P) - K) - (numel(P) - K);
end
kind = zeros(N,1);  kind(info+1) = 1;  kind(pc+1) = 2;
pos = zeros(N,1);   pos(info+1) = order;
end
