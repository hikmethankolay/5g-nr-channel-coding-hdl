function [w, w2, L, L2] = dciWidthSri(c)
%dciWidthSri Widths of the SRS resource indicator and of the second SRS resource indicator
%   c: fields 'uplink' of dciWidthDefaults, with 'panels' for formats 0_1 and 0_2
%   L, L2: largest number of layers of each indicator (non-codebook), the L_max of its table
two = numel(c.nSRS) == 2 && isfield(c,'twoCoresetPools') && ~c.twoCoresetPools;   % SRS resource set indicator present
N = c.nSRS(1);
if two
    N = max(c.nSRS);                                   % the indicator may select either set
elseif numel(c.nSRS) == 2 && isfield(c,'sTx_2Panel') && c.sTx_2Panel
    N = c.nSRS(1 + c.coresetPoolIndex);
end
w = 0;  w2 = 0;  L = 1;  L2 = 1;
switch c.txConfig
    case 'codebook'
        w = nextpow2(N);
        if two, w2 = nextpow2(c.nSRS(2)); end
    case 'nonCodebook'
        sdm = 0;  sfn = 0;
        if isfield(c, 'maxMIMO_LayersforSDM'), sdm = c.maxMIMO_LayersforSDM;  sfn = c.maxMIMO_LayersforSFN; end
        L = c.maxLayersUE;  L2 = L;
        if c.maxMIMO_Layers > 0
            L = max([c.maxMIMO_Layers sdm sfn]);
            L2 = c.maxMIMO_Layers;
            if sfn > 0, L2 = sfn; end
        end
        w = nextpow2(sum(combinations(L, N)));
        if two && sdm > 0
            w2 = nextpow2(sum(combinations(sdm, c.nSRS(2))));  L2 = sdm;
        elseif two                                     % the number of layers is that of the first indicator
            w2 = nextpow2(max(combinations(L2, c.nSRS(2))));
        end
    case 'none'
    otherwise, error('dci:config', 'unknown txConfig %s', c.txConfig);
end
end
function n = combinations(L, N)
n = arrayfun(@(k) nchoosek(N,k), 1:min(L,N));
end
