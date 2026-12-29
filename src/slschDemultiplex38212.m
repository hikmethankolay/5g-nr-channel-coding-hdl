function [sci2, slsch] = slschDemultiplex38212(y, gSci2, nLayers, qmSci2)
%slschDemultiplex38212 Receive side of TS 38.212 clauses 8.2.1 and 8.4.5, bit-exact with slsch_demux_hdl
%   y: soft values of the codeword, integers in [-32,31], positive = bit 0, after descrambling
%   gSci2: number of coded second-stage SCI bits.  nLayers: 1 or 2.  qmSci2: modulation order of the SCI
%   With two layers the second layer repeats the SCI symbols (the placeholders of the transmitter):
%   both soft values are added and clipped to [-32,31].
assert(ismember(nLayers, [1 2]), 'slsch:layers', 'sidelink has 1 or 2 layers');
assert(mod(gSci2, qmSci2) == 0, 'slsch:length', 'G^SCI2 must be a multiple of its modulation order');
s = reshape(y(1:nLayers*gSci2), qmSci2, nLayers, []);
sci2 = reshape(max(min(sum(s, 2), 31), -32), [], 1);
slsch = y(nLayers*gSci2+1:end);
end
