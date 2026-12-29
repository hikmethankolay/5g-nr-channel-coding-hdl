function cfg = csiCodebook38214(cfg)
%csiCodebook38214 Codebook values that CSI field widths need, TS 38.214 V20.0.0 clause 5.2.2.2
%   cfg = csiCodebook38214(cfg) adds the values below to the configuration of csiFieldsPusch38212. Every rule
%   is used only if its inputs are there. Combinations that the clause forbids for some port numbers, ranks or
%   R are not checked.
%   N1, N2            -> O1, O2                                             Tables 5.2.2.2.1-2, .1a-1, .2-1, .2a-1
%   numberOfBeams     -> K2, for typeII and typeII-PortSelection            Table 5.2.2.2.3-4
%   csiReportingBand  -> nSubbands and, with R (default 1), N3              clause 5.2.2.2.5
%       csiReportingBand is a logical vector over all subbands of the bandwidth part. R = 2 also needs
%       subbandSize, bwpStart and bwpSize, in resource blocks
%   paramCombination  -> numberOfBeams, beta, M(v)                          Tables 5.2.2.2.5-1, .6-1, .10-1, .8-2
%                     -> K1 (needs nPorts), beta, M; with M = 1 also N = 1  Tables 5.2.2.2.7-1, .9-2
%                     -> dQ{v}, one row [d Q] per layer                     Table 5.2.2.2.12-2 (pairingID-r20)
%   paramCombinationL, nTRP     -> numberOfBeams, one row per configured combination    Table 5.2.2.2.8-1
%   paramCombinationAlpha, nTRP -> K1 (needs nPorts), one row per combination           Table 5.2.2.2.9-1
%   N4                -> Q, for typeII-Doppler and typeII-Doppler-r19       clause 5.2.2.2.10
type = '';  if isfield(cfg,'codebookType'), type = cfg.codebookType; end
is = @(varargin) any(strcmpi(type, varargin));  has = @(n) isfield(cfg, n) && ~isempty(cfg.(n));
if has('N1'), cfg.O1 = 4;  cfg.O2 = 1 + 3*(cfg.N2 > 1); end
if is('typeII','typeII-PortSelection') && has('numberOfBeams'), cfg.K2 = 4 + 2*(cfg.numberOfBeams == 4); end
R = 1;  if has('R'), R = cfg.R; end
ps = is('typeII-PortSelection-r17','typeII-FePortSelection-r19','typeII-Doppler-PortSelection','typeII-CJT-PortSelection');
if has('paramCombination')
    p = cfg.paramCombination;
    if is('typeII-CJT-PortSelection')
        x = row([1 1/2; 1 3/4; 1 1; 2 1/2; 2 3/4], p);  cfg.M = x(1);  cfg.beta = x(2);
    elseif ps
        x = row([1 3/4 1/2; 1 1 1/2; 1 1 3/4; 1 1 1; 2 1/2 1/2; 2 3/4 1/2; 2 1 1/2; 2 1 3/4], p);
        cfg.M = x(1);  cfg.K1 = x(2)*cfg.nPorts;  cfg.beta = x(3);
    end
    if ps && cfg.M == 1, R = 1;  cfg.N = 1; end
end
if has('csiReportingBand')
    b = logical(cfg.csiReportingBand);  cfg.nSubbands = sum(b);  cfg.N3 = R*cfg.nSubbands;
    if R == 2                                           % half a subband or less at the edge of the BWP: one matrix
        S = cfg.subbandSize;
        cfg.N3 = cfg.N3 - (b(1) && mod(cfg.bwpStart, S) >= S/2) - (b(end) && 1 + mod(cfg.bwpStart+cfg.bwpSize-1, S) <= S/2);
    end
end
if has('paramCombination') && ~ps
    if is('pairingID-r20')
        t = {[32 1],[32 1;32 1],[],[]
             [32 2],[32 2;32 2],[32 1;32 1;32 2],repmat([32 1],4,1)
             [64 2],[64 2;64 2],[32 2;32 2;64 2],repmat([32 2],4,1)
             [128 2],[128 2;128 2],[64 2;64 2;128 2],repmat([64 2],4,1)
             [192 2],[192 2;192 2],[96 2;96 2;192 2],repmat([96 2],4,1)};
        cfg.dQ = row(t, p);
    else                                                % rows: L, p_v for rank 1 and 2, for rank 3 and 4, beta
        switch lower(type)
            case {'typeii-r16','typeii-portselection-r16','etypeii-r19'}
                x = row([2 1/4 1/8 1/4; 2 1/4 1/8 1/2; 4 1/4 1/8 1/4; 4 1/4 1/8 1/2; 4 1/4 1/4 3/4; 4 1/2 1/4 1/2; ...
                    6 1/4 NaN 1/2; 6 1/4 NaN 3/4], p);
            case {'typeii-doppler','typeii-doppler-r19'}
                x = row([2 1/8 1/16 1/4; 2 1/4 1/8 1/2; 4 1/4 1/8 1/4; 4 1/4 1/4 1/4; 4 1/4 1/4 1/2; 4 1/4 1/4 3/4; ...
                    4 1/2 1/4 1/2; 6 1/4 NaN 1/2; 6 1/4 NaN 3/4], p);
            case 'typeii-cjt'
                x = row([NaN 1/8 1/16 1/4; NaN 1/8 1/16 1/2; NaN 1/4 1/8 1/4; NaN 1/4 1/8 1/2; NaN 1/4 1/4 3/4; ...
                    NaN 1/2 1/4 1/2; NaN 1/2 1/2 1/2], p);
            otherwise, error('csi:codebook', 'no paramCombination for codebookType %s', type);
        end
        if ~is('typeII-CJT'), cfg.numberOfBeams = x(1); end
        cfg.beta = x(4);  cfg.M = ceil(x([2 2 3 3])*cfg.N3/R);      % NaN: the rank is not allowed
    end
end
if has('paramCombinationL')
    t = {[2;4;6], [2 2;2 4;4 2;4 4], [2 2 2;2 2 4;2 4 2;4 2 2;4 4 4], [2 2 2 2;2 2 2 4;2 2 4 4;4 4 4 4]};
    cfg.numberOfBeams = t{cfg.nTRP}(cfg.paramCombinationL, :);
end
if has('paramCombinationAlpha')
    h = 1/2;  q = 3/4;
    t = {[h;q;1], [h h;h 1;1 h;q q;1 1], [h h h;h h q;h q h;q h h;h h 1;h 1 h;1 h h;1 1 1], [h h h h;h h h 1;h h 1 1;1 1 1 1]};
    cfg.K1 = t{cfg.nTRP}(cfg.paramCombinationAlpha, :)*cfg.nPorts;
end
if has('N4') && is('typeII-Doppler','typeII-Doppler-r19'), cfg.Q = 1 + (cfg.N4 > 1); end
end
function x = row(t, p)
assert(isscalar(p) && p >= 1 && p <= size(t,1), 'csi:codebook', 'paramCombination must be from 1 to %d', size(t,1));
x = t(p,:);
end
