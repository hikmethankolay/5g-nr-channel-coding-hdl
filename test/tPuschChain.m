function tests = tPuschChain
%tPuschChain Complete uplink chains through the hardware models (MEX) with noise in between
%   PUSCH: data (segmentation, LDPC, rate matching) and HARQ-ACK, CSI part 1, CSI part 2 (small block or polar code)
%   to ulsch_mux_hdl, scrambling, noise, ulsch_demux_hdl and all receive cores. PUCCH: two UCI sequences the same way
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'build'), fullfile(r,'test'));  rng(12,'twister');
clear mex %#ok<CLMEX> every core starts from reset
end
function testPusch(t)
% A, R, Qm, layers, resource blocks, hopping, HARQ-ACK, CSI part 1, CSI part 2 bits, noise. A = 0: no UL-SCH
S = [1000 0.4 2 1 10 0  1  7    5 0.5
     1000 0.4 2 1 10 1  1  7    5 0.5
     3848 0.4 4 2 10 1  2 20   60 0.5
     8456 0.5 6 2 12 0  4 15 1013 0.4
     8456 0.5 6 2 12 1  4 15 1013 0.4
     1000 0.5 1 1 30 1 14 11  501 0.5
        0 0.3 6 1 12 0 30 40 1706 0.4
        0 0.3 6 1 12 1 30 40 1706 0.4];
