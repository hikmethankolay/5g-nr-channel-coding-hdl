function tests = tLdpcRateMatch
%tLdpcRateMatch Clause 5.4.2: models against 5G Toolbox, HDL designs against the models, Verilog
%   against the MATLAB trace
tests = functiontests(localfunctions);
end
function setupOnce(t)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(5,'twister');
t.TestData.mod = {'BPSK','QPSK','','16QAM','','64QAM','','256QAM','','1024QAM'};
end
function d = codeword(s)
N = (66-16*(s.bgn==2))*s.Zc;  fe = (20-12*(s.bgn==2))*s.Zc;
d = randi([0 1], N, 1);  d(fe-s.F+1:fe) = -1;
end
function n = name(s), n = jsonencode(s); end

%% Transmitter model
function testMatchModel(t)
for s = rateMatchCases(ldpcLiftingSizes())
    d = codeword(s);
    f = rateMatchLdpc38212(d, s.bgn, s.rv, s.Qm, s.E, s.Nref);
    t.verifyEqual(f, nrRateMatchLDPC(d, s.E, s.rv, t.TestData.mod{s.Qm}, 1, min(s.Nref,1e6)), name(s));
end
end
function testLengths(t)
% Several blocks, layers and a G that does not split evenly
for trial = 1:200
    C = randi(12);  NL = randi(4);  Qm = 2*randi(5);  Zc = 8;  bgn = randi(2);
    G = NL*Qm*randi([C 60*C]);
    E = ldpcRateMatchLengths(G, NL, Qm, true(C,1));
    D = zeros((66-16*(bgn==2))*Zc, C);  f = [];  rv = randi([0 3]);
    for r = 1:C
        D(:,r) = codeword(struct('bgn',bgn,'Zc',Zc,'F',5));
        f = [f; rateMatchLdpc38212(D(:,r), bgn, rv, Qm, E(r), Inf)]; %#ok<AGROW>
    end
    t.verifyEqual(f, nrRateMatchLDPC(D, G, rv, t.TestData.mod{Qm}, NL));
end
end
function testCbgTransmission(t)
% Whole DL-SCH with some code block groups not scheduled
A = 60000;  R = 0.6;  Qm = 6;  NL = 2;  M = 4;
info = nrDLSCHInfo(A, R);  t.assertGreaterThan(info.C, M);
trblk = randi([0 1], A, 1);
cbs = double(nrCodeBlockSegmentLDPC(nrCRCEncode(trblk, info.CRC), info.BGN));
enc = nrDLSCH('CBGTransmission',true,'TargetCodeRate',R);  setTransportBlock(enc, trblk);
for cbgti = [1 0 1 1; 0 1 0 0; 1 1 1 1; 0 0 1 1].'
    sched = cbgScheduled38214(cbgti, info.C);
    G = NL*Qm*(1500*nnz(sched) + 1);
    E = ldpcRateMatchLengths(G, NL, Qm, sched);
    t.verifyEqual(sum(E), G);  t.verifyEqual(E > 0, sched);
    f = [];
    for r = find(sched).'
        f = [f; rateMatchLdpc38212(encode38212(cbs(:,r), info.BGN), info.BGN, 2, Qm, E(r), Inf)]; %#ok<AGROW>
    end
    t.verifyEqual(f, double(enc('64QAM', NL, G, 2, cbgti)));
end
end
function testCbgGroups(t)
% Fewer code blocks than groups, equal groups, uneven groups
t.verifyEqual(cbgScheduled38214([1 0 1 1 1 1 1 1], 3), logical([1;0;1]));
t.verifyEqual(cbgScheduled38214([0 1], 4), logical([0;0;1;1]));
t.verifyEqual(cbgScheduled38214([1 0 0 1], 6), logical([1;1;0;0;0;1]));                % 2+2+1+1
end
function testNref(t)
% TBS against nrTBS over Table 5.4.2.1-1, layers and modulation; then the rules for X and Qm by hand
tab = [1 32; 32 32; 33 66; 66 66; 67 107; 107 107; 108 135; 135 135; 136 162; 162 162; 163 217; 217 217; 218 273; 275 273];
mod = {'64QAM','256QAM','1024QAM'};  tbl = {'qam64','qam256','qam1024'};
for k = 1:size(tab,1), for X = 1:4, for q = 1:3
    [Nref, x] = ldpcNref38212('DL-SCH', 7, struct('nPRB',tab(k,1),'maxMIMO_Layers',X,'mcsTable',tbl{q}));
    tbs = nrTBS(mod{q}, X, tab(k,2), 156, 948/1024);
    t.verifyEqual([x.TBS_LBRM Nref], [tbs floor(tbs*1.5/7)]);
