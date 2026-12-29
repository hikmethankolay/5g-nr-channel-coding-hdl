function tests = tDciDecode
%tDciDecode Meaning of received DCI bits, bandwidth part change, dormancy bitmap and the size rules around the formats
tests = functiontests(localfunctions);
end
function setupOnce(~)
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src'));  rng(12,'twister');
end
function s = set(s, varargin)
for k = 1:2:numel(varargin), s.(varargin{k}) = varargin{k+1}; end
end
function [v, m, info] = send(format, cfg, values, varargin)
% Through the encoder side with this configuration, then the decoder
if format(1) == '1', values.identifierForDciFormats = 1; end
build = str2func(['dciFormat' format]);
[v, m, info] = dciDecode38212(format, varargin{1}, packFields38212(build(cfg), values), varargin{2:end});
end
function c = ul
c = struct('resourceAllocation','type1', 'nRB',106, 'nBWP_RRC',1, 'txConfig','codebook', 'nSRS',2, ...
    'nrofSRS_Ports',2, 'maxRank',2, 'codebookSubset','fullyAndPartialAndNonCoherent', 'reportTriggerSize',2);
end

function testRiv(t)
% Every allocation, encoded with the formula of TS 38.214 clause 5.1.2.2.2
for N = [1 2 5 10 24 51 273]
    n = 0;
    for S = 0:N-1, for L = 1:N-S
        if L-1 <= floor(N/2), riv = N*(L-1) + S; else, riv = N*(N-L+1) + (N-1-S); end
        [s, l] = riv38214(riv, N);  n = n + isequal([s l], [S L]);
    end, end
    t.verifyEqual(n, N*(N+1)/2);
    t.verifyEmpty(riv38214(N*(N+1)/2, N));
end
end
function testFrequency(t)
c = struct('resourceAllocation','dynamicSwitch', 'nRB',51, 'nRBG',13);            % 14 bits
a = dciFrequency38212(bin2dec('01000000000101'), 14, c, false, 2);
t.verifyEqual(a.rbg, [0 10 12]);
a = dciFrequency38212(2^13 + 51*9 + 20, 14, c, false, 2);
t.verifyEqual([a.type a.start a.length], [1 20 10]);  t.verifyEmpty(a.hoppingOffset);
a = dciFrequency38212(2^13 + 3*2^9 + 51*4 + 7, 14, c, true, 4);                   % 11 bits: 2 for the offset
t.verifyEqual([a.start a.length a.hoppingOffset], [7 5 3]);
c = struct('resourceAllocation','type1', 'nRB',106, 'nRBG',0, 'resourceAllocationType1Granularity',4, 'nStart',2);
a = dciFrequency38212(27*2 + 5, 9, c, false, 2);                                  % 27 groups of 4 blocks
t.verifyEqual([a.start a.length], [5 3]);
% Interlaces: 30 kHz bitmap, 15 kHz RIV with M = 10 and Table 6.1.2.2.3-1, 3 RB sets
c = struct('useInterlacePUCCH_PUSCH',true, 'subcarrierSpacing',30, 'nRBset',3);
a = dciFrequency38212(bin2dec('10010011'), 8, c, false, 2);
t.verifyEqual(a.interlaces, [0 3]);  t.verifyEqual([a.rbSetStart a.rbSetLength], [0 2]);
c.subcarrierSpacing = 15;
a = dciFrequency38212((10*2+4)*8 + 2, 9, c, false, 2);
t.verifyEqual(a.interlaces, [4 5 6]);  t.verifyEqual([a.rbSetStart a.rbSetLength], [2 1]);
m0 = [0 0 1 1 2 2 3 4];  l = {[0 5],[0 1 5 6],[0 5],[0 1 2 3 5 6 7 8],[0 5],[0 1 2 5 6 7],[0 5],[0 5]};   % as printed
for k = 0:7
    a = dciFrequency38212((55+k)*8, 9, c, false, 2);  t.verifyEqual(a.interlaces, m0(k+1) + l{k+1});
