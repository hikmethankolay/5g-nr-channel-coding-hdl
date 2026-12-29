function fields = sciFormat1A(cfg)
%sciFormat1A Fields of SCI format 1-A, TS 38.212 clause 8.3.1.1, for packFields38212
%   cfg: RRC parameters of TS 38.331 with '-' written as '_'. A missing optional field = not configured.
%   sl_NumSubchannel, sl_MaxNumPerReserve (2 or 3), sl_PSSCH_DMRS_TimePatternList, sl_NumReservedBits: required
%   sl_TransmissionStructureForPSCCHandPSSCH: "contiguousRB" or "interlaceRB"
%   nRBset: number of RB sets in the resource pool, required for "interlaceRB"
%   sl_MultiReserveResource (its presence counts) with sl_ResourceReservePeriodList
%   sl_Additional_MCS_Table: string array with the one or two configured tables
%   sl_PSFCH_Period: 0, 1, 2 or 4 slots.  sl_IndicationUE_B: "enabled" or "disabled"
%   For the lists only the number of entries matters.
three = cfg.sl_MaxNumPerReserve == 3;
assert(three || cfg.sl_MaxNumPerReserve == 2, 'sci:reserve', 'sl_MaxNumPerReserve must be 2 or 3');
structure = isfield(cfg, 'sl_TransmissionStructureForPSCCHandPSSCH');
ueB = isfield(cfg, 'sl_IndicationUE_B') && cfg.sl_IndicationUE_B == "enabled";

freq = riv(cfg.sl_NumSubchannel, three);                % Y, sub-channel allocation
if structure && cfg.sl_TransmissionStructureForPSCCHandPSSCH == "interlaceRB"
    freq = riv(cfg.nRBset, three) + freq;               % X MSBs, RB set allocation
end
period = 0;
if isfield(cfg, 'sl_MultiReserveResource'), period = nextpow2(numel(cfg.sl_ResourceReservePeriodList)); end
mcsTable = 0;
if isfield(cfg, 'sl_Additional_MCS_Table'), mcsTable = numel(string(cfg.sl_Additional_MCS_Table)); end
psfch = isfield(cfg, 'sl_PSFCH_Period') && ismember(cfg.sl_PSFCH_Period, [2 4]);
reserved = cfg.sl_NumReservedBits - structure - ueB;    % the three cases of the clause
assert(reserved >= 0, 'sci:reserved', 'sl_NumReservedBits is too small for the flags that use it');

fields = {
    'priority',                       3
    'frequencyResourceAssignment',    freq
    'timeResourceAssignment',         5 + 4*three
    'resourceReservationPeriod',      period
    'dmrsPattern',                    nextpow2(numel(cfg.sl_PSSCH_DMRS_TimePatternList))
    'secondStageSciFormat',           2
    'betaOffsetIndicator',            2
    'numberOfDmrsPort',               1
    'modulationAndCodingScheme',      5
    'additionalMcsTableIndicator',    mcsTable
    'psfchOverheadIndication',        double(psfch)
    'reserved',                       reserved
    'cotSharingFlag',                 double(structure)
    'conflictInformationReceiverFlag',double(ueB)};
end
function w = riv(n, three)
% ceil(log2(.)) of the number of allocations for 2 or 3 reservations
if three, w = nextpow2(n*(n+1)*(2*n+1)/6); else, w = nextpow2(n*(n+1)/2); end
end
