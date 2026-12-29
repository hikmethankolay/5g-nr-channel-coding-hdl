function a = dciFrequency38212(v, w, c, hopping, nOffsets)
%dciFrequency38212 Meaning of the frequency domain resource assignment (TS 38.212 clause 7.3.1, TS 38.214 5.1.2.2, 6.1.2.2)
%   v, w    : field value and width
%   c       : fields 'frequency' and, where the format has them, 'granularity' and 'interlace' of dciWidthDefaults
%   hopping : the frequency hopping flag is 1.  nOffsets: entries of frequencyHoppingOffsetLists, 2 or 4
%   a.type 0: a.rbg           indices of the allocated resource block groups
%          1: a.start, a.length  in resource blocks, or in groups of K1/K2 blocks if a granularity is configured
%             a.hoppingOffset  entry of frequencyHoppingOffsetLists (0-based), [] without hopping
%          2: a.interlaces, a.rbSetStart, a.rbSetLength
%   start and length are [] for a value that is not an allocation
if isfield(c, 'useInterlacePUCCH_PUSCH') && c.useInterlacePUCCH_PUSCH
    Y = nextpow2(c.nRBset*(c.nRBset+1)/2);
    x = floor(v/2^Y);
    if c.subcarrierSpacing == 30                       % bitmap, interlace 0 in the MSB
        lace = find(bitget(x, 5:-1:1)) - 1;
    else
        [m0, L] = riv38214(x, 10);
        special = {[0 5], [0 1 5 6], [1 6], [1 2 3 4 6 7 8 9], [2 7], [2 3 4 7 8 9], [3 8], [4 9]};
        if ~isempty(L), lace = m0 + (0:L-1);           % special: m0 + l of Table 6.1.2.2.3-1
        elseif x-55 < numel(special), lace = special{x-54};
        else, lace = [];
        end
    end
    [s, L] = riv38214(mod(v, 2^Y), c.nRBset);
    a = struct('type',2, 'interlaces',lace, 'rbSetStart',s, 'rbSetLength',L);
    return
end
n = c.nRB;
if isfield(c, 'nStart')
    K = c.resourceAllocationType1Granularity;  n = ceil((c.nRB + mod(c.nStart,K)) / K);
end
type = str2double(c.resourceAllocation(end));
if strcmp(c.resourceAllocation, 'dynamicSwitch'), type = floor(v/2^(w-1)); end
if type == 0
    a = struct('type',0, 'rbg',find(bitget(mod(v, 2^c.nRBG), c.nRBG:-1:1)) - 1);
    return
end
bits = nextpow2(n*(n+1)/2);  v = mod(v, 2^bits);
offset = [];
if hopping
    assert(ismember(nOffsets, [2 4]), 'dci:config', 'nHoppingOffsets must be 2 or 4');
    bits = bits - log2(nOffsets);
    offset = floor(v/2^bits);  v = mod(v, 2^bits);
end
[s, L] = riv38214(v, n);
a = struct('type',1, 'start',s, 'length',L, 'hoppingOffset',offset);
end