end
a = dciFrequency38212(63*8 + 7, 9, c, false, 2);  t.verifyEmpty(a.interlaces);  t.verifyEmpty(a.rbSetStart);
end
function testNoAllocation(t)
c = @(r) struct('resourceAllocation',r);
got = [dciNoAllocation38212(0,9,c('type0')) dciNoAllocation38212(511,9,c('type0')) dciNoAllocation38212(0,9,c('type1')) ...
    dciNoAllocation38212(511,9,c('type1')) dciNoAllocation38212(0,9,c('dynamicSwitch')) dciNoAllocation38212(511,9,c('dynamicSwitch'))];
t.verifyEqual(got, [true false false true true true]);
c = struct('resourceAllocation','type1', 'useInterlacePUCCH_PUSCH',true, 'subcarrierSpacing',30);
t.verifyEqual([dciNoAllocation38212(0,6,c) dciNoAllocation38212(63,6,c)], [true false]);
c.subcarrierSpacing = 15;
t.verifyEqual([dciNoAllocation38212(0,7,c) dciNoAllocation38212(127,7,c)], [false true]);
end

function testUplinkCodebook(t)
c = set(ul, 'frequencyHopping',true, 'PTRS_UplinkConfig',1);
[v, m] = send('0_1', c, struct('bandwidthPartIndicator',1, 'frequencyDomainResourceAssignment',2^12 + 106*3 + 11, ...
    'frequencyHoppingFlag',1, 'redundancyVersion',2, 'srsResourceIndicator',1, 'precodingInformationAndNumberOfLayers',7, ...
    'antennaPorts',1, 'srsRequest',2, 'ptrsDmrsAssociation',1, 'modulationAndCodingScheme',19), c);
t.verifyEqual(v.modulationAndCodingScheme, 19);
t.verifyEqual(m.bandwidthPartIndicator, 'BWP-Id = 1');
f = m.frequencyDomainResourceAssignment;  t.verifyEqual([f.start f.length f.hoppingOffset], [11 4 1]);
t.verifyEqual(m.redundancyVersion, 2);  t.verifyEqual(m.srsResourceIndicator.sri, 1);
t.verifyEqual(m.precodingInformationAndNumberOfLayers, struct('layers',2, 'tpmi',1));           % Table -4: value 7
t.verifyEqual(m.antennaPorts, struct('cdmGroups',2, 'ports',[0 1], 'frontLoad',1, 'nscid',-1));   % Table -9
t.verifySubstring(m.srsRequest, 'set to 2');  t.verifySubstring(m.ptrsDmrsAssociation, '2nd scheduled');
[~, m] = send('0_1', c, struct('precodingInformationAndNumberOfLayers',12), c);
t.verifyEqual({m.precodingInformationAndNumberOfLayers m.antennaPorts}, {'reserved','reserved'});
% SRS resource with fewer ports than the largest: 2 of 4 ports use Table -4 instead of -2
c4 = set(ul, 'nrofSRS_Ports',4, 'maxRank',4);
[~, m] = send('0_1', c4, struct('precodingInformationAndNumberOfLayers',7), c4);
t.verifyEqual(m.precodingInformationAndNumberOfLayers.tpmi, 3);  t.verifyEqual(m.precodingInformationAndNumberOfLayers.layers, 2);
[~, m] = send('0_1', c4, struct('precodingInformationAndNumberOfLayers',7), c4, struct('srsPorts',2));
t.verifyEqual(m.precodingInformationAndNumberOfLayers.tpmi, 1);
% Transform precoder indicator 0 = enabled: Table -6 or -6A
d = set(ul, 'dynamicTransformPrecoderFieldPresence',true);
[~, m] = send('0_1', d, struct('antennaPorts',3), d);
t.verifyEqual(m.transformPrecoderIndicator, 'enabled');  t.verifyEqual(m.antennaPorts.ports, 3);
[~, m] = send('0_1', d, struct('antennaPorts',3), d, struct('pi2BPSK',true));
t.verifyEqual([m.antennaPorts.ports m.antennaPorts.nscid], [2 1]);
end
function testUplinkAntennaTables(t)
% The table has to follow the rank: every entry has as many ports as the SRI has layers. Two values per table as printed
for type = 1:2, for len = 1:2, for enh = [false true]
    c = set(ul, 'txConfig','nonCodebook', 'nSRS',8, 'maxMIMO_Layers',8, 'dmrs', ...
        struct('dmrs_Type',type, 'maxLength',len, 'dmrs_TypeEnh',enh));
    first = [0 8 36 92 162 218 246 254];               % first SRI value of each number of layers with 8 resources
    ranks = 8;
    if ~enh, ranks = [4 8; 6 8];  ranks = ranks(type,len); end
    for rank = 1:ranks
        [~, m] = send('0_1', c, struct('srsResourceIndicator',first(rank)), c);
        t.verifyEqual(m.srsResourceIndicator, struct('layers',rank, 'sri',0:rank-1));
        t.verifyNumElements(m.antennaPorts.ports, rank);
        t.verifyEqual(m.antennaPorts.frontLoad <= len, true);
    end
    if ranks < 8
        t.verifyError(@() send('0_1', c, struct('srsResourceIndicator',first(ranks+1)), c), 'dci:value');
    end