end, end, end
X = @(link, varargin) layersAndQm(link, struct('nPRB',50, varargin{:}));
t.verifyEqual(X('DL-SCH','maxMIMO_Layers',8), [4 6]);
t.verifyEqual(X('DL-SCH','maxLayersUE',2,'mcsTable','qam1024'), [2 10]);
t.verifyEqual(X('DL-SCH','maxLayersUE',2,'mcsTable','qam1024','qam1024Only2Layers',true), [2 10]);
t.verifyEqual(X('DL-SCH','maxLayersUE',4,'mcsTable','qam1024','qam1024Only2Layers',true), [4 8]);
t.verifyEqual(X('UL-SCH','maxMIMO_Layers',1,'maxRank',4), [1 6]);
t.verifyEqual(X('UL-SCH','maxMIMO_Layers',1,'maxMIMO_LayersforSDM',2), [1 6]);
t.verifyEqual(X('UL-SCH','maxMIMO_Layers',1,'maxMIMO_LayersforSDM',2,'multipanelScheme','SDM'), [4 6]);
t.verifyEqual(X('UL-SCH','maxMIMO_Layers',1,'maxMIMO_LayersforSFN',2,'multipanelScheme','SFN'), [2 6]);
t.verifyEqual(X('UL-SCH','maxRank',1,'maxRankSDM',1,'multipanelScheme','SDM','mcsTable','qam256'), [2 8]);
t.verifyEqual(X('UL-SCH','maxRank',1,'maxRankSFN',2,'multipanelScheme','SFN'), [2 6]);
t.verifyEqual(X('UL-SCH','maxLayersUE',3), [3 6]);
t.verifyEqual([X('multicast') X('multicast','maxMIMO_Layers',2) X('MCCH','maxMIMO_Layers',2,'mcsTable','qam256')], [1 6 2 6 1 8]);
t.verifyError(@() X('UL-SCH','mcsTable','qam1024'), 'ldpc:mcsTable');
end
function v = layersAndQm(link, cfg), [~,x] = ldpcNref38212(link, 1, cfg);  v = [x.X x.Qm]; end
function testTboms(t)
% Without interleaving (Qm = 1) the slots together are one uninterrupted read of the circular buffer.
% Small sizes with several turns of the buffer and slots that end inside, before and after the fillers
for trial = 1:300
    bgn = randi(2);  Zc = 2*randi(8);  F = randi([0 2*Zc-1]);  rv = randi([0 3]);  N = (66-16*(bgn==2))*Zc;
    Nref = Inf;  if rand < 0.5, Nref = randi([ceil(N/2) N]); end
    H = randi(N, 1, randi([2 8]));
    d = codeword(struct('bgn',bgn,'Zc',Zc,'F',F));  d(d >= 0) = randi([0 1], nnz(d >= 0), 1);
    k0 = ldpcTbomsStart38212(bgn, Zc, F, rv, Nref, H);
    f = [];
    for s = 1:numel(H), f = [f; rateMatchLdpc38212(d, bgn, rv, 1, H(s), Nref, k0(s))]; end %#ok<AGROW>
    t.verifyEqual(f, rateMatchLdpc38212(d, bgn, rv, 1, sum(H), Nref));
end
% BG2, Zc = 2, F = 2: fillers at 14 and 15. Worked by hand: 0 +14 = 14 (tau = 0), 14 +3+2 = 19, 19 +90 = 9 mod 100
t.verifyEqual(ldpcTbomsStart38212(2, 2, 2, 0, Inf, [14 3 90 1]), [0 14 19 9]);
end
function testTbomsHdl(t)
% Both cores with the starting positions of 4 slots, soft combining of the slots, then decoding
clear ldpc_ratematch_hdl_mex ldpc_raterecover_hdl_mex
bgn = 1;  Zc = 32;  F = 40;  Qm = 4;  K = 22*Zc;  H = [400 236 408 400];
c = [randi([0 1], K-F, 1); -ones(F,1)];  d = encode38212(c, bgn);
k0 = ldpcTbomsStart38212(bgn, Zc, F, 0, Inf, H);
cm = {};  cr = {};
for s = 1:4
    p = ldpcRateMatchConfig(bgn, Zc, F, 0, Qm, H(s), Inf, k0(s));
    cm{s} = p.ports;  cr{s} = [{s > 1}, p.ports]; %#ok<AGROW>
