function J = polarSubblock38212(N)
%polarSubblock38212 Sub-block interleaver J(0..N-1), 0-based, TS 38.212 clause 5.4.1.1: y_n = d_J(n)
P = polarTable('subblock');
n = (0:N-1).';
J = P(floor(32*n/N)+1)*(N/32) + mod(n, N/32);
end
