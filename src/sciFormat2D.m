function fields = sciFormat2D(cfg)
%sciFormat2D Fields of SCI format 2-D (shared SL PRS pool), TS 38.212 clause 8.4.1.4
%   cfg.embeddedSciFormat: value of that field, 0 (SCI format 2-A) or 1 (2-B)
%   cfg.sl_PRS_ResourcesSharedSL_PRS_RP: list of SL PRS resource IDs in a slot (its length matters)
%   optional: sl_SCI_basedSL_PRS_TxTriggerSCI2_D (its presence matters), and the fields of sciFormat2A
%   'Embedded SCI format payload' is returned as the fields of the embedded format and its padding.
A = sciFormat2A(cfg);  B = sciFormat2B();
big = max(sum([A{:,2}]), sum([B{:,2}]));
switch cfg.embeddedSciFormat
    case 0, payload = A;
    case 1, payload = B;
    otherwise, error('sci:embedded', 'embedded SCI format %d is reserved', cfg.embeddedSciFormat);
end
fields = [{
    'slPrsResourceID',     nextpow2(numel(cfg.sl_PRS_ResourcesSharedSL_PRS_RP))
    'slPrsRequest',        double(isfield(cfg, 'sl_SCI_basedSL_PRS_TxTriggerSCI2_D'))
    'embeddedSciFormat',   2}; payload; {'padding', big - sum([payload{:,2}])}];
end
