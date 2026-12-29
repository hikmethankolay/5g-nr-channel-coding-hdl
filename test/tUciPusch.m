function tests = tUciPusch
%tUciPusch UCI on PUSCH, TS 38.212 clause 6.3.2: lengths, bit sequences and different priority indexes
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'test'));  rng(8,'twister');
end
function testLengthsAgainstToolbox(t)
sz = [0 1 2 3 11 12 19 20 40 359 360 400 1100];  n = 0;  capped = 0;  special = [0 0];
for k = 1:1500
    data = rand < 0.6;
    o = [sz(randi(13)), sz(randi(13)), 0];
    if o(2) > 0, o(3) = sz(randi(13)); end
    if ~data
        if o(2) == 0, o(2) = 7; end
        if o(3) == 0, o(1) = max(o(1),2); end
    end
    [p, G, pusch] = ulschCase(o(1), o(2), o(3), data, 52);
    beta = struct('ack',pusch.BetaOffsetACK, 'csi1',pusch.BetaOffsetCSI1, 'csi2',pusch.BetaOffsetCSI2, 'cg',0);
    L = uciPuschLengths38212(p, struct('ack',o(1),'cg',0,'csi1',o(2),'csi2',o(3)), beta);
    got = [L.E.ack L.E.csi1 L.E.csi2 L.gAckRvd];  ref = double([G(2:4) p.gAckRvd]);
    if p.nHop1 > 0 && all(p.dmrs(find(p.dmrs,1):p.nHop1))           % first hop ends with DM-RS: the reserved
        special = special + [1, ~isequal(got,ref)];                 % elements of both hops can overlap
        t.assertEqual(got([1 4]), ref([1 4]));  continue
    end
    t.assertEqual(got, ref, mat2str([o data]));
    n = n + 1;  capped = capped + (o(3) > 0 && L.E.csi2 == 0);
end
fprintf('UCI lengths: %d configurations equal to nrULSCHInfo, CSI part 2 without room in %d; first hop ends with DM-RS in %d, %d of them differ\n', n, capped, special);
end

function testLengthsHand(t)
% 6 symbols of 48 elements, the first one DM-RS: 240 elements. Formula: ceil((O+L)*beta*elements*Ns/sumKr)
p = struct('mUlsch',[0 48 48 48 48 48],'dmrs',(1:6)==1,'nHop1',0,'ulsch',true,'nLayers',1,'Qm',2,'alpha',0.5,'sumKr',1000);
b = struct('ack',4,'cg',10,'csi1',2,'csi2',2);  Q = @(p,o) getfield(uciPuschLengths38212(p, o, b), 'Q'); %#ok<GFLD>
o = struct('ack',5,'cg',0,'csi1',0,'csi2',0);
t.verifyEqual(Q(p,o).ack, 5);                                       % 5*4*240/1000 = 4.8
q = p;  q.numberOfSlotsTBoMS = 2;  t.verifyEqual(Q(q,o).ack, 10);   % 9.6
q = p;  q.mUciNominal = [0 96 96 96 96 96];  t.verifyEqual(Q(q,o).ack, 10);    % repetition type B: 480 elements
q.mUlsch = [0 8 0 0 0 0];  t.verifyEqual(Q(q,o).ack, 8);            % limited by the actual repetition
q.alpha = 0.01;  t.verifyEqual(Q(q,o).ack, 5);                      % ceil(0.01*480)
o = struct('ack',0,'cg',8,'csi1',0,'csi2',0);
t.verifyEqual(Q(p,o).cg, 20);                                       % 8*10*240/1000 = 19.2, beta of CG-UCI
o.ack = 1;  L = uciPuschLengths38212(p, o, b);                      % joint: (1+8)*4*0.24 = 8.64, no reserved elements
t.verifyEqual([L.Q.ack L.Q.cg L.E.ack L.gAckRvd], [9 0 18 0]);
o.csi1 = 12;  t.verifyEqual(Q(p,o).csi1, 9);                        % (12+6)*2*0.24 = 8.64
q = p;  q.mUciNominal = [0 96 96 96 96 96];  L = uciPuschLengths38212(q, o, b);     % repetition type B:
t.verifyEqual([L.Q.ack L.Q.csi1], [9 18]);                          % CG-UCI from 240 elements, CSI from 480
q.ulsch = false;  t.verifyError(@() uciPuschLengths38212(q, o, b), 'uciPusch:cg');
end
function testSequencesOnePriority(t)
A = [1 0 1].';  C1 = [0 1 1 0].';  C2 = [1 1].';  g = ones(5,1);  b = struct('ack',1,'csi1',2,'csi2',3,'cg',4);
uci = @(ul, varargin) uciPuschSequences38212(struct(varargin{:}), struct('ulsch',ul), b);
s = uci(true, 'ack0',A, 'csi1',C1, 'csi2',C2);
t.verifyEqual(s.bits, {A, C1, C2});  t.verifyEqual(s.beta, struct('ack',1,'cg',4,'csi1',2,'csi2',3));
s = uci(false, 'csi1',C1);               t.verifyEqual(s.bits{1}, [0;0]);  t.verifyEqual(s.oAck, 2);   % 6.3.2.1.1
s = uci(false, 'csi1',C1, 'ack0',1);     t.verifyEqual(s.bits{1}, [1;0]);
s = uci(false, 'csi1',C1, 'ack0',A);     t.verifyEqual(s.bits{1}, A);
s = uci(false, 'csi1',C1, 'csi2',C2, 'ack0',1);  t.verifyEqual(s.bits{1}, 1);
s = uci(true, 'csi1',C1, 'ack0',1);      t.verifyEqual(s.bits{1}, 1);
s = uci(true, 'cg',g, 'ack0',A);         t.verifyEqual(s.bits{1}, [g;A]);                               % 6.3.2.1.4
t.verifyEqual([s.o.ack s.o.cg s.oAck s.cg], [3 5 3 1]);
s = uciPuschSequences38212(struct('ack1',A), struct('ulsch',true,'priority',1), b);
t.verifyEqual(s.bits{1}, A);  t.verifyEqual(s.beta.ack, 1);
t.verifyError(@() uci(true, 'csi2',C2), 'uciPusch:csi');
end
function testSequencesDifferentPriority(t)
% Clause 6.3.2.1.5 and the beta offsets of 6.3.2.4.1.6, one row per combination. Betas are 1 (HARQ-ACK),
% 10 (HARQ-ACK,0), 11 (HARQ-ACK,1), 2, 3 (CSI) and 4 (CG-UCI)
L = [0 0 1].';  H = [1 1 0 1].';  g = ones(5,1);  C = [0 1 0 1 1 0].';  D = [1 0].';  n = zeros(0,1);
b = struct('ack',1,'ack0',10,'ack1',11,'csi1',2,'csi2',3,'cg',4);
rows = { % priority, LP, HP, CG, CSI1, CSI2 ->  three sequences, their betas, CG-UCI present
    1  L n n n n  n      L       n  [0 10 0]  0
    1  L n n C n  n      C       L  [0 2 10]  0
    0  n H n n n  H      n       n  [11 0 0]  0
    0  n H n C D  H      C       D  [11 2 3]  0
    1  L H n n n  H      L       n  [1 10 0]  0
    1  L H n C n  H      C       L  [1 2 10]  0
    1  L n g C n  g      C       L  [4 2 10]  1
    1  L n g n n  g      L       n  [4 10 0]  1
    1  L H g C n  [g;H]  C       L  [1 2 10]  1
    0  L H n n n  H      L       n  [11 1 0]  0
    0  L H n C n  H      L       C  [11 1 2]  0
    0  n H g n n  H      g       n  [11 4 0]  0
    0  n H g C n  H      g       C  [11 4 2]  0
    0  L H g C n  H      [g;L]   C  [11 1 2]  0};
