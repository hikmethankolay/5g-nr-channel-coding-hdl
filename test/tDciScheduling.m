function tests = tDciScheduling
%tDciScheduling DCI formats 0_1, 0_2, 0_3, 1_1, 1_2, 1_3: expected widths worked out by hand from clause 7.3.1
%   check(...) lists the nonzero widths in order. Frequency assignment, type 1: 24 PRB: 300 -> 9 bits,
%   48: 1176 -> 11, 51: 1326 -> 11, 106: 5671 -> 13, 273: 37401 -> 16.
tests = functiontests(localfunctions);
end
function setupOnce(t)
root = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(root, 'src'));  rng(11,'twister');
t.TestData.ports = readtable(fullfile(root,'data','dci_antenna_ports.csv'), 'TextType','string', 'Delimiter',',');
t.TestData.tpmi  = readtable(fullfile(root,'data','dci_precoding.csv'), 'TextType','string', 'Delimiter',',');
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
function w = width(fields, name), w = fields{strcmp(fields(:,1), name), 2}; end
function n = names(fields), n = fields([fields{:,2}] > 0, 1).'; end
function s = set(s, varargin)
for k = 1:2:numel(varargin), s.(varargin{k}) = varargin{k+1}; end
end
function c = ul15()                                    % Release 15 uplink: 106 PRB, 2 ports, rank 2, 2 SRS resources
c = struct('resourceAllocation','type1', 'nRB',106, 'nBWP_RRC',1, 'txConfig','codebook', 'nSRS',2, ...
    'nrofSRS_Ports',2, 'maxRank',2, 'codebookSubset','fullyAndPartialAndNonCoherent', 'reportTriggerSize',2);
end

function test0_1Release15(t)
f = dciFormat0_1(ul15);
check(t, f, [1 1 13 4  5 1 2  4  1 2  1 4 3  2 2  1 1]);     % 48 bits
t.verifyEqual(names(f), {'identifierForDciFormats','bandwidthPartIndicator','frequencyDomainResourceAssignment', ...
    'timeDomainResourceAssignment','modulationAndCodingScheme','newDataIndicator','redundancyVersion', ...
    'harqProcessNumber','firstDownlinkAssignmentIndex','tpcCommandForScheduledPusch','srsResourceIndicator', ...
    'precodingInformationAndNumberOfLayers','antennaPorts','srsRequest','csiRequest','dmrsSequenceInitialization', ...
    'ulSchIndicator'});
% One port, no optional field, transform precoder enabled: no DMRS sequence initialization, 2 antenna port bits
check(t, dciFormat0_1(struct('resourceAllocation','type1','nRB',24,'txConfig','codebook','maxRank',1, ...
    'transformPrecoder',true)), [1 9 4 5 1 2 4 1 2 2 2 1]);
end

function test0_1EveryField(t)
% Two SRS resource sets, 4 ports, rank 4, two dynamic sub-codebooks plus multicast, SUL, all optional fields
c = set(ul15, 'cif',true, 'supplementaryUplink',true, 'nBWP_RRC',4, 'resourceAllocation','dynamicSwitch', ...
    'nRBG',14, 'frequencyHopping',true, 'dynamicTransformPrecoderFieldPresence',true, 'harq_ProcessNumberSize',5, ...
    'pdsch_HARQ_ACK_Codebook','dynamic', 'twoSubCodebooks',true, 'pdsch_HARQ_ACK_Codebook_Multicast','dynamic', ...
    'SecondTPCField',true, 'nSRS',[2 4], 'nrofSRS_Ports',[4 4], 'maxRank',4, 'dmrs',struct('dmrs_Type',2), ...
    'PTRS_UplinkConfig',2, 'availableSlotOffsetList',3, 'maxCodeBlockGroupsPerTransportBlock',4, 'betaOffsets',4, ...
    'sharedSpectrumFR1',true, 'ul_AccessConfigList',33, 'p0_PUSCH_SetList',true, 'olpc_ParameterSet',2, ...
    'priorityIndicator',true, 'invalidSymbolPatternIndicator',true, 'minimumSchedulingOffsetK2',true, ...
    'dormancyGroupWithinActiveTime',5, 'sidelinkHarqAck',true, 'searchSpaceGroupIdList',[0 1 2], ...
    'mg_Cancellation',true, 'cg_RetransmissionTimer',true);
check(t, dciFormat0_1(c), [1 3 1 1 2  15 4 1  5 1 2  1 5  2 2 2  2 2  2 2 2  6 5  4  3 2 2  4 2 2  2 1 1  6 1  1 1 1 5 2 2 1]);
end

function test0_1TwoCodewordsAndMultiPusch(t)
% Rank 8: second transport block (5+1+2), 8 ports codebook1 7 bits, 4 PTRS bits, CBG 2x4
c = struct('resourceAllocation','type1', 'nRB',273, 'txConfig','codebook', 'nrofSRS_Ports',8, 'maxRank',8, ...
    'CodebookTypeUL','codebook1', 'PTRS_UplinkConfig',2, 'maxCodeBlockGroupsPerTransportBlock',4);