end, end, end
end
function testTwoPanels(t)
% Two SRS resource sets without codebook, SDM: layers add up, rank 3 uses the tables with suffix A
c = set(ul, 'txConfig','nonCodebook', 'nSRS',[4 4], 'maxMIMO_Layers',2, 'multipanelScheme','SDM', ...
    'maxMIMO_LayersforSDM',2, 'maxNrofPorts_SDM',2, 'PTRS_UplinkConfig',2, 'maxRank',2);
x = struct('srsResourceSetIndicator',2, 'srsResourceIndicator',5, 'secondSrsResourceIndicator',2, 'antennaPorts',1, ...
    'ptrsDmrsAssociation',2);
[~, m] = send('0_1', c, x, c);
t.verifyEqual(m.srsResourceIndicator.sri, [0 2]);  t.verifyEqual(m.secondSrsResourceIndicator.sri, 2);
t.verifyEqual(m.antennaPorts.ports, [0 2 3]);                                       % Table -10A
t.verifySubstring(m.ptrsDmrsAssociation{1}, '2nd');  t.verifySubstring(m.ptrsDmrsAssociation{2}, '1st');
[~, m] = send('0_1', c, set(x, 'srsResourceSetIndicator',0), c);
t.verifyFalse(isfield(m, 'secondSrsResourceIndicator'));  t.verifyEqual(m.antennaPorts.ports, [0 1]);       % rank 2
% Repetition: the second indicator lists only entries with the layers of the first (Table -29A)
c = set(ul, 'txConfig','nonCodebook', 'nSRS',[3 4], 'maxMIMO_Layers',2);
[~, m] = send('0_1', c, struct('srsResourceSetIndicator',3, 'srsResourceIndicator',5, 'secondSrsResourceIndicator',4), c);
t.verifyEqual(m.srsResourceIndicator.sri, [1 2]);  t.verifyEqual(m.secondSrsResourceIndicator.sri, [1 3]);
% Codebook, second precoding information of Table -4B with the layers of the first
c = set(ul, 'nSRS',[2 2], 'nrofSRS_Ports',[2 2]);
[~, m] = send('0_1', c, struct('srsResourceSetIndicator',2, 'precodingInformationAndNumberOfLayers',2, ...
    'secondPrecodingInformation',1), c);
