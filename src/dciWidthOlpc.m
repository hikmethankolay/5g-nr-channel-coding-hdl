function w = dciWidthOlpc(c, sri)
%dciWidthOlpc Width of the open-loop power control parameter set indication
%   sri: width of the SRS resource indicator, which counts as present if it has at least one bit
dciWidthCheck(c, 'olpc_ParameterSet', 1:2);
w = c.p0_PUSCH_SetList * c.olpc_ParameterSet;
if sri > 0, w = min(w, 1); end
end
