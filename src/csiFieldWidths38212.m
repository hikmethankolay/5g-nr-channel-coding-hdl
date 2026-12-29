function w = csiFieldWidths38212(cfg, rank, assoc, i13)
%csiFieldWidths38212 Bit widths of all CSI fields, TS 38.212 Tables 6.3.1.1.2-1 to 6.3.1.1.2-6D
%   w = csiFieldWidths38212(cfg, rank)   widths for one reported rank (1..8)
%   It does not know which quantities are reported or how they are ordered: see csiFieldsReport38212.
%
%   cfg fields (needed only for the outputs that depend on them):
%   codebookType   : 'typeI-SinglePanel' (default), 'typeI-MultiPanel', 'typeII',
%                    'typeII-PortSelection', 'typeI-SinglePanel-r19' or 'typeI-MultiPanel-r19'.
%                    Leave it out for Early-CSI-MeasConfig: Tables -1 and -3 apply
%   codebookMode   : 1 (default) or 2; for typeI-SinglePanel-r19: 'ModeA' (default) or 'ModeB'
%   nPorts         : CSI-RS ports, default 1
%   N1 N2 O1 O2 Ng : antenna layout and oversampling of TS 38.214 clause 5.2.2.2, for more than 2 ports
%   allowedRanks   : rank values left by the rank restriction; its length is n_RI. Default: all
%   reportQuantity : only 'cri-RI-CQI' matters here (it changes the rank indicator)
%   nCsiRs, nSsb, nCliRssi : resources in the set (K_s), default 1. For a sub-report of
%                    CSI-ReportSubConfig with its own list of CSI-RS IDs, nCsiRs is the length of that list
%   cqiBitsPerSubband : true if cqi-BitsPerSubband is configured (subband CQI of 4 bits instead of 2)
%   numberOfBeams  : L of typeII (for typeII-PortSelection also L)
%   nrofTimeInstance, nrofTransmissionOccasion : for predicted beams and RS-PAI
%
%   w fields: CRI RI LI CQI1 CQI2 SBCQI1 SBCQI2 Ml, scalars. CQI1/2 and SBCQI1/2 are the wideband and
%   the per-subband value for the first/second transport block.
%   nCri: number of CRI values, only with 'single' and csiReportMode 2.
%   X1, X2 : n-by-2 cells {name, width}, the PMI fields from left to right; X2 is for wideband or per
%            subband. 2 ports: X1 is empty and X2 is the codebook index. Fields that are N/A are left out.
%   SSBRI RSRP dRSRP SINR dSINR CapabilityIndex MRI CLIRSSI dCLIRSSI TimeInstance RSPAI
%
%   w = csiFieldWidths38212(cfg, [v1 v2], 'pair')  CSI for one resource pair, Table -3A: RI is the rank
%   combination indicator, LI has two elements, X1/X2 are 1-by-2 cells of the cells above.
%   w = csiFieldWidths38212(cfg, rank, 'single')   CSI for one resource with csi-ReportMode, Table -3B
%   Both use: csiReportMode 1 or 2; nPairs = N; K1, K2 = resources in the two groups; sharedCMR;
%   sharedPairGroup = 1 or 2 if two pairs share a resource of that group (default 0);
%   allowedRankCombinations = number of rows is n_RI,NCJT (default all four), allowedRanks = n_RI,sTRP;
%   numberOfSingleTRP = 0, 1 or 2; with 2, CRI of 'single' is [first second].
%
%   i13: value of i_1,3, only for typeI-SinglePanel-r19 ModeA with rank 5 to 8 (default 0)
if nargin < 3, assoc = ''; end
if nargin < 4, i13 = 0; end
type = opt('codebookType', 'typeI-SinglePanel');
P = opt('nPorts', 1);
ranks = opt('allowedRanks', 1:min(P,8));
nRI = numel(ranks);
sb = 2 + 2*opt('cqiBitsPerSubband', false);
clog2 = @(x) nextpow2(x);                              % ceil(log2(x)) for integers x >= 1