end
f = runRateMatch(@ldpc_ratematch_hdl_mex, cm, repmat({max(d,0)},1,4), false, 1);
y = [];  llr = {};
for s = 1:4
    t.verifyEqual(f{s}, rateMatchLdpc38212(d, bgn, 0, Qm, H(s), Inf, k0(s)));
    llr{s} = max(min(round(8*(1-2*f{s} + 0.5*randn(H(s),1))),31),-31); %#ok<AGROW>
    y = rateRecoverLdpc38212(llr{s}, bgn, Zc, F, 0, Qm, Inf, y, k0(s));
end
g = runRateMatch(@ldpc_raterecover_hdl_mex, cr, llr, fi(0,1,6,0), 1);
t.verifyEqual(g{4}, y);
b = decode38212(g{4}, bgn, 20);
t.verifyEqual(b, max(c,0));
end

%% Receiver model
function testRecoverModel(t)
% A and R select BG, Zc, F and C. Small values cannot saturate; one-signed values saturate
% to the same result in any order, so the toolbox result clipped to 31 must match
n = 0;
for A = [24 40 100 250 500 1000 2000 3824 3900 6000 8000 20000]
    for R = [0.2 0.5 0.8]
        i = nrDLSCHInfo(A, R);
        for rv = 0:3
            Qm = 2*randi(5);  Nref = randi([ceil(i.N/2) 2*i.N]);
            rep = [0.4 0.9 3.5];  rep = rep(randi(3));
            E = Qm*ceil(rep*i.N/Qm);
            for kind = 1:2
                if kind == 1, f = randi([-3 3], E*i.C, 1); else, f = randi([0 20], E*i.C, 1); end
                ref = min(nrRateRecoverLDPC(f, A, R, rv, t.TestData.mod{Qm}, 1, i.C, Nref), 31);
                for r = 1:i.C
                    g = rateRecoverLdpc38212(f((r-1)*E+1:r*E), i.BGN, i.Zc, i.F, rv, Qm, Nref, []);
                    t.verifyEqual(g, ref(:,r));  n = n + 1;
                end
            end
        end
    end
end
fprintf('testRecoverModel: %d code blocks\n', n);
end
function testRecoverSaturationOrder(t)
% BG2, Zc=2, no fillers, N = 100, Qm = 1: position k receives f(k), f(k+100), f(k+200)
f = zeros(300,1);
f([1 101 201]) = [31 31 -31];  f([2 102 202]) = [-31 31 31];  f([3 103 203]) = [-32 0 1];
g = rateRecoverLdpc38212(f, 2, 2, 0, 0, 1, Inf, []);
t.verifyEqual(g(1:4), [0; 31; -30; 0]);
g = rateRecoverLdpc38212(-20*ones(100,1), 2, 2, 0, 0, 1, Inf, g);       % retransmission
t.verifyEqual(g(1:4), [-20; 11; -31; -20]);
end

%% HDL designs
function testMatchHdl(t)
clear ldpc_ratematch_hdl_mex
[S, cfg, in] = matchBlocks(ldpcLiftingSizes());
[out, ~, ~, cyc] = runRateMatch(@ldpc_ratematch_hdl_mex, cfg, cellfun(@(d) max(d,0),in,'UniformOutput',false), false, 0.95);
for k = 1:numel(S)
    s = S(k);
    t.verifyEqual(out{k}, rateMatchLdpc38212(in{k}, s.bgn, s.rv, s.Qm, s.E, s.Nref), name(s));
