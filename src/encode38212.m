function d = encode38212(c, bgn)
%encode38212 LDPC encoding of one code block, TS 38.212 clause 5.3.2
%   c: K-by-1 bits, filler (<NULL>) = -1.  d: N-by-1 bits, fillers kept as -1.
Kb = 22 - 12*(bgn==2);
Zc = numel(c)/Kb;
[edges, Kb, M] = ldpcBaseGraph(bgn, Zc);
x = zeros(Zc, Kb+M);
x(:,1:Kb) = reshape(max(c,0), Zc, Kb);

% Rows 0..3 summed: every core parity cancels except one shifted copy of p0
sumRow = zeros(Zc,1);
for e = edges(edges(:,1) < 4 & edges(:,2) < Kb, :).'
    sumRow = xor(sumRow, circshift(x(:,e(2)+1), -e(3)));
end
P = edges(edges(:,1) < 4 & edges(:,2) == Kb, 3);      % three shifts, two are equal
s = P(arrayfun(@(p) mod(sum(P==p),2) == 1, P));
x(:,Kb+1) = circshift(sumRow, s(1));

for i = [0 1 3 4:M-1]                                  % each row then has one unknown
    acc = zeros(Zc,1);
    target = Kb + i + (i < 2);                         % rows 0,1,3 give p1,p2,p3
    for e = edges(edges(:,1) == i & edges(:,2) ~= target, :).'
        acc = xor(acc, circshift(x(:,e(2)+1), -e(3)));
    end
    x(:,target+1) = acc;
end
d = x(2*Zc+1:end).';
f = find(c(2*Zc+1:end) < 0);
d(f) = -1;
end
