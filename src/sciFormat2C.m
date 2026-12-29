function fields = sciFormat2C(cfg)
%sciFormat2C Fields of SCI format 2-C (inter-UE coordination), TS 38.212 clause 8.4.1.3
%   cfg.providingRequestingIndicator: value of that field, 0 (providing) or 1 (requesting)
%   cfg.mu: subcarrier spacing configuration.  cfg.sl_NumSubchannel: number of sub-channels
%   optional: sl_TransmissionStructureForPSCCHandPSSCH with nRBset, sl_MultiReserveResource with
%             sl_ResourceReservePeriodList (see sciFormat1A), sl_DetermineResourceType ("uea" or "ueb")
%   The clause has one field 'Resource combinations' of 2*(...) bits, up to 64. It is returned as two
%   equal halves, because packFields38212 holds values in doubles (53 bits). The bits are the same.
%   For the same reason, and for the 32-bit values of field_packer_hdl, padding is split in two.
N = cfg.sl_NumSubchannel;
interlace = isfield(cfg, 'sl_TransmissionStructureForPSCCHandPSSCH') && ...
    cfg.sl_TransmissionStructureForPSCCHandPSSCH == "interlaceRB";
period = 0;
if isfield(cfg, 'sl_MultiReserveResource'), period = nextpow2(numel(cfg.sl_ResourceReservePeriodList)); end
slot = 10 + nextpow2(10*2^cfg.mu);
comb = nextpow2(N*(N+1)*(2*N+1)/6) + 9 + period;
rbSet = 0;
if interlace
    R = cfg.nRBset;  rbSet = nextpow2(R);
    comb = comb + nextpow2(R*(R+1)*(2*R+1)/6);
end
common = {
    'harqProcessNumber',              4
    'newDataIndicator',               1
    'redundancyVersion',              2
    'sourceID',                       8
    'destinationID',                  16
    'harqFeedbackEnabled',            1
    'csiRequest',                     1
    'providingRequestingIndicator',   1};
providing = {
    'resourceCombinationsMsbHalf',    comb
    'resourceCombinationsLsbHalf',    comb
    'firstResourceLocation',          8
    'referenceSlotLocation',          slot
    'resourceSetType',                1
    'lowestSubchannelIndices',        2*nextpow2(N)
    'lowestRbSetIndices',             2*rbSet};
if cfg.providingRequestingIndicator == 0
    fields = [common; providing];
    return
end
requesting = {
    'priority',                       3
    'numberOfSubchannels',            nextpow2(N)
    'numberOfRbSets',                 rbSet
    'resourceReservationPeriod',      period
    'resourceSelectionWindowLocation',2*slot
    'resourceSetType',                double(isfield(cfg, 'sl_DetermineResourceType') && cfg.sl_DetermineResourceType == "ueb")};
pad = sum([providing{:,2}]) - sum([requesting{:,2}]);   % same size as the providing variant
fields = [common; requesting; {'padding1', min(pad,32); 'padding2', max(pad-32,0)}];
end
