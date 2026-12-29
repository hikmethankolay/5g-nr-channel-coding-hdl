function f = cgUciFields38212(cfg)
%cgUciFields38212 CG-UCI fields, TS 38.212 V20.0.0 Table 6.3.2.1.3-1. f: n-by-2 cell {name, width}
%   cfg, a missing field means "not configured":
%   nrofHARQProcesses_v1700, cgCOTSharingOffset, ulToDLCOTSharingEDThreshold, semiStaticChannelAccessConfigUE :
%                       true if configured
%   cgCOTSharingList  : number of combinations C in the list
%   fr2_2             : true in frequency range 2-2
on = @(n) isfield(cfg, n) && ~isempty(cfg.(n)) && cfg.(n) > 0;
ed = on('ulToDLCOTSharingEDThreshold');  semi = on('semiStaticChannelAccessConfigUE');
if on('cgCOTSharingList') && (ed || semi || on('fr2_2')), cot = nextpow2(cfg.cgCOTSharingList);
else, cot = double(~ed && ~semi && on('cgCOTSharingOffset')); end
f = {'HARQProcessNumber', 4 + on('nrofHARQProcesses_v1700'); 'RedundancyVersion', 2; 'NewDataIndicator', 1; 'COTSharing', cot};
end
