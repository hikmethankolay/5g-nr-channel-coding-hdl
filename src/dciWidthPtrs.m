function [w, w2] = dciWidthPtrs(c)
%dciWidthPtrs Widths of the PTRS-DMRS association fields of formats 0_1 and 0_2
%   c: fields 'uplink' and 'panels' of dciWidthDefaults
%   The clause lists the widths per value of the SRS resource set indicator. The field position must not
%   depend on that value, so where the cases differ the larger width is used.
w = 0;  w2 = 0;
none = strcmp(c.multipanelScheme, 'none');
two = numel(c.nSRS) == 2 && ~c.twoCoresetPools;        % SRS resource set indicator present
if c.PTRS_UplinkConfig == 0 || (c.transformPrecoder && ...
        ~(c.dynamicTransformPrecoderFieldPresence && ~c.monitorOnlySP_CSI_RNTI)), return, end
if none && (c.maxRank == 1 || c.maxMIMO_Layers == 1), return, end
if (c.maxRank == 1 && c.maxRankSFN == 1) || (c.maxMIMO_Layers == 1 && c.maxMIMO_LayersforSFN == 1), return, end
if c.maxNrofPorts_SDM == 2 && ((c.maxRank == 1 && c.maxRankSDM == 1) || ...
        (c.maxMIMO_Layers == 1 && c.maxMIMO_LayersforSDM == 1)), return, end
layers = max(c.maxRank, c.maxMIMO_Layers);
three = max(c.nrofSRS_Ports) == 3;
w = 2;
if three && c.PTRS_UplinkConfig == 2 && (none || ~two), w = 1; end
if layers > 4 && c.PTRS_UplinkConfig == 2 && ~two && none, w = 4; end
if two && none
    if three && c.PTRS_UplinkConfig == 2, w2 = 1;
    elseif layers > 2,                    w2 = 2;
    end
end
end
