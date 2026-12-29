function b = pbchReference(abar, Lmax, ncellid)
%pbchReference Clauses 7.1.1 to 7.1.3 of TS 38.212 transcribed step by step, for tests only
%   abar: all 32 payload bits before interleaving.  Shares no code with src/pbchPayload38212.m;
%   sequence and CRC come from 5G Toolbox.
T = [0 16  4  8   8 24  12 3  16  9  20 14  24 21  28 27     % Table 7.1.1-1 in its printed layout
     1 23  5 30   9  7  13 2  17 11  21 15  25 22  29 28
     2 18  6 10  10  0  14 1  18 12  22 19  26 25  30 29
     3 17  7  6  11  5  15 4  19 13  23 20  27 26  31 31];
G = containers.Map(reshape(T(:,1:2:end),1,[]), reshape(T(:,2:2:end),1,[]));
Abar = 24;  A = Abar + 8;
jSFN = 0;  jHRF = 10;  jSSB = 11;  jOther = 14;
a = zeros(A,1);  from = zeros(A,1);
for i = 0:A-1
    if (i >= 1 && i <= 6) || (i >= Abar && i <= Abar+3)      % SFN bits
        pos = G(jSFN);  jSFN = jSFN + 1;
    elseif i == Abar+4
        pos = G(jHRF);
    elseif Abar+5 <= i && i <= Abar+7
        pos = G(jSSB);  jSSB = jSSB + 1;
    else
        pos = G(jOther);  jOther = jOther + 1;
    end
    a(pos+1) = abar(i+1);  from(pos+1) = i;
end
switch Lmax                                                 % bits of the candidate SS/PBCH block index
    case {4,8}, M = A-3;  ssb = [];
    case 10,    M = A-4;  ssb = Abar+7;
    case 20,    M = A-5;  ssb = Abar+[6 7];
    case 64,    M = A-6;  ssb = Abar+[5 6 7];
end
v = 2*abar(Abar+1+1) + abar(Abar+2+1);                      % Table 7.1.2-1
c = double(nrPRBS(ncellid, 4*M));
i = 0;  j = 0;  s = zeros(A,1);
while i < A
    if any(from(i+1) == [ssb, Abar+4, Abar+1, Abar+2])
        s(i+1) = 0;
    else
        s(i+1) = c(j + v*M + 1);
        j = j + 1;
    end
    i = i + 1;
end
b = double(nrCRCEncode(mod(a + s, 2), '24C'));
end