check(t, dciFormat0_1(c), [1 16 4 5 1 2 5 1 2 4 1 2 7 3 2 8 4 1 1]);
% 4 PUSCH, CBG 4: single 1+2+4+1 = 8 bits, several 4+4+0+0 = 8 bits -> no padding
c = struct('resourceAllocation','type1', 'nRB',51, 'nTimeDomainAllocation',64, 'maxScheduledPUSCH',4, ...
    'maxCodeBlockGroupsPerTransportBlock',4);
check(t, dciFormat0_1(c), [1 11 6 5 1 2 4 1 2 3 2 4 1 1]);
check(t, dciFormat0_1(set(c,'multiplePUSCH',true)), [1 11 6 5 4 4 4 1 2 3 2 1]);
% 8 PUSCH without CBG: single 1+2+1 = 4, several 16 -> 12 zeros behind the DCI for one PUSCH
c = set(c, 'maxScheduledPUSCH',8, 'maxCodeBlockGroupsPerTransportBlock',0);
f = dciFormat0_1(c);
t.verifyEqual(f(end,:), {'padding',12});
t.verifyEqual(sum([f{:,2}]), sum(cell2mat(getWidths(dciFormat0_1(set(c,'multiplePUSCH',true))))));
end
function w = getWidths(f), w = f(:,2); end

function test0_1DownlinkFeedback(t)
c = set(ul15, 'cg_RetransmissionTimer',true, 'sharedSpectrumFR1',true, 'indicateCG_DFI',true);   % 48 + 1 bits
check(t, dciFormat0_1(c), [1 1 16 2 29]);
check(t, dciFormat0_1(set(c,'nrofHARQ_Processes_v1700',true)), [1 1 32 2 13]);
t.verifyError(@() dciFormat0_1(set(c,'cg_RetransmissionTimer',false)), 'dci:config');
end

function testFrequency(t)
c = set(ul15,'nRBG',0);  w = @(varargin) dciWidthFrequency(set(c, varargin{:}));
t.verifyEqual(w('nRB',1), 0);
t.verifyEqual(w('resourceAllocation','type0','nRBG',14), 14);
t.verifyEqual(w('resourceAllocation','dynamicSwitch','nRBG',18), 19);
t.verifyEqual(w('nRB',51,'nStart',3,'resourceAllocationType1Granularity',4), 7);      % ceil(54/4) = 14 -> 105
t.verifyEqual(w('nRB',52,'nStart',4,'resourceAllocationType1Granularity',4), 7);      % 13 -> 91
t.verifyEqual(w('nRB',48,'nStart',5,'resourceAllocationType1Granularity',16), 4);     % ceil(53/16) = 4 -> 10
il = @(scs,n) w('useInterlacePUCCH_PUSCH',true,'subcarrierSpacing',scs,'nRBset',n);
t.verifyEqual([il(30,1) il(30,2) il(15,4) il(15,5)], [5 7 10 10]);                    % Y = 0, 2, 4, 4
t.verifyError(@() w('resourceAllocation','type0'), 'dci:config');
f = dciFormat0_1(set(c,'frequencyHopping',true,'useInterlacePUCCH_PUSCH',true));
t.verifyEqual(width(f,'frequencyHoppingFlag'), 0);
f = dciFormat0_1(set(c,'frequencyHopping',true,'pusch_RepTypeB',true));
t.verifyEqual(width(f,'frequencyHoppingFlag'), 0);
f = dciFormat0_1(set(c,'frequencyHoppingDCI',true,'pusch_RepTypeB',true));
t.verifyEqual(width(f,'frequencyHoppingFlag'), 1);
end

function testSri(t)
d = set(dciWidthDefaults({'uplink','panels'}), 'txConfig','nonCodebook');
sri = @(varargin) sriPair(set(d, varargin{:}));
t.verifyEqual(sri('nSRS',4,'maxMIMO_Layers',1), [2 0]);                               % 4
t.verifyEqual(sri('nSRS',4,'maxMIMO_Layers',2), [4 0]);                               % 4+6
t.verifyEqual(sri('nSRS',4,'maxLayersUE',4), [4 0]);                                  % 15
t.verifyEqual(sri('nSRS',3,'maxLayersUE',4), [3 0]);                                  % 3+3+1
t.verifyEqual(sri('nSRS',8,'maxMIMO_Layers',8), [8 0]);                               % 255
t.verifyEqual(sri('nSRS',[4 4],'maxMIMO_Layers',2), [4 3]);                           % second: max(4,6)
t.verifyEqual(sri('nSRS',[4 4],'maxMIMO_Layers',2,'maxMIMO_LayersforSFN',1), [4 2]);  % second: 4
t.verifyEqual(sri('nSRS',[4 4],'maxMIMO_Layers',1,'maxMIMO_LayersforSDM',2), [4 4]);  % both 4+6
t.verifyEqual(sri('nSRS',[2 4],'maxMIMO_Layers',1,'twoCoresetPools',true), [1 0]);
t.verifyEqual(sri('nSRS',[2 4],'maxMIMO_Layers',1,'twoCoresetPools',true,'sTx_2Panel',true,'coresetPoolIndex',1), [2 0]);
t.verifyEqual(sri('txConfig','codebook','nSRS',[1 3]), [2 2]);
end
function w = sriPair(c), [a,b] = dciWidthSri(c);  w = [a b]; end

