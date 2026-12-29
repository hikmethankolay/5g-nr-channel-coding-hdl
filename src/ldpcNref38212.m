function [Nref, x] = ldpcNref38212(link, C, cfg)
%ldpcNref38212 Limited buffer size N_ref for LDPC rate matching, TS 38.212 clause 5.4.2.1
%   link: 'UL-SCH', 'DL-SCH' (also PCH), 'multicast' (DCI format 4_1, 4_2) or 'MCCH' (DCI format 4_0)
%   C   : number of code blocks of the transport block
%   cfg : struct, a missing field means not configured
%     nPRB            required. Largest number of PRBs over all configured bandwidth parts (UL for UL-SCH, DL for
%                     DL-SCH, the initial one if there is no other), or over all CFRs for multicast and MCCH
%     mcsTable        highest table configured in any bandwidth part: 'qam64' (default), 'qam256', 'qam1024' (DL-SCH)
%     maxMIMO_Layers, maxLayersUE (supported by the UE, used if no other parameter gives the layers)
%     multipanelScheme 'none', 'SDM' or 'SFN', maxMIMO_LayersforSFN, maxMIMO_LayersforSDM, maxRank, maxRankSFN,
%                     maxRankSDM: UL-SCH only
%     qam1024Only2Layers   the UE indicated pdsch-1024QAM-2MIMO-FR1
%   x   : the values in between: X, Qm, nPRB_LBRM, TBS_LBRM
%   Use Nref for DL-SCH always, for UL-SCH only if rateMatching = limitedBufferRM (otherwise Nref = Inf).
cfg = dciConfig38212(cfg, struct('nPRB',[], 'mcsTable','qam64', 'maxMIMO_Layers',0, 'maxLayersUE',1, ...
    'multipanelScheme','none', 'maxMIMO_LayersforSFN',0, 'maxMIMO_LayersforSDM',0, 'maxRank',0, 'maxRankSFN',0, ...
    'maxRankSDM',0, 'qam1024Only2Layers',false));
q = find(strcmp(cfg.mcsTable, {'qam64','qam256','qam1024'}));
assert(~isempty(q) && (q < 3 || strcmp(link,'DL-SCH')), 'ldpc:mcsTable', 'mcsTable %s is not possible for %s', cfg.mcsTable, link);
x.Qm = 4 + 2*q;
switch link
    case 'UL-SCH'
        sdm = strcmp(cfg.multipanelScheme,'SDM');  sfn = strcmp(cfg.multipanelScheme,'SFN');
        if cfg.maxMIMO_Layers > 0
            x.X = max([cfg.maxMIMO_Layers, sfn*cfg.maxMIMO_LayersforSFN, sdm*2*cfg.maxMIMO_LayersforSDM]);
        elseif cfg.maxRank > 0
            x.X = max([cfg.maxRank, sfn*cfg.maxRankSFN, sdm*2*cfg.maxRankSDM]);
        else
            x.X = cfg.maxLayersUE;
        end
    case 'DL-SCH'
        x.X = cfg.maxMIMO_Layers;
        if x.X == 0, x.X = cfg.maxLayersUE; end
        if q == 3 && cfg.qam1024Only2Layers && x.X > 2, x.Qm = 8; end
    case 'multicast', x.X = max(cfg.maxMIMO_Layers, 1);
    case 'MCCH',      x.X = 1;
    otherwise, error('ldpc:link', 'unknown link %s', link);
end
% The limit of 4 is stated for UL-SCH and DL-SCH. Multicast has at most 4 configurable layers anyway
x.X = min(x.X, 4);
n = [32 66 107 135 162 217 273];                       % Table 5.4.2.1-1
x.nPRB_LBRM = n(find([33 67 108 136 163 218 Inf] > cfg.nPRB, 1));

% Transport block size with N_RE = 156 n_PRB and code rate 948/1024. The rounding steps are those of TS 38.214
% clause 5.1.3.2 (V20.0.0), step 4 for N_info > 3824 and R > 1/4.
Ninfo = 156*x.nPRB_LBRM * 948/1024 * x.Qm * x.X;
s = 2^(floor(log2(Ninfo-24)) - 5);
Ninfo = max(3840, s*round((Ninfo-24)/s));
if Ninfo > 8424, Ct = ceil((Ninfo+24)/8424); else, Ct = 1; end
x.TBS_LBRM = 8*Ct*ceil((Ninfo+24)/(8*Ct)) - 24;
Nref = floor(3*x.TBS_LBRM / (2*C));                    % R_LBRM = 2/3
end
