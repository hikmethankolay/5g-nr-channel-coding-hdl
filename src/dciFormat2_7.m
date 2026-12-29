function fields = dciFormat2_7(cfg)
%dciFormat2_7 DCI format 2_7 (paging early indication), TS 38.212 clause 7.3.1.3.8
%   cfg.po_NumPerPEI, .subgroupsNumPerPO   the paging indication field has their product as width; it is
%                          listed as one field per paging occasion, which gives the same bits
%      .trsIndBits         1 + highest indBitID of trs-ResourceSetConfig(-r18), 0 if not configured
%      .payloadSizeDCI_2_7 configured size, the remaining bits are reserved
cfg = dciConfig38212(cfg, struct('po_NumPerPEI',[], 'subgroupsNumPerPO',[], 'trsIndBits',0, 'payloadSizeDCI_2_7',[]));
assert(ismember(cfg.trsIndBits, 0:6), 'dci:config', 'trsIndBits must be 0..6');
fields = [compose('pagingIndication%d', (1:cfg.po_NumPerPEI).'), repmat({cfg.subgroupsNumPerPO}, cfg.po_NumPerPEI, 1)
    {'trsAvailabilityIndication', cfg.trsIndBits}];
fields = dciPad38212(fields, cfg.payloadSizeDCI_2_7);
end