function testPrecodingAgainstTables(t)
% Every width that the function can return is the size of the table column that it names
T = t.TestData.tpmi;  d = set(dciWidthDefaults({'uplink','panels'}), 'txConfig','codebook');  seen = strings(0);
subset = {'fullyAndPartialAndNonCoherent','partialAndNonCoherent','nonCoherent'};
for ports = [2 3 4 8], for rank = 1:ports, for mode = ["none","fullpowerMode1"], for tp = [false true]
    if ports == 3 && mode ~= "none", continue, end
    for k = 1:4                                        % coherence, or codebook type with 8 ports
        if ports == 8, c = set(d,'CodebookTypeUL',sprintf('codebook%d',k));
        elseif k == 4 || (ports == 2 && k == 2) || (ports == 3 && k < 3) || (mode ~= "none" && k == 1), continue
        else, c = set(d,'codebookSubset',subset{k});
        end
        c = set(c, 'nrofSRS_Ports',ports, 'maxRank',rank, 'ul_FullPowerTransmission',char(mode));
        for second = [false true]
            if second && ports == 8, continue, end
            if second, c.nSRS = [1 1]; end
            [w, table, column] = dciWidthPrecoding(c, second, tp);
            rows = T(T.table == "7.3.1.1.2-" + table & T.column == column, :);
            values = numel(unique(rows.value));
            t.verifyEqual(2^w, values, sprintf('%d ports, rank %d, table %s column %d', ports, rank, table, column));
            r = rank;  if tp, r = 1; end
            top = max(rows.layers(rows.tpmi >= 0));    % one column for each maxRank with 8 ports, shared otherwise
            t.verifyTrue(top == r || (ports < 8 && r > 1 && top > r));
            seen(end+1) = table; %#ok<AGROW>
        end
    end
end, end, end, end
t.verifyEmpty(setdiff(erase(unique(T.table), "7.3.1.1.2-"), seen));                    % no table left out
end

function testPrecodingRanks(t)
% Rank with two panels: first field max(maxRank, SDM/SFN rank), second field the SDM/SFN rank
d = set(dciWidthDefaults({'uplink','panels'}), 'txConfig','codebook', 'nSRS',[1 1], 'nrofSRS_Ports',[4 4], ...
    'codebookSubset','fullyAndPartialAndNonCoherent', 'maxRank',1);
w = @(varargin) precodingPair(set(d, varargin{:}));
t.verifyEqual(w(), [5 5]);                                                            % Table 3 twice
t.verifyEqual(w('multipanelScheme','SDM','maxRankSDM',2), [6 6]);                     % Table 2 twice
t.verifyEqual(w('multipanelScheme','SFN','maxRankSFN',2), [6 5]);                     % Tables 2 and 2C
t.verifyEqual(w('maxRank',2,'multipanelScheme','SFN','maxRankSFN',1), [6 5]);         % Tables 2 and 3
t.verifyEqual(w('nrofSRS_Ports',[4 2],'maxRank',2), [6 3]);                           % each with its own ports: 2, 4B
t.verifyEqual(w('nrofSRS_Ports',[2 4],'maxRank',2), [6 5]);                           % first field: maximum of both sets
t.verifyEqual(w('twoCoresetPools',true), [5 0]);
t.verifyEqual(w('txConfig','nonCodebook'), [0 0]);
t.verifyEqual(w('nrofSRS_Ports',[1 1]), [0 0]);
% Transform precoder indicator: larger of enabled (Table 3, 5) and disabled (Table 2, 6)
t.verifyEqual(w('maxRank',2,'transformPrecoder',true), [5 5]);
t.verifyEqual(w('maxRank',2,'transformPrecoder',true,'dynamicTransformPrecoderFieldPresence',true), [6 5]);
t.verifyError(@() w('nrofSRS_Ports',[2 2],'maxRank',3), 'dci:config');
t.verifyError(@() w('ul_FullPowerTransmission','mode1'), 'dci:config');
t.verifyError(@() w('nrofSRS_Ports',[3 3]), 'dci:config');                            % non-coherent only
t.verifyEqual(w('nrofSRS_Ports',[3 3],'maxRank',3,'codebookSubset','nonCoherent'), [3 2]);
end
function w = precodingPair(c), w = [dciWidthPrecoding(c,false), dciWidthPrecoding(c,true)]; end