% Tables -6 to -6D
w.CRI = clog2(opt('nCsiRs', 1));
w.SSBRI = clog2(opt('nSsb', 1));
w.RSRP = 7;  w.dRSRP = 4;  w.SINR = 7;  w.dSINR = 4;  w.CapabilityIndex = 2;
w.MRI = clog2(opt('nCliRssi', 1));  w.CLIRSSI = 7;  w.dCLIRSSI = 4;
w.TimeInstance = clog2(opt('nrofTimeInstance', 1));
w.RSPAI = clog2(opt('nrofTransmissionOccasion', 0) + 1);
w.Ml = 0;

if strcmp(assoc, 'pair')                               % Table -3A
    assert(numel(rank) == 2, 'csi:rank', 'a resource pair needs two ranks');
    w.RI = min(2, clog2(size(opt('allowedRankCombinations', zeros(4,2)), 1))) * (P > 1);
    w.LI = [clog2(rank(1)) clog2(rank(2))] * (P > 1);
    w.CQI1 = 4;  w.CQI2 = 0;  w.SBCQI1 = sb;  w.SBCQI2 = 0;
    if opt('csiReportMode', 1) == 1, w.CRI = clog2(cfg.nPairs); else, w.CRI = clog2(sum(singles()) + cfg.nPairs); end
    [a1, a2] = pmi(rank(1));  [b1, b2] = pmi(rank(2));
    w.X1 = {a1, b1};  w.X2 = {a2, b2};
    return
end

assert(isscalar(rank) && rank >= 1 && rank <= min(P,8), 'csi:rank', 'rank does not fit the number of ports');
two = rank > 4;                                        % second transport block
switch type
    case 'typeI-SinglePanel'                           % Tables -3 and -3B
        if P == 1, w.RI = 0; elseif P == 2, w.RI = min(1, clog2(nRI)); elseif P == 4, w.RI = min(2, clog2(nRI));
        else, w.RI = clog2(nRI); end
        if strcmp(opt('reportQuantity',''), 'cri-RI-CQI') && isempty(assoc), w.RI = min(3, clog2(P)); end
    case 'typeI-SinglePanel-r19',            w.RI = clog2(nRI);  w.CRI = 0;           % Table -3C
    case 'typeI-MultiPanel',                 w.RI = min(2, clog2(nRI));               % Table -4
    case 'typeI-MultiPanel-r19',             w.RI = min(2, clog2(nRI));  w.CRI = 0;
    case {'typeII','typeII-PortSelection'},  w.RI = min(1, clog2(nRI));  w.CRI = 0;   % Table -5
        w.Ml = clog2(2*cfg.numberOfBeams - 1);
    otherwise, error('csi:codebook', 'codebookType %s is not in clause 6.3.1.1.2', type);
end
if ~startsWith(type, 'typeI-Single')
    assert(rank <= 4 - 2*startsWith(type, 'typeII'), 'csi:rank', 'rank %d is not in the table of %s', rank, type);
end
w.LI = min(2, clog2(rank));
w.CQI1 = 4;  w.CQI2 = 4*two;  w.SBCQI1 = sb;  w.SBCQI2 = sb*two;
if strcmp(assoc, 'single')                             % CRI of Table -3B
    M = singles();
    if opt('csiReportMode', 1) == 2
        w.nCri = sum(M) + cfg.nPairs;  w.CRI = clog2(w.nCri);
    elseif opt('numberOfSingleTRP', 0) == 2
        w.CRI = [clog2(M(1)) clog2(M(2))];
    else
        w.CRI = clog2(sum(M));
    end
