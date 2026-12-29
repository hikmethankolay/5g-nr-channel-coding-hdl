function tests = tDciFormats
%tDciFormats DCI formats 0_0, 1_0, 2_x, 3_x, 4_x: expected widths worked out by hand from clause 7.3.1
%   W(...) lists the nonzero widths in order. Frequency assignment: 24 PRB: 300 -> 9 bits, 48: 1176 -> 11,
%   51: 1326 -> 11, 96: 4656 -> 13, 106: 5671 -> 13, 273: 37401 -> 16.
tests = functiontests(localfunctions);
end
function setupOnce(~)
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src'));  rng(11,'twister');
end
function check(t, fields, expected)
% Order and widths of the present fields, and a pack/unpack round trip with random values
w = [fields{:,2}];
t.verifyEqual(w(w > 0), expected);
v = struct;
for k = 1:size(fields,1), v.(fields{k,1}) = floor(rand*2^fields{k,2}); end
b = packFields38212(fields, v);
t.verifyNumElements(b, sum(expected));
t.verifyEqual(unpackFields38212(fields, b), v);
end
function n = names(fields), n = fields([fields{:,2}] > 0, 1).'; end

function testFormat0_0(t)
base = [4 1 5 1 2 4 2];
check(t, dciFormat0_0(struct('nRB',48)), [1 11 base]);
check(t, dciFormat0_0(struct('nRB',273,'rnti','TC')), [1 16 base]);
check(t, dciFormat0_0(struct('nRB',1)), [1 base]);                                    % log2(1) = 0
check(t, dciFormat0_0(struct('nRB',106,'sharedSpectrumFR1',true)), [1 13 base 2]);
check(t, dciFormat0_0(struct('nRB',106,'FR2_2',true)), [1 13 base]);
check(t, dciFormat0_0(struct('nRB',106,'FR2_2',true,'ChannelAccessMode2_r17',true)), [1 13 base 2]);
il = struct('nRB',106,'useInterlacePUCCH_PUSCH',true,'scs',30,'nRBset',2);            % Y = ceil(log2(3)) = 2
check(t, dciFormat0_0(il), [1 7 base]);
il.scs = 15;                    check(t, dciFormat0_0(il), [1 8 base]);
il.commonSearchSpace = true;    check(t, dciFormat0_0(il), [1 6 base]);
il.commonSearchSpace = false;   il.rnti = 'TC';  il.scs = 30;  check(t, dciFormat0_0(il), [1 5 base]);
t.verifyEqual(names(dciFormat0_0(struct('nRB',48))), {'identifierForDciFormats', ...
    'frequencyDomainResourceAssignment','timeDomainResourceAssignment','frequencyHoppingFlag', ...
    'modulationAndCodingScheme','newDataIndicator','redundancyVersion','harqProcessNumber','tpcCommandForScheduledPusch'});
