function fields = dciFormat4_1(cfg)
%dciFormat4_1 DCI format 4_1 (multicast PDSCH), TS 38.212 clause 7.3.1.5.2
%   cfg.nRB: size of CORESET 0, or of the initial DL bandwidth part if there is no CORESET 0
cfg = dciConfig38212(cfg, struct('nRB',[]));
fields = {
    'frequencyDomainResourceAssignment', ceil(log2(cfg.nRB*(cfg.nRB+1)/2))
    'timeDomainResourceAssignment', 4
    'vrbToPrbMapping', 1
    'modulationAndCodingScheme', 5
    'newDataIndicator', 1
    'redundancyVersion', 2
    'harqProcessNumber', 4
    'downlinkAssignmentIndex', 2
    'pucchResourceIndicator', 3
    'pdschToHarqFeedbackTimingIndicator', 3
    'reserved', 3};
end
