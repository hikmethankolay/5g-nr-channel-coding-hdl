function tests = tUciPucch
%tUciPucch UCI on PUCCH, TS 38.212 clause 6.3.1. Expected field lists are worked out by hand from the
%   tables of the clause; coding is compared with nrUCIEncode; the multiplexing is also run on ulsch_mux_hdl
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'build'), fullfile(r,'tools'));  rng(8,'twister');
end

% ---- PMI widths, Tables 6.3.1.1.2-1 to -2A
function testPmiSinglePanel(t)
c41 = cb(8,4,1,4,1);  c42 = cb(16,4,2,4,4);  c44 = cb(32,4,4,4,4);  c22 = cb(8,2,2,4,4);  c81 = cb(16,8,1,4,1);
c21 = cb(4,2,1,4,1);  c32 = cb(12,3,2,4,4);  c61 = cb(12,6,1,4,1);
% config, codebookMode, rank, [X1 X2]
T = {c21 1 1 [3 0 2];   c21 2 1 [2 0 4];   c21 1 2 [3 0 1 1]; c21 2 2 [2 0 1 3]; c21 1 3 [3 0 0 1]; c21 2 4 [3 0 0 1]
     c22 1 1 [3 3 2];   c22 2 1 [2 2 4];   c22 1 2 [3 3 2 1]; c22 2 2 [2 2 2 3]; c22 1 3 [3 3 2 1]; c22 1 7 [3 3 1]
     c41 1 1 [4 0 2];   c41 2 1 [3 0 4];   c41 1 2 [4 0 2 1]; c41 2 2 [3 0 2 3]; c41 1 4 [4 0 2 1]
     c41 1 5 [4 0 1];   c41 1 6 [4 0 1];   c41 1 7 [3 0 1];   c41 1 8 [3 0 1]
     c42 1 3 [3 3 2 1]; c42 1 5 [4 3 1];   c42 1 7 [4 2 1];   c42 1 8 [4 2 1]
     c44 1 1 [4 4 2];   c44 2 2 [3 3 2 3]; c44 1 4 [3 4 2 1]; c44 1 8 [4 4 1]
     c81 1 3 [4 0 2 1]; c81 1 7 [5 0 1];   c32 1 1 [4 3 2];   c32 2 1 [3 2 4];   c32 1 3 [4 3 2 1]; c32 1 7 [4 2 1]
     c61 1 7 [5 0 1];   struct('nPorts',2) 1 1 2; struct('nPorts',2) 1 2 1; struct('nPorts',1) 1 1 []};
for k = 1:size(T,1)
    c = T{k,1};  c.codebookMode = T{k,2};  w = csiFieldWidths38212(c, T{k,3});
    t.verifyEqual([w.X1{:,2} w.X2{:,2}], T{k,4}, sprintf('row %d', k));
end
c41.reportQuantity = 'cri-RI-CQI';  w = csiFieldWidths38212(c41, 1);
t.verifyEmpty([w.X1; w.X2]);  t.verifyEqual(w.RI, 3);
end
function testPmiRel19SinglePanel(t)
c = cb(64,8,4,4,4);  c.codebookType = 'typeI-SinglePanel-r19';  c.nCsiRs = 4;
A = {[5 4 2], [5 4 2 1], [5 4 2 1], [5 4 2 1], [5 4 1 3 4 3 4 1], [5 4 1 3 4 3 4 1], ...
     [5 4 1 3 4 3 4 3 4 1], [5 4 1 3 4 3 4 3 4 1]};
B = {[4 5 2], [4 5 5 2 2], [4 5 5 5 2 2 2], [4 5 5 5 5 2 2 2 2], [4 13 1 1 2], [4 13 1 1 1], [4 16 1 2 1 1], [4 16 1 1 1 1]};
for r = 1:8                                                      % C(32,3) = 4960, C(32,4) = 35960
    w = csiFieldWidths38212(c, r);                               t.verifyEqual([w.X1{:,2} w.X2{:,2}], A{r}, sprintf('A%d',r));
    d = c;  d.codebookMode = 'ModeB';  w = csiFieldWidths38212(d, r);  t.verifyEqual([w.X1{:,2} w.X2{:,2}], B{r}, sprintf('B%d',r));
    t.verifyEqual([w.CRI w.RI w.CQI2], [0 3 4*(r>4)]);
