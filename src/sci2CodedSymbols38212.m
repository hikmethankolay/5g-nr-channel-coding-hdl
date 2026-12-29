function [Q, G] = sci2CodedSymbols38212(p)
%sci2CodedSymbols38212 Coded symbols Q'_SCI2 and bits G^SCI2 of the second-stage SCI, TS 38.212 clause 8.4.4
%   p.oSci2     : payload bits without CRC
%   p.betaOffset: beta_offset of the second-stage SCI (sciInterpret38212 gives it)
%   p.Qm        : modulation order of the second-stage SCI
%   p.R1024     : target code rate x 1024 of the MCS in SCI format 1-A (TS 38.214)
%   p.sl_Scaling: alpha
%   p.nPrb, p.nDmrs, p.sl_TimeResourcePSCCH, p.sl_FreqResourcePSCCH, optional p.ptrs, p.pscchPrb, p.lD:
%                 resources of PSSCH, see psschResourceMap38211. They give M_sc(l) and gamma.
%                 Default lD = nSh + 1 minus the PSFCH symbols counted below. Set it when the slot differs,
%                 for example PSFCH overhead is indicated but this slot has none, or the second starting symbol
%   p.nSh       : N_symb^sh = sl_LengthSymbols - 2 (or sl_NumRefSymbolLength - 2)
%   p.sl_PSFCH_Period (default 0), p.psfchOverheadIndication (default 0)
%   p.nSlPrs    : numSym-SL-PRS-2ndStageSCI, only for SCI format 2-D (default 0)
p = setDefault(setDefault(setDefault(p, 'sl_PSFCH_Period'), 'psfchOverheadIndication'), 'nSlPrs');
switch p.sl_PSFCH_Period
    case 0,     nPsfch = 0;
    case 1,     nPsfch = 3;
    case {2,4}, nPsfch = 3*p.psfchOverheadIndication;
    otherwise,  error('sci2:psfch', 'sl_PSFCH_Period must be 0, 1, 2 or 4');
end
nSym = p.nSh - nPsfch - p.nSlPrs;
if isfield(p, 'pscchPrb'), nPscch = numel(p.pscchPrb); else, nPscch = p.sl_FreqResourcePSCCH; end
total = 12*(nSym*p.nPrb - min(nSym, p.sl_TimeResourcePSCCH)*nPscch);
% Integer numerators, so that ceil sees an exact quotient whenever there is one
Q = min(ceil((p.oSci2 + 24)*p.betaOffset*1024 / (p.Qm*p.R1024)), ceil(round(100*p.sl_Scaling)*total/100));
assert(Q > 0, 'sci2:space', 'PSCCH leaves no element for the second-stage SCI');
if ~isfield(p, 'lD'), p.lD = p.nSh + 1 - nPsfch; end
edge = cumsum(psschResourceMap38211(p));
last = find(edge >= Q, 1);
assert(~isempty(last), 'sci2:space', 'PSSCH has fewer than the %d free elements needed', Q);
gamma = edge(last) - Q;
Q = Q + gamma;
G = Q*p.Qm;
assert(G <= 4096, 'sci2:length', 'G = %d, a UE is not expected to have more than 4096', G);
end
function p = setDefault(p, f)
if ~isfield(p, f), p.(f) = 0; end
end
