function s = uciPuschSequences38212(u, p, b)
%uciPuschSequences38212 UCI bit sequences on PUSCH, TS 38.212 V20.0.0 clauses 6.3.2.1.1 to 6.3.2.1.5
%   A PUSCH has three places for UCI: that of HARQ-ACK, of CSI part 1 and of CSI part 2. This function
%   decides which bits go to which place, and with which beta offset. The rest of the chain
%   (uciPuschLengths38212, uciEncode38212, ulschMultiplex38212) does not need to know about priorities.
%   u: bit vectors, a missing or empty field means "not sent"
%     ack0, ack1 : HARQ-ACK with priority index 0 and 1
%     cg         : CG-UCI or UTO-UCI bits
%     ueiri      : UEIRI bits of ueiriBits38212, coded together with HARQ-ACK of the same priority if there is any
%     csi1, csi2 : CSI part 1 and part 2
%   p.priority   : priority index of the PUSCH, 0 (default) or 1. The CG-UCI has the same one
%   p.ulsch      : true if the PUSCH carries UL-SCH
%   b: beta offsets. ack, csi1, csi2, cg, and for different priority indexes ack0 = beta^HARQ-ACK,0 and
%      ack1 = beta^HARQ-ACK,1. Only the ones in use are needed
%   s.bits : 1-by-3 cell with the sequences a for the three places
%   s.o, s.beta : inputs of uciPuschLengths38212
%      With ueiri, beta.ack is used for the HARQ-ACK place (TS 38.213 clause 9.3). See betaOffset38213
%   s.oAck, s.cg : p.oAck and p.cg of ulschMuxConfig38212
[ack0, ack1, cg, csi1, csi2] = deal(bitsOf('ack0'), bitsOf('ack1'), bitsOf('cg'), bitsOf('csi1'), bitsOf('csi2'));
ueiri = bitsOf('ueiri');
assert(isempty(cg) || isempty(ueiri), 'uciPusch:ueiri', 'only one of CG-UCI, UTO-UCI and UEIRI can be in a PUSCH');
prio = 0;  if isfield(p,'priority'), prio = p.priority; end
none = zeros(0,1);  has = @(x) ~isempty(x);
assert(~has(csi2) || has(csi1), 'uciPusch:csi', 'CSI part 2 needs CSI part 1');
if prio == 0, same = ack0;  other = ack1; else, same = ack1;  other = ack0; end
drop2 = @() assert(~has(csi2), 'uciPusch:csi', 'CSI part 2 is not sent in this combination of priorities');
assert(~has(ueiri) || ~has(other), 'uciPusch:ueiri', 'clause 6.3.2.1.5 has no UEIRI');
n1 = 'csi1';  n2 = 'csi2';  nAck = 'ack';
if ~has(other)                                          % 6.3.2.1.1, .3, .3A, .4: one priority index
    ack = pad(same);
elseif prio == 0 && ~has(ack0) && ~has(cg)              % 6.3.2.1.5, priority 1 HARQ-ACK on a priority 0 PUSCH
    ack = ack1;  nAck = 'ack1';
    if isscalar(ack), ack = pad(ack); end
elseif prio == 1                                        % priority 0 HARQ-ACK on a priority 1 PUSCH, with or
    drop2();  ack = ack1;                               % without priority 1 HARQ-ACK and CG-UCI
    if has(csi1), csi2 = ack0;  n2 = 'ack0'; else, csi1 = ack0;  n1 = 'ack0'; end
else                                                    % priority 1 HARQ-ACK, and priority 0 HARQ-ACK and/or
    drop2();  ack = ack1;  nAck = 'ack1';               % CG-UCI, on a priority 0 PUSCH
    csi2 = csi1;  n2 = 'csi1';                          % CSI part 1 moves to the place of CSI part 2
    csi1 = [cg; ack0];  n1 = 'ack';  if ~has(ack0), n1 = 'cg'; end
    cg = none;
end
nCg = 'cg';  if has(ueiri), cg = ueiri;  nCg = 'ack'; end
s.bits = {[cg; ack], csi1, csi2};
s.o = struct('ack', numel(ack), 'cg', numel(cg), 'csi1', numel(csi1), 'csi2', numel(csi2));
s.beta = struct('ack', beta(nAck), 'cg', beta(nCg), 'csi1', beta(n1), 'csi2', beta(n2));
s.oAck = numel(ack);  s.cg = has(cg);

    function x = bitsOf(name)
        x = zeros(0,1);  if isfield(u, name), x = double(u.(name)(:)); end
    end
    function a = pad(a)
        if ~p.ulsch && has(csi1) && ~has(csi2), a(end+1:2,1) = 0; end
    end
    function v = beta(name)
        v = 0;  if isfield(b, name), v = b.(name); end
    end
end
