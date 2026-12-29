function [ulsch, ack, csi1, csi2] = ulschDemultiplex38212(p, G, r)
%ulschDemultiplex38212 Receive side of TS 38.212 clause 6.2.7: soft values of one PUSCH codeword to four streams
%   p, G : as for ulschMuxConfig38212.  r: one soft value per coded bit, positive = bit 0.
%   Outputs: soft values of UL-SCH, HARQ-ACK (and/or CG-UCI), CSI part 1 and CSI part 2, in coded bit order.
%   A bit that was not sent, because HARQ-ACK overwrote it, gets 0 (unknown).
s = ulschPlace38212(p, G);
own = [s.own{:}];  ord = [s.ord{:}];  punct = [s.punct{:}];
assert(numel(r) == p.nlqm*numel(own), 'ulschMux:length', 'need %d soft values', p.nlqm*numel(own));
r = reshape(r, p.nlqm, []);
x = {zeros(p.nlqm, nnz(own == 1)), zeros(p.nlqm, G(1)/p.nlqm), zeros(p.nlqm, G(2)/p.nlqm), zeros(p.nlqm, G(3)/p.nlqm)};
x{2}(:, punct(punct > 0)) = r(:, punct > 0);
r(:, punct > 0) = 0;
for k = 1:4
    x{k}(:, ord(own == k)) = r(:, own == k);
end
ulsch = x{1}(:);  ack = x{2}(:);  csi1 = x{3}(:);  csi2 = x{4}(:);
end