for r = rows.'
    s = uciPuschSequences38212(struct('ack0',r{2},'ack1',r{3},'cg',r{4},'csi1',r{5},'csi2',r{6}), struct('ulsch',true,'priority',r{1}), b);
    t.verifyEqual(s.bits, r(7:9).');
    B = [s.beta.ack s.beta.csi1 s.beta.csi2];  if s.cg && s.o.ack == 0, B(1) = s.beta.cg; end
    B(cellfun(@isempty, s.bits)) = 0;
    t.verifyEqual({B, double(s.cg)}, r(10:11).');
    t.verifyEqual(s.oAck, numel(r{3}));
end
s = uciPuschSequences38212(struct('ack1',1,'csi1',C), struct('ulsch',false,'priority',0), b);
t.verifyEqual(s.bits, {[1;0], C, n});
t.verifyError(@() uciPuschSequences38212(struct('ack0',L,'csi1',C,'csi2',D), struct('ulsch',true,'priority',1), b), 'uciPusch:csi');
end
function testChain(t)
% Bits to codeword, then back with the receiver functions of 5G Toolbox. Low priority HARQ-ACK takes the
% place of CSI part 2 and CG-UCI that of HARQ-ACK, so the toolbox gets them as such.
qms = [1 2 4 6 8];  mods = {'pi/2-BPSK','QPSK','16QAM','64QAM','256QAM'};  n = 0;
sizes = [0 0 7 0; 2 0 20 9; 30 0 0 0; 0 12 30 0; 2 0 400 0; 0 18 0 0; 5 14 19 0];     % HP, CG, CSI1, LP
for z = sizes.'
    for k = 1:25
        [p, ~, pusch, tcr, tbs] = ulschCase(0, 0, 0, true, 52);
        if pusch.NumLayers > 4, continue, end
        p.priority = 1;  rb = @(m) randi([0 1], m, 1);
        u = struct('ack1',rb(z(1)), 'cg',rb(z(2)), 'csi1',rb(z(3)), 'ack0',rb(z(4)));
        b = struct('ack',pusch.BetaOffsetACK, 'csi1',pusch.BetaOffsetCSI1, 'ack0',pusch.BetaOffsetCSI2, 'cg',pusch.BetaOffsetACK);
        s = uciPuschSequences38212(u, p, b);
        L = uciPuschLengths38212(p, s.o, s.beta);
        len = cellfun(@numel, s.bits);
        r = nrULSCHInfo(pusch, tcr, tbs, len(1), len(2), len(3));
        E = [L.E.ack + L.E.cg, L.E.csi1, L.E.csi2];
        t.assertEqual(E, double([r.GACK r.GCSI1 r.GCSI2]));
        g = cell(1,3);  im = find(qms == p.Qm);  len(E == 0) = 0;                % no room: not sent
        for i = 1:3
            g{i} = zeros(0,1);
            if len(i) > 0
                g{i} = uciEncode38212(s.bits{i}, E(i), p.Qm);
                t.assertEqual(g{i}, double(nrUCIEncode(s.bits{i}, E(i), mods{im})));
            end
        end
        p.oAck = s.oAck;  p.cg = s.cg;  p.gAckRvd = L.gAckRvd;
        try c = ulschMultiplex38212(p, rb(double(r.GULSCH)), g{:});
        catch e, t.assertEqual(e.identifier, 'ulschMux:overflow');  continue, end
        if overrun(p, E), continue, end                             % differs from the toolbox, see tModelsUci
        soft = 10*(1 - 2*c);  soft(c < 0) = 10*(1 - 2*randi([0 1], nnz(c < 0), 1));
        y = find(c == -2);  soft(y) = soft(y-1);
        [~, d1, d2, d3] = nrULSCHDemultiplex(pusch, tcr, tbs, sum(s.bits{1} >= 0), len(2), len(3), soft);
        d = {d1, d2, d3};
        for i = 1:3
            if len(i) == 0 || (i == 3 && s.oAck <= 2 && ~s.cg && E(1) > 0), continue, end    % punctured
            t.assertEqual(double(nrUCIDecode(d{i}, len(i), mods{im})), s.bits{i}, mat2str([z.' i]));
        end
        n = n + 1;
    end
end
fprintf('UCI on PUSCH, bits to codeword to bits: %d cases\n', n);
t.verifyGreaterThan(n, 80);
end
function yes = overrun(p, E)
yes = p.nHop1 > 0 && any(getfield(ulschPlace38212(p, E),'multi'));
if p.nHop1 > 0
    k = find(p.dmrs, 1);  l = k - 1 + find(~p.dmrs(k:end), 1);  m = p.mUlsch .* ~p.dmrs;
    yes = yes || sum(m(l:p.nHop1)) < floor(max(E(1), p.gAckRvd)/p.nlqm/2);
end
end
function testCgUciFields(t)
w = @(varargin) widths(cgUciFields38212(struct(varargin{:})));
t.verifyEqual(w(), [4 2 1 0]);
t.verifyEqual(w('nrofHARQProcesses_v1700',true), [5 2 1 0]);
t.verifyEqual(w('cgCOTSharingOffset',true), [4 2 1 1]);
t.verifyEqual(w('cgCOTSharingList',5,'ulToDLCOTSharingEDThreshold',true), [4 2 1 3]);
t.verifyEqual(w('cgCOTSharingList',1709,'semiStaticChannelAccessConfigUE',true,'cgCOTSharingOffset',true), [4 2 1 11]);
t.verifyEqual(w('cgCOTSharingList',8,'fr2_2',true), [4 2 1 3]);
t.verifyEqual(w('cgCOTSharingList',8), [4 2 1 0]);                  % list alone is not enough
t.verifyEqual(w('cgCOTSharingOffset',true,'ulToDLCOTSharingEDThreshold',true), [4 2 1 0]);
t.verifyEqual(packFields38212(cgUciFields38212(struct), struct('HARQProcessNumber',9,'RedundancyVersion',2,'NewDataIndicator',1)), [1 0 0 1 1 0 1].');
end
function testCgUciAllConditions(t)
% The three conditions of the COT field, sentence by sentence, for every combination of parameters
for k = 0:63
    b = bitget(k, 1:6) == 1;  [ed, semi, fr, list, off, v17] = deal(b(1), b(2), b(3), b(4), b(5), b(6));
    c = struct('ulToDLCOTSharingEDThreshold',ed, 'semiStaticChannelAccessConfigUE',semi, 'fr2_2',fr, ...
        'cgCOTSharingList',12*list, 'cgCOTSharingOffset',off, 'nrofHARQProcesses_v1700',v17);
    w = 0;
    if (ed && list) || (semi && list) || (list && fr), w = 4;       % ceil(log2(12))
    elseif ~ed && ~semi && off, w = 1; end
    t.assertEqual(widths(cgUciFields38212(c)), [4+v17 2 1 w]);
end
end
function testUeiri(t)
t.verifyEqual(ueiriBits38212([7 2 5], [true false true]), [0 1 1].');
% With HARQ-ACK: UEIRI first, coded together, offset of HARQ-ACK. Alone: the same offset
b = struct('ack',4,'cg',10,'ack1',7,'csi1',2);  q = struct('ulsch',true);
s = uciPuschSequences38212(struct('ueiri',[0 1 1],'ack0',[1 0]), q, b);
t.verifyEqual(s.bits{1}, [0 1 1 1 0].');  t.verifyEqual([s.o.cg s.o.ack s.oAck s.cg s.beta.ack], [3 2 2 1 4]);
p = struct('mUlsch',[0 48 48 48 48 48],'dmrs',(1:6)==1,'nHop1',0,'ulsch',true,'nLayers',1,'Qm',2,'alpha',0.5,'sumKr',1000);
L = uciPuschLengths38212(p, s.o, s.beta);  t.verifyEqual([L.Q.ack L.gAckRvd], [5 0]);       % 5*4*0.24 = 4.8
s = uciPuschSequences38212(struct('ueiri',[0 1 1]), q, b);
L = uciPuschLengths38212(p, s.o, s.beta);  t.verifyEqual([L.Q.cg L.gAckRvd s.cg], [3 0 1]); % 3*4*0.24 = 2.88
t.verifyError(@() uciPuschSequences38212(struct('ueiri',1,'cg',1), q, b), 'uciPusch:ueiri');
t.verifyError(@() uciPuschSequences38212(struct('ueiri',1,'ack1',1), q, b), 'uciPusch:ueiri');
end
function testBetaOffset(t)
b = @betaOffset38213;  i = [2 9 15];
t.verifyEqual([b('ack',i,2) b('ack',i,3) b('ack',i,11) b('ack',i,12)], [2.5 12.625 12.625 126]);
t.verifyEqual([b('joint',i,2) b('joint',i,12) b('cg',20)], [12.625 126 0.05]);
t.verifyEqual([b('csi',[0 18],11) b('csi',[0 18],12) b('csi',[8 10],1)], [1.125 20 2.875]);
t.verifyError(@() b('cg',21), 'uciPusch:beta');  t.verifyError(@() b('csi',[19 0],1), 'uciPusch:beta');
end
function testCodebook(t)
% Expected values worked out from the tables of TS 38.214 clause 5.2.2.2
c = @(varargin) csiCodebook38214(struct(varargin{:}));  all = {'csiReportingBand',true(1,13)};
r = c('codebookType','typeII-r16','paramCombination',6,'N1',4,'N2',2,all{:});
t.verifyEqual([r.numberOfBeams r.beta r.M r.O1 r.O2 r.N3], [4 0.5 7 7 4 4 4 4 13]);
e = {'codebookType','eTypeII-r19','paramCombination',3,all{:},'R',2,'subbandSize',8,'bwpStart'};
r = c(e{:},4,'bwpSize',100);  t.verifyEqual([r.N3 r.M r.beta], [25 4 4 2 2 0.25]);  % half a subband at the start
r = c(e{:},3,'bwpSize',99);   t.verifyEqual(r.N3, 26);
r = c(e{:},3,'bwpSize',94);   t.verifyEqual(r.N3, 25);                               % one block at the end
r = c('codebookType','typeII-PortSelection-r16','paramCombination',1,all{:},'N1',8,'N2',1);
t.verifyEqual([r.numberOfBeams r.beta r.M r.O2], [2 0.25 4 4 2 2 1]);
r = c('codebookType','typeII-Doppler','paramCombination',1,all{:},'N4',4);
t.verifyEqual([r.numberOfBeams r.beta r.M r.Q], [2 0.25 2 2 1 1 2]);
r = c('codebookType','typeII-Doppler-r19','paramCombination',8,all{:},'N4',1);
t.verifyEqual([r.numberOfBeams r.beta r.M r.Q], [6 0.5 4 4 NaN NaN 1]);
r = c('codebookType','typeII-CJT','paramCombination',7,'paramCombinationL',[2 3],'nTRP',3,all{:});
t.verifyEqual({r.numberOfBeams, r.beta, r.M}, {[2 2 4; 2 4 2], 0.5, [7 7 7 7]});
r = c('codebookType','typeII-PortSelection-r17','paramCombination',5,'nPorts',32,all{:});
t.verifyEqual([r.M r.K1 r.beta r.N3], [2 16 0.5 13]);
r = c('codebookType','typeII-FePortSelection-r19','paramCombination',1,'nPorts',64,all{:},'R',2);
t.verifyEqual([r.M r.K1 r.beta r.N r.N3], [1 48 0.5 1 13]);         % M = 1: R is 1
r = c('codebookType','typeII-CJT-PortSelection','paramCombination',4,'paramCombinationAlpha',[4 1],'nTRP',2,'nPorts',16);
t.verifyEqual({r.K1, r.M, r.beta}, {[12 12; 8 8], 2, 0.5});
r = c('codebookType','typeII','numberOfBeams',4);  t.verifyEqual(r.K2, 6);
r = c('codebookType','typeII','numberOfBeams',3);  t.verifyEqual(r.K2, 4);
t.verifyError(@() c('codebookType','typeII-r16','paramCombination',9,all{:}), 'csi:codebook');
% Together with the field lists: same as r16() with M = 4 for rank 1 and 2, but M = 2 for rank 3
r = csiCodebook38214(struct('reportQuantity','cri-RI-PMI-CQI','codebookType','typeII-r16','paramCombination',4,'N1',4,'N2',2,all{:}));
a = csiFieldsPusch38212(r, struct('rank',2,'kNZ',17));  b = csiFieldsPusch38212(r16(), struct('rank',2,'kNZ',17));
t.verifyEqual({a.part1 a.wideband a.subband}, {b.part1 b.wideband b.subband});
end
function testCsiPairingId(t)
c = struct('reportQuantity','RI-PMI-CQI-RelInd','codebookType','pairingID-r20','paramCombination',4, ...
    'cqiFormatIndicator','subbandCQI','nSubbands',3);
r = csiFieldsPusch38212(c, struct('rank',3));
t.verifyEqual(r.part1, {'RI',2;'CQI1',4;'SBCQI1_sb0',2;'SBCQI1_sb1',2;'SBCQI1_sb2',2;'ReliabilityIndicator',1});
t.verifyEmpty(r.wideband);  t.verifyEqual([total(r.levels{1}) total(r.levels{2})], [256 256]);
t.verifyEqual(r.subband([1 64 65 128 129 256],1).', {'i1_0','i1_63','i2_0','i2_63','i3_0','i3_127'});
c = struct('reportQuantity','RI-PMI-CQI','codebookType','pairingID-r20','allowedRanks',1:2);
bits = zeros(5,4);
for k = 1:5
    for v = 1:4
        c.paramCombination = k;
        if k == 1 && v > 2, t.verifyError(@() csiFieldsPusch38212(c, struct('rank',v)), 'csi:rank');  continue, end
        r = csiFieldsPusch38212(c, struct('rank',v));  bits(k,v) = total(r.subband);  t.verifyEqual(widths(r.part1), [1 4]);
    end
end
t.verifyEqual(bits, [32 64 0 0; 64 128 128 128; 128 256 256 256; 256 512 512 512; 384 768 768 768]);
end
function testCoefficientOrder(t)
% The four versions of Pri(l,i,f) in TS 38.214 clause 5.2.3, evaluated one element at a time
for k = 1:200
    v = randi(4);  I = 2*randi(4);  M = randi(4);  kind = randi(3);  Q = 1 + (kind == 3);  N3 = 13;
    n3 = zeros(v, M);  for l = 1:v, n3(l,2:M) = sort(randperm(N3-1, M-1)); end
    map = rand(v,I,M,Q) < 0.6;  strong = false(size(map));
    for l = 1:v, map(l,1,1,1) = true;  strong(l,1,1,1) = true; end
    pri = zeros(size(map));
    for l = 1:v, for i = 0:I-1, for f = 0:M-1, for tau = 0:Q-1 %#ok<ALIGN>
        switch kind
            case 1, x = I*v*min(2*n3(l,f+1), 2*(N3-n3(l,f+1))-1) + v*i + l;    % I = 2L
            case 2, x = I*v*f + v*i + l;                                       % I = K1
            case 3, x = I*v*M*tau + I*v*f + v*i + l;                           % N4 > 1
        end
        pri(l,i+1,f+1,tau+1) = x;
    end, end, end, end
    if kind == 1, [a, b] = csiCoefficientOrder38214(map, strong, n3, N3); else, [a, b] = csiCoefficientOrder38214(map, strong); end
    t.assertEqual(sort(a).', 1:numel(map));  t.assertTrue(all(diff(pri(a)) > 0));
    t.assertEqual(sort(b), reshape(find(map & ~strong), [], 1));  t.assertTrue(all(diff(pri(b)) > 0));
end
end
function testPart2Omission(t)
% 240 elements. Report: part 2 levels of 20, 100 and 200 bits, twice the level order of Table 5.2.3-1
f = @(n) {'x', n};
r = struct('twoPart',true,'part1',{f(5)},'wideband',{f(10)},'subband',{[f(50);f(100)]},'levels',{{f(50),f(100)}});
p = struct('mUlsch',[0 48 48 48 48 48],'dmrs',(1:6)==1,'nHop1',0,'ulsch',true,'nLayers',1,'Qm',2,'alpha',0.5,'sumKr',1000);
o = struct('ack',0,'cg',0,'csi1',10,'csi2',0);  b = struct('ack',4,'csi1',2,'csi2',2);
[q, n] = csiPart2Omit38214({r, r}, p, o, b);                        % room 120 - 5: ceil((O+11)*0.48) <= 115
t.verifyEqual(n, 4);                                                % 220 bits: 111. With 320: 159
t.verifyEqual([total(q{1}.subband) total(q{2}.subband) total(q{2}.wideband)], [150 50 10]);
p.alpha = 0.2;  [q, n] = csiPart2Omit38214({r, r}, p, o, b);        % room 48 - 5: 70 bits: 39
t.verifyEqual([n total(q{1}.subband) total(q{2}.subband)], [2 50 0]);
p.alpha = 0.02;  [q, n] = csiPart2Omit38214({r, r}, p, o, b);       % no room at all
t.verifyEqual([n numel(q{1}.wideband) numel(q{1}.subband) total(q{1}.part1)], [0 0 0 5]);
p.ulsch = false;  p.R = 0.3;  p.alpha = 1;                          % Q'_CSI1 = ceil(20/0.6) = 34, Q'_CSI2 = 206
[~, n] = csiPart2Omit38214({r, r}, p, o, b);  t.verifyEqual(n, 1);  % O + L < 412*0.15 = 61.8: 31 fits, 81 does not
p.R = 0.9;  [~, n] = csiPart2Omit38214({r, r}, p, o, b);            % 228 elements, 205.2: 170 + 11 fits, 231 does not
t.verifyEqual(n, 3);
% Levels of real reports join to the subband list, for every kind of report
c = struct('reportQuantity','cri-RI-PMI-CQI','nPorts',8,'N1',4,'N2',1,'O1',4,'O2',1,'nSubbands',4, ...
    'pmiFormatIndicator','subbandPMI','cqiFormatIndicator','subbandCQI');
s = rmfield(c, 'nSubbands');  s.sub = struct('nSubbands',{4,3});  m = c;  m.valueOfM = 2;  m.nCsiRs = 4;
R = {csiFieldsPusch38212(c, struct('rank',5)), csiFieldsPusch38212(s, struct('rank',{1,2})), ...
    csiFieldsPusch38212(m, struct('rank',[1 2],'cri',[0 3])), csiFieldsPusch38212(r16(), struct('rank',2,'kNZ',17))};
t.verifyEqual(cellfun(@(x) numel(x.levels), R), [2 4 4 2]);
for x = R, t.verifyEqual(vertcat(x{1}.levels{:}), x{1}.subband); end
end
function testCsiTypeIEveryRank(t)
% PMI widths of Tables 6.3.1.1.2-1 to -2A for one antenna layout per codebook: rank, {X1, X2}
s = {'reportQuantity','cri-RI-PMI-CQI','O1',4,'N1',4,'N2',2,'O2',4,'nPorts',16};
A = {[4 3],2; [4 3 2],1; [3 3 2],1; [3 3 2],1; [4 3],1; [4 3],1; [4 2],1; [4 2],1};
check(t, struct(s{:}), A, 3);
check(t, struct(s{:},'codebookMode',2), {[3 2],4; [3 2 2],3}, 3);
A = {[4 3],2; [4 3 2],1; [4 3 2],1; [4 3 2],1; [4 3 1 2 3 2 3],1; [4 3 1 2 3 2 3],1; [4 3 1 2 3 2 3 2 3],1; [4 3 1 2 3 2 3 2 3],1};
check(t, struct(s{:},'codebookType','typeI-SinglePanel-r19'), A, 3);
r = csiFieldsPusch38212(struct(s{:},'codebookType','typeI-SinglePanel-r19'), struct('rank',7,'i13',1));
t.verifyEqual(widths(r.wideband(2:end,:)), [4 3 1 4 1 4 1 4 1 1]);
A = {[4 3],2; [4 3 3],[2 2]; [4 3 3 3],[2 2 2]; [4 3 3 3 3],[2 2 2 2]; [4 6],[1 1 2]; [4 6],[1 1 1]; [4 7],[1 2 1 1]; [4 7],[1 1 1 1]};
check(t, struct(s{:},'codebookType','typeI-SinglePanel-r19','codebookMode','ModeB'), A, 3);
A = {[4 3 2 4 3 2 2],[2 2]; [4 3 2 4 3 2 2],[1 1]; [4 3 2 4 3 2 2],[1 1]; [4 3 2 4 3 2 2],[1 1]};
check(t, struct(s{:},'codebookType','typeI-MultiPanel-r19','Ng',2,'allowedRanks',1:4), A, 2);
s = {'reportQuantity','cri-RI-PMI-CQI','codebookType','typeI-MultiPanel','O1',4,'N2',1,'O2',1,'nPorts',16,'allowedRanks',1:4};
check(t, struct(s{:},'Ng',4,'N1',2), {[3 0 2 2 2],2; [3 0 1 2 2 2],1; [3 0 0 2 2 2],1; [3 0 0 2 2 2],1}, 2);
check(t, struct(s{:},'Ng',2,'N1',4,'codebookMode',2), {[4 0 2 2],[2 1 1]; [4 0 2 2 2],[1 1 1]; [4 0 2 2 2],[1 1 1]; [4 0 2 2 2],[1 1 1]}, 2);
end
function check(t, c, A, ri)
for v = 1:size(A,1)
    r = csiFieldsPusch38212(c, struct('rank',v));
    t.verifyEqual(widths(r.wideband), [4*(v > 4) A{v,:}], sprintf('rank %d', v));
    t.verifyEqual(widths(r.part1), [0 ri 4]);
    c.pmiFormatIndicator = 'subbandPMI';  c.cqiFormatIndicator = 'subbandCQI';  c.nSubbands = 3;
    r = csiFieldsPusch38212(c, struct('rank',v));  x = A{v,2};  q = 2*(v > 4);
    t.verifyEqual(widths(r.part1), [0 ri 4 2 2 2]);
    t.verifyEqual(widths(r.subband), [q q x x q x]);
    c = rmfield(c, {'pmiFormatIndicator','cqiFormatIndicator','nSubbands'});
end
end
function testCsiTypeIIEveryRank(t)
% Group 0 widths and total size of groups 1 and 2, ranks 1 to 4, worked out from Tables 6.3.2.1.2-1A to -2D
b = {'reportQuantity','cri-RI-PMI-CQI','N1',4,'N2',2,'O1',4,'O2',4,'O3',4,'nPorts',32,'N3',13,'beta',0.5,'codebookMode',1};
r16 = {b{:},'numberOfBeams',4,'M',[4 4 2 2]};
X = @(first, w, w1) {[first w1], [first w w], [first w w w], [first w w w w]};
T = {
    last(r16{:},'codebookType','typeII-r16'),                              12, X([4 7],3,4),         [121 158 135 152]
    last(r16{:},'codebookType','typeII-r16','N3',26),                      12, X([4 7],3,4),         [122 157 131 146]
    last(r16{:},'codebookType','eTypeII-r19','N1',8,'N2',4),               12, X([4 16],3,4),        [121 158 135 152]
    last(r16{:},'codebookType','typeII-PortSelection-r16','d',2),          12, X(3,3,4),             [121 158 135 152]
    last(r16{:},'codebookType','typeII-CJT','numberOfBeams',[4 2]),        12, X([4 4 7 5],4,4),     [143 196 165 190]
    last(r16{:},'codebookType','typeII-Doppler','Q',2,'N4',8),             12, X([4 7],4,4),         [156 228 192 228]
    last(r16{:},'codebookType','typeII-Doppler-r19','Q',2,'N4',2),         12, X([4 7],4,4),         [153 222 183 216]
    last(b{:},'codebookType','typeII-PortSelection-r17','K1',8,'M',1,'N',1),               8, X(11,3,3), [53 66 71 76]
    last(b{:},'codebookType','typeII-FePortSelection-r19','K1',8,'M',1,'N',1,'nPorts',64), 8, X(16,3,3), [53 66 71 76]
    last(b{:},'codebookType','typeII-Doppler-PortSelection','K1',8,'M',1,'N',1),           8, X(11,3,3), [53 66 71 76]
    last(b{:},'codebookType','typeII-CJT-PortSelection','K1',[8 4],'M',2,'N',4),          12, X([11 7 2],5,5), [111 132 153 174]};
for r = T.'
    for v = 1:4
        a = csiFieldsPusch38212(r{1}, struct('rank',v,'kNZ',r{2}));
        t.verifyEqual(widths(a.wideband), r{3}{v}, sprintf('%s rank %d', r{1}.codebookType, v));
        t.verifyEqual(total(a.subband), r{4}(v), sprintf('%s rank %d', r{1}.codebookType, v));
    end
end
s = struct('NPSK',4,'subbandAmplitude',false,'codebookType','typeII','N1',4,'N2',2,'O1',4,'O2',4,'numberOfBeams',4,'K2',6);
pmi = @(c, v, M) cellfun(@widths, pmiPair(c, v, M), 'UniformOutput', false);
t.verifyEqual(pmi(s,1,8), {[4 7 3 21], 14});                        % typeII, off, rank 1 and 2
t.verifyEqual(pmi(s,2,[8 2]), {[4 7 3 21 3 21], [14 2]});
s.NPSK = 8;  s.subbandAmplitude = true;
t.verifyEqual(pmi(s,1,8), {[4 7 3 21], [19 5]});                    % on, rank 1 (rank 2: testCsiTypeII)
s.codebookType = 'typeII-PortSelection';  s.nPorts = 32;  s.d = 4;  s.numberOfBeams = 3;  s.K2 = 4;
t.verifyEqual(pmi(s,1,6), {[2 3 15], [13 3]});
t.verifyEqual(pmi(s,2,[6 3]), {[2 3 15 3 15], [13 6 3 2]});
s.NPSK = 4;  s.subbandAmplitude = false;
t.verifyEqual(pmi(s,2,[6 3]), {[2 3 15 3 15], [10 4]});
end
function c = last(varargin)
% struct(...) in which a later value replaces an earlier one
for k = 1:2:nargin, c.(varargin{k}) = varargin{k+1}; end
end
function x = pmiPair(c, v, M)
x = cell(1,2);  [x{:}] = csiPmiTypeII38212(c, v, struct('M',M));
end
function testCsiTypeI(t)
c = struct('reportQuantity','cri-RI-LI-PMI-CQI','nPorts',8,'N1',4,'N2',1,'O1',4,'O2',1,'nCsiRs',4);
r = csiFieldsPusch38212(c, struct('rank',5));                       % wideband only, still two parts
t.verifyEqual(r.part1, {'CRI',2;'RI',3;'CQI1',4});
t.verifyEqual(r.wideband, {'CQI2',4;'LI',2;'i11',4;'i12',0;'i2',1});  t.verifyEmpty(r.subband);
c.cqiFormatIndicator = 'subbandCQI';  c.pmiFormatIndicator = 'subbandPMI';  c.nSubbands = 5;
r = csiFieldsPusch38212(c, struct('rank',5));
t.verifyEqual([total(r.part1) total(r.wideband) total(r.subband)], [19 10 15]);
t.verifyEqual(r.subband(:,1).', {'SBCQI2_sb0','SBCQI2_sb2','SBCQI2_sb4','i2_sb0','i2_sb2','i2_sb4','SBCQI2_sb1','SBCQI2_sb3','i2_sb1','i2_sb3'});
% Two sub-reports, one wideband and one with subbands: Table -5H, even subbands of all, then odd ones
c.nSubbands = 3;  c.sub = struct('cqiFormatIndicator',{'subbandCQI','widebandCQI'}, 'nCsiRs',{1,2});
r = csiFieldsPusch38212(c, struct('rank',{1,2}));
t.verifyEqual([total(r.part1) total(r.wideband)], [(0+3+4+6)+(1+3+4), (0+0+4+0)+(0+1+4+0+2)]);
v = r.subband(widths(r.subband) > 0, :);
t.verifyEqual(v(:,1).', {'i2_sb0_s1','i2_sb2_s1','i2_sb0_s2','i2_sb2_s2','i2_sb1_s1','i2_sb1_s2'});
% Resource pair, mode 1, no single-TRP CSI, wideband: one part on PUCCH, two on PUSCH
c = struct('reportQuantity','cri-RI-PMI-CQI','nPorts',2,'csiReportMode',1,'nPairs',2,'K1',2,'K2',2);
r = csiFieldsPusch38212(c, struct('rank',[1 2]));
t.verifyEqual(widths(r.part1), [1 2 4]);  t.verifyEqual(r.wideband, {'i2_r1',2;'i2_r2',1});
end
function testCsiSeveralCri(t)
% Four resources, resource 2 always reported, resources 3 and 0 chosen by the terminal (3 choices left: 2 bits)
c = struct('reportQuantity','cri-RI-PMI-CQI','nPorts',4,'N1',2,'N2',1,'O1',4,'O2',1,'valueOfM',3,'mrSelectedResources',2);
c.resource = struct('allowedRanks', {[1 2], [], [], []});
r = csiFieldsPusch38212(c, struct('rank',[1 3 2],'cri',[2 0]));
t.verifyEqual(r.part1, {'RI_m1',2;'CQI1_m1',4;'CRI_m2',2;'RI_m2',2;'pad_m2',0;'CQI1_m2',4;'CRI_m3',2;'RI_m3',1;'pad_m3',1;'CQI1_m3',4});
t.verifyEqual(total(r.wideband), 5+4+5);
c = r16();  c.valueOfM = 2;  c.nCsiRs = 5;
a = csiFieldsPusch38212(r16(), struct('rank',2,'kNZ',17));  b = csiFieldsPusch38212(r16(), struct('rank',1,'kNZ',3));
r = csiFieldsPusch38212(c, struct('rank',[2 1],'kNZ',[17 3],'cri',[4 1]));
t.verifyEqual(widths(r.part1), [3 2 0 4 5 3 2 0 4 5]);              % CRI, RI, padding, CQI, K_NZ
t.verifyEqual(widths(r.wideband), [widths(a.wideband) widths(b.wideband)]);       % Table -5J
t.verifyEqual(widths(r.subband), [widths(a.subband) widths(b.subband)]);
end
function testCsiTypeII(t)
c = struct('reportQuantity','cri-RI-LI-PMI-CQI','codebookType','typeII','nPorts',16,'N1',4,'N2',2,'O1',4,'O2',4, ...
    'numberOfBeams',4,'NPSK',8,'subbandAmplitude',true,'K2',6,'allowedRanks',1:2);
r = csiFieldsPusch38212(c, struct('rank',2,'M',[8 5]));
t.verifyEqual(r.part1, {'CRI',0;'RI',1;'CQI1',4;'M0',3;'M1',3});
t.verifyEqual(r.wideband, {'CQI2',0;'LI',1;'i11',4;'i12',7;'i131',3;'i141',21;'i132',3;'i142',21;'i211',19;'i212',12;'i221',5;'i222',4});
c.pmiFormatIndicator = 'subbandPMI';  c.cqiFormatIndicator = 'subbandCQI';  c.nSubbands = 3;
r = csiFieldsPusch38212(c, struct('rank',2,'M',[8 5]));
t.verifyEqual([total(r.part1) total(r.wideband) total(r.subband)], [17 60 120]);
t.verifyEqual(r.subband([1 5 9],1).', {'i211_sb0','i211_sb2','i211_sb1'});
[X1, X2] = csiPmiTypeII38212(struct('codebookType','typeII-PortSelection','nPorts',16,'d',3,'numberOfBeams',2, ...
    'NPSK',4,'subbandAmplitude',false), 1, struct('M',4));
t.verifyEqual({widths(X1), X2}, {[2 2 9], {'i211',6}});
end
function testCsiTypeIIr16(t)
r = csiFieldsPusch38212(r16(), struct('rank',2,'kNZ',17));
t.verifyEqual(r.part1, {'RI',2;'CQI1',4;'KNZ',5});
t.verifyEqual(r.wideband, {'i11',4;'i12',7;'i181',3;'i182',3});
f = r.subband;  t.verifyEqual(f(1:4,:), {'i231',4;'i232',4;'i161',8;'i162',8});
k = regexprep(f(5:end,1), '_\d+$', '');
t.verifyEqual([sum(strcmp(k,'i24')) sum(strcmp(k,'i25')) sum(strcmp(k,'i17'))], [15 15 64]);
% group 1: 7 amplitudes, 7 phases, 56 bitmap bits; group 2: 8, 8 and 8
t.verifyEqual(k([7 8 14 15 70 71 78 79 86 87 94]).', {'i24','i25','i25','i17','i17','i24','i24','i25','i25','i17','i17'});
t.verifyEqual(total(f), 129 + 64);
c = r16();  c.allowedRanks = 1;  c.N3 = 26;  c.M = 7;
r = csiFieldsPusch38212(c, struct('rank',1,'kNZ',1));               % smallest report, N3 > 19
t.verifyEqual(widths(r.part1), [0 4 5]);                            % K0 = 28, rank 1 only
t.verifyEqual(widths(r.wideband), [4 7 0]);
t.verifyEqual([widths(r.subband(1:3,:)) total(r.subband)], [4 4 11 75]);
c.codebookType = 'typeII-PortSelection-r16';  c.nPorts = 32;  c.d = 4;
r = csiFieldsPusch38212(c, struct('rank',1,'kNZ',1));  t.verifyEqual(widths(r.wideband), [2 0]);
end
function testCsiTypeIICjt(t)
c = struct('reportQuantity','cri-RI-PMI-CQI','codebookType','typeII-CJT','N1',4,'N2',1,'O1',4,'O2',1,'O3',4, ...
    'numberOfBeams',[2 2 2; 4 2 2],'N3',13,'M',[4 4 4 4],'beta',0.5,'codebookMode',1);
p = struct('rank',2,'kNZ',10,'selected',[1 0 1],'combination',2);
r = csiFieldsPusch38212(c, p);
t.verifyEqual(r.part1, {'RI',2;'CQI1',4;'ResourceBitmap',3;'CombinationIndicator',1;'KNZ',6});
t.verifyEqual(r.wideband, {'i11_1',2;'i11_2',2;'i12_1',0;'i12_2',3;'i181',4;'i182',4});
t.verifyEqual(r.subband(1:6,:), {'i231',4;'i232',4;'i161',8;'i162',8;'i19_1',6;'i24_1',3});
t.verifyEqual(total(r.subband), 182);
c.codebookMode = 2;  c.restrictedCMRSelection = true;  r = csiFieldsPusch38212(c, p);
t.verifyEqual([total(r.part1) total(r.subband)], [13 176]);
c = struct('reportQuantity','cri-RI-PMI-CQI','codebookType','typeII-CJT-PortSelection','nPorts',32,'K1',[16 8], ...
    'M',1,'N',1,'N3',13,'O3',4,'beta',1,'codebookMode',1);
r = csiFieldsPusch38212(c, struct('rank',3,'kNZ',9));
t.verifyEqual(r.part1, {'RI',2;'CQI1',4;'ResourceBitmap',2;'KNZ',6});
t.verifyEqual(widths(r.wideband), [14 11 5 5 5]);
t.verifyEqual(r.subband([3 4 5 6 7 8 9],1).', {'i233','i24_1','i24_2','i25_1','i25_2','i19_1','i17_1'});
t.verifyEqual(total(r.subband), 132);
end
function testCsiTypeIIr17Doppler(t)
c = struct('reportQuantity','cri-RI-PMI-CQI','codebookType','typeII-PortSelection-r17','nPorts',32,'K1',16,'M',2,'N',4,'beta',1);
r = csiFieldsPusch38212(c, struct('rank',1,'kNZ',32));
t.verifyEqual({widths(r.part1), r.wideband}, {[2 4 6], {'i12',14;'i16',2;'i181',5}});
t.verifyEqual(total(r.subband), 4 + 31*7);                          % all coefficients nonzero: no bitmap
c.codebookType = 'typeII-Doppler-PortSelection';  c.N = 2;
r = csiFieldsPusch38212(c, struct('rank',1,'kNZ',31));
t.verifyEqual({widths(r.wideband), total(r.subband)}, {[14 5], 4 + 30*7 + 32});
c = r16();  c.codebookType = 'typeII-Doppler';  c.N2 = 1;  c.O2 = 1;  c.numberOfBeams = 2;  c.Q = 2;  c.N4 = 4;
c.secondTdCQI = true;  c.cqiFormatIndicator = 'subbandCQI';  c.nSubbands = 3;
r = csiFieldsPusch38212(c, struct('rank',1,'kNZ',5));
t.verifyEqual(widths(r.part1), [2 4 2 2 2 5]);
t.verifyEqual(r.wideband, {'i11',2;'i12',3;'i181',3;'CQI1_td2',4});
t.verifyEqual(r.subband(1:3,:), {'i231',4;'i161',8;'i1101',2});
t.verifyEqual(total(r.subband), 74 + 6);
n = r.subband(startsWith(r.subband(:,1),'SB'),1);  t.verifyEqual(n.', {'SBCQI1_td2_sb0','SBCQI1_td2_sb2','SBCQI1_td2_sb1'});
end
function testCsiOnePart(t)
f = @(varargin) getfield(csiFieldsPusch38212(struct(varargin{:})), 'part1'); %#ok<GFLD>
t.verifyEqual(f('reportQuantity','tdcp','nDelays',2,'phaseReporting',true), {'Amplitude1',4;'Amplitude2',4;'Phase1',4;'Phase2',4});
c = {'nTRP',4,'valueOfMD',64,'valueOfMFO',32};
t.verifyEqual(widths(f('reportQuantity','cjtc-Dd',c{:})), [2 6 6 6 1 1 1]);
t.verifyEqual(widths(f('reportQuantity','cjtc-F',c{:})), [2 5 5 5]);
t.verifyEqual(widths(f('reportQuantity','cjtc-Dd-F',c{:})), [2 2 6 6 6 1 1 1 5 5 5]);
t.verifyEqual(widths(f('reportQuantity','cjtc-P','nTRP',3,'valueOfMPhi',16,'nSubbands',3)), [2 4*ones(1,6)]);
t.verifyEqual(widths(f('reportQuantity','cjtc-P','nTRP',2,'valueOfMPhi',16)), [1 4]);
t.verifyEqual(f('reportQuantity','cli-SRS-RSRP','nSrsRsrp',4,'nrofReportedRS',2), {'MRI1',2;'MRI2',2;'SRSRSRP1',7;'dSRSRSRP2',4});
t.verifyEqual(f('reportQuantity','csi-PAI','maxRank',2), {'SGCS1_1',4;'SGCS1_2',4;'SGCS2_1',4;'SGCS2_2',4});
e = {'reportQuantity','ssb-Index-RSRP','nSsb',64,'nReported',2,'nCsiConfig',3,'conditionFulfillmentIndicator',true, ...
    'currentBeamReport',true,'nMaxPayload',40,'eventTypeUEInitiated'};
t.verifyEqual(widths(f(e{:},'event2')), [2 6 6 7 4 1 1 4 9]);
t.verifyEqual(widths(f(e{:},'event1')), [2 6 6 7 4 1 1 7 6]);
t.verifyEqual(widths(f('reportQuantity','cri-RSRP','nCsiRs',16)), [4 7]);
m = csiFieldsPusch38212(struct('reportQuantity','cri-RI-PMI-CQI','nPorts',2,'mobilityReport',true), struct('rank',1));
t.verifyFalse(m.twoPart);
end
function testReportOrderAndRoundTrip(t)
% Tables 6.3.2.1.2-6 and -7: part 1 of all reports; group 0 of all reports, then the rest report by report
a = csiFieldsPusch38212(r16(), struct('rank',2,'kNZ',17));
b = csiFieldsPusch38212(struct('reportQuantity','tdcp','nDelays',1,'phaseReporting',false));
[f1, f2] = uciPucchFields38212({a, b, a});
t.verifyEqual(widths(f1), [2 4 5 4 2 4 5]);
t.verifyEqual(widths(f2), [widths(a.wideband) widths(a.wideband) widths(a.subband) widths(a.subband)]);
v = struct;  for k = 1:size(f2,1), v.(f2{k,1}) = randi([0 2^f2{k,2}-1]); end
bits = packFields38212(f2, v);
t.verifyEqual(numel(bits), 2*(17+193));
u = unpackFields38212(f2, bits);
for k = 1:size(f2,1), t.assertEqual(double(u.(f2{k,1})), v.(f2{k,1})); end
end
function c = r16()
c = struct('reportQuantity','cri-RI-PMI-CQI','codebookType','typeII-r16','N1',4,'N2',2,'O1',4,'O2',4, ...
    'numberOfBeams',4,'N3',13,'M',[4 4 4 4],'beta',0.5);
end
function w = widths(f)
w = [f{:,2}];
end
function n = total(f)
n = sum([f{:,2}]);
end
