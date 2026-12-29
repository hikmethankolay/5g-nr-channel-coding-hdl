function g = ulschMultiplex38212(p, gUlsch, gAck, gCsi1, gCsi2)
%ulschMultiplex38212 UL-SCH data and control multiplexing, TS 38.212 V20.0.0 clause 6.2.7
%   p: see ulschMuxConfig38212.  The other inputs are coded bits (column vectors, [] if absent).
%   gAck: coded HARQ-ACK, CG-UCI, UTO-UCI, UEIRI, or HARQ-ACK jointly coded with one of them (then p.cg = true).
%   g: multiplexed codeword.  Elements that no input fills are 0.
s = ulschPlace38212(p, [numel(gAck) numel(gCsi1) numel(gCsi2)]);
own = [s.own{:}];  ord = [s.ord{:}];  punct = [s.punct{:}];
assert(numel(gUlsch) == p.nlqm*nnz(own == 1), 'ulschMux:length', 'UL-SCH must have %d coded bits', p.nlqm*nnz(own == 1));
src = {gUlsch, gAck, gCsi1, gCsi2};
g = zeros(p.nlqm, numel(own));
for k = 1:4
    x = reshape(src{k}, p.nlqm, []);
    g(:, own == k) = x(:, ord(own == k));
end
x = reshape(gAck, p.nlqm, []);
g(:, punct > 0) = x(:, punct(punct > 0));               % step 5
g = g(:);
end
