function fields = dciFormat4_0(cfg)
%dciFormat4_0 DCI format 4_0 (broadcast and RRC_INACTIVE multicast PDSCH), TS 38.212 clause 7.3.1.5.1
%   cfg.nRB: size of CORESET 0, or of the initial DL bandwidth part if there is no CORESET 0
cfg = dciConfig38212(cfg, struct('nRB',[]));
fields = {
    'frequencyDomainResourceAssignment', ceil(log2(cfg.nRB*(cfg.nRB+1)/2))
    'timeDomainResourceAssignment', 4
    'vrbToPrbMapping', 1
    'modulationAndCodingScheme', 5
    'redundancyVersion', 2
    'mcchChangeNotification', 2                           % reserved unless MCCH-RNTI or Multicast MCCH-RNTI
    'reserved', 14};
end