end
w = csiFieldWidths38212(c, 7, '', 1);
t.verifyEqual(w.X1(:,1).', {'i11','i12','i13','i112','i122','i113','i123','i114','i124'});
t.verifyEqual([w.X1{:,2}], [5 4 1 5 2 5 2 5 2]);                 % i_1,3 = 1 moves the oversampling
end
function testPmiMultiPanel(t)
m = cb(8,2,1,4,1);  m.codebookType = 'typeI-MultiPanel';  m.Ng = 2;       % N1*N2 = 2
b = cb(32,2,2,4,4);  b.codebookType = 'typeI-MultiPanel';  b.Ng = 4;      % N1*N2 = 4
T = {m 1 1 [3 0 2 2]; m 1 2 [3 0 1 2 1]; m 1 3 [3 0 0 2 1]; m 1 4 [3 0 0 2 1]
     m 2 1 [3 0 2 2 2 1 1]; m 2 2 [3 0 1 2 2 1 1 1]; m 2 4 [3 0 0 2 2 1 1 1]
     b 1 1 [3 3 2 2 2 2]; b 1 2 [3 3 2 2 2 2 1]; b 1 4 [3 3 2 2 2 2 1]};
for k = 1:size(T,1)
    c = T{k,1};  c.codebookMode = T{k,2};  w = csiFieldWidths38212(c, T{k,3});
    t.verifyEqual([w.X1{:,2} w.X2{:,2}], T{k,4}, sprintf('row %d', k));
end
b.codebookMode = 2;  t.verifyError(@() csiFieldWidths38212(b,1), 'csi:panels');
m.codebookType = 'typeI-MultiPanel-r19';
w = csiFieldWidths38212(m, 1);  t.verifyEqual([w.X1{:,2} w.X2{:,2}], [3 0 2 3 0 2 2 2 2]);
b.codebookType = 'typeI-MultiPanel-r19';
w = csiFieldWidths38212(b, 3);  t.verifyEqual([w.X1{:,2} w.X2{:,2}], [repmat([3 3 2],1,4) 2 2 2 1 1 1 1]);
end
function testRiLiCriWidths(t)
% ports, allowed ranks, rank, [RI LI CQI2 SBCQI2]
T = {1 1 1 [0 0 0 0]; 2 1:2 2 [1 1 0 0]; 2 1 1 [0 0 0 0]; 4 1:4 3 [2 2 0 0]; 4 1:2 2 [1 1 0 0]
     8 1:8 4 [3 2 0 0]; 8 1:8 8 [3 2 4 2]; 8 1:3 1 [2 0 0 0]; 8 1:5 5 [3 2 4 2]};
lay = containers.Map({1,2,4,8}, {struct('nPorts',1), struct('nPorts',2), cb(4,2,1,4,1), cb(8,4,1,4,1)});
for k = 1:size(T,1)
    c = lay(T{k,1});  c.allowedRanks = T{k,2};  c.nCsiRs = 5;  w = csiFieldWidths38212(c, T{k,3});
    t.verifyEqual([w.RI w.LI w.CQI2 w.SBCQI2], T{k,4}, sprintf('row %d', k));
    t.verifyEqual([w.CRI w.CQI1 w.SBCQI1], [3 4 2]);
end
c.cqiBitsPerSubband = true;  w = csiFieldWidths38212(c, 5);  t.verifyEqual([w.SBCQI1 w.SBCQI2], [4 4]);
t.verifyError(@() csiFieldWidths38212(struct('nPorts',2), 3), 'csi:rank');
t.verifyError(@() csiFieldWidths38212(struct('codebookType','typeII-r16'), 1), 'csi:codebook');
for n = [0 1; 1 3; 3 4; 4 5; 7 8].'                              % RS-PAI: ceil(log2(N+1)), not ceil(log2(N))+1
    f = csiFieldsBeam38212(struct('reportQuantity','rs-PAI','nrofTransmissionOccasion',n(1)));
    t.verifyEqual(f{2}, ceil(log2(n(1)+1)));
end
end

% ---- one-part reports
function testWidebandReport(t)
c = cb(8,4,1,4,1);  c.nCsiRs = 2;  c.reportQuantity = 'cri-RI-PMI-CQI';
same(t, one(c,1), {'CRI',1;'RI',3;'pad',3;'i11',4;'i12',0;'i2',2;'CQI1',4;'CQI2',0});
same(t, one(c,8), {'CRI',1;'RI',3;'pad',1;'i11',3;'i12',0;'i2',1;'CQI1',4;'CQI2',4});
for r = 1:8, f = one(c,r);  t.verifyEqual(sum([f{:,2}]), 17); end   % the receiver does not know the rank yet
c.allowedRanks = 1:4;  f = one(c,1);  t.verifyEqual(sum([f{:,2}]), 1+2+11);
c.reportQuantity = 'cri-RI-i1';
same(t, one(c,1), {'CRI',1;'RI',2;'pad',2;'i11',4;'i12',0});
c.reportQuantity = 'cri-RI-CQI';  c.allowedRanks = 1:8;
same(t, one(c,2), {'CRI',1;'RI',3;'pad',4;'CQI1',4;'CQI2',0});
c = struct('nPorts',2,'reportQuantity','cri-RI-LI-PMI-CQI');
same(t, one(c,1), {'CRI',0;'RI',1;'LI',0;'pad',0;'i2',2;'CQI1',4;'CQI2',0});
same(t, one(c,2), {'CRI',0;'RI',1;'LI',1;'pad',0;'i2',1;'CQI1',4;'CQI2',0});
c.nPorts = 1;
same(t, one(c,1), {'CRI',0;'RI',0;'LI',0;'pad',0;'CQI1',4;'CQI2',0});
end
function testBeamReports(t)
q = @(varargin) csiFieldsBeam38212(struct(varargin{:}));
same(t, q('reportQuantity','cri-RSRP','nCsiRs',16), {'CRI1',4;'RSRP1',7});
f = q('reportQuantity','ssb-Index-RSRP','nSsb',64,'nrofReportedRS',4);
same(t, f, {'SSBRI1',6;'SSBRI2',6;'SSBRI3',6;'SSBRI4',6;'RSRP1',7;'dRSRP2',4;'dRSRP3',4;'dRSRP4',4});
same(t, q('reportQuantity','cri-SINR-Index','nCsiRs',3,'nrofReportedRS',2), ...
    {'CRI1',2;'CRI2',2;'SINR1',7;'dSINR2',4;'CapabilityIndex1',2;'CapabilityIndex2',2});
same(t, q('reportQuantity','ssb-Index-RSRP','nSsb',8,'nrofReportedGroups',2), ...
    {'ResourceSetIndicator',1;'SSBRI1_g1',3;'SSBRI2_g1',3;'SSBRI1_g2',3;'SSBRI2_g2',3; ...
     'RSRP1_g1',7;'dRSRP2_g1',4;'dRSRP1_g2',4;'dRSRP2_g2',4});
f = q('reportQuantity','ssb-Index-RSRP','nSsb',16,'nrOfReportedCells',2,'nrofReportedRSPerCell',3);
t.verifyEqual([f{:,2}], [4 4 4 4 4 4 7 4 4 4 4 4]);
same(t, q('reportQuantity','cli-RSSI','nCliRssi',5,'nrofReportedRS',2), {'MRI1',3;'MRI2',3;'CLIRSSI1',7;'dCLIRSSI2',4});
same(t, q('reportQuantity','cri-RSRP','nCsiRs',32,'nrofReportedPredictedRS',2), {'CRI1',5;'CRI2',5;'RSRP1',7;'dRSRP2',4});
same(t, q('reportQuantity','cri-RSRP','nCsiRs',32,'nrofReportedPredictedRS',2,'nrofTimeInstance',3), ...
    {'TimeInstance',2;'CRI1_t1',5;'CRI2_t1',5;'CRI1_t2',5;'CRI2_t2',5;'CRI1_t3',5;'CRI2_t3',5; ...
     'RSRP1_t1',7;'dRSRP2_t1',4;'dRSRP1_t2',4;'dRSRP2_t2',4;'dRSRP1_t3',4;'dRSRP2_t3',4});
same(t, q('reportQuantity','rs-PAI','nrofTransmissionOccasion',4), {'RSPAI',3});
t.verifyError(@() q('reportQuantity','cri-SINR','nrofReportedGroups',1), 'csi:quantity');
t.verifyError(@() q('reportQuantity','cri-RI-CQI'), 'csi:quantity');
end

% ---- two-part reports
function testTwoPartReport(t)
c = cb(32,4,4,4,4);  c.reportQuantity = 'cri-RI-LI-PMI-CQI';  c.nSubbands = 3;
c.pmiFormatIndicator = 'subbandPMI';  c.cqiFormatIndicator = 'subbandCQI';
r = csiFieldsReport38212(c, struct('rank',5));
same(t, r.part1, {'CRI',0;'RI',3;'CQI1',4;'SBCQI1_sb0',2;'SBCQI1_sb1',2;'SBCQI1_sb2',2});
same(t, r.wideband, {'CQI2',4;'LI',2;'i11',4;'i12',4});
same(t, r.subband, {'SBCQI2_sb0',2;'SBCQI2_sb2',2;'i2_sb0',1;'i2_sb2',1;'SBCQI2_sb1',2;'i2_sb1',1});
c.pmiFormatIndicator = 'widebandPMI';  r = csiFieldsReport38212(c, struct('rank',2));
same(t, r.wideband, {'CQI2',0;'LI',1;'i11',4;'i12',4;'i13',2;'i2',1});
same(t, r.subband, {'SBCQI2_sb0',0;'SBCQI2_sb2',0;'SBCQI2_sb1',0});
c.pmiFormatIndicator = 'subbandPMI';  c.cqiFormatIndicator = 'widebandCQI';  r = csiFieldsReport38212(c, struct('rank',1));
same(t, r.part1, {'CRI',0;'RI',3;'CQI1',4});
same(t, r.subband, {'i2_sb0',2;'i2_sb2',2;'i2_sb1',2});
c.reportQuantity = 'cri-RI-CQI';                                 % no PMI, so its format does not matter
t.verifyFalse(csiFieldsReport38212(c, struct('rank',1)).twoPart);
% several PMI fields per subband stay together
c = cb(8,2,1,4,1);  c.codebookType = 'typeI-MultiPanel';  c.Ng = 2;  c.codebookMode = 2;
c.reportQuantity = 'cri-RI-PMI-CQI';  c.pmiFormatIndicator = 'subbandPMI';  c.nSubbands = 3;
r = csiFieldsReport38212(c, struct('rank',1));
t.verifyEqual(r.subband(:,1).', {'i20_sb0','i21_sb0','i22_sb0','i20_sb2','i21_sb2','i22_sb2','i20_sb1','i21_sb1','i22_sb1'});
end
function testTypeII(t)
c = struct('codebookType','typeII','numberOfBeams',4,'nPorts',16,'allowedRanks',1:2,'reportQuantity','cri-RI-PMI-CQI', ...
    'pmiFormatIndicator','subbandPMI','cqiFormatIndicator','subbandCQI','nSubbands',2);
r = csiFieldsReport38212(c, struct('rank',1));
same(t, r.part1, {'CRI',0;'RI',1;'CQI1',4;'SBCQI1_sb0',2;'SBCQI1_sb1',2;'M0',3;'M1',3});
t.verifyTrue(r.twoPart);  t.verifyEmpty([r.wideband; r.subband]);
c.allowedRanks = 1;  c.numberOfBeams = 2;  r = csiFieldsReport38212(c, struct('rank',1));
same(t, r.part1, {'CRI',0;'RI',0;'CQI1',4;'SBCQI1_sb0',2;'SBCQI1_sb1',2;'M0',2});
end
function testResourcePairs(t)
c = cb(4,2,1,4,1);  c.reportQuantity = 'cri-RI-LI-PMI-CQI';  c.csiReportMode = 1;  c.nPairs = 2;  c.K1 = 4;  c.K2 = 3;
r = csiFieldsReport38212(c, struct('rank',[2 1]));               % Table -7A, M1 = 2, M2 = 1
t.verifyFalse(r.twoPart);
same(t, r.part1, {'CRI',1;'RI',2;'LI_r1',1;'LI_r2',0;'pad',1; ...  % B: 14 15 15 16 for {1,1} {1,2} {2,1} {2,2}
    'i11_r1',3;'i12_r1',0;'i13_r1',1;'i2_r1',1;'i11_r2',3;'i12_r2',0;'i2_r2',2;'CQI1',4});
c.numberOfSingleTRP = 2;  c.pmiFormatIndicator = 'subbandPMI';  c.cqiFormatIndicator = 'subbandCQI';  c.nSubbands = 2;
r = csiFieldsReport38212(c, struct('rank',[2 1],'rankSingle',[1 2]));   % Tables -9A, -10A, -11A
same(t, r.part1, {'CRI',1;'RI',2;'CQI1',4;'SBCQI1_sb0',2;'SBCQI1_sb1',2; ...
    'CRI_c1',1;'RI_c1',2;'CQI1_c1',4;'SBCQI1_sb0_c1',2;'SBCQI1_sb1_c1',2; ...
    'CRI_c2',0;'RI_c2',2;'CQI1_c2',4;'SBCQI1_sb0_c2',2;'SBCQI1_sb1_c2',2});
same(t, r.wideband, {'LI_r1',1;'LI_r2',0;'i11_r1',3;'i12_r1',0;'i13_r1',1;'i11_r2',3;'i12_r2',0; ...
    'CQI2_c1',0;'LI_c1',0;'i11_c1',3;'i12_c1',0;'CQI2_c2',0;'LI_c2',1;'i11_c2',3;'i12_c2',0;'i13_c2',1});
same(t, r.subband, {'i2_sb0_r1',1;'i2_sb0_r2',2;'SBCQI2_sb0_c1',0;'i2_sb0_c1',2;'SBCQI2_sb0_c2',0;'i2_sb0_c2',1; ...
    'i2_sb1_r1',1;'i2_sb1_r2',2;'SBCQI2_sb1_c1',0;'i2_sb1_c1',2;'SBCQI2_sb1_c2',0;'i2_sb1_c2',1});
c.numberOfSingleTRP = 1;  w = csiFieldWidths38212(c, 1, 'single');  t.verifyEqual(w.CRI, 2);          % log2(2+1)
c.csiReportMode = 2;  c.K1 = 4;  c.K2 = 4;  c.sharedPairGroup = 1;  c.allowedRanks = 1;               % M = 3, 2
r = csiFieldsReport38212(c, struct('rank',[1 1],'isPair',true));         % Tables -9B, -10B, -11B
same(t, r.part1, {'CRI',3;'RI',2;'pad',0;'CQI1',4;'SBCQI1_sb0',2;'SBCQI1_sb1',2});
same(t, r.wideband, {'LI_r1',0;'LI_r2',0;'i11_r1',3;'i12_r1',0;'i11_r2',3;'i12_r2',0});
same(t, r.subband, {'i2_sb0_r1',2;'i2_sb0_r2',2;'i2_sb1_r1',2;'i2_sb1_r2',2});
r = csiFieldsReport38212(c, struct('rank',1,'isPair',false));
same(t, r.part1, {'CRI',3;'RI',0;'pad',2;'CQI1',4;'SBCQI1_sb0',2;'SBCQI1_sb1',2});
same(t, r.wideband, {'CQI2',0;'LI',0;'i11',3;'i12',0});
same(t, r.subband, {'SBCQI2_sb0',0;'i2_sb0',2;'SBCQI2_sb1',0;'i2_sb1',2});
% M1, M2 of the clause: K1 = 5, K2 = 7
S = {true 1 0 [5 7]; false 1 0 [4 6]; false 2 0 [3 5]; false 2 1 [4 5]; false 2 2 [3 6]};
c = struct('nPorts',2,'csiReportMode',1,'numberOfSingleTRP',2,'K1',5,'K2',7);
for k = 1:size(S,1)
    c.sharedCMR = S{k,1};  c.nPairs = S{k,2};  c.sharedPairGroup = S{k,3};  w = csiFieldWidths38212(c, 1, 'single');
    t.verifyEqual(w.CRI, ceil(log2(S{k,4})));
end
end
function testValueOfM(t)
c = cb(8,4,1,4,1);  c.reportQuantity = 'cri-RI-PMI-CQI';  c.nCsiRs = 2;  c.valueOfM = 2;
r = csiFieldsReport38212(c, struct('rank',[1 5]));               % Table -7B: 13 bits after the rank indicator
same(t, r.part1, {'CRI_m1',1;'RI_m1',3;'pad_m1',3;'i11_m1',4;'i12_m1',0;'i2_m1',2;'CQI1_m1',4;'CQI2_m1',0; ...
    'CRI_m2',1;'RI_m2',3;'pad_m2',0;'i11_m2',4;'i12_m2',0;'i2_m2',1;'CQI1_m2',4;'CQI2_m2',4});
c.resource = [struct('nPorts',2,'allowedRanks',1) struct('nPorts',8,'allowedRanks',1:8)];
r = csiFieldsReport38212(c, struct('rank',[1 1],'cri',[0 1]));   % 16 bits for CRI 1; CRI 0 needs 0+2+4
same(t, r.part1, {'CRI_m1',1;'RI_m1',0;'pad_m1',10;'i2_m1',2;'CQI1_m1',4;'CQI2_m1',0; ...
    'CRI_m2',1;'RI_m2',3;'pad_m2',3;'i11_m2',4;'i12_m2',0;'i2_m2',2;'CQI1_m2',4;'CQI2_m2',0});
c.pmiFormatIndicator = 'subbandPMI';  c.cqiFormatIndicator = 'subbandCQI';  c.nSubbands = 2;
r = csiFieldsReport38212(c, struct('rank',[1 5],'cri',[0 1]));   % Tables -9C, -10C, -11D
same(t, r.part1, {'CRI_m1',1;'RI_m1',0;'pad_m1',3;'CQI1_m1',4;'SBCQI1_sb0_m1',2;'SBCQI1_sb1_m1',2; ...
    'CRI_m2',1;'RI_m2',3;'pad_m2',0;'CQI1_m2',4;'SBCQI1_sb0_m2',2;'SBCQI1_sb1_m2',2});
same(t, r.wideband, {'CQI2_m1',0;'CQI2_m2',4;'i11_m2',4;'i12_m2',0});
same(t, r.subband, {'SBCQI2_sb0_m1',0;'i2_sb0_m1',2;'SBCQI2_sb1_m1',0;'i2_sb1_m1',2; ...
    'SBCQI2_sb0_m2',2;'i2_sb0_m2',1;'SBCQI2_sb1_m2',2;'i2_sb1_m2',1});
end
function testSubReports(t)
c = struct('reportQuantity','cri-RI-PMI-CQI','pmiFormatIndicator','subbandPMI','nSubbands',2,'nCsiRs',1);
c.sub = [struct('nPorts',2,'nCsiRs',4) struct('nPorts',2,'nCsiRs',1)];
r = csiFieldsReport38212(c, struct('rank',{1 2}));
same(t, r.part1, {'CRI_s1',2;'RI_s1',1;'CQI1_s1',4;'CRI_s2',0;'RI_s2',1;'CQI1_s2',4});
same(t, r.wideband, {'CQI2_s1',0;'CQI2_s2',0});
same(t, r.subband, {'i2_sb0_s1',2;'i2_sb0_s2',1;'i2_sb1_s1',2;'i2_sb1_s2',1});     % Table -11C
end

% ---- bit sequences
function testSequences(t)
ack = [1 0 1].';  sr = 1;
t.verifyEqual(uciPucchBits38212(ack, []), {ack});
t.verifyEqual(uciPucchBits38212(ack, sr), {[1 0 1 1].'});
t.verifyEqual(uciPucchPriority38212(ack, sr, [0 1]), {[1 0 1 1].', [0 1].'});
beam = csiFieldsBeam38212(struct('reportQuantity','cri-RSRP','nCsiRs',4));
[f1, f2] = uciPucchFields38212({beam});
t.verifyEqual(f2, []);
t.verifyEqual(uciPucchBits38212(ack, sr, f1, f2, struct('n1_CRI1',2,'n1_RSRP1',65)), {[1 0 1 1, 1 0, 1 0 0 0 0 0 1].'});
% a two-part report in front of a beam report: the beam report goes into sequence 1
c = struct('nPorts',2,'reportQuantity','cri-RI-PMI-CQI','pmiFormatIndicator','subbandPMI','nSubbands',1);
[f1, f2] = uciPucchFields38212({csiFieldsReport38212(c, struct('rank',2)), beam, csiFieldsReport38212(c, struct('rank',1))});
same(t, f1, {'n1_CRI',0;'n1_RI',1;'n1_CQI1',4;'n2_CRI1',2;'n2_RSRP1',7;'n3_CRI',0;'n3_RI',1;'n3_CQI1',4});
same(t, f2, {'n1_CQI2',0;'n3_CQI2',0;'n1_i2_sb0',1;'n3_i2_sb0',2});
v = struct('n1_RI',1,'n1_CQI1',15,'n2_CRI1',1,'n1_i2_sb0',1,'n3_i2_sb0',2);
a = uciPucchBits38212([], [], f1, f2, v);
t.verifyEqual(a{1}, [1 1 1 1 1, 0 1 0 0 0 0 0 0 0, 0 0 0 0 0].');
t.verifyEqual(a{2}, [1 1 0].');
[f1, f2] = uciPucchFields38212({csiFieldsReport38212(c, struct('rank',2))});
a = uciPucchBits38212([], [], f1, f2, struct('n1_i2_sb0',1));
t.verifyEqual(a{2}, [1 0 0].');                                  % one bit, zeros up to 3
end
function testRoundTrip(t)
c = cb(32,4,4,4,4);  c.reportQuantity = 'cri-RI-LI-PMI-CQI';  c.nSubbands = 13;  c.nCsiRs = 4;
c.pmiFormatIndicator = 'subbandPMI';  c.cqiFormatIndicator = 'subbandCQI';
b = csiFieldsBeam38212(struct('reportQuantity','ssb-Index-RSRP','nSsb',64,'nrofReportedRS',4));
for rank = 1:8
    [f1, f2] = uciPucchFields38212({b, csiFieldsReport38212(c, struct('rank',rank)), b});
    f = [f1; f2];  v = cell2struct(arrayfun(@(w) floor(rand*2^w), [f{:,2}], 'UniformOutput', false).', f(:,1));
    a = uciPucchBits38212([1;0], [], f1, f2, v);
    u1 = unpackFields38212(f1, a{1}(3:end));  u2 = unpackFields38212(f2, a{2});
    for n = f1(:,1).', t.verifyEqual(u1.(n{1}), v.(n{1})); end
    for n = f2(:,1).', t.verifyEqual(u2.(n{1}), v.(n{1})); end
end
end

function testShortSequences(t)
% V20.0.0: zeros behind CSI up to 3 bits. RS-PAI alone, and behind one HARQ-ACK bit
f = @(n) uciPucchFields38212({csiFieldsBeam38212(struct('reportQuantity','rs-PAI','nrofTransmissionOccasion',n))});
v = struct('n1_RSPAI',1);
t.verifyEqual(uciPucchBits38212([], [], f(1), [], v), {[1 0 0].'});
t.verifyEqual(uciPucchBits38212([], [], f(2), [], v), {[0 1 0].'});
t.verifyEqual(uciPucchBits38212(1, [], f(1), [], v), {[1 1 0].'});
t.verifyEqual(uciPucchBits38212([], 1, f(2), [], v), {[1 0 1].'});
t.verifyEqual(uciPucchBits38212([1;1], [], f(1), [], v), {[1 1 1].'});
t.verifyEqual(uciPucchBits38212(1, []), {1});                    % no CSI, no zeros
end
function testPriority(t)
% Order of TS 38.214 clause 5.2.5: type of report, then beam reports first, then cell, then report ID
v = @(y,k,c,s) csiPriority38214(y, k, c, s, 32, 48);
t.verifyEqual(v(5,1,2,3), 2*32*48*5 + 32*48 + 48*2 + 3);
t.verifyTrue(issorted([v(4,0,31,47) v(4,1,0,0) v(4,1,0,47) v(4,1,1,0) v(4,1,31,47) v(5,0,0,0)], 'strictascend'));
end
function testResourceBlocks(t)
% capacity of one block: format 2, one symbol, r = 0.25: 16*0.25 = 4 bits. Format 3, 4 symbols, QPSK, 0.25: 24 bits
p = struct('format',2,'Qm',2,'nSymbUci',1,'nPrb',16,'maxCodeRate',0.25);
f = @(A, p) deal2(A, p);
t.verifyEqual(f(8, p), [2 1]);   t.verifyEqual(f(9, p), [3 1]);
t.verifyEqual(f(12, p), [5 1]);                                  % 12+6 = 18
t.verifyEqual(f(53, p), [16 1]);  t.verifyEqual(f(54, p), [16 0]);          % 64 and 65 bits with CRC
p = struct('format',3,'Qm',2,'nSymbUci',4,'nPrb',16,'maxCodeRate',0.25);
t.verifyEqual(f(133, p), [6 1]);                                 % 144 = 6*24
t.verifyEqual(f(134, p), [8 1]);                                 % 7 blocks are not allowed
t.verifyEqual(f(250, p), [12 1]);                                % 261/24 = 10.9, 11 is not allowed
t.verifyEqual(f([20 30], p), [3 1]);                             % 31+41 = 72 bits
p.maxCodeRateLP = 0.5;                                           % 31/0.25 + 41/0.5 = 206 of 96 per block
t.verifyEqual(f([20 30], p), [3 1]);  t.verifyEqual(f([10 30], p), [2 1]);  % 40+82 = 122
p = rmfield(p, {'maxCodeRateLP','nPrb'});  p.interlace = [10 10];
t.verifyEqual(f(229, p), [10 1]);  t.verifyEqual(f(230, p), [20 1]);  t.verifyEqual(f(1000, p), [20 0]);
% 288 coded bits = 43.2 bits per block. From 360 bits on there are two code blocks with a CRC each
p = struct('format',3,'Qm',2,'nSymbUci',12,'nPrb',16,'maxCodeRate',0.15);
t.verifyEqual(f(359, p), [9 1]);  t.verifyEqual(f(370, p), [10 1]);        % 370 and 392 bits; 9 blocks hold 388
end
function testSelectCsi(t)
rep = @(b1, wb, lv) struct('twoPart',~isempty(lv), 'part1',{{'a',b1}}, 'wideband',{{'w',wb}}, ...
    'subband',{[repmat({'s'},numel(lv),1) num2cell(lv(:))]}, 'levels',{num2cell([repmat({'s'},numel(lv),1) num2cell(lv(:))],2).'});
% One part, 40 bits per block and code rate 1/4: reports of 20 bits. 1 HARQ-ACK bit, CRC 11
p = struct('format',2,'Qm',2,'nSymbUci',1,'nPrb',16,'maxCodeRate',0.25);     % 64 bits at most
R = {{'a',20}, {'b',20}, {'c',20}};
[q, r, n] = pucchSelectCsi38213(p, 1, 0, R);  t.verifyEqual([numel(r) n q.nPrb], [2 2 0 16]);     % 1+40+11 = 52
[q, r] = pucchSelectCsi38213(p, 1, 0, R(1:2));  t.verifyEqual([numel(r) q.nPrb], [2 13]);
[~, r] = pucchSelectCsi38213(p, 40, 0, R);  t.verifyEmpty(r);
% Two parts, 288 elements, QPSK, 1/4: 144 bits. Part 1: 1+10+10 = 21, CRC 11, so 64 elements and 224 for part 2:
% 112 bits with CRC, 101 without. Levels: wideband 20+20, then 15 15 (report 1), 15 15 15 15 (report 2)
p = struct('format',3,'Qm',2,'nSymbUci',12,'nPrb',2,'maxCodeRate',0.25);
R = {rep(10,20,[15 15]), rep(10,20,[15 15 15 15])};
[q, r, n] = pucchSelectCsi38213(p, 1, 0, R);
t.verifyEqual([n q.nPrb], [2 5 2]);                              % 40+15+15+15+15 = 100, one more would be 115
t.verifyEqual(cellfun(@(x) sum([x.subband{:,2}]), r), [30 30]);  
end
% ---- lengths, coding, multiplexing
function testLengths(t)
p = struct('format',2,'Qm',2,'nSymbUci',2,'nPrb',3);
t.verifyEqual(uciPucchLengths38212(10, p), 96);
p = struct('format',3,'Qm',2,'nSymbUci',10,'nPrb',1,'maxCodeRate',0.6);
[E, tot] = uciPucchLengths38212([12 5], p);  t.verifyEqual([E tot], [30 210 240]);     % 18/0.6/2 = 15
t.verifyEqual(uciPucchLengths38212([11 5], p), [20 220]);                              % no CRC: ceil(9.17)*2
t.verifyEqual(uciPucchLengths38212([200 5], p), [240 0]);                              % limited by Etot
t.verifyEqual(uciPucchLengths38212([40 5], setfield(p,'maxCodeRate',0.35)), [146 94]); %#ok<SFLD> 51/0.35/2 = 72.86
p.Qm = 1;  t.verifyEqual(uciPucchLengths38212([12 5], p), [30 90]);
p.sf = 2;  p.format = 4;  t.verifyEqual(uciPucchLengths38212(5, p), 60);
% exact rounding: E1 is the smallest multiple of Qm with E1*R >= A+L
p = struct('format',3,'nSymbUci',12,'nPrb',16);
for R = [8 15 25 35 45 60 80]
    for Qm = 1:2
        for A = [1:40 359:361]
            p.Qm = Qm;  p.maxCodeRate = R/100;  L = 0 + 6*(A >= 12) + 5*(A >= 20);
            [E, tot] = uciPucchLengths38212([A 1], p);  e = (Qm:Qm:tot).';
            ref = [e(e*R >= 100*(A+L)); tot];
            t.assertEqual(E(1), ref(1), sprintf('R%d Qm%d A%d', R, Qm, A));
        end
    end
end
p.format = 2;  p.Qm = 1;  t.verifyError(@() uciPucchLengths38212(5, p), 'pucch:format');
end
function testEncode(t)
n = 0;
for A = [3:60 100:97:1706 359:361 1012:1014 1706]
    for E = [randi([2*A+40 min(16384, 8*A+400)], 1, 3) 1087 1088 1089 2*A+61]
        C = 1 + (A >= 1013 || (A >= 360 && E >= 1088));
        if A/C + 14 > floor(E/C) || floor(E/C) > 8192, continue, end
        a = randi([0 1], A, 1);  n = n + 1;
        t.assertEqual(uciEncode38212(a, E, 2), nrUCIEncode(a, E), sprintf('A%d E%d', A, E));
    end
end
fprintf('%d UCI sequences equal to nrUCIEncode\n', n);
end
function testEncodeOneAndTwoBits(t)
mods = {'pi/2-BPSK','QPSK','16QAM','64QAM','256QAM'};  Qm = [1 2 4 6 8];
for m = 1:5
    for v = 0:5                                        % 0, 1, then 00, 01, 10, 11
        if v < 2, a = v; else, a = [v >= 4; mod(v,2)]; end
        for E = Qm(m)*[2 3 7 24]
            t.verifyEqual(double(uciEncode38212(a, E, Qm(m))), double(nrUCIEncode(a, E, mods{m})), ...
                sprintf('%s v%d E%d', mods{m}, v, E));
        end
    end
end
end
function testMultiplexByHand(t)
g1 = 101:1000;  g2 = 1001:2000;                                  % labels instead of bits
p = struct('format',3,'nSymb',4,'dmrs',1,'nPrb',1,'Qm',2);       % UCI symbols 0 and 2, then 3; 24 bits each
t.verifyEqual(pucchMultiplex38212(g1(1:60), g2(1:12), p), [g1(1:60) g2(1:12)].');
t.verifyEqual(pucchMultiplex38212(g1(1:10), g2(1:62), p), [g1(1:6) g2(1:18) g1(7:10) g2(19:62)].');
% 14 symbols, DM-RS 3 and 10: set 1 is {2,4,9,11}. Six elements: 2 2 1 1
p = struct('format',4,'nSymb',14,'dmrs',[3 10],'nPrb',1,'sf',4,'Qm',2);   % 3 elements = 6 bits per symbol
g = reshape(pucchMultiplex38212(g1(1:12), g2(1:60), p), 6, 12);           % UCI symbols 0 1 2 4 5 6 7 8 9 11 12 13
t.verifyEqual(sum(g < 1001), [0 0 4 4 0 0 0 0 2 2 0 0]);
t.verifyEqual(g(g < 1001).', g1(1:12));  t.verifyEqual(g(g > 1000).', g2(1:60));
p.format = 2;  t.verifyEqual(pucchMultiplex38212([1;2], [3;4], p), (1:4).');
t.verifyError(@() pucchSymbolSets38212(struct('nSymb',5,'dmrs',1,'nPrb',1)), 'pucch:dmrs');
end
function testMultiplexHdl(t)
% ulsch_mux_hdl does the placement: sequence 1 on csi1, sequence 2 on csi2. All rows of the table
clear ulsch_mux_hdl_mex
T = readmatrix(fullfile(fileparts(mfilename('fullpath')), '..', 'data', 'pucch_symbols.csv'));  n = 0;
for row = T.'
    for Qm = 1:2
        for sf = [1 2 4]
            p = struct('format',3,'nSymb',row(1),'dmrs',find(row(2:end) == 0)-1,'nPrb',1+(sf == 1)*randi([0 3]),'sf',sf,'Qm',Qm);
            [set, nRe] = pucchSymbolSets38212(p);  tot = numel(set)*nRe;
            for e = unique([0 1 tot randi([0 tot], 1, 6)])
                g1 = randi([0 1], e*Qm, 1);  g2 = randi([0 1], (tot-e)*Qm, 1);  n = n + 1;
                t.assertEqual(runMux(pucchMuxConfig38212(e*Qm, p), Qm, g1, g2), pucchMultiplex38212(g1, g2, p), ...
                    sprintf('%d symbols, Qm %d, sf %d, %d elements', row(1), Qm, sf, e));
            end
        end
    end
end
fprintf('%d PUCCH blocks equal to the model on ulsch_mux_hdl_mex\n', n);
end
function testMultiplexRtl(t)
% The Verilog of ulsch_mux_hdl with PUCCH configurations. The trace is replayed from a temporary copy, because
% rtlCheck writes into build/ulsch_mux_hdl, which tUlschMuxHdl also uses
clear ulsch_mux_hdl_mex
root = fullfile(fileparts(mfilename('fullpath')), '..');
D = readmatrix(fullfile(root, 'data', 'pucch_symbols.csv'));  X = {};  Y = {};
for row = D.'
    for Qm = 1:2
        p = struct('format',3,'nSymb',row(1),'dmrs',find(row(2:end) == 0)-1,'nPrb',2,'Qm',Qm);
        [set, nRe] = pucchSymbolSets38212(p);  e = randi([0 numel(set)*nRe]);
        g1 = randi([0 1], e*Qm, 1);  g2 = randi([0 1], (numel(set)*nRe-e)*Qm, 1);
        [out, X{end+1}, Y{end+1}] = runMux(pucchMuxConfig38212(e*Qm, p), Qm, g1, g2); %#ok<AGROW>
        t.assertEqual(out, pucchMultiplex38212(g1, g2, p));
    end
end
d = tempname;  mkdir(d, 'tools');  mkdir(d, 'rtl');  clean = onCleanup(@() rmdir(d, 's'));
copyfile(fullfile(root,'tools','rtlCheck.m'), fullfile(d,'tools'));
copyfile(fullfile(root,'rtl','ulsch_mux_hdl'), fullfile(d,'rtl','ulsch_mux_hdl'));
here = cd(fullfile(d,'tools'));  back = onCleanup(@() cd(here));    % the copy in the current folder comes first
rtlCheck('ulsch_mux_hdl', {'start',1;'nlqm',8;'ulsch_en',1;'m',16;'rvd_d',16;'rvd_m',16;'ack_d',16;'ack_m',16; ...
    'csi1_d',16;'csi1_m',16;'csi2_d',16;'csi2_m',16;'ulsch_bit',1;'ulsch_valid',1;'ack_sym',2;'ack_valid',1; ...
    'csi1_sym',2;'csi1_valid',1;'csi2_sym',2;'csi2_valid',1}, ...
    {'idle',1;'ulsch_ready',1;'ack_ready',1;'csi1_ready',1;'csi2_ready',1;'out_sym',2;'out_valid',1;'out_last',1}, ...
    vertcat(X{:}), vertcat(Y{:}));
clear back rtlCheck
end
function testChain(t)
% HARQ-ACK, SR and a two-part CSI report from the values to the PUCCH bits, checked back with the toolbox decoder
c = cb(32,4,4,4,4);  c.reportQuantity = 'cri-RI-PMI-CQI';  c.nSubbands = 10;
c.pmiFormatIndicator = 'subbandPMI';  c.cqiFormatIndicator = 'subbandCQI';
[f1, f2] = uciPucchFields38212({csiFieldsReport38212(c, struct('rank',5))});
a = uciPucchBits38212([1;1;0], 1, f1, f2, struct('n1_RI',4,'n1_CQI1',9,'n1_i11',7,'n1_CQI2',11));
p = struct('format',3,'nSymb',14,'dmrs',[3 10],'nPrb',4,'Qm',2,'maxCodeRate',0.25);
p.nSymbUci = numel(pucchSymbolSets38212(p));
E = uciPucchLengths38212(cellfun(@numel, a), p);
g = pucchMultiplex38212(uciEncode38212(a{1}, E(1), 2), uciEncode38212(a{2}, E(2), 2), p);
idx = pucchMultiplex38212(1:E(1), E(1)+(1:E(2)), p);  r = zeros(sum(E),1);  r(idx) = 1 - 2*g;
t.verifyEqual(double(nrUCIDecode(r(1:E(1)), numel(a{1}))), a{1});
t.verifyEqual(double(nrUCIDecode(r(E(1)+1:end), numel(a{2}))), a{2});
end

function x = deal2(A, p)
[n, fits] = pucchPrbs38213(A, p);  x = [n fits];
end
function f = one(c, rank)
r = csiFieldsReport38212(c, struct('rank',rank));  assert(~r.twoPart && isempty(r.wideband) && isempty(r.subband));  f = r.part1;
end
function same(t, f, ref)
t.verifyEqual(f, ref);
end
function c = cb(P, N1, N2, O1, O2)
c = struct('nPorts',P,'N1',N1,'N2',N2,'O1',O1,'O2',O2);
end
function [out, X, Y] = runMux(T, q, g1, g2)
out = [];  i1 = 0;  i2 = 0;  l = 1;  b1 = [g1; 0];  b2 = [g2; 0];  z = fi(0,0,2,0);  X = zeros(1e4,20);  Y = zeros(1e4,8);
for n = 1:1e4
    v1 = i1 < numel(g1) && rand < 0.9;  v2 = i2 < numel(g2) && rand < 0.9;
    r = T(min(l,end),:);  c = num2cell(uint16(r));  go = l <= size(T,1);
    X(n,:) = [go q 0 r 0 0 0 0 b1(i1+1) v1 b2(i2+1) v2];
    [idle, u, k, r1, r2, s, v, last] = ulsch_mux_hdl_mex(go, uint8(q), false, c{:}, false, false, z, false, ...
        fi(b1(i1+1),0,2,0), v1, fi(b2(i2+1),0,2,0), v2);
    Y(n,:) = [idle u k r1 r2 double(s) v last];
    i1 = i1 + (v1 && r1);  i2 = i2 + (v2 && r2);
    if v, out(end+1,1) = double(s); end %#ok<AGROW>
    done = last && l > size(T,1);
    l = l + (idle && go);
    if done, break, end
end
assert(done && i1 == numel(g1) && i2 == numel(g2), 'the core did not finish');
X = X(1:n,:);  Y = Y(1:n,:);
end
