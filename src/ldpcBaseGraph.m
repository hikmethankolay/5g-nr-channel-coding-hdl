function [edges, Kb, M] = ldpcBaseGraph(bgn, Zc)
%ldpcBaseGraph TS 38.212 Tables 5.3.2-1..3: edges = [row col P], 0-based, P = mod(V,Zc)
persistent T
if isempty(T)
    d = fullfile(fileparts(mfilename('fullpath')), '..', 'data');
    T = {readmatrix(fullfile(d,'bg1.csv')), readmatrix(fullfile(d,'bg2.csv'))};
end
assert(ismember(Zc, ldpcLiftingSizes()), 'ldpc:Zc', 'Zc=%g is not in Table 5.3.2-1', Zc);
a = Zc;
while mod(a,2) == 0, a = a/2; end
iLS = (a-1)/2;                       % set index: Zc = (2*iLS+1)*2^j
edges = [T{bgn}(:,1:2), mod(T{bgn}(:,3+iLS), Zc)];
Kb = 22 - 12*(bgn==2);
M  = 46 -  4*(bgn==2);
end
