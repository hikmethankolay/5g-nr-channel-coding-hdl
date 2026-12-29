function [T, order] = ulschMuxConfig38212(p, G)
%ulschMuxConfig38212 Configuration of ulsch_mux_hdl for one PUSCH codeword, TS 38.212 V20.0.0 clause 6.2.7
%   p.mUlsch   : resource elements for data in each PUSCH symbol, without DM-RS and PT-RS
%   p.dmrs     : true for each symbol that carries DM-RS
%   p.nlqm     : layers * modulation order of the codeword
%   p.nHop1    : number of symbols in the first hop, 0 without frequency hopping
%   p.oAck     : number of HARQ-ACK information bits
%   p.gAckRvd  : coded bits reserved for HARQ-ACK (clause 6.3.2.4.2.1 with O_ACK = 2)
%   p.ulsch    : true if UL-SCH data is present
%   p.cg       : optional, true if CG-UCI, UTO-UCI or UEIRI is present, alone or jointly coded with HARQ-ACK
%   G          : coded bits of [HARQ-ACK and/or CG-UCI, CSI part 1, CSI part 2]
%   T          : one row per start of the core (rows with M = 0 are skipped):
%                [M, dRvd, mRvd, dAck, mAck, dCsi1, mCsi1, dCsi2, mCsi2]. Each type takes m resource
%                elements, d apart, counted over the elements that are still available to it.
%                One row is one OFDM symbol, except where the UCI of the first hop runs over into a
%                symbol of the second hop: that symbol is cut into runs with a single owner.
%   order      : for each column of G, the order in which the core reads the groups of nlqm coded bits.
%                It is 1, 2, 3, ... except in those overrun cases.
s = ulschPlace38212(p, G);
T = zeros(0,9);
for l = 1:numel(s.own)
    if ~s.multi(l), T = [T; s.T(l,:)]; continue, end %#ok<AGROW>
    key = s.own{l} + 8*(s.punct{l} > 0);
    e = [find(diff(key)) numel(key)];                   % last element of each run
    m = diff([0 e]).';  k = key(e).';  o = ones(size(m));
    T = [T; m, o, m.*(k >= 8), o, m.*(k >= 8 | k == 2), o, m.*(k == 3), o, m.*(mod(k,8) == 4)]; %#ok<AGROW>
end
own = [s.own{:}];  ord = [s.ord{:}];  punct = [s.punct{:}];
order = {[ord(own == 2), punct(punct > 0)], ord(own == 3), ord(own == 4)};
end