t.verifyEqual(m.precodingInformationAndNumberOfLayers.layers, 2);
t.verifyEqual(m.secondPrecodingInformation, struct('layers',2, 'tpmi',1));
end
function testUplinkLayouts(t)
% Several PUSCH: the time domain entry selects the layout. CG-DFI: flag and RNTI do
c = set(ul, 'maxScheduledPUSCH',3);
[v, m] = send('0_1', set(c, 'multiplePUSCH',true), struct('timeDomainResourceAssignment',5, 'newDataIndicator',6, ...
    'redundancyVersion',3), c, struct('multipleEntries',[5 7]));
t.verifyEqual(v.newDataIndicator, 6);  t.verifyEqual(m.newDataIndicator, [1 1 0]);
t.verifyEqual(m.redundancyVersion, [0 2 2]);
c = set(ul, 'cg_RetransmissionTimer',true, 'sharedSpectrumFR1',true, 'ul_AccessConfigList',4);
[~, m] = send('0_1', set(c, 'indicateCG_DFI',true), struct('dfiFlag',1, 'harqAckBitmap',2^15+1), c, struct('csRnti',true));
t.verifyEqual(find(m.harqAckBitmap) - 1, [0 15]);
[~, m] = send('0_1', c, struct('dfiFlag',1, 'channelAccessCPextCAPC',2), c);
t.verifySubstring(m.channelAccessCPextCAPC, 'entry 3');
% Two codewords, the second disabled by MCS 26 and rv 1
c = set(ul, 'nrofSRS_Ports',8, 'maxRank',8, 'CodebookTypeUL','codebook1');
[~, m] = send('0_1', c, struct('modulationAndCodingScheme2',26, 'redundancyVersion2',1), c);
t.verifyEqual([m.transportBlock1Enabled m.transportBlock2Enabled], [true false]);
end
function test0_2(t)
c = set(ul, 'numberOfBitsForRV',1, 'harq_ProcessNumberSize',4, 'srs_Request',1, 'supplementaryUplink',true);
[~, m] = send('0_2', c, struct('redundancyVersion',1, 'srsRequest',3, 'precodingInformationAndNumberOfLayers',2), c);
t.verifyEqual(m.redundancyVersion, 3);                                              % Table 7.3.1.2.3-1
t.verifySubstring(m.srsRequest, 'upplementary');  t.verifySubstring(m.srsRequest, 'set to 1');
t.verifyEqual(m.antennaPorts.ports, [0 1]);                                         % field absent: value 0
end
function test0_3(t)
one = set(ul, 'numberOfBitsForRV',1, 'harq_ProcessNumberSize',3);  one = rmfield(one, 'reportTriggerSize');
c.cells = {one, set(one, 'nRB',24, 'nrofSRS_Ports',1, 'maxRank',1), one};
x = struct('frequencyDomainResourceAssignment_1',2^13-1, 'frequencyDomainResourceAssignment_2',24*2+5, ...
    'redundancyVersion_2',1, 'frequencyDomainResourceAssignment_3',7, 'precodingInformationAndNumberOfLayers',2);
[~, m, info] = send('0_3', c, x, c);
t.verifyEqual(info.cells, [2 3]);  t.verifyFalse(isfield(m, 'frequencyDomainResourceAssignment_1'));
t.verifyEqual([m.frequencyDomainResourceAssignment_2.start m.frequencyDomainResourceAssignment_2.length], [5 3]);
t.verifyEqual([m.redundancyVersion_2 m.redundancyVersion_3], [3 0]);
t.verifyEqual([m.precodingInformationAndNumberOfLayers_2.layers m.precodingInformationAndNumberOfLayers_3.layers], [1 2]);
% With a combination list the entry selects the blocks, and the special values have no meaning
c.scheduledCellComboList = {1, [1 3], [1 2 3]};  c.tdra_FieldIndexList = 10;
[~, m, info] = send('0_3', set(c, 'scheduledCells',2), struct('scheduledCellsIndicator',1, 'timeDomainResourceAssignment',6, ...
    'frequencyDomainResourceAssignment_1',2^13-1), c);