end
E = [S.E].';
t.verifyEqual(cyc(:,4) - cyc(:,3), 3*ones(numel(S),1));            % documented latency
t.verifyEqual(cyc(:,5) - cyc(:,4), E - 1);
fprintf('testMatchHdl: %d blocks\n', numel(S));
end
function testRecoverHdl(t)
clear ldpc_raterecover_hdl_mex
[cfg, in, ref] = recoverBlocks(ldpcLiftingSizes());
[out, ~, ~, cyc] = runRateMatch(@ldpc_raterecover_hdl_mex, cfg, in, fi(0,1,6,0), 0.95);
for k = 1:numel(cfg), t.verifyEqual(out{k}, ref{k}, sprintf('block %d', k)); end
t.verifyEqual(cyc(:,4) - cyc(:,3), 3*ones(numel(cfg),1));
fprintf('testRecoverHdl: %d transmissions\n', numel(cfg));
end
function testHarqLink(t)
% encode (HDL), rate match (HDL), noise, rate recovery (HDL), decode (model). Rate 0.92 in the first
% transmission at a noise level where it fails, rv 2 combined into the same buffer repairs it
clear ldpc_encoder_hdl_mex ldpc_ratematch_hdl_mex ldpc_raterecover_hdl_mex
bgn = 1;  Zc = 64;  F = 100;  Qm = 4;  K = 22*Zc;  E = 4*ceil((K-F)/0.92/4);
c = [randi([0 1], K-F, 1); -ones(F,1)];
d = runCore(@ldpc_encoder_hdl_mex, {bgn==2, uint16(Zc)}, max(c,0));
cm = {};  cr = {};
for rv = [0 2]
    p = ldpcRateMatchConfig(bgn, Zc, F, rv, Qm, E, Inf);
    cm{end+1} = p.ports;  cr{end+1} = [{rv ~= 0}, p.ports]; %#ok<AGROW>
end
f = runRateMatch(@ldpc_ratematch_hdl_mex, cm, {d, d}, false, 1);
y = cellfun(@(b) max(min(round(4*(1-2*b + 0.6*randn(E,1))),31),-31), f, 'UniformOutput', false);
g = runRateMatch(@ldpc_raterecover_hdl_mex, cr, y, fi(0,1,6,0), 1);
[~, ok1] = decode38212(g{1}, bgn, 20);
[b, ok2] = decode38212(g{2}, bgn, 20);
t.verifyFalse(ok1);  t.verifyTrue(ok2);  t.verifyEqual(b, max(c,0));
end

%% Verilog
function testMatchRtl(~)
clear ldpc_ratematch_hdl_mex
[~, cfg, in] = matchBlocks([2 7 16 60 384]);
[~, X, Y] = runRateMatch(@ldpc_ratematch_hdl_mex, cfg, cellfun(@(d) max(d,0),in,'UniformOutput',false), false, 0.9);
rtlCheck('ldpc_ratematch_hdl', [{'start',1}; cfgPorts(); {'in_bit',1;'in_valid',1}], ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1}, X, Y);
end
function testRecoverRtl(~)
clear ldpc_raterecover_hdl_mex
[cfg, in] = recoverBlocks([2 7 16 60 384]);
[~, X, Y] = runRateMatch(@ldpc_raterecover_hdl_mex, cfg, in, fi(0,1,6,0), 0.9);
rtlCheck('ldpc_raterecover_hdl', [{'start',1;'keep',1}; cfgPorts(); {'llr',6;'in_valid',1}], ...
    {'idle',1;'in_ready',1;'out_llr',6;'out_valid',1;'out_last',1}, X, Y);
end
function p = cfgPorts()
p = {'n',16;'fs',16;'fe',16;'nn',16;'first',16;'step',16;'qm',8;'e',32};
end
function [S, cfg, in] = matchBlocks(sizes)
S = rateMatchCases(sizes);  cfg = cell(1,numel(S));  in = cfg;
for k = 1:numel(S)
    s = S(k);  in{k} = codeword(s);
    p = ldpcRateMatchConfig(s.bgn, s.Zc, s.F, s.rv, s.Qm, s.E, s.Nref);  cfg{k} = p.ports;
end
end
function [cfg, in, ref] = recoverBlocks(sizes)
% Every block is sent once or twice; the second transmission has another rv, Qm and E
cfg = {};  in = {};  ref = {};
for s = rateMatchCases(sizes)
    prev = [];
    for tx = 1:randi(2)
        if tx == 2
            s.rv = randi([0 3]);  s.Qm = 2*randi(5);  s.E = s.Qm*randi(20*s.Zc);
        end
        f = max(min(randi([-40 40], s.E, 1), 31), -32);
        p = ldpcRateMatchConfig(s.bgn, s.Zc, s.F, s.rv, s.Qm, s.E, s.Nref);
        prev = rateRecoverLdpc38212(f, s.bgn, s.Zc, s.F, s.rv, s.Qm, s.Nref, prev);
        cfg{end+1} = [{tx == 2}, p.ports];  in{end+1} = f;  ref{end+1} = prev; %#ok<AGROW>
    end
end
end
