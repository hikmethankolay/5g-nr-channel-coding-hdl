function T = pucchMuxConfig38212(G1, p)
%pucchMuxConfig38212 Configuration of ulsch_mux_hdl for the multiplexing of TS 38.212 clause 6.3.1.6
%   G1: number of coded bits of the first sequence.  p: as in pucchMultiplex38212, format 3 or 4.
%   T: one row per UCI symbol, the ports m, rvd_d, rvd_m, ack_d, ack_m, csi1_d, csi1_m, csi2_d, csi2_m.
%   The first sequence goes to the csi1 input, the second to csi2, with nlqm = p.Qm and ulsch_en = 0.
[set, nRe] = pucchSymbolSets38212(p);
left = G1/p.Qm;  n = zeros(numel(set),1);              % resource elements of the first sequence
for i = 1:3                                            % fill the sets one after the other
    l = find(set == i);  now = min(left, numel(l)*nRe);
    n(l) = floor(now/max(numel(l),1)) + ((1:numel(l)) <= mod(now, max(numel(l),1)));
    left = left - now;
end
o = ones(size(n));  z = zeros(size(n));
T = [nRe*o, o, z, o, z, o, n, o, nRe-n];
end