function testAntennaPortsAgainstTables(t)
% {link, dmrs-Type, maxLength, TypeEnh, tables named by the clause for this case}
P = t.TestData.ports;
L = {'UL-TP',1,1,false,["6" "6A"]; 'UL-TP',1,2,false,["7" "7A"]
    'UL',1,1,false,["8" "9" "10" "10A" "11"]
    'UL',1,2,false,["12" "13" "14" "14A" "15" "15A" "15B" "15C" "15D"]
    'UL',2,1,false,["16" "17" "18" "18A" "19" "19A" "19B"]
    'UL',2,2,false,["20" "21" "22" "22A" "23" "23A" "23B" "23C" "23D"]
    'UL',1,1,true,["38" "39" "40" "40A" "41" "42" "43" "44" "45"]
    'UL',1,2,true,["46" "47" "48" "48A" "49" "50" "51" "52" "53"]
    'UL',2,1,true,["54" "55" "56" "56A" "57" "58" "59" "60" "61"]
    'UL',2,2,true,["62" "63" "64" "64A" "65" "66" "67" "68" "69"]
    'DL',1,1,false,["1" "1A"]; 'DL',1,2,false,["2" "2A"]; 'DL',2,1,false,["3" "3A"]; 'DL',2,2,false,["4" "4A"]
    'DL',1,1,true,["7" "7A"]; 'DL',1,2,true,["8" "8A"]; 'DL',2,1,true,["9" "9A"]; 'DL',2,2,true,["10" "10A"]};
seen = strings(0);
for k = 1:size(L,1)
    w = dciWidthAntennaPorts(struct('dmrs_Type',L{k,2},'maxLength',L{k,3},'dmrs_TypeEnh',L{k,4}), L{k,1});
    name = "7.3.1." + (1 + (L{k,1} == "DL")) + ".2-" + L{k,5};
    for n = name
        t.verifyEqual(2^w, numel(unique(P.value(P.table == n))), n);
    end
    seen = [seen name]; %#ok<AGROW>
end
t.verifyEmpty(setxor(unique(P.table), seen));                                         % no table left out
both = [struct('dmrs_Type',1,'maxLength',2) struct('dmrs_Type',2,'maxLength',2)];     % mapping types A and B
t.verifyEqual([dciWidthAntennaPorts(both,'UL') dciWidthAntennaPorts(both,'DL')], [5 6]);
end

function testPtrs(t)
d = set(dciWidthDefaults({'uplink','panels'}), 'txConfig','codebook', 'nrofSRS_Ports',4, 'PTRS_UplinkConfig',1);
w = @(varargin) ptrsPair(set(d, varargin{:}));
t.verifyEqual(w('maxRank',1), [0 0]);
t.verifyEqual(w('maxRank',2), [2 0]);
t.verifyEqual(w('maxRank',2,'PTRS_UplinkConfig',0), [0 0]);
t.verifyEqual(w('maxRank',2,'transformPrecoder',true), [0 0]);
t.verifyEqual(w('maxRank',2,'transformPrecoder',true,'dynamicTransformPrecoderFieldPresence',true), [2 0]);
t.verifyEqual(w('maxRank',2,'nSRS',[1 1]), [2 0]);                                    % one bit for each panel
t.verifyEqual(w('maxRank',3,'nSRS',[1 1]), [2 2]);
t.verifyEqual(w('maxRank',3,'nSRS',[1 1],'multipanelScheme','SFN','maxRankSFN',1), [2 0]);
t.verifyEqual(w('maxRank',1,'nSRS',[1 1],'multipanelScheme','SFN','maxRankSFN',1), [0 0]);
t.verifyEqual(w('maxRank',1,'nSRS',[1 1],'multipanelScheme','SDM','maxRankSDM',1,'maxNrofPorts_SDM',2), [0 0]);
t.verifyEqual(w('maxRank',1,'nSRS',[1 1],'multipanelScheme','SDM','maxRankSDM',1,'maxNrofPorts_SDM',1), [2 0]);
t.verifyEqual(w('maxRank',3,'nrofSRS_Ports',3,'PTRS_UplinkConfig',2), [1 0]);
t.verifyEqual(w('maxRank',3,'nrofSRS_Ports',[3 3],'nSRS',[1 1],'PTRS_UplinkConfig',2), [1 1]);
t.verifyEqual(w('maxRank',3,'nrofSRS_Ports',[3 3],'nSRS',[1 1]), [2 2]);
t.verifyEqual(w('maxRank',2,'nrofSRS_Ports',[3 3],'nSRS',[1 1]), [2 0]);
t.verifyEqual(w('maxRank',8,'nrofSRS_Ports',8), [2 0]);
t.verifyEqual(w('maxRank',8,'nrofSRS_Ports',8,'PTRS_UplinkConfig',2), [4 0]);
end
function w = ptrsPair(c), [a,b] = dciWidthPtrs(c);  w = [a b]; end