% UL/SUL indicator: 31 bits here, present only if format 1_0 has more
sul = struct('nRB',48,'supplementaryUplink',true,'sizeFormat1_0',32);
check(t, dciFormat0_0(sul), [1 11 base 1]);
sul.sizeFormat1_0 = 31;  check(t, dciFormat0_0(sul), [1 11 base]);
t.verifyError(@() dciFormat0_0(struct('nRB',48,'supplementaryUplink',true)), 'dci:config');
t.verifyError(@() dciFormat0_0(struct('nrb',48)), 'dci:config');
t.verifyError(@() dciFormat0_0(struct), 'dci:config');
end
function testFormat1_0(t)
s = @(r,varargin) struct('nRB',48,'rnti',r,varargin{:});
check(t, dciFormat1_0(s('C')), [1 11 4 1 5 1 2 4 2 2 3 3]);
check(t, dciFormat1_0(s('TC')), [1 11 4 1 5 1 2 4 2 2 3 3]);
check(t, dciFormat1_0(s('C','sharedSpectrumFR1',true)), [1 11 4 1 5 1 2 4 2 2 3 3 2]);
f = dciFormat1_0(s('C','FR2_2',true,'commonSearchSpace',true));
check(t, f, [1 11 4 1 5 1 2 4 2 2 3 3 2]);  t.verifyEqual(f{end,2}, 2);               % reserved
f = dciFormat1_0(s('TC','FR2_2',true,'commonSearchSpace',true,'ChannelAccessMode2_r17',true));
t.verifyEqual(f{end-1,2}, 2);  t.verifyEqual(f{end,2}, 0);                            % ChannelAccess-CPext
check(t, dciFormat1_0(s('C','FR2_2',true)), [1 11 4 1 5 1 2 4 2 2 3 3]);
check(t, dciFormat1_0(s('SI')), [11 4 1 5 2 1 15]);
check(t, dciFormat1_0(s('SI','FR2_2',true)), [11 4 1 5 2 1 17]);
check(t, dciFormat1_0(s('P')), [2 8 11 4 1 5 2 6]);
check(t, dciFormat1_0(s('P','trsIndBits',6)), [2 8 11 4 1 5 2 6]);
f = dciFormat1_0(s('P','trsIndBits',6));  t.verifyEqual(f{end-1,2}, 6);
check(t, dciFormat1_0(s('P','trsIndBits',2,'sharedSpectrumFR1',true)), [2 8 11 4 1 5 2 2 6]);
check(t, dciFormat1_0(s('RA')), [11 4 1 5 2 16]);
check(t, dciFormat1_0(s('RA','responseWindowOver10ms',true)), [11 4 1 5 2 16]);
check(t, dciFormat1_0(s('MsgB','responseWindowOver10ms',true)), [11 4 1 5 2 2 14]);
check(t, dciFormat1_0(s('RA','responseWindowOver10ms',true,'sharedSpectrumFR1',true)), [11 4 1 5 2 2 16]);
o = @(varargin) dciFormat1_0(s('PDCCH-order',varargin{:}));
check(t, o(), [1 11 6 1 6 4 10]);
check(t, o('sharedSpectrumFR1',true), [1 11 6 1 6 4 12]);
check(t, o('FR2_2',true), [1 11 6 1 6 4 10]);
check(t, o('FR2_2',true,'commonSearchSpace',true), [1 11 6 1 6 4 12]);
check(t, o('EarlyUL_SyncConfig',3), [1 11 6 1 6 4 2 1 7]);                            % Y1 = 2 + 1
check(t, o('EarlyUL_SyncConfig',4), [1 11 6 1 6 4 3 1 6]);
check(t, o('tag2_Id',true), [1 11 6 1 6 4 10]);
check(t, o('tag2_Id',true,'twoCoresetPools',true), [1 11 6 1 6 4 1 9]);
one = {'tag2_Id',true,'SSB_MTC_AdditionalPCI',true,'prachAssociationDCI_1_0',true};
check(t, o(one{:}), [1 11 6 1 6 4 1 9]);
check(t, o(one{:},'pathlossOffsetInTciState',true), [1 11 6 1 6 4 10]);
check(t, o('pathlossOffsetPRACH_DCI_1_0',true), [1 11 6 1 6 4 10]);
f = o('EarlyUL_SyncConfig',1,'tag2_Id',true,'twoCoresetPools',true,'pathlossOffsetInTciState',true, ...
    'pathlossOffsetPRACH_DCI_1_0',true,'rach_Config_Adapt',true,'sbfd_RACH',true);
check(t, f, [1 11 6 1 6 4 1 1 1 1 1 1 4]);
t.verifyEqual(names(f), {'identifierForDciFormats','frequencyDomainResourceAssignment','randomAccessPreambleIndex', ...
    'ulSulIndicator','ssPbchIndex','prachMaskIndex','cellIndicator','prachAssociationIndicator', ...
    'prachRetransmissionIndicator','pathlossOffsetIndicator','prachResourceIndicator','rachOccasionIndicator','reserved'});
