function w = dciWidthFrequency(c)
%dciWidthFrequency Width of the frequency domain resource assignment in formats 0_1 to 1_3
%   c: fields 'frequency' and, where the format has them, 'granularity' and 'interlace' of dciWidthDefaults
if isfield(c, 'useInterlacePUCCH_PUSCH') && c.useInterlacePUCCH_PUSCH
    k = find(c.subcarrierSpacing == [30 15]);
    assert(~isempty(k), 'dci:config', 'interlaced PUSCH needs 15 or 30 kHz subcarrier spacing');
    w = 4 + k + nextpow2(c.nRBset*(c.nRBset+1)/2);     % 5 or 6 interlace bits + Y bits for the RB sets
    return
end
n = c.nRB;
if isfield(c, 'nStart')
    K = c.resourceAllocationType1Granularity;
    n = ceil((c.nRB + mod(c.nStart,K)) / K);           % N_RBG,K1 or N_RBG,K2
end
riv = nextpow2(n*(n+1)/2);
assert(strcmp(c.resourceAllocation,'type1') || c.nRBG > 0, 'dci:config', 'resource allocation type 0 needs nRBG');
switch c.resourceAllocation
    case 'type0',         w = c.nRBG;
    case 'type1',         w = riv;
    case 'dynamicSwitch', w = max(riv, c.nRBG) + 1;
    otherwise, error('dci:config', 'unknown resourceAllocation %s', c.resourceAllocation);
end
end
