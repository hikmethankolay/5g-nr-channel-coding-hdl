function [g1, g2] = pucchDemultiplex38212(g, G1, p)
%pucchDemultiplex38212 Receive side of TS 38.212 clause 6.3.1.6, inverse of pucchMultiplex38212
%   g: bits or soft values in transmission order.  G1: length of the first sequence.  p: see pucchMultiplex38212.
x = zeros(numel(g), 1);
x(pucchMultiplex38212(1:G1, G1+1:numel(g), p)) = g(:);
g1 = x(1:G1);  g2 = x(G1+1:end);
end