end
function testFormat1_0SameSizeForAllRnti(t)
% The reserved bits of the clause exist to give all common search space variants one size, 4_0 and 4_1 too
for nRB = [24 48 96]
    for shared = [false true]
        n = [];
        for r = {'C','TC','P','SI','RA','MsgB','PDCCH-order'}
            f = dciFormat1_0(struct('nRB',nRB,'rnti',r{1},'commonSearchSpace',true,'FR2_2',shared));
            n(end+1) = sum([f{:,2}]); %#ok<AGROW>
        end
        t.verifyEqual(n, (28 + 2*shared + ceil(log2(nRB*(nRB+1)/2)))*ones(1,7));
    end
    f = dciFormat4_0(struct('nRB',nRB));  g = dciFormat4_1(struct('nRB',nRB));
    t.verifyEqual([sum([f{:,2}]) sum([g{:,2}])], n([1 1]) - 2);
end
end
function testGroupFormats(t)
f = dciFormat2_0(struct('maxSFIindex',[15 16 0],'nRBsets',3,'coDurationListSize',[64 33 1], ...
    'nSwitchTriggers',2,'payloadSize',40));
check(t, f, [4 5 1 3 6 6 1 1 1 12]);
f = dciFormat2_0(struct('maxSFIindex',[511 7],'nSwitchTriggers',1,'positionInDCI',[6 0 15],'payloadSize',18));
check(t, f, [3 3 9 1 2]);
t.verifyEqual(names(f), {'slotFormatIndicator2','gap2','slotFormatIndicator1','searchSpaceSwitchingFlag1','padding'});
t.verifyError(@() dciFormat2_0(struct('maxSFIindex',[511 7],'positionInDCI',[2 0])), 'dci:blocks');
t.verifyError(@() dciFormat2_0(struct('payloadSize',129)), 'dci:size');
check(t, dciFormat2_1(struct('N',3)), [14 14 14]);
check(t, dciFormat2_1(struct('N',9,'payloadSize',126)), 14*ones(1,9));
t.verifyError(@() dciFormat2_1(struct('N',10)), 'dci:size');
check(t, dciFormat2_2(struct('N',3,'sizeFormat1_0',39)), [2 2 2 33]);
check(t, dciFormat2_2(struct('N',2,'sizeFormat1_0',39,'twoPC_AdjustmentStates',true)), [1 2 1 2 33]);
t.verifyError(@() dciFormat2_2(struct('N',20,'sizeFormat1_0',39)), 'dci:size');
A = struct('srs_TPC_PDCCH_Group','typeA','srsRequest',[1 0],'nTpc',[3 1],'nClosedLoop',[2 0],'sizeFormat1_0',37);
check(t, dciFormat2_3(A), [2 2 2 2 1 1 2 25]);
A.blockStart = [4 20];                                                                % block 1 ends at bit 14
check(t, dciFormat2_3(A), [4 2 2 2 2 1 1 6 2 15]);
A.blockStart = [4 13];  t.verifyError(@() dciFormat2_3(A), 'dci:blocks');
check(t, dciFormat2_3(struct('srs_TPC_PDCCH_Group','typeB','srsRequest',[1 0],'nClosedLoop',[0 1],'sizeFormat1_0',37)), [2 2 2 1 30]);
check(t, dciFormat2_4(struct('N',2,'ci_PayloadSize',14,'dci_PayloadSizeForCI',30)), [14 14 2]);
check(t, dciFormat2_4(struct('N',1,'ci_PayloadSize',8)), [8 4]);                       % at least 12 bits
check(t, dciFormat2_5(struct('maxAIindex',[127 256],'payloadSize',20)), [7 9 4]);
check(t, dciFormat2_5(struct('maxAIindex',0,'positionInDCI',4,'payloadSize',12)), [4 1 7]);
check(t, dciFormat2_1(struct('N',2,'positionInDCI',[28 0],'payloadSize',56)), [14 14 14 14]);
check(t, dciFormat2_4(struct('N',2,'ci_PayloadSize',[7 14],'positionInDCI',[14 0],'dci_PayloadSizeForCI',30)), [14 7 9]);
check(t, dciFormat2_6(struct('nDormancyGroups',[0 5 2],'sizeDCI_2_6',20)), [1 1 5 1 2 10]);
check(t, dciFormat2_6(struct('nDormancyGroups',1,'blockStart',9,'sizeDCI_2_6',15)), [9 1 1 4]);
check(t, dciFormat2_7(struct('po_NumPerPEI',4,'subgroupsNumPerPO',8,'trsIndBits',6,'payloadSizeDCI_2_7',43)), [8 8 8 8 6 5]);
check(t, dciFormat2_7(struct('po_NumPerPEI',1,'subgroupsNumPerPO',2,'payloadSizeDCI_2_7',12)), [2 10]);
check(t, dciFormat2_8(struct('numberOfFields',3,'aperiodicBeamFieldWidth',5,'nTimeResources',5)), [5 5 5 3 3 3]);
check(t, dciFormat2_8(struct('numberOfFields',2,'aperiodicBeamFieldWidth',6,'nTimeResources',1)), [6 6 1 1]);
check(t, dciFormat2_9(struct('rnti','cellDTRX','cellDTX_DRX',{{'dtxdrx','drx','none','dtx'}}, ...
    'nesMode',[true false false false],'sizeDCI_2_9',14)), [2 1 1 1 9]);
