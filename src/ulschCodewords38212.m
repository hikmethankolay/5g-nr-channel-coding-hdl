function [T, order, n] = ulschCodewords38212(p, G, imcs)
%ulschCodewords38212 Configuration of ulsch_mux_hdl for a PUSCH with two transport blocks, TS 38.212 V20.0.0 clause 6.2.7
%   p, G   : as in ulschMuxConfig38212, but p.nlqm has two values. gAckRvd and G belong to codeword n
%   imcs   : [I_MCS of the first, I_MCS of the second transport block] of the initial PUSCH
%   n      : codeword that carries all UCI: the one with the highest I_MCS, the first one if they are equal
%   T, order : 1-by-2 cells, results of ulschMuxConfig38212 for each codeword. The other codeword is only data
%   Call it with G = [] to get n alone: the lengths (uciPuschLengths38212) need nLayers, Qm and sumKr of n.
n = 1 + (imcs(2) > imcs(1));  T = cell(1,2);  order = T;
if isempty(G), return, end
for k = 1:2
    q = p;  q.nlqm = p.nlqm(k);  g = G;
    if k ~= n, q.oAck = 0;  q.gAckRvd = 0;  q.cg = false;  g = [0 0 0]; end
    [T{k}, order{k}] = ulschMuxConfig38212(q, g);
end
end
