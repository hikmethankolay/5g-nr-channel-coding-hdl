function Z = ldpcLiftingSizes()
%ldpcLiftingSizes All 51 lifting sizes of TS 38.212 Table 5.3.2-1
Z = (1:2:15).' * 2.^(0:8);
Z = sort(Z(Z >= 2 & Z <= 384)).';
end