t.verifyEqual(info.cells, [1 3]);  t.verifySubstring(m.timeDomainResourceAssignment, '7th');
t.verifySubstring(m.scheduledCellsIndicator, '2nd');
end

function c = dl
c = struct('resourceAllocation','type1', 'nRB',51, 'nBWP_RRC',4, 'maxNrofCodeWordsScheduledByDCI',2, ...
    'dmrs',struct('dmrs_Type',2, 'maxLength',1), 'pdsch_HARQ_ACK_Codebook','dynamic', 'nServingCells',2, ...
    'vrb_ToPRB_Interleaver',true, 'maxCodeBlockGroupsPerTransportBlock',4, 'tci_SelectionPresentInDCI',true);
end
function test1_1(t)
c = dl;
x = struct('bandwidthPartIndicator',2, 'vrbToPrbMapping',1, 'antennaPorts',1, 'downlinkAssignmentIndex',9, ...
    'cbgTransmissionInformation',bin2dec('10110001'), 'tciSelection',2, 'redundancyVersion',3);
[~, m] = send('1_1', c, x, c);
t.verifySubstring(m.bandwidthPartIndicator, 'BWP-Id = 3');  t.verifyEqual(m.vrbToPrbMapping, 'Interleaved');
t.verifyEqual(m.downlinkAssignmentIndex, struct('counter',2, 'total',1, 'totalOtherGroup',[]));
t.verifyEqual(m.cbgTransmissionInformation, [1 0 1 1; 0 0 0 1]);  t.verifySubstring(m.tciSelection, 'Both');
t.verifyEqual(m.antennaPorts.ports, 0:5);                                           % Table 2.2-3, two codewords
[~, m] = send('1_1', c, set(x, 'modulationAndCodingScheme2',26, 'redundancyVersion2',1), c);
t.verifyFalse(m.transportBlock2Enabled);  t.verifyEqual(m.antennaPorts.ports, 1);   % the one codeword column
[~, m] = send('1_1', c, set(x, 'modulationAndCodingScheme2',26, 'redundancyVersion2',1, 'antennaPorts',24), c, struct('twoTciStates',true));
t.verifyEqual(m.antennaPorts.ports, [0 2 3]);                                       % added by Table 2.2-3A
end
function testDormancy(t)
c = rmfield(dl, 'vrb_ToPRB_Interleaver');
x = struct('frequencyDomainResourceAssignment',2^11-1, 'modulationAndCodingScheme',bin2dec('10011'), 'newDataIndicator',1, ...
    'redundancyVersion',1, 'harqProcessNumber',bin2dec('1000'));
[~, m, info] = send('1_1', c, x, c, struct('nScell',9));
t.verifyEqual(info.dormancy, [1 0 0 1 1 1 0 1 1]);  t.verifyFalse(isfield(m, 'antennaPorts'));
[~, ~, info] = send('1_1', c, set(x, 'antennaPorts',18, 'dmrsSequenceInitialization',1), c, struct('nScell',18));
t.verifyEqual(info.dormancy(13:18), [1 0 0 1 0 1]);                                 % 12 bits before the antenna ports
[~, m, info] = send('1_1', c, set(x, 'frequencyDomainResourceAssignment',5), c, struct('nScell',9));
t.verifyEmpty(info.dormancy);  t.verifyTrue(isfield(m, 'antennaPorts'));
o = set(c, 'pdsch_HARQ_ACK_OneShotFeedback',true);
[~, ~, info] = send('1_1', o, set(x, 'oneShotHarqAckRequest',1), o, struct('nScell',9));  t.verifyEmpty(info.dormancy);
t.verifyError(@() send('1_1', c, x, c, struct('nScell',31)), 'dci:config');
% Format 1_3: cell 2 has no allocation and carries the bitmap, cell 1 is scheduled
one = struct('resourceAllocation','type0', 'nRB',51, 'nRBG',7, 'numberOfBitsForRV',2, 'harq_ProcessNumberSize',4);
c = struct;  c.cells = {one, one};
x = struct('frequencyDomainResourceAssignment_1',65, 'modulationAndCodingScheme_2',9, 'newDataIndicator_2',1);
[~, m, info] = send('1_3', c, x, c, struct('nScell',8));
t.verifyEqual(info.dormancy, [0 1 0 0 1 1 0 0]);  t.verifyEqual(info.cells, 1);
t.verifyEqual(m.frequencyDomainResourceAssignment_1.rbg, [0 6]);
t.verifyFalse(isfield(m, 'frequencyDomainResourceAssignment_2'));
end