check(t, dciFormat2_9(struct('rnti','adaptSSB_PeriodicityIndication','nSsbBurstPeriodicity',[1 2 0],'sizeDCI_2_9',12)), [1 2 9]);
end
function testSidelinkFormats(t)
c = struct('nResourcePools',3,'nSubchannel',10,'sl_MaxNumPerReserve',2,'nPsfchToPucch',8);
check(t, dciFormat3_0(c), [2 3 4 1 4 6 5 3 3 2]);                                     % 55 -> 6
c.sl_MaxNumPerReserve = 3;  c.slCsRnti = true;                                        % 385 -> 9
check(t, dciFormat3_0(c), [2 3 4 1 4 9 9 3 3 3 2]);
c.interlaceRB = true;  c.nRBset = 4;                                                  % 30 -> 5
check(t, dciFormat3_0(c), [2 3 4 1 4 2 14 9 3 3 3 2]);
c.sizeLargestPool = 60;
check(t, dciFormat3_0(c), [2 3 4 1 4 2 14 9 3 3 3 2 10]);
check(t, dciFormat3_1(struct('nSubchannel',5,'frequencyResourceLocationBits',4,'timeGapBits',4)), [3 3 3 4 4 2 3 1]);
p = struct('nResourcePools',2,'nSlPrs',12,'sl_MaxNumPerReserve',2);
check(t, dciFormat3_2(p), [1 3 4 5 4]);
p.sl_MaxNumPerReserve = 3;  p.slPrsCsRnti = true;                                     % 2*log2(12) = 7.17 -> 8
check(t, dciFormat3_2(p), [1 3 4 9 8 3 1]);
end
function testFormat4_2(t)
b = struct('resourceAllocation','type1','nRB',106,'nDlDataToUL_ACK',8,'sizeDCI_4_2',60);
check(t, dciFormat4_2(b), [13 4 5 1 2 4 3 3 4 1 20]);
c = b;  c.resourceAllocation = 'type0';  c.nRBG = 14;  c.vrb_ToPRB_Interleaver = true;  c.nTimeDomainAllocations = 1;
check(t, dciFormat4_2(c), [14 5 1 2 4 3 3 4 1 23]);
c = struct('resourceAllocation','dynamicSwitch','nRB',106,'nRBG',14,'nTimeDomainAllocations',5,'vrb_ToPRB_Interleaver',true, ...
    'prb_BundlingType','dynamicBundling','nRateMatchPatternGroups',2,'nZpCsiRs',3,'maxNrofCodeWordsScheduledByDCI',2, ...
    'dynamicCodebook',[false true],'nDlDataToUL_ACK',[2 5],'dmrs',[1 1 0; 2 2 0],'tci_PresentInDCI',true, ...
    'priorityIndicatorDCI_4_2',true,'harqFeedbackDciEnabler',true,'sizeDCI_4_2',140);
