function S = rateMatchCases(sizes)
%rateMatchCases Random and corner-case configurations of clause 5.4.2: struct array with
%   bgn Zc F rv Qm E Nref. Corner cases sit on small sizes, where E can be many times Ncb
QM = [1 2 4 6 8 10];  S = struct([]);
    function add(bgn, Zc, F, rv, Qm, rows, Nref)
        S = [S, struct('bgn',bgn,'Zc',Zc,'F',F,'rv',rv,'Qm',Qm,'E',rows*Qm,'Nref',Nref)];
    end
i = 0;
for Zc = sizes
    for bgn = 1:2
        N = (66-16*(bgn==2))*Zc;  Kb = 22-12*(bgn==2);  i = i + 1;
        Qm = QM(mod(i,6)+1);
        Nref = Inf;  if mod(i,3) == 0, Nref = randi([ceil(N/3) N]); end
        add(bgn, Zc, randi([0 2*Zc]), randi([0 3]), Qm, randi(ceil(1.3*N/Qm)), Nref);
        if Zc > 16, continue, end
        F = randi([1 2*Zc]);  Nn = N - F;  fe = (Kb-2)*Zc;
        add(bgn, Zc, F, randi([0 3]), 10, Nn,   Inf);       % every row starts on the same bit
        add(bgn, Zc, F, randi([0 3]), 2,  Nn+1, Inf);       % neighbouring rows overlap by one
        add(bgn, Zc, F, randi([0 3]), 8,  max(1,floor(Nn/2)), Inf);
        add(bgn, Zc, F, randi([0 3]), Qm, 1,    Inf);       % shortest output
        add(bgn, Zc, F, 0, 4, 2*Nn, fe - ceil(F/2));        % Ncb ends inside the fillers
        add(bgn, Zc, F, 3, 1, 3*Nn, fe - F);                % Ncb ends at the first filler
        for rv = 1:3, add(bgn, Zc, 0, rv, 6, randi(N), Inf); end
    end
end
end