function testBandwidthPartChange(t)
% From 24 to 106 blocks: 9 -> 13 bits, zeros in front. Back: the 9 LSBs
small = set(ul, 'nRB',24);  s = struct('bwpCfg',{{[], ul}});
x = struct('bandwidthPartIndicator',1, 'frequencyDomainResourceAssignment',2*106+9, 'antennaPorts',2, ...
    'precodingInformationAndNumberOfLayers',0);
[v, m] = send('0_1', small, x, small, s);
t.verifyEqual(v.frequencyDomainResourceAssignment, 221);
t.verifyEqual([m.frequencyDomainResourceAssignment.start m.frequencyDomainResourceAssignment.length], [9 3]);
x.frequencyDomainResourceAssignment = 2^12 + 2*24 + 3;
[v, m] = send('0_1', ul, x, ul, struct('bwpCfg',{{[], small}}));
t.verifyEqual(v.frequencyDomainResourceAssignment, 51);
t.verifyEqual([m.frequencyDomainResourceAssignment.start m.frequencyDomainResourceAssignment.length], [3 3]);
[~, m] = send('0_1', ul, set(x, 'bandwidthPartIndicator',0), ul, struct('bwpCfg',{{[], small}}));
t.verifyEqual(m.frequencyDomainResourceAssignment.start, 13);                       % active part: 4147 = 39*106 + 13
% dynamicSwitch and a shorter field: resource allocation type 0
big = set(ul, 'resourceAllocation','dynamicSwitch', 'nRBG',14);
[~, m] = send('0_1', small, set(x, 'frequencyDomainResourceAssignment',511), small, struct('bwpCfg',{{[], big}}));
t.verifyEqual(m.frequencyDomainResourceAssignment.rbg, 5:13);
% PTRS-DMRS association only for the indicated part: not present
p = set(ul, 'PTRS_UplinkConfig',1);  x.frequencyDomainResourceAssignment = 0;
[~, m, info] = send('0_1', small, x, small, struct('bwpCfg',{{[], p}}));
t.verifyFalse(isfield(m, 'ptrsDmrsAssociation'));
t.verifyEqual(info.fields{strcmp(info.fields(:,1),'ptrsDmrsAssociation'),2}, 0);
% Transport block 2 only for the indicated part: ignored
c1 = set(dl, 'maxNrofCodeWordsScheduledByDCI',1);
[~, m] = send('1_1', c1, struct('bandwidthPartIndicator',1, 'antennaPorts',1), c1, struct('bwpCfg',{{[], dl}}));
t.verifyFalse(isfield(m, 'transportBlock2Enabled'));  t.verifyEqual(m.antennaPorts.ports, 1);
% TCI field: present as for the active part
a = set(dl, 'tci_PresentInDCI',true);
[v, ~, info] = send('1_1', a, struct('bandwidthPartIndicator',1, 'transmissionConfigurationIndication',6), a, struct('bwpCfg',{{[], dl}}));
t.verifyEqual(v.transmissionConfigurationIndication, 6);
t.verifyEqual(info.fields{strcmp(info.fields(:,1),'transmissionConfigurationIndication'),2}, 3);
end
function testInterlacedBandwidthPartChange(t)
% X and Y change on their own (TS 38.213 clause 12): 15 kHz, 1 RB set -> 30 kHz, 3 sets, and back
k15 = set(ul, 'useInterlacePUCCH_PUSCH',true, 'subcarrierSpacing',15, 'nRBset',1);
k30 = set(k15, 'subcarrierSpacing',30, 'nRBset',3);
x = struct('bandwidthPartIndicator',1, 'frequencyDomainResourceAssignment',bin2dec('110110'));
v = send('0_1', k15, x, k15, struct('bwpCfg',{{[], k30}}));
t.verifyEqual(v.frequencyDomainResourceAssignment, bin2dec('10110000'));
x.frequencyDomainResourceAssignment = bin2dec('10110101');
v = send('0_1', k30, x, k30, struct('bwpCfg',{{[], set(k15, 'nRBset',2)}}));
t.verifyEqual(v.frequencyDomainResourceAssignment, bin2dec('01011001'));
end
function testBandwidthPartChangeSeveralCells(t)
% Cell 2 has the indicated bandwidth part, cell 1 has not and keeps its own
one = struct('resourceAllocation','type1', 'nRB',51, 'nBWP_RRC',1, 'numberOfBitsForRV',2, 'harq_ProcessNumberSize',4);
c.cells = {one, set(one, 'nBWP_RRC',3)};  d.cells = {c.cells{1}, set(c.cells{2}, 'nRB',273)};
x = struct('bandwidthPartIndicator',2, 'frequencyDomainResourceAssignment_1',51+4, 'frequencyDomainResourceAssignment_2',273+4);
[~, m] = send('1_3', c, x, c, struct('bwpCfg',{{[], [], d}}));
t.verifyEqual([m.frequencyDomainResourceAssignment_1.start m.frequencyDomainResourceAssignment_1.length], [4 2]);
t.verifyEqual([m.frequencyDomainResourceAssignment_2.start m.frequencyDomainResourceAssignment_2.length], [4 2]);
end

