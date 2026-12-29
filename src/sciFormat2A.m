function fields = sciFormat2A(cfg)
%sciFormat2A Fields of SCI format 2-A, TS 38.212 clause 8.4.1.1
%   cfg.cotSharingFlag: value of that field in SCI format 1-A (default 0 = 0 or absent)
%   cfg.mu: subcarrier spacing configuration, needed when cotSharingFlag = 1
fields = {
    'harqProcessNumber',     4
    'newDataIndicator',      1
    'redundancyVersion',     2
    'sourceID',              8
    'destinationID',         16
    'harqFeedbackEnabled',   1
    'castTypeIndicator',     2
    'csiRequest',            1};
if nargin > 0 && isfield(cfg, 'cotSharingFlag') && cfg.cotSharingFlag == 1
    fields = [fields; {
        'capc',                    2
        'cotSharingCastType',      2
        'cotSharingAdditionalID',  24
        'remainingCotDuration',    nextpow2(10*2^cfg.mu)}];
end
end
