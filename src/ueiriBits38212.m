function a = ueiriBits38212(pucchResourceId, positive)
%ueiriBits38212 UEIRI bit sequence on PUSCH, TS 38.212 V20.0.0 clause 6.3.2.1.3B
%   pucchResourceId : pucch-ResourceId of each PUCCH resource for UEIRI
%   positive        : true for each one whose UEIRI is positive
[~, k] = sort(pucchResourceId(:));
a = double(positive(k) ~= 0);  a = a(:);
end