function testSizeRules(t)
a = dciFormat1_1(dl);  b = dciFormat1_1(set(dl, 'tci_PresentInDCI',true));  c = dciFormat1_1(set(dl, 'cif',true));
[a2, b2, c2] = dciEqualSize38212(a, b, c);  n = @(f) sum([f{:,2}]);
t.verifyEqual([n(a2) n(b2) n(c2)], repmat(n(a)+3, 1, 3));  t.verifyEqual(c2, c);
% CS-RNTI
cs = dciFormat0_1(set(ul, 'reportTriggerSize',0));  full = dciFormat0_1(ul);
f = dciCsRnti38212(cs, full);
bits = packFields38212(f, struct('modulationAndCodingScheme',5));
t.verifyEqual(unpackFields38212(full, bits).modulationAndCodingScheme, 5);
t.verifyError(@() dciCsRnti38212(full, cs), 'dci:config');
% Bandwidth part of an SCell
t.verifyEqual({dciScellBwp38212('1_1',true,false,true,true), dciScellBwp38212('1_1',false,false,false,true), ...
    dciScellBwp38212('0_3',false,false,true,true), dciScellBwp38212('1_3',false,false,true,true), ...
    dciScellBwp38212('0_1',true,true,false,false)}, {'active','firstActiveDownlinkBWP-Id','firstActiveUplinkBWP-Id', ...
    'firstWithinActiveTimeBWP-Id','firstOutsideActiveTimeBWP-Id'});
