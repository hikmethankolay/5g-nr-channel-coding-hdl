function [i17, i24] = csiCoefficientOrder38214(bitmap, strongest, n3, N3)
%csiCoefficientOrder38214 Priority order of type II coefficients, function Pri of TS 38.214 V20.0.0 clause 5.2.3
%   [i17, i24] = csiCoefficientOrder38214(bitmap, strongest)
%       further enhanced port selection codebooks (r17 family), and predicted PMI with N4 > 1
%   [i17, i24] = csiCoefficientOrder38214(bitmap, strongest, n3, N3)
%       all others: typeII-r16, typeII-PortSelection-r16, eTypeII-r19, typeII-CJT, and predicted PMI with N4 = 1
%   bitmap    : i_1,7,l as a logical array, layers x beams or ports x M_v x Q. The second dimension is 2L or K1
%               long. For CJT it runs through the selected CSI-RS resources one after the other
%   strongest : same size, true for the strongest coefficient of each layer, which is not sent
%   n3        : layers x M_v, n_3,l^(f) after remapping (so n3(:,1) is 0). N3: number of precoding matrices
%   i17, i24  : linear indexes into bitmap, highest priority first. The fields of csiPmiTypeII38212 are then
%               i17_k = bitmap(i17(k)), i24_k = amplitude(i24(k)) and i25_k = phase(i24(k))
[v, I, M, Q] = size(bitmap);
[l, i, f, tau] = ndgrid(1:v, 0:I-1, 0:M-1, 0:Q-1);
if nargin > 2, f = repmat(reshape(min(2*n3, 2*(N3-n3)-1), v, 1, M), 1, I, 1, Q); end
[~, i17] = sort(reshape(v*I*(M*tau + f) + v*i + l, [], 1));
i24 = i17(bitmap(i17) & ~strongest(i17));
end