function testCommonWidths(t)
d = dciWidthDefaults({'bwp','common','access','dormancy','srs'});
w = @(name, varargin) getfield(dciWidthCommon(set(d, varargin{:})), name); %#ok<GFLD>
t.verifyEqual(arrayfun(@(n) w('bwp','nBWP_RRC',n), 0:4), [0 1 2 2 2]);
t.verifyEqual(arrayfun(@(n) w('srsOffset','availableSlotOffsetList',n), 0:4), [0 0 1 2 2]);
m = @(g,s) w('pdcchMonitoring','searchSpaceGroupIdList',g,'pdcch_SkippingDurationList',s);
t.verifyEqual([m(0,0) m(0,1) m(0,2) m(0,3) m([0 1],0) m([0 1 2],0) m([0 1],1)], [0 1 2 2 1 2 2]);
a = @(varargin) w('channelAccess','ul_AccessConfigList',17,varargin{:});
t.verifyEqual([a() a('sharedSpectrumFR1',true) a('sharedSpectrumFR1',true,'channelAccessMode','semiStatic') ...
    a('FR2_2',true) a('FR2_2',true,'ChannelAccessMode2',true)], [0 5 2 0 5]);
t.verifyEqual(w('dormancy','dormancyGroupWithinActiveTime',3,'dormancyFieldApplicable',false), 0);
u = struct('pdsch_HARQ_ACK_Codebook',{{'semiStatic','enhancedDynamic'}}, 'twoSubCodebooks',true, ...
    'UL_TotalDAI_Included',true, 'pdsch_HARQ_ACK_Codebook_Multicast','semiStatic', 'fdmed_ReceptionMulticast',true, ...
    'priorityIndicator',true);
t.verifyEqual(dciWidthUlDai(u), [4 4 1]);                                             % padded to the wider codebook
t.verifyEqual(dciWidthUlDai(set(u,'priorityIndicator',false)), [1 0 1]);
t.verifyError(@() dciFormat0_1(set(ul15,'nBWP_RRC',5)), 'dci:config');
t.verifyError(@() dciFormat0_1(set(ul15,'typo',5)), 'dci:config');
t.verifyError(@() dciFormat0_1(struct('nRB',5)), 'dci:config');
% Open-loop power control: 1 bit next to an SRS resource indicator, otherwise olpc-ParameterSet
f = dciFormat0_1(set(ul15,'p0_PUSCH_SetList',true,'olpc_ParameterSet',2,'nSRS',1));
t.verifyEqual(width(f,'openLoopPowerControlParameterSetIndication'), 2);
f = dciFormat0_1(set(ul15,'p0_PUSCH_SetList',true,'olpc_ParameterSet',2));
t.verifyEqual(width(f,'openLoopPowerControlParameterSetIndication'), 1);
end

function test0_2(t)
% Smallest: every optional field absent. 1+9+4+5+1+2+1 = 23 bits
c = struct('resourceAllocation','type1', 'nRB',24, 'numberOfBitsForRV',0, 'harq_ProcessNumberSize',0);
check(t, dciFormat0_2(c), [1 9 4 5 1 2 1]);
c = set(ul15, 'carrierIndicatorSize',2, 'supplementaryUplink',true, 'resourceAllocationType1Granularity',4, ...
    'nTimeDomainAllocation',5, 'frequencyHopping',true, 'numberOfBitsForRV',1, 'harq_ProcessNumberSize',3, ...
    'downlinkAssignmentIndex',true, 'pdsch_HARQ_ACK_Codebook','dynamic', 'twoSubCodebooks',true, ...
    'pdsch_HARQ_ACK_Codebook_Multicast','semiStatic', 'fdmed_ReceptionMulticast',true, 'SecondTPCField',true, ...
    'antennaPortsFieldPresence',true, 'srs_Request',1, 'availableSlotOffsetList',2, 'reportTriggerSize',6, ...
    'PTRS_UplinkConfig',1, 'betaOffsets',2, 'dmrs_SequenceInitialization',true, 'sharedSpectrumFR1',true, ...
    'ul_AccessConfigList',4, 'p0_PUSCH_SetList',true, 'priorityIndicator',true, ...
    'invalidSymbolPatternIndicator',true, 'pdcch_SkippingDurationList',1, 'mg_Cancellation',true);
% Frequency: ceil(106/4) = 27 -> 378 -> 9 bits
check(t, dciFormat0_2(c), [1 2 1 1 9 3 1 5 1 1 3  2 2 1  2 2  1 4 3  2 1 6 2 1 1 1  2 1 1 1 1 1]);
t.verifyError(@() dciFormat0_2(set(c,'numberOfBitsForRV',3)), 'dci:config');
t.verifyError(@() dciFormat0_2(rmfield(c,'numberOfBitsForRV')), 'dci:config');
t.verifyError(@() dciFormat0_2(set(c,'pdsch_HARQ_ACK_Codebook','enhancedDynamic')), 'dci:config');
f = dciFormat0_2(set(c,'transformPrecoder',true));
t.verifyEqual(width(f,'dmrsSequenceInitialization'), 0);
end

