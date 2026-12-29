function tests = tModelsSidelink
%tModelsSidelink SCI formats against sizes worked out by hand from clause 8, SCI and SL-BCH coding
%   against 5G Toolbox, multiplexing against the literal loops of clause 8.2.1
tests = functiontests(localfunctions);
end
function setupOnce(~)
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src'));  rng(8,'twister');
end
function testFormat1A(t)
c = struct('sl_NumSubchannel',10, 'sl_MaxNumPerReserve',2, 'sl_PSSCH_DMRS_TimePatternList',2, 'sl_NumReservedBits',2);
f = sciFormat1A(c);
%                 pri frq time per dmrs fmt beta port mcs tab psf res cot conf
check(t, f, [3 6 5 0 0 2 2 1 5 0 0 2 0 0]);                    % 26 bits
t.verifyEqual(f(:,1).', {'priority','frequencyResourceAssignment','timeResourceAssignment', ...
    'resourceReservationPeriod','dmrsPattern','secondStageSciFormat','betaOffsetIndicator','numberOfDmrsPort', ...
    'modulationAndCodingScheme','additionalMcsTableIndicator','psfchOverheadIndication','reserved', ...
    'cotSharingFlag','conflictInformationReceiverFlag'});
c.sl_ResourceReservePeriodList = 1:4;                          % ignored without sl_MultiReserveResource
check(t, sciFormat1A(c), [3 6 5 0 0 2 2 1 5 0 0 2 0 0]);
d = c;  d.sl_MaxNumPerReserve = 3;  d.sl_MultiReserveResource = "enabled";  d.sl_PSSCH_DMRS_TimePatternList = 2:4;
d.sl_Additional_MCS_Table = ["qam256" "qam64LowSE"];  d.sl_PSFCH_Period = 4;  d.sl_NumReservedBits = 4;
d.sl_IndicationUE_B = "enabled";
check(t, sciFormat1A(d), [3 9 9 2 2 2 2 1 5 2 1 3 0 1]);       % 385 combinations, 42 bits
d.sl_Additional_MCS_Table = "qam256";  d.sl_PSFCH_Period = 1;  d.sl_IndicationUE_B = "disabled";
check(t, sciFormat1A(d), [3 9 9 2 2 2 2 1 5 1 0 4 0 0]);
s = c;  s.sl_TransmissionStructureForPSCCHandPSSCH = "contiguousRB";
check(t, sciFormat1A(s), [3 6 5 0 0 2 2 1 5 0 0 1 1 0]);
s.sl_TransmissionStructureForPSCCHandPSSCH = "interlaceRB";  s.sl_NumSubchannel = 5;  s.nRBset = 3;
s.sl_IndicationUE_B = "enabled";
check(t, sciFormat1A(s), [3 7 5 0 0 2 2 1 5 0 0 0 1 1]);       % X = 3, Y = 4
s.sl_MaxNumPerReserve = 3;
check(t, sciFormat1A(s), [3 10 9 0 0 2 2 1 5 0 0 0 1 1]);      % 14 -> 4 and 55 -> 6
s.sl_NumReservedBits = 1;
t.verifyError(@() sciFormat1A(s), 'sci:reserved');
w = @(n,r) sum(cell2mat(subsref(sciFormat1A(setfield(setfield(c,'sl_NumSubchannel',n),'sl_MaxNumPerReserve',r)), ...
    substruct('()',{2,2}))));                                  %#ok<SFLD>
t.verifyEqual([w(1,2) w(2,2) w(27,2) w(1,3) w(2,3) w(27,3)], [0 2 9 0 3 13]);
end
function testFormat1B(t)
c = struct('sl_SRC_ID_LenDedicatedSL_PRS_RP',12, 'sl_MaxNumPerReserveDedicatedSL_PRS_RP',2, ...
    'sl_PRS_ResourcesDedicatedSL_PRS_RP',1:5, 'sl_NumReservedBitsSCI1B_DedicatedSL_PRS_RP',2);
f = sciFormat1B(c);
check(t, f, [3 12 24 2 0 5 3 0 2]);
t.verifyEqual(f(:,1).', {'priority','sourceID','destinationID','castTypeIndicator','resourceReservationPeriod', ...
    'timeResourceAssignment','resourceIDIndication','slPrsRequest','reserved'});
