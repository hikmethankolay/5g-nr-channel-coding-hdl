function w = dciWidthMimo(c)
%dciWidthMimo Widths of the multiple antenna fields that formats 0_1 and 0_2 share
%   c: fields 'uplink' and 'panels' of dciWidthDefaults, p0_PUSCH_SetList and olpc_ParameterSet
dciWidthCheck(c, 'multipanelScheme', {'none','SDM','SFN'}, 'PTRS_UplinkConfig', 0:2);
w.tpIndicator = double(c.dynamicTransformPrecoderFieldPresence && ~c.monitorOnlySP_CSI_RNTI);
w.srsSet = 2*(numel(c.nSRS) == 2 && ~c.twoCoresetPools && ~strcmp(c.txConfig,'none'));
[w.sri, w.sri2] = dciWidthSri(c);
w.precoding  = dciWidthPrecoding(c, false);
w.precoding2 = dciWidthPrecoding(c, true);
w.antennaPorts = dciWidthAntennaPorts(c.dmrs, 'UL');
tp = dciWidthAntennaPorts(c.dmrs, 'UL-TP');
if w.tpIndicator, w.antennaPorts = max(w.antennaPorts, tp); elseif c.transformPrecoder, w.antennaPorts = tp; end
[w.ptrs, w.ptrs2] = dciWidthPtrs(c);
w.dmrsInit = double(~c.transformPrecoder || w.tpIndicator);
w.olpc = dciWidthOlpc(c, w.sri);
end