check(t, dciFormat4_2(c), [15 3 1 1 2 2 5 1 2 5 1 2 4 2 3 3 6 3 1 1 1 76]);
want = [4 5 5 6 5 7 6 8];  k = 0;                                                     % Tables ...-1 2 3 4 7 8 9 10
for enh = 0:1
    for type = 1:2
        for len = 1:2
            k = k + 1;  c = b;  c.dmrs = [type len enh];  f = dciFormat4_2(c);
            t.verifyEqual(f{strcmp(f(:,1),'antennaPorts'),2}, want(k));
        end
    end
end
b.nDlDataToUL_ACK = [2 5];  t.verifyError(@() dciFormat4_2(b), 'dci:config');
b.nDlDataToUL_ACK = 8;  b.sizeDCI_4_2 = 39;  t.verifyError(@() dciFormat4_2(b), 'dci:size');
end
function testPaddingToTwelveBits(t)
f = dciPad38212({'x',5});
t.verifyEqual(f, {'x',5; 'padding',7});
t.verifyEqual(dciPad38212({'x',5;'padding',1;'y',1}, 13), {'x',5;'padding',7;'y',1});
t.verifyError(@() dciPad38212({'x',14}, 13), 'dci:size');
end

function f = L(n), f = {'x', n}; end
function n = S(d, name), n = sum([d.(name){:,2}]); end
function testAlignCommonSearchSpace(t)
% 24 PRB CORESET 0: format 1_0 has 28+9 = 37 bits. Format 0_0: 20 + 9 = 29, or 20 + 16 = 36, or 38 with 2 more
d.css1_0 = dciFormat1_0(struct('nRB',24));
d.css0_0 = dciFormat0_0(struct('nRB',24));
a = dciSizeAlign38212(d);
check(t, a.css0_0, [1 9 4 1 5 1 2 4 2 8]);
d.css0_0 = dciFormat0_0(struct('nRB',273,'sharedSpectrumFR1',true));                  % 38 > 37: cut 1 bit
a = dciSizeAlign38212(d);
check(t, a.css0_0, [1 15 4 1 5 1 2 4 2 2]);
t.verifyEqual(a.css1_0, d.css1_0);
d.css0_0 = dciFormat0_0(struct('nRB',24,'supplementaryUplink',true,'sizeFormat1_0',37));
a = dciSizeAlign38212(d);
t.verifyEqual(a.css0_0(end-1:end,:), {'padding',7; 'ulSulIndicator',1});              % indicator is the last bit
end
function testAlignUeSpecific(t)
% UL 273, DL 24 PRB: 0_0 has 36, 1_0 has 37 bits. UL 273 + 2 bits: 38, so 1_0 is padded, not cut
d.uss1_0 = dciFormat1_0(struct('nRB',24));  d.uss0_0 = dciFormat0_0(struct('nRB',273));
a = dciSizeAlign38212(d);  t.verifyEqual([S(a,'uss0_0') S(a,'uss1_0')], [37 37]);
d.uss0_0 = dciFormat0_0(struct('nRB',273,'sharedSpectrumFR1',true));
a = dciSizeAlign38212(d);  t.verifyEqual([S(a,'uss0_0') S(a,'uss1_0')], [38 38]);
t.verifyEqual(a.uss1_0{end,1}, 'padding');
d.uss0_0_sul = dciFormat0_0(struct('nRB',24));                                        % SUL and non-SUL
a = dciSizeAlign38212(d);  t.verifyEqual([S(a,'uss0_0') S(a,'uss0_0_sul') S(a,'uss1_0')], [38 38 38]);
end
function testAlignStep2(t)
d = struct('uss0_0',{L(40)},'uss1_0',{L(40)},'f0_1',{L(38)},'f0_1_sul',{L(40)},'f1_1',{L(40)});
[a, i] = dciSizeAlign38212(d);
t.verifyEqual([S(a,'f0_1') S(a,'f0_1_sul') S(a,'f1_1')], [41 41 41]);                 % aligned, then one bit
t.verifyEqual([i.nSizes i.nSizesCRNTI], [2 2]);  t.verifyEmpty(i.step4);  t.verifyEmpty(i.errors);
end
function testAlignStep4(t)
% Five sizes, all with C-RNTI: 40 (css), 44 (uss), 50, 52, 45 -> 0_1 = 44 gets one bit in step 2
d = struct('css0_0',{L(40)},'css1_0',{L(40)},'uss0_0',{L(44)},'uss1_0',{L(44)},'f0_1',{L(44)},'f1_1',{L(52)});
t.verifyError(@() dciSizeAlign38212(d), 'dci:align');                                 % the initial variants are missing
fd = 'frequencyDomainResourceAssignment';
d.ini0_0 = {'y',30; fd,13};  d.ini1_0 = L(40);
[a, i] = dciSizeAlign38212(d);                                                        % 40 40 44 52: three sizes
t.verifyEqual(a.uss0_0, {'y',30; fd,10});  t.verifyEqual(S(a,'f0_1'), 44);            % step 2 padding removed
t.verifyFalse(isfield(a,'ini0_0'));  t.verifyEqual(i.step4, '4A');  t.verifyEqual(i.nSizesCRNTI, 3);
d.f0_2 = L(30);  d.f1_2 = L(35);                                                      % 40 44 52 30 35: 4B, 4C
[a, i] = dciSizeAlign38212(d);
t.verifyEqual([S(a,'f0_2') S(a,'f1_2') S(a,'f0_1') S(a,'f1_1')], [35 35 52 52]);
t.verifyEqual(i.step4, '4C');  t.verifyEqual(i.nSizes, 3);  t.verifyEmpty(i.errors);
d.f0_3 = L(70);  d.f1_3 = L(60);                                                      % 40 35 52 70: still 4, C-RNTI limit 3
[a, i] = dciSizeAlign38212(d);
t.verifyEqual([S(a,'f0_3') S(a,'f1_3')], [70 70]);
t.verifyEqual(i.step4, '4D');  t.verifyEqual(i.errors, {'more than 3 DCI sizes with C-RNTI'});
% The limit of 4 counts formats without C-RNTI: 40, 50, 52 and two others
d = struct('css1_0',{L(40)},'f0_1',{L(50)},'f1_1',{L(52)});
[a, i] = dciSizeAlign38212(d, [20 30]);
t.verifyEqual(S(a,'f0_1'), 52);  t.verifyEqual([i.nSizes i.nSizesCRNTI], [4 2]);
[a, i] = dciSizeAlign38212(d, 20);
t.verifyEqual(S(a,'f0_1'), 50);  t.verifyEmpty(i.step4);
end
function testAlignReports(t)
[~, i] = dciSizeAlign38212(struct('uss0_0',{L(40)},'uss1_0',{L(40)},'f0_2',{L(40)},'f1_2',{L(45)}));
t.verifyEqual(i.check, {'uss0_0 f0_2'});  t.verifyEmpty(i.errors);
d = struct('css1_0',{L(40)},'uss0_0',{L(50)},'uss1_0',{L(50)},'f0_1',{L(40)},'f0_2',{L(60)}, ...
    'f1_1',{L(39)},'ini0_0',{L(40)},'ini1_0',{L(40)});
