function L = uciPuschLengths38212(p, o, beta)
%uciPuschLengths38212 Coded symbols and rate matching lengths of UCI on PUSCH, TS 38.212 V20.0.0 clause 6.3.2.4
%   p.mUlsch, p.dmrs, p.nHop1, p.ulsch: as in ulschMuxConfig38212 (of this repetition or this slot)
%   p.nLayers, p.Qm      : of the codeword that carries UCI
%   p.alpha              : higher layer parameter scaling
%   p.sumKr              : with UL-SCH, sum of the code block sizes K_r (0 for blocks that CBGTI excludes)
%   p.R                  : without UL-SCH, target code rate
%   p.numberOfSlotsTBoMS : optional, default 1
%   p.mUciNominal        : only for repetition type B with UL-SCH: UCI resource elements per symbol of the
%                          nominal repetition without segmentation (0 for DM-RS symbols)
%   o.ack, o.cg, o.csi1, o.csi2 : payload sizes in bits, 0 if absent. o.cg is CG-UCI, UTO-UCI or UEIRI
%   beta                 : offsets, same fields. HARQ-ACK jointly coded with CG-UCI uses beta.ack
%   L.Q, L.E, L.C, L.Er  : fields ack, cg, csi1, csi2: symbols per layer Q', coded bits E_UCI, code blocks
%                          and coded bits per block. Joint HARQ-ACK and CG-UCI is in ack, and cg is 0
%   L.gAckRvd            : coded bits reserved for HARQ-ACK, input of ulschMuxConfig38212
%   L.csi2Fits           : false if some of CSI part 2 has to be omitted, see csiPart2Omit38214
mUci = p.mUlsch(:).' .* ~p.dmrs(:).';  total = sum(mUci);  nlqm = p.nLayers*p.Qm;
k = find(p.dmrs, 1);
l0 = k - 1 + find(~p.dmrs(k:end), 1);                   % first symbol after the first DM-RS symbols
Ns = 1;  if isfield(p,'numberOfSlotsTBoMS'), Ns = p.numberOfSlotsTBoMS; end
typeB = p.ulsch && isfield(p,'mUciNominal');
if typeB, ref = sum(p.mUciNominal); else, ref = total; end
joint = o.ack > 0 && o.cg > 0;
assert(o.cg == 0 || p.ulsch, 'uciPusch:cg', 'clause 6.3.2.4 has formulas for CG-UCI only with UL-SCH');

% First terms of the minimum in every formula, and the limits by scaling
if p.ulsch, demand = @(O, b) ceilTol((O + crcLen(O)) * b * ref * Ns, p.sumKr);
else, demand = @(O, b) ceilTol((O + crcLen(O)) * b, p.R*p.Qm); end
if typeB
    ackMax = min(ceilTol(p.alpha*ref, 1), total);  csiMax = ackMax;
else
    ackMax = ceilTol(p.alpha*sum(mUci(l0:end)), 1);
    if p.ulsch, csiMax = ceilTol(p.alpha*total, 1); else, csiMax = total; end
end

Q = struct('ack',0, 'cg',0, 'csi1',0, 'csi2',0);
% The formulas for CG-UCI have no variant for repetition type B: always the resource elements of the PUSCH itself
cgDemand = @(O, b) ceilTol((O + crcLen(O)) * b * total * Ns, p.sumKr);  cgMax = ceilTol(p.alpha*sum(mUci(l0:end)), 1);
if joint,          Q.ack = min(cgDemand(o.ack + o.cg, beta.ack), cgMax);     % 6.3.2.4.1.5
elseif o.ack > 0,  Q.ack = min(demand(o.ack, beta.ack), ackMax);             % 6.3.2.4.1.1
elseif o.cg > 0,   Q.cg = min(cgDemand(o.cg, beta.cg), cgMax);               % 6.3.2.4.1.4
end
L.gAckRvd = 0;  L.csi2Fits = true;  before1 = Q.ack + Q.cg;  before2 = before1;
if o.ack <= 2 && o.cg == 0
    b = 0;  if isfield(beta,'ack'), b = beta.ack; end
    L.gAckRvd = nlqm*min(demand(2, b), ackMax);
    q = p;  q.oAck = o.ack;  q.nlqm = nlqm;  q.gAckRvd = L.gAckRvd;
    s = ulschPlace38212(q, [0 0 0]);
    before1 = sum(s.nRvd);  before2 = 0;                % reserved elements count for CSI part 1 only
end
if o.csi1 > 0                                           % 6.3.2.4.1.2
    Q.csi1 = csiMax - before1;
    if p.ulsch || o.csi2 > 0, Q.csi1 = min(demand(o.csi1, beta.csi1), Q.csi1); end
end
if o.csi2 > 0                                           % 6.3.2.4.1.3
    Q.csi2 = csiMax - before2 - Q.csi1;
    if p.ulsch
        need = demand(o.csi2, beta.csi2);  L.csi2Fits = need <= Q.csi2;  Q.csi2 = min(need, Q.csi2);
    else                                                % code rate below c_T = R/beta, TS 38.214 clause 5.2.3
        L.csi2Fits = (o.csi2 + crcLen(o.csi2))*beta.csi2 < nlqm*Q.csi2*p.R*(1 - 1e-9);
    end
end
A = o;  if joint, A.ack = o.ack + o.cg;  A.cg = 0; end
for f = {'ack','cg','csi1','csi2'}
    x = f{1};
    Q.(x) = max(Q.(x), 0);                              % nothing left over: the type is not sent
    L.E.(x) = nlqm*Q.(x);
    L.C.(x) = (A.(x) > 0) + (A.(x) >= 1013 || (A.(x) >= 360 && L.E.(x) >= 1088));    % clause 5.2.1
    L.Er.(x) = floor(L.E.(x)/max(L.C.(x),1));
end
L.Q = Q;
end
function L = crcLen(O)
% Clause 6.3.1.2.1; 0 for the small block codes (6.3.2.4.2)
L = 11*(O >= 20) + 6*(O >= 12 && O <= 19);
end
function y = ceilTol(num, den)
% ceil(num/den) that does not round up because of binary representation errors in beta, alpha or R (about 1e-15).
% The tolerance must stay below the smallest real fraction, 1/(40*sum K_r)
y = ceil(num/den - 1e-13*max(1, num/den));
end
