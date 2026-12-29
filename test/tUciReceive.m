function tests = tUciReceive
%tUciReceive UCI receive chain: uciDecode38212, uciPucchDecode38212, uci_desegment_hdl and uci_concat_hdl
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(10,'twister');
end

% ---- models
function testDecode(t)
% Encoded by 5G Toolbox, noise at which errors must not occur; odd E with two blocks included
n = 0;  two = 0;
for A = [3:40 100:97:1706 359:361 1012:1014 1706]
    for E = [randi([3*A+60 min(16384, 8*A+400)], 1, 2) 1087 1088 1089]
        C = 1 + (A >= 1013 || (A >= 360 && E >= 1088));
        if 2*A/C + 40 > floor(E/C) || floor(E/C) > 8192, continue, end
        a = randi([0 1], A, 1);
        [b, ok] = uciDecode38212(soft(nrUCIEncode(a, E), 0.3), A, 2);
        t.assertEqual(b, a, sprintf('A%d E%d', A, E));
        t.assertEqual(ok, true(1, C*(A > 11)));
        n = n + 1;  two = two + (C == 2 && mod(E,2) == 1);
    end
end
fprintf('%d UCI sequences decoded, %d with two blocks and odd E\n', n, two);
t.verifyGreaterThan(two, 0);
end
function testDecodeOneAndTwoBits(t)
% Placeholders as the receiver sees them after descrambling: x is unknown, y repeats the bit before it
for Qm = [1 2 4 6 8]
    for v = 0:5
        if v < 2, a = v; else, a = [v >= 4; mod(v,2)]; end
        for E = Qm*[3 7 24]
            g = uciEncode38212(a, E, Qm);
            for i = find(g(:).' == -2), g(i) = g(i-1); end
            llr = soft(g, 0.3);  llr(g == -1) = randi([-31 31], nnz(g == -1), 1);
            [b, ok] = uciDecode38212(llr, numel(a), Qm);
            t.verifyEqual(b, a, sprintf('Qm%d v%d E%d', Qm, v, E));  t.verifyEmpty(ok);
        end
    end
end
end
function testDecodeFailure(t)
% Noise only: the 11-bit CRC must refuse nearly everything (4 candidates, 2^-11 each)
n = 0;
for k = 1:100, [~, ok] = uciDecode38212(randi([-31 31], 400, 1), 100, 2);  n = n + ok; end
t.verifyLessThanOrEqual(n, 2);
% Only the second of two blocks is damaged
a = randi([0 1], 1100, 1);  l = soft(uciEncode38212(a, 5000, 2), 0.3);  l(2501:end) = randi([-31 31], 2500, 1);
[b, ok] = uciDecode38212(l, 1100, 2);
t.verifyEqual(ok, [true false]);  t.verifyEqual(b(1:550), a(1:550));
end
function testReportedValues(t)
f = @csiReportedValues38212;  q = struct('reportQuantity','cri-RI-PMI-CQI','nPorts',8);
t.verifyEqual(f(setfield(q,'allowedRanks',[2 5 7]), struct('RI',1)).rank, 5); %#ok<SFLD>
t.verifyEqual(f(setfield(q,'allowedRanks',[7 5 2]), struct('RI',0)).rank, 2); %#ok<SFLD> increasing order
t.verifyEqual(f(q, struct).rank, 1);
r = q;  r.reportQuantity = 'cri-RI-CQI';  r.allowedRanks = [2 5];
t.verifyEqual(f(r, struct('RI',1)).rank, 2);                     % 0 is rank 1, whatever is allowed
t.verifyError(@() f(setfield(q,'allowedRanks',[2 5 7]), struct('RI',3)), 'csi:reserved'); %#ok<SFLD>
r = q;  r.csiReportMode = 1;  r.numberOfSingleTRP = 2;
s = f(r, struct('RI',2,'RI_c1',0,'RI_c2',3));  t.verifyEqual(s.rank, [2 1]);  t.verifyEqual(s.rankSingle, [1 4]);
r.csiReportMode = 2;  r.N1 = 4;  r.N2 = 1;  r.O1 = 4;  r.O2 = 1;  r.nPairs = 1;  r.K1 = 2;  r.K2 = 2;           % CRI 0 and 1 single, 2 pair
s = f(r, struct('CRI',2,'RI',3));  t.verifyEqual(s.rank, [2 2]);  t.verifyTrue(s.isPair);
s = f(r, struct('CRI',1,'RI',3));  t.verifyEqual(s.rank, 4);  t.verifyFalse(s.isPair);
r = q;  r.valueOfM = 2;  r.resource = [struct('allowedRanks',3) struct('allowedRanks',1:8)];
s = f(r, struct('CRI_m1',1,'RI_m1',6,'CRI_m2',0));  t.verifyEqual(s.rank, [7 3]);  t.verifyEqual(s.cri, [1 0]);
r = q;  r.sub = [struct('nPorts',2) struct('nPorts',8)];
s = f(r, struct('RI_s1',1,'RI_s2',5));  t.verifyEqual([s.rank], [2 6]);
end
function testPucchReceiver(t)
% Random reports of every kind: values -> PUCCH -> soft values with noise -> values. The receiver knows only the
% configurations. A part 2 whose size depends on i_1,3 has to be found by trying both sizes.
c41 = struct('reportQuantity','cri-RI-LI-PMI-CQI','nPorts',8,'N1',4,'N2',1,'O1',4,'O2',1,'nCsiRs',4);
sb = @(c) setfield(setfield(setfield(c,'pmiFormatIndicator','subbandPMI'),'cqiFormatIndicator','subbandCQI'),'nSubbands',5); %#ok<SFLD>
c21 = struct('reportQuantity','cri-RI-LI-PMI-CQI','nPorts',4,'N1',2,'N2',1,'O1',4,'O2',1);
pair = c21;  pair.csiReportMode = 1;  pair.nPairs = 2;  pair.K1 = 4;  pair.K2 = 3;
pairS = pair;  pairS.numberOfSingleTRP = 2;
pair2 = pair;  pair2.csiReportMode = 2;
r41 = c41;  r41.allowedRanks = [1 3 6 8];
m = c41;  m.reportQuantity = 'cri-RI-PMI-CQI';  m.nCsiRs = 2;  m.valueOfM = 2;
m.resource = [struct('nPorts',2,'allowedRanks',1:2) struct('nPorts',8,'allowedRanks',1:8)];
s2 = c41;  s2.sub = [struct('nPorts',2,'nCsiRs',4) struct('nPorts',8,'nCsiRs',1)];
r19 = struct('reportQuantity','cri-RI-LI-PMI-CQI','codebookType','typeI-SinglePanel-r19','nPorts',64,'N1',32,'N2',1,'O1',4,'O2',1);
t2 = struct('codebookType','typeII','numberOfBeams',4,'nPorts',16,'allowedRanks',1:2,'reportQuantity','cri-RI-PMI-CQI');
pai = struct('reportQuantity','rs-PAI','nrofTransmissionOccasion',1);
beam = struct('reportQuantity','ssb-Index-RSRP','nSsb',64,'nrofReportedRS',4);
r2 = r19;  r2.N1 = 8;  r2.N2 = 4;  r2.O2 = 4;               % only the borders of the fields depend on i_1,3
S = {{c41}, {pai}, {beam}, {r41}, {pair}, {m}, {s2}, {r2}, {beam,c41,beam}, {sb(c41)}, {sb(r41)}, {sb(pair)}, {sb(pairS)}, {sb(pair2)}, ...
     {sb(m)}, {sb(s2)}, {sb(r19)}, {sb(t2)}, {sb(r2)}, {beam,sb(c41),c21}, {sb(c21),sb(r19),sb(r19)}};
nr = zeros(1,numel(S));  amb = 0;  off = warning('off','csi:ambiguous');  back = onCleanup(@() warning(off));
lost = 0;  used = zeros(1,10);  both = zeros(1,2);
for k = 1:numel(S)
    for n = 1:12 + 88*(k == 17)                        % set 17: see the size that depends on itself
        [r, v] = randomReport(S{k});  nA = randi([0 6]);  nS = randi([0 2]);
        p = struct('format',3,'nSymb',14,'dmrs',[3 10],'nPrb',10,'Qm',randi(2),'maxCodeRate',0.05*randi([3 7]));
        p.nSymbUci = numel(pucchSymbolSets38212(p));  v10 = [1 1 1 2 2 3 4 5 10 10];  p.nPrb = v10(randi(10));
        [p, q] = pucchSelectCsi38213(p, nA, nS, r);
        [f1, f2] = uciPucchFields38212(q);  [g1, g2] = uciPucchFields38212(r);  all1 = [f1; asList(f2)];
        lost = lost + (size([g1; asList(g2)],1) > size(all1,1));  used(p.nPrb) = used(p.nPrb) + 1;
        gone = setdiff(fieldnames(v), all1(:,1));  v = rmfield(v, gone);
        if nA + nS < 3 && size(f1,1) == 0, continue, end    % no CSI left, nothing to test
        a = uciPucchBits38212(randi([0 1],nA,1), randi([0 1],nS,1), f1, f2, v);
        E = uciPucchLengths38212(cellfun(@numel, a), p);
        if numel(a) == 2, g = pucchMultiplex38212(uciEncode38212(a{1},E(1),p.Qm), uciEncode38212(a{2},E(2),p.Qm), p);
        else, g = uciEncode38212(a{1}, E, p.Qm); end
        if ~isempty(f2)                                % how often the size depended on i_1,3
            i = find(~cellfun(@isempty, regexp(f2(:,1), 'i13$')) & k == 17);
            if ~isempty(i) && v.n1_RI > 3 && isfield(v, f2{i,1}), both(1 + v.(f2{i,1})) = both(1 + v.(f2{i,1})) + 1; end
        end
        lastwarn('');  [w, ok] = uciPucchDecode38212(soft(g, 0.3), p, nA, nS, S{k});
        msg = sprintf('set %d run %d', k, n);
        t.assertTrue(all(ok), msg);
        t.assertEqual([w.ack; w.sr], a{1}(1:nA+nS), msg);
        w = rmfield(w, {'ack','sr'});
        [~, id] = lastwarn;
        if strcmp(id, 'csi:ambiguous') && ismember(k, [17 21])    % part 2 is left out, never wrong
            amb = amb + 1;  t.assertEqual(sort(fieldnames(w)), sort(f1(:,1)), msg);  v = rmfield(v, intersect(fieldnames(v), f2(:,1)));
        else
            t.assertEqual(sort(fieldnames(w)), sort(all1(:,1)), msg);
        end
        for x = fieldnames(v).', t.assertEqual(w.(x{1}), v.(x{1}), [msg ' ' x{1}]); end
        nr(k) = nr(k) + 1;
    end
end
fprintf('%d PUCCHs with dropped CSI; resource blocks used: %s\n', lost, mat2str(used));
t.verifyGreaterThan(lost, 20);
fprintf('%d PUCCHs with %d kinds of report sets decoded; i_1,3 = 0/1 above rank 4: %d/%d, %d ambiguous\n', sum(nr), numel(S), both, amb);
t.verifyGreaterThan(both, 0);
% One part and N2 = 1: the padding in front of the PMI depends on i_1,3 behind it. Never a wrong value: either
% the values come back, or both layouts fit and the CSI is left out
res = [0 0];
for n = 1:200
    [r, v] = randomReport({r19});  f1 = uciPucchFields38212(r);  a = uciPucchBits38212(1, [], f1, [], v);
    w = uciPucchDecode38212(soft(uciEncode38212(a{1}, 960, 2), 0.3), struct('format',2,'nSymbUci',2,'nPrb',30,'Qm',2), 1, 0, {r19}); 
    if ~isfield(w, 'n1_RI'), res(2) = res(2) + 1;  continue, end
    res(1) = res(1) + 1;
    for x = fieldnames(v).', t.assertEqual(w.(x{1}), v.(x{1}), x{1}); end
end
fprintf('one-part r19 reports with N2 = 1: %d decoded, %d ambiguous\n', res);
t.verifyGreaterThan(res(1), 100);
% Damaged part 1: no CSI values are given out
l = randi([-31 31], 2880, 1);  p.nPrb = 10;  p.Qm = 2;
[w, ok] = uciPucchDecode38212(l, p, 3, 0, {sb(c41)});
t.verifyFalse(all(ok));  t.verifyEqual(fieldnames(w), {'ack';'sr'});
end

% ---- hardware
function testDesegmentEverySize(t)
A = 12:1706;  E = randi([1088 1e5], size(A));  E(1:2:end) = randi([1 1087], 1, ceil(numel(A)/2));
bad = 0;  nb = 0;
for i = 1:100:numel(A)
    g = i:min(i+99, numel(A));  [~, ~, b, n] = desegment(t, [A(g); E(g)]);  bad = bad + b;  nb = nb + n;
end
fprintf('uci_desegment_hdl_mex: %d code blocks, %d with a CRC error\n', nb, bad);
t.verifyGreaterThan([bad nb-bad], 100);
end
function testDesegmentRtl(t)
[X, Y] = desegment(t, [12 19 20 359 360 361 360 1012 1013 1014 1706 25; 1e5 100 100 5000 1088 1088 1087 1087 1087 2000 16384 300]);
rtlCheck('uci_desegment_hdl', {'start',1;'a',16;'e',32;'in_bit',1;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1;'cb_done',1;'cb_err',1}, X, Y);
end
function testConcat(t)
% Transmitter and receiver direction, odd and even E, one and two blocks, against clause 5.5 done by hand
S = [12 300; 13 301; 359 1089; 360 1087; 360 1088; 361 1089; 1012 1087; 1012 2001; 1013 1087; 1013 1088; 1706 4001; 1706 16383];
S = [S zeros(size(S,1),1); S ones(size(S,1),1)];  S = S(randperm(size(S,1)),:);  n = size(S,1);
cfg = cell(n,3);  in = cell(1,n);  want = in;  odd = 0;
for i = 1:n
    A = S(i,1);  E = S(i,2);  C = size(segmentUci38212(zeros(A,1), E), 2);  Er = floor(E/C);
    cfg(i,:) = {S(i,3) == 1, uint16(A), uint32(E)};
    if S(i,3), in{i} = randi([-32 31], E, 1);  want{i} = in{i}(1:C*Er);  else
        in{i} = randi([0 1], C*Er, 1);  want{i} = [in{i}; zeros(E-C*Er,1)]; end
    in{i} = fi(in{i},1,6,0);  odd = odd + (E > C*Er);
end
t.verifyEqual(odd, 10);
clear uci_concat_hdl_mex
[out, X, Y] = runPolarBlocks(@uci_concat_hdl_mex, cfg, in, 0.1);
for i = 1:n, t.verifyEqual(out{i}, want{i}, mat2str(S(i,:))); end
rtlCheck('uci_concat_hdl', {'start',1;'rx',1;'a',16;'e',32;'in_soft',6;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_soft',6;'out_valid',1;'out_last',1}, X, Y);
end
function testChainHdl(t)
% Both directions through the cores only (MEX), one after the other:
% uci_segment, polar_encoder, polar_ratematch, uci_concat | uci_concat, polar_raterecover, polar_decoder, uci_desegment
clear uci_segment_hdl_mex polar_encoder_hdl_mex polar_ratematch_hdl_mex polar_raterecover_hdl_mex
clear polar_decoder_hdl_mex uci_desegment_hdl_mex uci_concat_hdl_mex
u = @uint16;  n = 0;
for S = [12 19 26 361 1013 1706; 101 220 400 1301 4001 8001]
    A = S(1);  E = S(2);  a = randi([0 1], A, 1);  L = 6 + 5*(A > 19);
    C = 1 + (A >= 1013 || (A >= 360 && E >= 1088));  Er = floor(E/C);  K = ceil(A/C) + L;
    Y = runBlocks(@uci_segment_hdl_mex, {u(A), uint32(E)}, {a}, 6);
    c = reshape(Y(Y(:,4) == 1, 3), K, C);
    d = runPolarBlocks(@polar_encoder_hdl_mex, repmat({u(K),u(Er),true},C,1), num2cell(c == 1, 1).', 0.1);
    d = cellfun(@(x) x == 1, d, 'UniformOutput', false);
    f = runPolarBlocks(@polar_ratematch_hdl_mex, repmat({u(K),u(Er),true,true},C,1), d, 0.1);
    g = runPolarBlocks(@uci_concat_hdl_mex, {false,u(A),uint32(E)}, {fi(vertcat(f{:}),1,6,0)}, 0.1);
    t.assertEqual(g{1}, double(nrUCIEncode(a, E)), sprintf('A%d E%d', A, E));
    s = runPolarBlocks(@uci_concat_hdl_mex, {true,u(A),uint32(E)}, {fi(soft(g{1},0.3),1,6,0)}, 0.1);
    s = num2cell(fi(reshape(s{1}, Er, C),1,6,0), 1).';
    q = runPolarBlocks(@polar_raterecover_hdl_mex, repmat({u(K),u(Er),true,true},C,1), s, 0.1);
    b = cell(C,1);
    for r = 1:C, [b{r}, ok] = polarDecoder(q{r}, K, Er, double(L == 11));  t.verifyTrue(ok); end
    Y = runBlocks(@uci_desegment_hdl_mex, {u(A), uint32(E)}, {vertcat(b{:})}, 7);
    t.verifyEqual(Y(Y(:,4) == 1, 3), a, sprintf('A%d E%d', A, E));
    t.verifyEqual(Y(Y(:,6) == 1, 7), zeros(C,1));  n = n + C;
end
fprintf('%d code blocks through both hardware chains\n', n);
end

% ---- helpers
function q = soft(g, sigma)
q = max(min(round(10*(1 - 2*double(g(:)) + sigma*randn(numel(g),1))), 31), -31);
end
function f = asList(f)
if ~iscell(f), f = cell(0,2); end
end
function [r, v] = randomReport(cfgs)
% Terminal side: chooses ranks, then values for all other fields. Padding is 0.
r = cell(size(cfgs));  fix = struct;
for n = 1:numel(cfgs)
    c = cfgs{n};  x = sprintf('n%d_', n);
    if ~startsWith(c.reportQuantity, 'cri-RI'), r{n} = csiFieldsBeam38212(c);  continue, end
    own = struct;                                      % random indicators, drawn again until they have a meaning
    while true
        for i = ["CRI" "RI" "RI_c1" "RI_c2" "CRI_m1" "CRI_m2" "RI_m1" "RI_m2" "RI_s1" "RI_s2" "i13"], own.(i) = randi([0 7]); end
        own.i13 = mod(own.i13, 2);
        try rep = csiReportedValues38212(c, own);  r{n} = csiFieldsReport38212(c, rep); catch, continue, end
        f = [r{n}.part1; r{n}.wideband];  [has, at] = ismember(fieldnames(own), f(:,1));  w = [f{at(has),2}];
        nm = fieldnames(own);  val = cellfun(@(i) own.(i), nm(has)).';
        if all(val < 2.^w), break, end
    end
    for i = nm(has).', fix.([x i{1}]) = own.(i{1}); end
end
[f1, f2] = uciPucchFields38212(r);  f = f1;  if iscell(f2), f = [f1; f2]; end
v = fix;
for i = 1:size(f,1)
    if isfield(v, f{i,1}), continue, end
    v.(f{i,1}) = floor(rand*2^f{i,2})*~contains(f{i,1}, 'pad');
end
end
function [X, Y, bad, nb] = desegment(t, S)
% One block in three gets one to three wrong bits per code block. The expected CRC result comes from crc38212
n = size(S,2);  cfg = cell(n,2);  in = cell(1,n);  want = in;  err = in;
for i = 1:n
    a = randi([0 1], S(1,i), 1);  c = segmentUci38212(a, S(2,i));  [K, C] = size(c);  L = 6 + 5*(S(1,i) > 19);
    if mod(i,3) == 0, for r = 1:C, j = randi(K, 1, 3);  c(j,r) = 1 - c(j,r); end, end
    cfg(i,:) = {uint16(S(1,i)), uint32(S(2,i))};  in{i} = c(:);
    p = reshape(c(1:K-L,:), [], 1);  want{i} = p(end-S(1,i)+1:end);
    for r = 1:C, [~, rem] = crc38212(c(:,r), num2str(L));  err{i}(r,1) = any(rem); end
end
clear uci_desegment_hdl_mex
[Y, X] = runBlocks(@uci_desegment_hdl_mex, cfg, in, 7);
t.verifyEqual(Y(Y(:,4) == 1, 3), vertcat(want{:}));
t.verifyEqual(find(Y(Y(:,4) == 1, 5)), cumsum(S(1,:)).');
e = double(vertcat(err{:}));  t.verifyEqual(Y(Y(:,6) == 1, 7), e);
bad = sum(e);  nb = numel(e);
end
function [b, ok] = polarDecoder(q, K, E, sel)
% One block through polar_decoder_hdl_mex
[n, kind, pos] = polarDecodeConfig38212(K, E, 10);  i = 0;  s = true;  b = zeros(0,1);  last = false;
while ~last
    v = i < 2^n;  j = min(i+1, 2^n);
    [idle, rdy, x, xv, last, ok] = polar_decoder_hdl_mex(s, uint8(n), uint16(K), fi(sel,0,2,0), uint16(0), ...
        fi(q(j),1,6,0), fi(kind(j),0,2,0), fi(pos(j),0,10,0), v);
    if idle, s = false; end
    i = i + (v && rdy);
    if xv, b(end+1,1) = x; end %#ok<AGROW>
end
end