c.sl_SRC_ID_LenDedicatedSL_PRS_RP = 24;  c.sl_MaxNumPerReserveDedicatedSL_PRS_RP = 3;
c.sl_PRS_ResourceReservePeriodList = 1:16;  c.sl_SCI_basedSL_PRS_TxTriggerSCI1_B = true;
c.sl_NumReservedBitsSCI1B_DedicatedSL_PRS_RP = 0;
check(t, sciFormat1B(c), [3 24 24 2 4 9 5 1 0]);               % ceil(2*log2(5)) = 5, not 2*3
end
function testFormats2A2B2D(t)
A = [4 1 2 8 16 1 2 1];  B = [4 1 2 8 16 1 12 4];
f = sciFormat2A();
check(t, f, A);
t.verifyEqual(f(:,1).', {'harqProcessNumber','newDataIndicator','redundancyVersion','sourceID','destinationID', ...
    'harqFeedbackEnabled','castTypeIndicator','csiRequest'});
check(t, sciFormat2A(struct('cotSharingFlag',0)), A);
for mu = 0:3
    check(t, sciFormat2A(struct('cotSharingFlag',1,'mu',mu)), [A 2 2 24 4+mu]);
end
f = sciFormat2B();
check(t, f, B);
t.verifyEqual(f(7:8,1).', {'zoneID','communicationRangeRequirement'});
c = struct('embeddedSciFormat',0, 'sl_PRS_ResourcesSharedSL_PRS_RP',1:12);
check(t, sciFormat2D(c), [4 0 2 A 13]);
c.embeddedSciFormat = 1;  c.sl_SCI_basedSL_PRS_TxTriggerSCI2_D = true;
check(t, sciFormat2D(c), [4 1 2 B 0]);
c.cotSharingFlag = 1;  c.mu = 1;                               % 2-A has 68 bits, 2-B is padded
check(t, sciFormat2D(c), [4 1 2 B 20]);
c.embeddedSciFormat = 2;
t.verifyError(@() sciFormat2D(c), 'sci:embedded');
end
function testFormat2C(t)
H = [4 1 2 8 16 1 1 1];
c = struct('providingRequestingIndicator',0, 'mu',0, 'sl_NumSubchannel',10);
check(t, sciFormat2C(c), [H 18 18 8 14 1 8 0]);                % 9 + 9 + 0 per combination, 101 bits
c.providingRequestingIndicator = 1;
check(t, sciFormat2C(c), [H 3 4 0 0 28 0 32 0]);
c.sl_DetermineResourceType = "ueb";
check(t, sciFormat2C(c), [H 3 4 0 0 28 1 31 0]);
% Largest configuration: reaches exactly 140 bits, the limit of the polar interleaver (K = 164)
c = struct('providingRequestingIndicator',0, 'mu',3, 'sl_NumSubchannel',27, 'nRBset',5, ...
    'sl_TransmissionStructureForPSCCHandPSSCH',"interlaceRB", 'sl_MultiReserveResource',"enabled", ...
    'sl_ResourceReservePeriodList',1:16);
check(t, sciFormat2C(c), [H 32 32 8 17 1 10 6]);
c.providingRequestingIndicator = 1;
check(t, sciFormat2C(c), [H 3 5 3 4 34 0 32 25]);
c.sl_TransmissionStructureForPSCCHandPSSCH = "contiguousRB";   % no RB set parts
check(t, sciFormat2C(c), [H 3 5 0 4 34 0 32 10]);  % 88 - 46 = 42
end
function testSciCoding(t)
% First stage equals DCI with RNTI 0; second stage differs in the coded bit interleaver only
for A = [12 26 35 48 101 140]
    for E = [ceil(1.3*(A+24)) 216 432 1200 4096]
        if E < A + 27, continue, end
        a = randi([0 1], A, 1);
        g1 = sciEncode38212(a, E, 1);  g2 = sciEncode38212(a, E, 2);
        t.verifyEqual(g1, double(nrDCIEncode(a, 0, E)));
        c = crc38212(a, '24C', true);  K = numel(c);
        d = nrPolarEncode(c, E);
        t.verifyEqual(g2, double(nrRateMatchPolar(d, K, E, true)));
        for stage = 1:2
            g = g1;  if stage == 2, g = g2; end
            y = rateRecoverPolar38212(max(min(round(8*(1-2*g) + 3*randn(E,1)),31),-31), K, numel(d), stage == 2);
            [b, ok] = polarDecode38212(y, K, E, 3, 0);
            t.verifyTrue(ok);  t.verifyEqual(b(1:A), a);
        end
    end
end
end
function testFieldsToCodedBitsAndBack(t)
c = struct('providingRequestingIndicator',1, 'mu',1, 'sl_NumSubchannel',12, 'sl_DetermineResourceType',"ueb");
r = struct('embeddedSciFormat',1, 'sl_PRS_ResourcesSharedSL_PRS_RP',1:7);
a1 = struct('sl_NumSubchannel',10, 'sl_MaxNumPerReserve',3, 'sl_PSSCH_DMRS_TimePatternList',2:4, 'sl_NumReservedBits',3);
b1 = struct('sl_SRC_ID_LenDedicatedSL_PRS_RP',24, 'sl_MaxNumPerReserveDedicatedSL_PRS_RP',3, ...
    'sl_PRS_ResourcesDedicatedSL_PRS_RP',1:5, 'sl_NumReservedBitsSCI1B_DedicatedSL_PRS_RP',1);
F = {sciFormat1A(a1), sciFormat1B(b1), sciFormat2A(), sciFormat2B(), sciFormat2C(c), sciFormat2D(r)};
for k = 1:6
    f = F{k};  w = [f{:,2}].';
    v = cell2struct(num2cell(floor(rand(size(w)).*2.^w)), f(:,1));
    a = packFields38212(f, v);
    g = sciEncode38212(a, 480, 1 + (k > 2));
    y = rateRecoverPolar38212(9*(1-2*g), numel(a)+24, 512, k > 2);
    [b, ok] = polarDecode38212(y, numel(a)+24, 480, 3, 0);
    t.verifyTrue(ok);
    t.verifyEqual(unpackFields38212(f, b), v);
end
end
function testCodedSymbols(t)
p = struct('oSci2',35, 'betaOffset',2.25, 'Qm',2, 'R1024',120, 'sl_Scaling',1, 'nPrb',50, 'nSh',12, ...
    'nDmrs',2, 'sl_TimeResourcePSCCH',3, 'sl_FreqResourcePSCCH',10);
[Q, G] = sci2CodedSymbols38212(p);
t.verifyEqual([Q G], [576 1152]);                              % 566.4 -> 567: 300 in the DM-RS symbol, then 23 blocks
q = p;  q.nPrb = 10;   q.sl_Scaling = 0.5;                   % cap 0.5*(12*120-360) = 540 = 45 blocks
t.verifyEqual(sci2CodedSymbols38212(q), 540);
q.sl_PSFCH_Period = 4;
t.verifyEqual(sci2CodedSymbols38212(q), 540);                  % indication 0: no PSFCH symbols
q.psfchOverheadIndication = 1;
t.verifyEqual(sci2CodedSymbols38212(q), 360);                  % 9 symbols
q.sl_PSFCH_Period = 1;  q.psfchOverheadIndication = 0;
t.verifyEqual(sci2CodedSymbols38212(q), 360);
q.nSlPrs = 2;
t.verifyEqual(sci2CodedSymbols38212(q), 240);                  % 7 symbols
q.sl_Scaling = 0.65;
t.verifyEqual(sci2CodedSymbols38212(q), 312);                  % 0.65*480 is exact, 60 + 21 blocks. 313 would give 324
e = p;  e.oSci2 = 40;  e.betaOffset = 1.25;  e.R1024 = 512;    % (64*1.25)/(2*0.5) = 80 exactly
e.nPrb = 10;
t.verifyEqual(sci2CodedSymbols38212(e), 84);                   % 60 in the DMRS symbol, then 24
p.R1024 = 30;
t.verifyError(@() sci2CodedSymbols38212(p), 'sci2:length');
q = struct('oSci2',20,'betaOffset',14/8,'Qm',2,'R1024',822,'sl_Scaling',1,'nPrb',22,'nSh',6,'sl_PSFCH_Period',1,'lD',6, ...
    'nDmrs',2,'sl_TimeResourcePSCCH',3,'sl_FreqResourcePSCCH',22);
t.verifyError(@() sci2CodedSymbols38212(q), 'sci2:space');     % PSCCH covers every counted symbol
end
function testResourceMap(t)
% By hand: 4 blocks, DM-RS in symbols 1 6 11, PSCCH in 2 blocks and 2 symbols, PT-RS in blocks 1 and 3
p = struct('nPrb',4, 'lD',13, 'nDmrs',3, 'sl_TimeResourcePSCCH',2, 'sl_FreqResourcePSCCH',2);
r = psschResourceMap38211(p);
d = [6 6 6 6];  n = [12 12 12 12];
t.verifyEqual(r.', [0 0 6 6, 0 0 12 12, n n n, d, n n n n, d, n]);
p.ptrs = struct('L',1, 'K',2, 'nId',1, 'nLayers',1);
r = psschResourceMap38211(p);  n = [12 11 12 11];
t.verifyEqual(r.', [0 0 6 6, 0 0 12 11, n n n, d, n n n n, d, n]);
p.pscchPrb = [1 3];                                            % interlaced PSCCH
r = psschResourceMap38211(p);
t.verifyEqual(r(1:8).', [6 0 6 0, 12 0 12 0]);
% PSCCH as wide as PSSCH hides the DM-RS of symbol 1: the SCI starts at symbol 6
q = rmfield(p, {'ptrs','pscchPrb'});  q.sl_FreqResourcePSCCH = 4;
t.verifyEqual(psschResourceMap38211(q).', [d 12*ones(1,16) d 12*ones(1,4)]);
q.lD = 8;
t.verifyError(@() psschResourceMap38211(q), 'pssch:dmrs');     % no 3-symbol pattern for l_d = 8
end
function testResourceMapAgainstToolbox(t)
% PDSCH with the same DM-RS symbols has the same DM-RS (one CDM group) and PT-RS rules, with n_RNTI for N_ID
offs = ["00" "01" "10" "11"];  n = 0;
for lD = [6 9 10 11 13]
  for nDmrs = 2:min(4, 2+(lD>=9)+(lD>=11))
    for L = [1 2 4]
      for K = [2 4]
        p = struct('nPrb',randi([5 60]), 'lD',lD, 'nDmrs',nDmrs, 'sl_TimeResourcePSCCH',2+mod(n,2), 'sl_FreqResourcePSCCH',0);
        s = struct('L',L, 'K',K, 'nId',randi([0 65535]), 'nLayers',1, 'resourceElementOffset',randi([0 3]));
        p.ptrs = s;
        [~, m] = psschResourceMap38211(p);
        c = nrCarrierConfig('NSizeGrid',p.nPrb);
        d = nrPDSCHConfig('PRBSet',0:p.nPrb-1, 'SymbolAllocation',[0 lD-1], 'RNTI',s.nId, 'EnablePTRS',true);
        d.DMRS.CustomSymbolSet = find(any(m == 1)) - 1;
        d.PTRS.TimeDensity = L;  d.PTRS.FrequencyDensity = K;
        d.PTRS.REOffset = char(offs(s.resourceElementOffset+1));
        x = zeros(12*p.nPrb, 14);
        x(nrPDSCHDMRSIndices(c, d)) = 1;  x(nrPDSCHPTRSIndices(c, d)) = 2;
        t.verifyEqual(m, x(:,1:lD-1));
        n = n + 1;
      end
    end
  end
end
t.verifyGreaterThan(n, 50);
p.ptrs.nLayers = 2;  p.ptrs.resourceElementOffset = 1;         % second port two subcarriers higher
[~, m2] = psschResourceMap38211(p);  p.ptrs.nLayers = 1;
[~, m1] = psschResourceMap38211(p);
t.verifyEqual(m2 == 2, m1 == 2 | circshift(m1 == 2, 2));
end
function testPtrsDensity(t)
f = @(mcs, nPrb) ptrsDensity38214(mcs, nPrb, false, [5 10 20], [8 32]);
t.verifyEmpty(f(4, 40));  t.verifyEmpty(f(12, 7));
g = zeros(4,2);  c = [5 8; 10 31; 19 32; 28 100];
for i = 1:4, [g(i,1), g(i,2)] = f(c(i,1), c(i,2)); end
t.verifyEqual(g, [4 2; 2 2; 2 4; 1 4]);
[L, K] = ptrsDensity38214(0, 1, false, [], []);                % nothing configured
t.verifyEqual([L K], [1 2]);
t.verifyEqual(ptrsDensity38214(10, 50, true, [5 10 10], []), 1);    % equal thresholds switch density 2 off
t.verifyError(@() ptrsDensity38214(28, 50, true, [], []), 'ptrs:mcs');
end
function testScrambling(t)
% Against the literal loop of TS 38.211 clause 8.3.1.1
a = randi([0 1], 26, 1);  c = crc38212(a, '24C', true);
nId = mod(sum(c(end-23:end).' .* 2.^(23:-1:0)), 2^16);
t.verifyEqual(sciNid38211(a), nId);
for NL = 1:2
    g = randi([0 1], 48, 1);  u = randi([0 1], 40, 1);
    b = slschMultiplex38212(u, g, NL, 2);  M = numel(b);  M2 = 48*NL;
    c = double(nrPRBS(2^15*nId + 1010, M));
    w = zeros(M,1);  j = 0;
    for i = 0:M-1
        if b(i+1) == -1
            w(i+1) = w(i-1);  j = j + 1;
        elseif i < M2
            w(i+1) = mod(b(i+1) + c(i-j+1), 2);
        else
            w(i+1) = mod(b(i+1) + c(i-M2+1), 2);
        end
    end
    h = find(b == -1);  b(h) = b(h-2);
    t.verifyEqual(mod(b + psschScramblingSequence38211(nId, 48, 40, NL), 2), w);
end
end
function testBroadcast(t)
% Clause 8.1: BCH chain without payload interleaving and scrambling, other E
for E = [1386 1782]
    a = randi([0 1], 32, 1);  c = crc38212(a, '24C');
    t.verifyEqual(c, double(nrCRCEncode(a, '24C')));
    f = rateMatchPolar38212(polarEncode38212(c, E, 9), 56, E, false);
    d = nrPolarEncode(c, E);
    t.verifyEqual(f, double(nrRateMatchPolar(d, 56, E)));
    y = rateRecoverPolar38212(max(min(round(4*(1-2*f) + 4*randn(E,1)),31),-31), 56, 512, false);
    [b, ok] = polarDecode38212(y, 56, E, 2);
    t.verifyTrue(ok);  t.verifyEqual(b, c);
end
end
function testMultiplex(t)
t.verifyEqual(slschMultiplex38212([1;1;0], [1;0;0;1], 1, 2), [1 0 0 1 1 1 0].');
t.verifyEqual(slschMultiplex38212([1;1;0], [1;0;0;1], 2, 2), [1 0 -1 -1 0 1 -1 -1 1 1 0].');
for Qm = [2 4]
    s = randi([0 1], 10*Qm, 1);  u = randi([0 1], 77, 1);
    g = [];  m = 0;                                            % loops of clause 8.2.1 for N_L = 2
    for i = 0:numel(s)/Qm-1
        for v = 0:1
            for q = 0:Qm-1
                if v == 0, g(m+1,1) = s(i*Qm+q+1); else, g(m+1,1) = -1; end
                m = m + 1;
            end
        end
    end
    for i = 0:numel(u)-1, g(m+1,1) = u(i+1);  m = m + 1; end
    t.verifyEqual(slschMultiplex38212(u, s, 2, Qm), g);
end
end
function testDemultiplex(t)
% Hand-worked: with two layers the pairs (5,7) and (-20,-20) are added, the second one clips
y = [5 -3 7 -4 -20 30 -20 10 1 -2].';
[s, d] = slschDemultiplex38212(y, 4, 2, 2);
t.verifyEqual(s, [12 -7 -32 31].');  t.verifyEqual(d, [1 -2].');
[s, d] = slschDemultiplex38212(y, 4, 1, 2);
t.verifyEqual(s, y(1:4));  t.verifyEqual(d, y(5:10));
end
function testInterpretation(t)
% Tables 8.3.1.1-1 to -3, 8.3.1.2-1, 8.4.1.1-1 and 8.4.1.4-1, all rows
sl = struct('sl_TransmissionStructureForPSCCHandPSSCH',"interlaceRB");
one = @(f,k,cot) getfield(sciInterpret38212("1-A", struct('priority',0, 'secondStageSciFormat',k, 'betaOffsetIndicator',k, ...
    'numberOfDmrsPort',mod(k,2), 'cotSharingFlag',cot, 'conflictInformationReceiverFlag',mod(k,2)), f), 'secondStageSciFormat'); %#ok<GFLD>
all4 = @(f,cot) [one(f,0,cot) one(f,1,cot) one(f,2,cot) one(f,3,cot)];
t.verifyEqual(all4(struct,0), ["2-A" "2-B" "2-C" "2-D"]);
t.verifyEqual(all4(sl,0), ["2-A" "reserved" "2-C" "reserved"]);
t.verifyEqual(all4(sl,1), ["2-A" "reserved" "reserved" "reserved"]);
m = sciInterpret38212("1-A", struct('priority',7, 'secondStageSciFormat',0, 'betaOffsetIndicator',2, 'numberOfDmrsPort',1, ...
    'cotSharingFlag',0, 'conflictInformationReceiverFlag',1), struct('sl_BetaOffsets2ndSCI',[3 5 9 11]));
t.verifyEqual(m, struct('priority',8, 'secondStageSciFormat',"2-A", 'betaOffsetIndex',9, 'betaOffset',3.125, 'antennaPorts',[1000 1001], ...
    'canReceiveConflictInformation',true));
want = ["broadcast" "groupcast" "unicast" "reserved"];
wantA = ["broadcast" "groupcast ACK/NACK" "unicast" "groupcast NACK only"];
for k = 0:3
    m = sciInterpret38212("1-B", struct('priority',0, 'castTypeIndicator',k));
    t.verifyEqual(m, struct('priority',1, 'castType',want(k+1)));
    v = struct('redundancyVersion',k, 'castTypeIndicator',k);
    t.verifyEqual(sciInterpret38212("2-A", v), struct('redundancyVersion',k, 'castType',wantA(k+1)));
    m = sciInterpret38212("2-A", v, sl);
    t.verifyEqual(m.castType == "reserved", k == 3);
end
v = struct('castTypeIndicator',0, 'capc',3, 'cotSharingCastType',2, 'cotSharingAdditionalID',hex2dec('AB1234'));
m = sciInterpret38212("2-A", v, sl);
t.verifyEqual({m.capc m.cotSharingCastType m.cotSharingDestinationID m.cotSharingSourceID}, {4 "unicast" hex2dec('1234') hex2dec('AB')});
v.cotSharingCastType = 1;  m = sciInterpret38212("2-A", v, sl);
t.verifyEqual(m.cotSharingSourceID, "reserved");
v = struct('providingRequestingIndicator',1, 'priority',1, 'resourceSetType',0);
t.verifyEqual(sciInterpret38212("2-C", v), struct('priority',2, 'purpose',"requesting", 'castType',"unicast"));
m = sciInterpret38212("2-C", v, struct('sl_DetermineResourceType',"ueb"));
t.verifyEqual(m.resourceSetType, "preferred");
v = struct('providingRequestingIndicator',0, 'resourceSetType',1);
t.verifyEqual(sciInterpret38212("2-C", v), struct('purpose',"providing", 'castType',"unicast", 'resourceSetType',"non-preferred"));
v = struct('embeddedSciFormat',0, 'redundancyVersion',2, 'castTypeIndicator',2);
t.verifyEqual(sciInterpret38212("2-D", v), struct('embeddedSciFormat',"2-A", ...
    'embedded',struct('redundancyVersion',2, 'castType',"unicast")));
v.embeddedSciFormat = 1;
t.verifyEqual(sciInterpret38212("2-D", v).embedded, struct('redundancyVersion',2));
v.embeddedSciFormat = 3;
t.verifyEqual(sciInterpret38212("2-D", v).embeddedSciFormat, "reserved");
end
function check(t, f, w)
t.verifyEqual([f{:,2}], w);
v = cell2struct(num2cell(floor(rand(size(w)).*2.^w)).', f(:,1));   % pack and unpack again
b = packFields38212(f, v);
t.verifyEqual(numel(b), sum(w));
t.verifyEqual(unpackFields38212(f, b), v);
end
