function s = segmentConfig38212(A, bgn)
%segmentConfig38212 Code block sizes for a transport block of A bits, TS 38.212 clause 5.2.2
%   Fields: C code blocks, K bits per code block, Kp = K' (K without fillers), Zc lifting size,
%   tb24 true when the transport block CRC is CRC24A, false for CRC16 (clauses 6.2.1, 7.2.1).
%   C, K, Kp and tb24 are the configuration ports of cb_segment_hdl and cb_desegment_hdl.
s.tb24 = A > 3824;
B = A + 16 + 8*s.tb24;
Kcb = 8448;  if bgn == 2, Kcb = 3840; end
if B <= Kcb
    s.C = 1;  Bp = B;
else
    s.C = ceil(B/(Kcb-24));  Bp = B + 24*s.C;
end
s.Kp = Bp/s.C;
assert(A >= 1 && mod(s.Kp,1) == 0, 'segment:size', ...
    'A = %d cannot be split into %d equal code blocks; use a size from TS 38.214', A, s.C);
if bgn == 1,     Kb = 22;
elseif B > 640,  Kb = 10;
elseif B > 560,  Kb = 9;
elseif B > 192,  Kb = 8;
else,            Kb = 6;
end
Z = ldpcLiftingSizes();                             % ascending
s.Zc = Z(find(Kb*Z >= s.Kp, 1));
s.K = (22 - 12*(bgn==2))*s.Zc;
end