% Secondary PUCCH group
s = dciSecondaryPucch38212(dl, struct('pdsch_HARQ_ACK_Codebook','semiStatic', 'pucch_sSCellDyn',true));
t.verifyEqual(n(dciFormat1_1(s)), n(a) - 4 + 1);
t.verifyError(@() dciSecondaryPucch38212(dl, struct('nRB',1)), 'dci:config');
end
function testRandomBits(t)
% Any bit pattern must decode without an error, and pack again to the same bits
c03 = set(ul, 'numberOfBitsForRV',2, 'harq_ProcessNumberSize',4);  c03 = rmfield(c03, 'reportTriggerSize');
u3.cells = {c03, set(c03, 'txConfig','nonCodebook', 'nSRS',4, 'maxMIMO_Layers',4)};
u3.sri_Type = 'type2';  u3.antennaPorts_Type = 'type2';  u3.srs_RequestList = 9;  u3.srs_OffsetList = 5;
d3.cells = {struct('resourceAllocation','type1', 'nRB',51, 'numberOfBitsForRV',1, 'harq_ProcessNumberSize',4, ...
    'maxNrofCodeWordsScheduledByDCI',2, 'dmrs',struct('dmrs_Type',1,'maxLength',2)), ...
    struct('resourceAllocation','dynamicSwitch', 'nRB',51, 'nRBG',13, 'numberOfBitsForRV',2, 'harq_ProcessNumberSize',4, 'maxScheduledPDSCH',4)};
d3.antennaPorts_Type = 'type2';  d3.scheduledCellComboList = {1, 2, [1 2]};  d3.tci_List = 7;  d3.tci_PresentInDCI = true;
d3.rateMatchList = 9;  d3.zp_CSI_RSList = 3;
u1 = set(ul, 'nSRS',[2 2], 'nrofSRS_Ports',[4 4], 'maxRank',4, 'PTRS_UplinkConfig',2, 'dynamicTransformPrecoderFieldPresence',true, ...
    'supplementaryUplink',true, 'availableSlotOffsetList',3, 'minimumSchedulingOffsetK2',true, 'frequencyHopping',true, ...
    'maxCodeBlockGroupsPerTransportBlock',8, 'sharedSpectrumFR1',true, 'channelAccessMode','semiStatic');
u2 = set(ul, 'numberOfBitsForRV',2, 'harq_ProcessNumberSize',4, 'txConfig','nonCodebook', 'nSRS',[4 3], 'maxMIMO_Layers',4, ...
    'antennaPortsFieldPresence',true, 'nBWP_RRC',4, 'multipanelScheme','SFN', 'maxMIMO_LayersforSFN',2);
d2 = struct('resourceAllocation','type0', 'nRB',51, 'nRBG',13, 'numberOfBitsForRV',1, 'harq_ProcessNumberSize',4, ...
    'numberOfBitsForPUCCH_ResourceIndicator',3, 'downlinkAssignmentIndex',4, 'antennaPortsFieldPresence',true, ...
    'dmrs',struct('dmrs_Type',{1,2}), 'sharedSpectrumFR1',true, 'ul_AccessConfigList',5);
d1 = set(dl, 'advReceiver_MU_MIMO',true, 'supplementaryUplink',true, 'priorityIndicator',true, ...
    'pdsch_HARQ_ACK_Codebook',{{'enhancedDynamic','semiStatic'}}, 'nfi_TotalDAI_Included',true, 'maxCodeBlockGroupsPerTransportBlock',[4 2]);
d1.pdsch_HARQ_ACK_Codebook = {'enhancedDynamic','semiStatic'};
cases = {'0_1',u1; '0_2',u2; '0_3',u3; '1_1',d1; '1_2',d2; '1_3',d3};
for k = 1:size(cases,1)
    f = feval(['dciFormat' cases{k,1}], cases{k,2});
    for r = 1:200
        bits = randi([0 1], sum([f{:,2}]), 1);  bits(1) = cases{k,1}(1) == '1';
        if k == 6, w = f{strcmp(f(:,1),'scheduledCellsIndicator'),2};  bits(2:1+w) = dec2bin(randi(3)-1, w).' - '0'; end
        [v, ~, info] = dciDecode38212(cases{k,1}, cases{k,2}, bits, struct('mappingType','B', 'nScell',4));
        x = rmfield(v, 'padding');  g = info.fields;  n = sum([g{:,2}]) - g{end,2};
        t.assertEqual(packFields38212(g(1:end-1,:), x), bits(1:n));
    end
end
end