[~, i] = dciSizeAlign38212(d);                                                        % 40 50 60 39 -> 4A -> 40 60 39
t.verifyEqual(i.errors, {'uss0_0 f0_1 have the same size'});
t.verifyError(@() dciSizeAlign38212(struct('f9_9',{L(1)})), 'dci:align');
end
function testFallbackBuilder(t)
% CORESET 0 with 48, initial UL 51, active 273 and 106 resource blocks, SUL with 24 and 48
b = struct('initialUL',51,'activeUL',273,'initialDL',24,'activeDL',106,'coreset0',48);
n = structfun(@(f) sum([f{:,2}]), dciFallback38212(b)).';                            % 1_0: 28+, 0_0: 20+
t.verifyEqual(n, [39 31 41 36 39 31]);
b.coreset0 = 0;  b.initialUL_sul = 24;  b.activeUL_sul = 48;
d = dciFallback38212(b);
t.verifyEqual(fieldnames(d).', {'css1_0','css0_0','css0_0_sul','uss1_0','uss0_0','uss0_0_sul','ini1_0','ini0_0','ini0_0_sul'});
t.verifyEqual(structfun(@(f) sum([f{:,2}]), d).', [37 32 30 41 37 32 37 32 30]);      % UL/SUL indicator in all 0_0
[d, i] = dciSizeAlign38212(d);
t.verifyEqual(structfun(@(f) sum([f{:,2}]), d).', [37 37 37 41 41 41]);  t.verifyEqual(i.nSizes, 2);
d = dciFallback38212(rmfield(b,{'initialUL_sul','activeUL_sul'}), struct('sharedSpectrumFR1',true), struct('sharedSpectrumFR1',true));
t.verifyEqual(structfun(@(f) sum([f{:,2}]), d).', [39 33 43 38 39 33]);
end
function testRulesFrom38213And38214(t)
% Table 5.1.2.2.1-1 at the limits of its rows, and a start that is not a multiple of P
n = arrayfun(@(b) dciRbgCount38214(b, 0, 1), [36 37 72 73 144 145 275]);
t.verifyEqual(n, [18 10 18 10 18 10 18]);
t.verifyEqual([dciRbgCount38214(106,5,2) dciRbgCount38214(106,5,3) dciRbgCount38214(20,3,3)], [7 4 3]);
% Table 8.3-1 of TS 38.213 and the configured lists; 49 RB: 11 bits, 106 RB: 13 bits
[o, n] = arrayfun(@(v) dciHoppingOffset38212(49, v, 11, []), [1023 1024]);
t.verifyEqual([o n], [24 12 1 1]);
[o, n] = arrayfun(@(v) dciHoppingOffset38212(106, v*2^11 + 7, 13, []), 0:3);
t.verifyEqual([o n], [53 26 -26 NaN 2 2 2 2]);
t.verifyEqual(dciHoppingOffset38212(106, 2^12, 13, [10 20]), 20);
t.verifyEqual(dciHoppingOffset38212(106, 3*2^11, 13, [10 20 30 40]), 40);
end
function testTables(t)
t.verifyEqual(dciMeaning38212('1.1.1-4', 1), 'Type2A-ULChannelAccess defined in clause 4.2.1.2.1 in TS 37.213 [14] | 3');
t.verifyEqual(dciMeaning38212('1.1.1-2', 3), '3');
rows = [2 4 2 4 4 4 4 2 2 4 2 2];  k = 0;
for n = ["1.1.1-1","1.1.1-2","1.1.1-3","1.1.1-4","1.1.1-4A","1.1.1-4B","1.2.1-1","1.2.1-2","1.2.1-3","1.2.1-4","1.2.1-5","1.2.1-6"]
    k = k + 1;  T = dciTables38212('meanings');
    t.verifyEqual(sort(T.value(T.table == "7.3." + n)), (0:rows(k)-1).', char(n));
end
end
function testAlignSidelink(t)
d = struct('css1_0',{L(40)},'f0_1',{L(50)},'f1_1',{L(52)},'f3_0',{L(41)},'f3_1',{L(20)},'f3_2',{L(30)});
a = dciSizeAlign38212(d);                                                             % 40 50 52 41: four sizes
t.verifyEqual([S(a,'f3_0') S(a,'f3_1') S(a,'f3_2')], [41 41 41]);
[a, i] = dciSizeAlign38212(d, 60);                                                    % five: up to 50
t.verifyEqual([S(a,'f3_0') S(a,'f3_1') S(a,'f3_2')], [50 50 50]);  t.verifyEmpty(i.errors);
d.f3_0 = L(61);  [~, i] = dciSizeAlign38212(d, 60);
t.verifyEqual(i.errors, {'sidelink format larger than all others and more than 4 DCI sizes'});
end
