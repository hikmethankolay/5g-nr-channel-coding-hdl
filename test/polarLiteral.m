function [f, d] = polarLiteral(c, E, iBIL)
%polarLiteral Uplink polar coding and rate matching without parity checks, for tests only
%   Written line by line from TS 38.212 clauses 5.3.1, 5.3.1.2, 5.4.1.1, 5.4.1.2 and 5.4.1.3 with n_PC = 0,
%   without any function of src. c: K bits.  d: N coded bits.  f: E bits after rate matching.
data = fullfile(fileparts(mfilename('fullpath')), '..', 'data');
Qmax = readmatrix(fullfile(data, 'polar_sequence.csv')).';  Qmax = Qmax(:).';
P = readmatrix(fullfile(data, 'polar_subblock.csv')).';  P = P(:).';
K = numel(c);
if E <= 9/8*2^(ceil(log2(E))-1) && K/E < 9/16, n1 = ceil(log2(E)) - 1; else, n1 = ceil(log2(E)); end
n = max(min([n1, ceil(log2(K/(1/8))), 10]), 5);  N = 2^n;
J = zeros(1,N);
for i = 0:N-1
    J(i+1) = P(floor(32*i/N)+1)*(N/32) + mod(i, N/32);
end
QF = [];
if E < N
    if K/E <= 7/16
        for i = 0:N-E-1, QF = union(QF, J(i+1)); end
        if E >= 3*N/4, QF = union(QF, 0:ceil(3*N/4 - E/2)-1); else, QF = union(QF, 0:ceil(9*N/16 - E/4)-1); end
    else
        for i = E:N-1, QF = union(QF, J(i+1)); end
    end
end
QI = Qmax(Qmax < N);  QI = QI(~ismember(QI, QF));  QI = QI(end-K+1:end);
u = zeros(1,N);  k = 0;
for i = 0:N-1
    if ismember(i, QI), u(i+1) = c(k+1);  k = k + 1; end
end
G = 1;
for i = 1:n, G = kron(G, [1 0; 1 1]); end
d = mod(u*G, 2).';
y = d(J+1);
e = zeros(E,1);
for i = 0:E-1
    if E >= N, e(i+1) = y(mod(i,N)+1); elseif K/E <= 7/16, e(i+1) = y(i+N-E+1); else, e(i+1) = y(i+1); end
end
f = e;
if ~iBIL, return, end
T = 0;
while T*(T+1)/2 < E, T = T + 1; end
v = nan(T);  k = 0;
for i = 0:T-1
    for j = 0:T-1-i
        if k < E, v(i+1,j+1) = e(k+1); end
        k = k + 1;
    end
end
k = 0;
for j = 0:T-1
    for i = 0:T-1-j
        if ~isnan(v(i+1,j+1)), f(k+1) = v(i+1,j+1);  k = k + 1; end
    end
end
end
