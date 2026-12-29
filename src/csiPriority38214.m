function v = csiPriority38214(y, k, c, s, nCells, Ms)
%csiPriority38214 Priority value of a CSI report, TS 38.214 V20.0.0 clause 5.2.5. The lowest value goes first
%   y: 5 periodic on PUCCH, 4 semi-persistent on PUCCH, 3 semi-persistent on PUSCH, 1 aperiodic on PUSCH;
%      0 and 2 UE-initiated in modeA and modeB
%   k: 0 for reports with L1-RSRP, P-CRI, P-SSBRI, P-L1-RSRP, RS-PAI or L1-SINR, 1 for others
%   c: serving cell index.  s: reportConfigID
%   nCells: maxNrofServingCells.  Ms: maxNrofCSI-ReportConfigurations
%   Reports configured with ltm-CSI-ReportConfig go before all others, whatever their value.
v = 2*nCells*Ms*y + nCells*Ms*k + Ms*c + s;
end