function c = ulCells
a = struct('resourceAllocation','type1', 'nRB',106, 'numberOfBitsForRV',2, 'harq_ProcessNumberSize',4, ...
    'txConfig','codebook', 'nSRS',2, 'nrofSRS_Ports',2, 'maxRank',2, 'codebookSubset','fullyAndPartialAndNonCoherent', ...
    'PTRS_UplinkConfig',1);
b = struct('resourceAllocation','type1', 'nRB',51, 'numberOfBitsForRV',1, 'harq_ProcessNumberSize',3, ...
    'maxScheduledPUSCH',4, 'transformPrecoder',true, 'nBWP_RRC',2);
c = {a, b};
end
function test0_3(t)
% Per cell: frequency 13/11, MCS 5/5, NDI 1/4, RV 2/4, HARQ 4/3, TPC 2/2, SRI 1/0, TPMI 4/0, ports 3/2, PTRS 2/0
c.cells = ulCells;  c.tdra_FieldIndexList = 20;
f = dciFormat0_3(c);
check(t, f, [1 2  13 11 5  5 5 1 4 2 4 4 3 1  2 2  1 4 3  2  1 1]);
n = f(startsWith(f(:,1),'redundancyVersion'), 1);
t.verifyEqual(n, {'redundancyVersion_1'; 'redundancyVersion_2'});
c2 = set(c, 'sri_Type','type2', 'tpmi_Type','type2', 'antennaPorts_Type','type2', 'nCellSets',3, ...
    'pdsch_HARQ_ACK_Codebook','dynamic', 'twoSubCodebooks',true, 'srs_RequestList',5, 'srs_OffsetList',2, ...
    'reportTriggerSize',1, 'minimumSchedulingOffsetK0',true, 'dormancyGroupWithinActiveTime',2, ...
    'pdcch_SkippingDurationList',2, 'priorityIndicator',true, 'mg_Cancellation',true);
check(t, dciFormat0_3(c2), [1 2 2  13 11 5  5 5 1 4 2 4 4 3 2 2  2 2  1 4 3 2  3 1 1  2  1 1  1 1 1]);
f = dciFormat0_3(set(c2, 'dormancyDCI',true, 'pdcchMonAdaptDCI',true));
t.verifyEqual([width(f,'scellDormancyIndication') width(f,'pdcchMonitoringAdaptationIndication')], [2 2]);
% Three combinations: 2 bits. Payload of cell 1: 13+5+1+2+4+2+2 = 29, of cell 2: 11+5+4+4+3+2 = 29, of both 58
c.scheduledCellComboList = {1, 2, [1 2]};
common = [1 2 2  5  1  1 4 3  1 1];                                                   % 21 bits
for e = 1:3
    f = dciFormat0_3(set(c, 'scheduledCells',e));
    t.verifyEqual(sum([f{:,2}]), sum(common) + 58);
    t.verifyEqual(f{end,2}, 29*(e < 3));
end
% One entry: no indicator, blocks of its cells only. SRI, TPMI and ports still from the whole set
f = dciFormat0_3(set(c, 'scheduledCellComboList',{2}));
check(t, f, [1 2  11 5  5 4 4 3  1  2  1 4 3  1 1]);
c.cells{1}.transformPrecoder = true;                                                  % now in every cell
t.verifyEqual(width(dciFormat0_3(c),'dmrsSequenceInitialization'), 0);
end

function c = dl15
c = struct('resourceAllocation','type1', 'nRB',106, 'nBWP_RRC',1, 'dl_DataToUL_ACK',8, ...
    'pdsch_HARQ_ACK_Codebook','dynamic', 'tci_PresentInDCI',true);
end
function test1_1Release15(t)
f = dciFormat1_1(dl15);
check(t, f, [1 1 13 4  5 1 2  4 2 2 3 3  4 3 2 1]);                                   % 51 bits
t.verifyEqual(names(f), {'identifierForDciFormats','bandwidthPartIndicator','frequencyDomainResourceAssignment', ...
    'timeDomainResourceAssignment','modulationAndCodingScheme','newDataIndicator','redundancyVersion', ...
    'harqProcessNumber','downlinkAssignmentIndex','tpcCommandForScheduledPucch','pucchResourceIndicator', ...
    'pdschToHarqFeedbackTimingIndicator','antennaPorts','transmissionConfigurationIndication','srsRequest', ...
    'dmrsSequenceInitialization'});