end
[w.X1, w.X2] = pmi(rank);

    function v = opt(name, default)
        v = default;
        if isfield(cfg, name) && ~isempty(cfg.(name)), v = cfg.(name); end
    end
    function M = singles()                             % M1, M2 of clause 6.3.1.1.2
        M = [cfg.K1 cfg.K2];
        if ~opt('sharedCMR', false)
            M = M - cfg.nPairs;
            g = opt('sharedPairGroup', 0);
            if cfg.nPairs == 2 && g > 0, M(g) = M(g) + 1; end
        end
    end
    function [X1, X2] = pmi(r)
        X1 = cell(0,2);  X2 = cell(0,2);
        if P == 1 || startsWith(type, 'typeII') || strcmp(opt('reportQuantity',''), 'cri-RI-CQI')
            return                                     % typeII PMI is in clause 6.3.2.1.2 only
        elseif P == 2
            X2 = {'i2', 3-r};  return
        end
        A = cfg.N1*cfg.O1;  B = cfg.N2*cfg.O2;  a = clog2(A);  b = clog2(B);
        mode = opt('codebookMode', 1);
        switch type
            case 'typeI-SinglePanel'                   % Table -1
                assert(P == 2*cfg.N1*cfg.N2, 'csi:ports', 'nPorts must be 2*N1*N2');
                assert(r <= 4 || P >= 8, 'csi:rank', 'rank above 4 needs 8 ports or more');
                i3 = [];  i2 = 1;
                if r <= 2
                    if mode == 2
                        a = clog2(A/2);
                        if cfg.N2 > 1, b = clog2(B/2); else, b = 0; end
                    end
                    i2 = 3 - r + 2*(mode == 2);
                    if r == 2, i3 = 1 + (P > 4); end
                elseif r <= 4
                    if P >= 16, a = clog2(A/2); end
                    i3 = 2*(P > 4);
                elseif r >= 7
                    if cfg.N1 == 4 && cfg.N2 == 1, a = clog2(A/2); end
                    if cfg.N1 > 2 && cfg.N2 == 2, b = clog2(B/2); end
                end
                X1 = {'i11', a; 'i12', b};
                if ~isempty(i3), X1(3,:) = {'i13', i3}; end
                X2 = {'i2', i2};
            case 'typeI-SinglePanel-r19'
                if ~strcmp(mode, 'ModeB')              % Table -1A
                    X1 = {'i11', a; 'i12', b};
                    if r >= 2, X1(3,:) = {'i13', 1 + (r <= 4)}; end
                    if i13 == 0, c = [clog2(cfg.N1) b]; else, c = [a clog2(cfg.N2)]; end
                    for m = 2:(r > 4)*(3 + (r > 6))
                        X1 = [X1; {sprintf('i11%d',m), c(1); sprintf('i12%d',m), c(2)}]; %#ok<AGROW>
                    end
                    X2 = {'i2', 1 + (r == 1)};
                else                                   % Table -1B
                    X1 = {'i11', clog2(cfg.O1*cfg.O2)};
                    if r <= 4
                        for m = 1:r, X1 = [X1; {sprintf('i12%d',m), clog2(cfg.N1*cfg.N2)}]; end %#ok<AGROW>
                    else
                        X1(2,:) = {'i12', clog2(nchoosek(cfg.N1*cfg.N2, 3 + (r > 6)))};
                    end
                    v = {2, [2 2], [2 2 2], [2 2 2 2], [1 1 2], [1 1 1], [1 2 1 1], [1 1 1 1]};
                    X2 = [compose('i2%d', 1:numel(v{r})); num2cell(v{r})].';
                end
            case 'typeI-MultiPanel'                    % Table -2
                assert(mode == 1 || cfg.Ng == 2, 'csi:panels', 'codebookMode 2 needs Ng = 2');
                X1 = {'i11', a; 'i12', b};
                if r >= 2
                    if cfg.N1*cfg.N2 > 2, i3 = 2; else, i3 = r == 2; end
                    X1(3,:) = {'i13', double(i3)};
                end
                for m = 1:max(cfg.Ng-1, mode), X1 = [X1; {sprintf('i14%d',m), 2}]; end %#ok<AGROW>
                if mode == 1, X2 = {'i2', 1 + (r == 1)}; else, X2 = {'i20', 1 + (r == 1); 'i21', 1; 'i22', 1}; end
            case 'typeI-MultiPanel-r19'                % Table -2A
                for m = 1:cfg.Ng
                    X1 = [X1; {sprintf('i11%d',m), a; sprintf('i12%d',m), b; sprintf('i13%d',m), 2}]; %#ok<AGROW>
                    X2 = [X2; {sprintf('i2%d',m), 1 + (r == 1)}]; %#ok<AGROW>
                end
                for m = 1:cfg.Ng-1, X1 = [X1; {sprintf('i14%d',m), 2}]; end %#ok<AGROW>
        end
    end
end
