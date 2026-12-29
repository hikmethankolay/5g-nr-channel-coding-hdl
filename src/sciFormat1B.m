function fields = sciFormat1B(cfg)
%sciFormat1B Fields of SCI format 1-B (dedicated SL PRS pool), TS 38.212 clause 8.3.1.2
%   cfg: RRC parameters of TS 38.331 with '-' written as '_'. A missing optional field = not configured.
%   sl_SRC_ID_LenDedicatedSL_PRS_RP: 12 or 24
%   sl_MaxNumPerReserveDedicatedSL_PRS_RP: 2 or 3
%   sl_PRS_ResourcesDedicatedSL_PRS_RP: list of SL PRS resources in a slot (its length matters)
%   sl_NumReservedBitsSCI1B_DedicatedSL_PRS_RP: number of reserved bits
%   optional: sl_PRS_ResourceReservePeriodList (its length matters),
%             sl_SCI_basedSL_PRS_TxTriggerSCI1_B (its presence matters)
three = cfg.sl_MaxNumPerReserveDedicatedSL_PRS_RP == 3;
assert(three || cfg.sl_MaxNumPerReserveDedicatedSL_PRS_RP == 2, 'sci:reserve', 'reservations must be 2 or 3');
assert(ismember(cfg.sl_SRC_ID_LenDedicatedSL_PRS_RP, [12 24]), 'sci:srcId', 'source ID has 12 or 24 bits');
period = 0;
if isfield(cfg, 'sl_PRS_ResourceReservePeriodList')
    period = nextpow2(numel(cfg.sl_PRS_ResourceReservePeriodList));
end
fields = {
    'priority',                  3
    'sourceID',                  cfg.sl_SRC_ID_LenDedicatedSL_PRS_RP
    'destinationID',             24
    'castTypeIndicator',         2
    'resourceReservationPeriod', period
    'timeResourceAssignment',    5 + 4*three
    'resourceIDIndication',      nextpow2(numel(cfg.sl_PRS_ResourcesDedicatedSL_PRS_RP)^(1+three))  % ceil(2*log2(n)) for 3
    'slPrsRequest',              double(isfield(cfg, 'sl_SCI_basedSL_PRS_TxTriggerSCI1_B'))
    'reserved',                  cfg.sl_NumReservedBitsSCI1B_DedicatedSL_PRS_RP};
end