end
function test1_1EveryField(t)
c = set(dl15, 'cif',true, 'resourceAllocation','dynamicSwitch', 'nRBG',18, 'vrb_ToPRB_Interleaver',true, ...
    'prb_BundlingType','dynamicBundling', 'rateMatchPatternGroups',2, 'aperiodicZP_CSI_RS_ResourceSets',3, ...
    'maxNrofCodeWordsScheduledByDCI',2, 'harq_ProcessNumberSize',5, 'pdsch_HARQ_ACK_Codebook','enhancedDynamic', ...
    'nfi_TotalDAI_Included',true, 'nServingCells',2, 'SecondTPCField',true, 'pdsch_HARQ_ACK_EnhType3ToAddModList',5, ...
    'pdsch_HARQ_ACK_EnhType3DCI_Field',true, 'pdsch_HARQ_ACK_Retx',true, 'dmrs',struct('dmrs_Type',2,'maxLength',2), ...
    'tci_SelectionPresentInDCI',true, 'supplementaryUplink',true, 'availableSlotOffsetList',4, ...
    'maxCodeBlockGroupsPerTransportBlock',4, 'codeBlockGroupFlushIndicator',true, 'priorityIndicator',true, ...
    'sharedSpectrumFR1',true, 'ul_AccessConfigList',16, 'minimumSchedulingOffsetK0',true, ...
    'dormancyGroupWithinActiveTime',1, 'pdcch_SkippingDurationList',3, 'pucch_sSCellDyn',true, ...
    'advReceiver_MU_MIMO',true, 'tpc_OfSRS_ClosedLoopIndexInDCI',true, 'srs_ClosedLoopIndexIndicatorInDCI',true, 'mg_Cancellation',true);
check(t, dciFormat1_1(c), [1 3 1 19 4 1 1 2 2  5 1 2  5 1 2  5 6 2 2 3 3  1 3 1 2 1 1  6 3 2 3 2  8 1  1 1 4 1 1 2 1  3 2 1 1]);
end
function test1_1Details(t)
dai = @(varargin) width(dciFormat1_1(set(dl15, varargin{:})), 'downlinkAssignmentIndex');
b = 'pdsch_HARQ_ACK_Codebook';
t.verifyEqual([dai(b,'semiStatic') dai() dai('nServingCells',2) dai('jointFeedback',true) dai(b,'enhancedDynamic') ...
    dai(b,'enhancedDynamic','nServingCells',2) dai(b,'enhancedDynamic','nfi_TotalDAI_Included',true) ...
    dai(b,{'semiStatic','dynamic'}) dai(b,{'semiStatic','dynamic'},'priorityIndicator',true)], [0 2 4 4 2 4 4 0 2]);
tim = @(varargin) width(dciFormat1_1(set(dl15, varargin{:})), 'pdschToHarqFeedbackTimingIndicator');
n = [2 1; 4 8];                                        % row: codebook, column: cell for PUCCH
t.verifyEqual([tim('dl_DataToUL_ACK',n) tim('dl_DataToUL_ACK',n,'priorityIndicator',true) ...
    tim('dl_DataToUL_ACK',n,'priorityIndicator',true,'pucch_sSCellDyn',true) tim('dl_DataToUL_ACK',1)], [1 2 3 0]);
cbg = @(varargin) width(dciFormat1_1(set(dl15, 'maxCodeBlockGroupsPerTransportBlock',[2 6], varargin{:})), ...
    'cbgTransmissionInformation');
t.verifyEqual([cbg() cbg('priorityIndicator',true)], [2 6]);
% 8 PDSCH, two codewords: single 2*(1+2) = 6, several 2*16 = 32 bits
c = set(dl15, 'maxScheduledPDSCH',8, 'maxNrofCodeWordsScheduledByDCI',2);
check(t, dciFormat1_1(set(c,'multiplePDSCH',true)), [1 1 13 4  5 8 8 5 8 8  4 2 2 3 3 4 3 2 1]);
f = dciFormat1_1(c);  t.verifyEqual(f(end,:), {'padding',26});
end

function test1_2(t)
c = struct('resourceAllocation','type1', 'nRB',24, 'numberOfBitsForRV',0, 'harq_ProcessNumberSize',0, ...
    'numberOfBitsForPUCCH_ResourceIndicator',0);
check(t, dciFormat1_2(c), [1 9 4 5 1 2]);              % 22 bits
c = set(c, 'nRB',273, 'resourceAllocationType1Granularity',8, 'nStart',1, 'carrierIndicatorSize',1, 'nBWP_RRC',3, ...
    'nTimeDomainAllocation',3, 'vrb_ToPRB_Interleaver',true, 'prb_BundlingType','dynamicBundling', ...
    'rateMatchPatternGroups',1, 'aperiodicZP_CSI_RS_ResourceSets',1, 'numberOfBitsForRV',2, 'harq_ProcessNumberSize',5, ...
    'downlinkAssignmentIndex',[1 4], 'priorityIndicator',true, 'SecondTPCField',true, ...
    'numberOfBitsForPUCCH_ResourceIndicator',[1 3], 'pucch_sSCellPattern',true, 'dl_DataToUL_ACK',5, ...
    'pdsch_HARQ_ACK_EnhType3DCI',true, 'pdsch_HARQ_ACK_EnhType3ToAddModList',2, 'pdsch_HARQ_ACK_EnhType3DCI_Field',true, ...
    'pdsch_HARQ_ACK_Retx',true, 'antennaPortsFieldPresence',true, 'dmrs',struct('dmrs_TypeEnh',true), 'tci_Present',2, ...
    'tci_SelectionPresentInDCI',true, 'srs_Request',2, 'supplementaryUplink',true, 'availableSlotOffsetList',2, ...
    'dmrs_SequenceInitialization',true, 'pdcch_SkippingDurationList',2, 'sharedSpectrumFR1',true, ...
    'channelAccessMode','semiStatic', 'pucch_sSCellDyn',true, 'mg_Cancellation',true);