two = 0;  odd = 0;
for s = S.'
    [ok, err, C, E] = pusch(t, s);  msg = mat2str(s.');
    t.verifyEqual(ok, true(1,4), msg);  t.verifyEqual(err, zeros(size(err)), msg);
    two = two + (C == 2);  odd = odd + (C == 2 && mod(E,2) == 1);
end
fprintf('%d PUSCH, CSI part 2 with two polar blocks in %d, %d of them with odd E\n', size(S,1), two, odd);
t.verifyGreaterThan([two odd], 0);
end
function testBadChannelIsDetected(t)
[ok, err] = pusch(t, [3848 0.4 4 2 10 1 14 20 60 4]);
t.verifyFalse(any(ok));  t.verifyEqual(err, ones(size(err)));
end
function testPucch(t)
p = struct('format',3, 'nSymb',14, 'dmrs',[3 10], 'nPrb',5, 'Qm',2, 'maxCodeRate',0.35);
p.nSymbUci = numel(pucchSymbolSets38212(p));
a = {randi([0 1],25,1), randi([0 1],70,1)};
E = uciPucchLengths38212([25 70], p);
g = {encode(t, a{1}, E(1), 2), encode(t, a{2}, E(2), 2)};
x = runMux(2, false, pucchMuxConfig38212(E(1), p), {[], [], g{:}});
t.verifyEqual(x, pucchMultiplex38212(g{:}, p));
y = channel(x, x, 0.6);
q = runDemux(2, false, pucchMuxConfig38212(E(1), p), y);
for k = 1:2
    [b, err] = decode(q{k+2}, numel(a{k}), 2);
    t.verifyEqual(b, a{k});  t.verifyEqual(err, 0);
end
end

function [ok, err, C2, E2] = pusch(t, v)
% ok: data, HARQ-ACK, CSI part 1, CSI part 2 received without error. err: every CRC result of the receive cores
v = num2cell(v);  [A, R, Qm, NL, nPrb, hop, n1, n2, n3, sigma] = v{:};  o = [n1 n2 n3];
dmrs = ismember(1:14, [3 11]);
p = struct('mUlsch',12*nPrb*~dmrs, 'dmrs',dmrs, 'nHop1',7*hop, 'ulsch',A > 0, 'nLayers',NL, 'Qm',Qm, 'alpha',1, 'R',R, ...
    'nlqm',NL*Qm);
if p.ulsch
    a = randi([0 1], A, 1);  bgn = selectBaseGraph38212(A, R);  [cr, s] = segment38212(a, bgn);
    p.sumKr = s.C*s.K;
end
u = arrayfun(@(n) randi([0 1], n, 1), o, 'UniformOutput', false);
beta = struct('ack',betaOffset38213('ack',[9 7 5],n1), 'csi1',betaOffset38213('csi',[9 6],n2), 'csi2',betaOffset38213('csi',[9 0],n3));
sq = uciPuschSequences38212(struct('ack0',u{1}, 'csi1',u{2}, 'csi2',u{3}), p, beta);
L = uciPuschLengths38212(p, sq.o, sq.beta);  E = [L.E.ack L.E.csi1 L.E.csi2];
p.oAck = sq.oAck;  p.cg = sq.cg;  p.gAckRvd = L.gAckRvd;
C2 = L.C.csi2;  E2 = E(3);
[T, order] = ulschMuxConfig38212(p, E);

% Transmitter
in = {zeros(0,1), encode(t,u{1},E(1),Qm), encode(t,u{2},E(2),Qm), encode(t,u{3},E(3),Qm)};
if p.ulsch
    G = p.nlqm*sum(p.mUlsch) - sum(E) + E(1)*(n1 <= 2);     % 1 or 2 HARQ-ACK bits overwrite data
    seg = {uint8(s.C), uint16(s.K), uint16(s.Kp), s.tb24};
    Y = runBlocks(@cb_segment_hdl_mex, seg, {a}, 5);
    cb = reshape(Y(Y(:,4)==1,3), s.K, s.C);
    t.assertEqual(cb, max(cr,0));
    Er = ldpcRateMatchLengths(G, NL, Qm, true(s.C,1));  ports = cell(1,s.C);
    for r = 1:s.C
        d = runCore(@ldpc_encoder_hdl_mex, {bgn==2, uint16(s.Zc)}, cb(:,r));
        rm = ldpcRateMatchConfig(bgn, s.Zc, s.K-s.Kp, 0, Qm, Er(r), Inf);  ports{r} = rm.ports;
        f = runRateMatch(@ldpc_ratematch_hdl_mex, ports(r), {d}, false, 0.9);
        in{1} = [in{1}; f{1}];
    end
end
x = runMux(p.nlqm, p.ulsch, T, [in(1), regroup(in(2:4), order, p.nlqm, false)]);
t.assertEqual(x, model(p, in));

% Channel and receiver. The receiver knows where placeholders are from the configuration alone
zero = [{zeros(size(in{1}))}, arrayfun(@(k) symbols(uciEncode38212(zeros(o(k),1), E(k), Qm)), 1:3, 'UniformOutput', false)];
y = channel(x, model(p, zero), sigma);
q = runDemux(p.nlqm, p.ulsch, T, y);
q(2:4) = regroup(q(2:4), order, p.nlqm, true);
err = zeros(0,1);  ok = true(1,4);
for k = 1:3
    [b, e] = decode(q{k+1}, o(k), Qm);  ok(k+1) = isequal(b, u{k});  err = [err; e]; %#ok<AGROW>
end
if ~p.ulsch, return, end
f = mat2cell(q{1}, Er, 1);  dec = zeros(s.K, s.C);
for r = 1:s.C
    l = runRateMatch(@ldpc_raterecover_hdl_mex, {[{false}, ports{r}]}, f(r), fi(0,1,6,0), 0.9);
    dec(:,r) = runCore(@ldpc_decoder_hdl_mex, {bgn==2, uint16(s.Zc), uint8(15)}, l{1});
end
Y = runBlocks(@cb_desegment_hdl_mex, seg, {dec(:)}, 9);
ok(1) = isequal(Y(Y(:,4)==1,3), a);  err = [err; Y(Y(:,6)==1,7); Y(Y(:,8)==1,9)];
end
function g = model(p, in)
in = cellfun(@(x) x.*(x < 2) + (1-x).*(x > 1), in, 'UniformOutput', false);
g = symbols(ulschMultiplex38212(p, in{:}));
end
function x = symbols(x)
x(x < 0) = 1 - x(x < 0);                               % placeholders x -1 -> 2, y -2 -> 3
end
function s = regroup(s, order, q, back)
% The order in which the core reads or delivers the groups of nlqm bits, see ulschMuxConfig38212
for k = 1:3
    g = reshape(s{k}, q, []);
    if back, g(:,order{k}) = g; else, g = g(:,order{k}); end
    s{k} = g(:);
end
end
function y = channel(x, known, sigma)
% Scrambling with the placeholder rules of TS 38.211 clause 6.3.1.1, noise, 6-bit soft values, descrambling
c = goldSequence38211(numel(x), randi(2^31-1));
b = mod(x + c, 2);  b(x == 2) = 1;  h = find(x == 3);  b(h) = b(h-1);
y = max(min(round(6*(1 - 2*b + sigma*randn(size(b)))), 31), -31);
h = find(known == 3);  c(h) = c(h-1);
y = y.*(1 - 2*c);
end
function g = encode(t, a, E, Qm)
% One UCI sequence through the transmit cores, checked against uciEncode38212
A = numel(a);  u = @uint16;
if A <= 11
    g = runPolarBlocks(@small_block_encoder_hdl_mex, {uint8(A), uint8(Qm), fi(E,0,21,0)}, {a == 1});
else
    [K, C] = size(segmentUci38212(a, E));  Er = floor(E/C);
    Y = runBlocks(@uci_segment_hdl_mex, {u(A), uint32(E)}, {a}, 6);
    c = reshape(Y(Y(:,4) == 1, 3), K, C) == 1;
    d = runPolarBlocks(@polar_encoder_hdl_mex, repmat({u(K),u(Er),true},C,1), num2cell(c, 1));
    d = cellfun(@(x) x == 1, d, 'UniformOutput', false);
    f = runPolarBlocks(@polar_ratematch_hdl_mex, repmat({u(K),u(Er),true,true},C,1), d);
    g = runPolarBlocks(@uci_concat_hdl_mex, {false,u(A),uint32(E)}, {fi(vertcat(f{:}),1,6,0)});
end
g = g{1};
t.assertEqual(g, symbols(uciEncode38212(a, E, Qm)));
end
function [a, err] = decode(q, A, Qm)
% One UCI sequence through the receive cores. err: CRC result of each code block, empty up to 11 bits
E = numel(q);  u = @uint16;  q = fi(q,1,6,0);  err = zeros(0,1);
if A <= 11
    a = runPolarBlocks(@small_block_decoder_hdl_mex, {uint8(A), uint8(Qm), fi(E,0,21,0)}, {q});  a = a{1};
    return
end
[K, C] = size(segmentUci38212(zeros(A,1), E));  Er = floor(E/C);
s = runPolarBlocks(@uci_concat_hdl_mex, {true,u(A),uint32(E)}, {q});
s = num2cell(fi(reshape(s{1}, Er, C),1,6,0), 1);
q = runPolarBlocks(@polar_raterecover_hdl_mex, repmat({u(K),u(Er),true,true},C,1), s);
b = zeros(K, C);
for r = 1:C, b(:,r) = polarDecoder(q{r}, K, Er, double(A > 19)); end
Y = runBlocks(@uci_desegment_hdl_mex, {u(A), uint32(E)}, {b(:)}, 7);
a = Y(Y(:,4) == 1, 3);  err = Y(Y(:,6) == 1, 7);
end
function b = polarDecoder(q, K, E, sel)
[n, kind, pos] = polarDecodeConfig38212(K, E, 10);  i = 0;  s = true;  b = zeros(0,1);  last = false;
while ~last
    v = i < 2^n;  j = min(i+1, 2^n);
    [idle, rdy, x, xv, last] = polar_decoder_hdl_mex(s, uint8(n), uint16(K), fi(sel,0,2,0), uint16(0), ...
        fi(q(j),1,6,0), fi(kind(j),0,2,0), fi(pos(j),0,10,0), v);
    s = s && ~idle;  i = i + (v && rdy);
    if xv, b(end+1,1) = x; end %#ok<AGROW>
end
end
function out = runMux(q, ue, T, in)
% All rows back to back, random gaps on all streams
T = num2cell(uint16(T(T(:,1) > 0, :)));  L = size(T,1);  l = 1;  done = 0;  i = zeros(1,4);  out = zeros(0,1);
len = cellfun(@numel, in);  in = cellfun(@(x) [x(:); 0], in, 'UniformOutput', false);  tab = num2cell(fi(0:3,0,2,0));
for n = 1:3*sum(len)+1e4
    v = i < len & rand(1,4) < 0.9;  x = arrayfun(@(k) in{k}(i(k)+1), 1:4);
    [idle, r0, r1, r2, r3, o, ov, last] = ulsch_mux_hdl_mex(l <= L, uint8(q), ue, T{min(l,L),:}, x(1) == 1, v(1), ...
        tab{x(2)+1}, v(2), tab{x(3)+1}, v(3), tab{x(4)+1}, v(4));
    l = l + (l <= L && idle);  i = i + (v & [r0 r1 r2 r3]);  done = done + last;
    if ov, out(end+1,1) = double(o); end %#ok<AGROW>
    if done == L, break, end
end
assert(done == L && isequal(i, len), 'ulschMux:hang', 'core did not finish or left bits over');
end
function y = runDemux(q, ue, T, r)
% y: soft values of UL-SCH, HARQ-ACK, CSI part 1, CSI part 2
T = num2cell(uint16(T(T(:,1) > 0, :)));  L = size(T,1);  l = 1;  i = 0;  done = 0;  nmax = 3*numel(r) + 1e4;
Y = zeros(nmax, 6);  r = fi([r; 0],1,6,0);  N = numel(r) - 1;
for n = 1:nmax
    v = i < N && rand < 0.9;
    [idle, rdy, s, u, c1, c2, k, kv, last] = ulsch_demux_hdl_mex(l <= L, uint8(q), ue, T{min(l,L),:}, r(i+1), v);
    Y(n,:) = [double(s) double(k) u kv c1 c2];
    l = l + (l <= L && idle);  i = i + (v && rdy);  done = done + last;
    if done == L, break, end
end
assert(done == L && i == N, 'ulschDemux:hang', 'core did not finish');
y = {Y(Y(:,3) == 1, 1), Y(Y(:,4) == 1, 2), Y(Y(:,5) == 1, 1), Y(Y(:,6) == 1, 1)};
end