c.dl_DataToUL_ACK = [5 5];
% Frequency: ceil(274/8) = 35 -> 630 -> 10 bits
check(t, dciFormat1_2(c), [1 1 2 10 2 1 1 1 1  5 1 2 5  4 2 2 3 3  1 1 1  5 2 2  3 1 1 1  2 2 1 1]);
f = dciFormat1_2(set(c,'pucch_sSCellPattern',false,'pucch_sSCellDyn',false));
t.verifyEqual(width(f,'pucchResourceIndicator'), 1);
t.verifyError(@() dciFormat1_2(set(c,'prb_BundlingType','dynamic')), 'dci:config');
end

function test1_3(t)
a = struct('resourceAllocation','type1', 'nRB',106, 'numberOfBitsForRV',2, 'harq_ProcessNumberSize',4);
b = struct('resourceAllocation','type0', 'nRB',51, 'nRBG',7, 'numberOfBitsForRV',1, 'harq_ProcessNumberSize',5, ...
    'maxScheduledPDSCH',2, 'maxNrofCodeWordsScheduledByDCI',2, 'dmrs',struct('maxLength',2), 'vrb_ToPRB_Interleaver',true);
c.cells = {a, b};  c.tdra_FieldIndexList = 64;  c.dl_DataToUL_ACK = 8;  c.pdsch_HARQ_ACK_Codebook = 'dynamic';
f = dciFormat1_3(c);
check(t, f, [1  13 7  6 1  5 5 1 2 2 2  5 2 2  4 5  4 2 3 3  5  1]);
t.verifyEqual(f(endsWith(f(:,1),'2_2') ,1), {'modulationAndCodingScheme2_2'; 'newDataIndicator2_2'; 'redundancyVersion2_2'});
c2 = set(c, 'nCellSets',2, 'rateMatchList',3, 'zp_CSI_RSList',2, 'pdsch_HARQ_ACK_EnhType3DCI',true, ...
    'pdsch_HARQ_ACK_EnhType3ToAddModList',4, 'pdsch_HARQ_ACK_EnhType3DCI_Field',true, 'pdsch_HARQ_ACK_Retx',true, ...
    'antennaPorts_Type','type2', 'tci_PresentInDCI',true, 'tci_List',16, 'srs_RequestList',16, 'srs_OffsetList',8, ...
    'priorityIndicator',true, 'sharedSpectrumFR1',true, 'ul_AccessConfigList',2, 'minimumSchedulingOffsetK0',true, ...
    'dormancyDCI',true, 'dormancyGroupWithinActiveTime',5, 'pdcchMonAdaptDCI',true, 'pdcch_SkippingDurationList',1, ...
    'pucch_sSCellDyn',true, 'mg_Cancellation',true);
check(t, dciFormat1_3(c2), [1 1  13 7  6 1 2 1  5 5 1 2 2 2  5 2 2  4 5  4 2 3 3  1 2 1  4 5  4 4 3  1 1 1 1 5 1 1 1]);
% Combinations {1}, {1,2}: the first has no block of transport block 2. 13+5+1+2+4 = 25 against 25 + 7+5+2+2+9+5 = 55
c.scheduledCellComboList = {1, [1 2]};
f = dciFormat1_3(c);
t.verifyFalse(any(endsWith(f(:,1), '_2')));
t.verifyEqual(f(end,:), {'padding',30});
f2 = dciFormat1_3(set(c,'scheduledCells',2));
t.verifyEqual(sum([f{:,2}]), sum([f2{:,2}]));
end

function testPolarCoding(t)
% The packed bits go through DCI coding (CRC, polar code) and back
fields = {dciFormat0_1(ul15), dciFormat1_1(dl15)};
for k = 1:2
    v = struct('modulationAndCodingScheme',19, 'harqProcessNumber',11, 'frequencyDomainResourceAssignment',5000);
    b = packFields38212(fields{k}, v);
    cw = nrDCIEncode(b(:), 4660, 432);
    [d, err] = nrDCIDecode(10*(1 - 2*double(cw)), numel(b), 8, 4660);
    t.verifyEqual(err, uint32(0));
    u = unpackFields38212(fields{k}, d);
    t.verifyEqual([u.modulationAndCodingScheme u.harqProcessNumber u.frequencyDomainResourceAssignment], [19 11 5000]);
end
end
