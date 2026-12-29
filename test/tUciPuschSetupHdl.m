function tests = tUciPuschSetupHdl
%tUciPuschSetupHdl uci_pusch_setup_hdl against uciPuschLengths38212, ulsch_mux_setup_hdl against ulschMuxConfig38212,
%   their Verilog, and both in a row driving ulsch_mux_hdl and ulsch_demux_hdl
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(21,'twister');
end
function testLengths(t)
clear uci_pusch_setup_hdl_mex
n = 0;  bad = 0;  both = 0;  cyc = zeros(1,5000);
for k = 1:5000
    [p, o, b] = randomCase();
    [y, cyc(k)] = lengths(p, o, b);
    [w, cause] = modelLengths(p, o, b);
    t.assertEqual(y.cause, cause, msg(p, o, b));
    if cause, bad = bad + 1; else, t.assertEqual(y.v, w, msg(p, o, b));  n = n + 1; end
    if ~cause && p.nHop1 && o.ack <= 2 && ~o.cg && o.csi1       % reserved sets of both hops in one symbol, both partial
        s = ulschPlace38212(ports2(setfield(p,'gAckRvd',y.v(19)), o), [0 0 0]); %#ok<SFLD>
        both = both + any(s.multi & s.nRvd < p.mUlsch);
    end
end
fprintf('uci_pusch_setup_hdl: %d configurations equal to the model, %d with overlapping reserved sets, %d rejected, start to done %d..%d cycles, mean %.0f\n', ...
    n, both, bad, min(cyc), max(cyc), mean(cyc));
t.verifyGreaterThan(n, 4000);  t.verifyGreaterThan(both, 0);
end
function testLengthsEveryBetaAndSize(t)
% Every table value of beta and alpha, all payload sizes around the limits, every modulation order
clear uci_pusch_setup_hdl_mex
ack = arrayfun(@(i) betaOffset38213('cg', i), 0:20);  csi = arrayfun(@(i) betaOffset38213('csi', i, 1), 0:18);
sz = [0 1 2 3 11 12 19 20 359 360 1012 1013 1706];  al = [0.5 0.65 0.8 1];  qm = [1 2 4 6 8];  n = 0;
for ul = [true false]
    for i = 0:20
        for s = sz
            p = struct('mUlsch',12*randi(270)*[1 1 0 1 1 1 1 1 1 1 1 0 1 1], 'dmrs',ismember(1:14,[3 12]), 'nHop1',7*randi([0 1]), ...
                'ulsch',ul, 'nLayers',randi(4), 'Qm',qm(randi(5)), 'alpha',al(randi(4)), 'sumKr',randi(150)*8448, 'R',randi([60 1896])/2048);
            o = struct('ack',s, 'cg',0, 'csi1',sz(randi(13)), 'csi2',sz(randi(13)));
            b = struct('ack',ack(i+1), 'cg',0, 'csi1',csi(mod(i,19)+1), 'csi2',csi(mod(i+7,19)+1));
            y = lengths(p, o, b);  t.assertEqual(y.v, modelLengths(p, o, b), msg(p, o, b));  n = n + 1;
        end
    end
end
fprintf('uci_pusch_setup_hdl: %d configurations over all beta offsets equal to the model\n', n);
end
function testLengthsRounding(t)
% The exact quotient is 5426.0000025 here, the clause rounds it up. A tolerance of 1e-9 in the model was too large
clear uci_pusch_setup_hdl_mex
p = struct('mUlsch',[0 2733*ones(1,7) 2730], 'dmrs',(1:9)==1, 'nHop1',0, 'ulsch',true, 'nLayers',4, 'Qm',2, 'alpha',1, 'sumKr',11*4576, 'R',0.5);
o = struct('ack',776, 'cg',0, 'csi1',0, 'csi2',0);  b = struct('ack',15.875, 'cg',0, 'csi1',0, 'csi2',0);
t.assertEqual([787*635*21861 - 5426*40*p.sumKr, sum(p.mUlsch)], [5 21861]);
y = lengths(p, o, b);  t.verifyEqual([y.v(2) getfield(uciPuschLengths38212(p,o,b),'Q','ack')], [5427 5427]); %#ok<GFLD>
end
function testLengthsBadParameters(t)
clear uci_pusch_setup_hdl_mex
p = struct('mUlsch',120*ones(1,14), 'dmrs',(1:14)==3, 'nHop1',0, 'ulsch',true, 'nLayers',1, 'Qm',2, 'alpha',1, 'sumKr',1000, 'R',0.5);
o = struct('ack',4, 'cg',0, 'csi1',10, 'csi2',0);  b = struct('ack',2, 'cg',2, 'csi1',2, 'csi2',2);
S = {'nHop1',14,1; 'nLayers',0,1; 'nLayers',5,1; 'Qm',3,1; 'alpha',0,1; 'alpha',1.05,1; 'sumKr',0,1; 'numberOfSlotsTBoMS',3,1; ...
    'dmrs',false(1,14),2; 'nHop1',7,2; 'mUlsch',120*ones(1,14),0};
for s = S.'
    q = p;  q.(s{1}) = s{2};  y = lengths(q, o, b);  t.verifyEqual(y.cause, s{3}, s{1});
end
q = o;  q.ack = 1707;  y = lengths(p, q, b);  t.verifyEqual(y.cause, 1);
q = o;  q.ack = 1000;  q.cg = 707;  y = lengths(p, q, b);  t.verifyEqual(y.cause, 1);
q = p;  q.ulsch = false;  q.R = 0;  y = lengths(q, o, b);  t.verifyEqual(y.cause, 1);
q = p;  q.ulsch = false;  r = o;  r.cg = 5;  y = lengths(q, r, b);  t.verifyEqual(y.cause, 3);
end
function testRows(t)
clear ulsch_mux_setup_hdl_mex
n = 0;  c = zeros(1,6);  data = 0;  cyc = zeros(1,5000);
for k = 1:5000
    [p, o, b] = randomCase();
    p = ports2(p, o);  [L, cause] = modelLengths(p, o, b);
    if cause, continue, end
    q = [L(6) L(2)+L(3) L(4) L(5)];
    if rand < 0.1, q(randi(4)) = randi(4000); end         % lengths that do not belong to this PUSCH
    p.gAckRvd = q(1)*p.nlqm;
    [T, cause, cyc(k)] = rows(p, q);
    [W, want] = modelRows(p, q);
    m = [msg(p, o, b) mat2str(q)];
    if want(1) == 0 && cause == 4                        % the model accepts any lengths, but places other numbers of bits
        s = ulschPlace38212(p, q(2:4)*p.nlqm);  own = [s.own{:}];
        t.assertFalse(isequal([nnz(own==3) nnz(own==4)], q(3:4)), m);
    elseif want(1) == 0 && cause == 6 && floor(q(1)/2) > sum(p.mUlsch(~p.dmrs))    % more reserved than the PUSCH has
        t.assertEqual(q(2:3), [0 0], m);                  % the model accepts it because nothing is sent there
    else
        t.assertTrue(any(cause == want), m);
        if cause == 0, t.assertEqual(T, W, m);  n = n + 1;  data = data + all(q(2:4) == 0); end
    end
    if cause, c(cause) = c(cause) + 1; end
end
fprintf('ulsch_mux_setup_hdl: %d configurations equal to the model, %d of them without UCI, causes 1 to 6: %s, start to done %d..%d cycles\n', ...
    n, data, mat2str(c), min(cyc(cyc>0)), max(cyc));
t.verifyGreaterThan(n, 2500);  t.verifyGreaterThan(c([4 5 6]), 0);
end
function testRowsBadParameters(t)
clear ulsch_mux_setup_hdl_mex
p = struct('mUlsch',120*ones(1,14), 'dmrs',(1:14)==3, 'nHop1',0, 'ulsch',true, 'oAck',4, 'cg',false);  q = [0 20 10 0];
S = {'nHop1',14,1; 'mUlsch',zeros(1,14),5; 'dmrs',false(1,14),2; 'nHop1',7,2; 'mUlsch',120*ones(1,14),0};
for s = S.'
    r = p;  r.(s{1}) = s{2};  [~, cause] = rows(r, q);  t.verifyEqual(cause, s{3}, s{1});
end
r = p;  r.mUlsch = zeros(1,14);  [~, cause] = rows(r, [0 0 0 0]);  t.verifyEqual(cause, 1);
r = p;  r.dmrs = ismember(1:14,[3 10]);  r.nHop1 = 7;  r.ulsch = false;  r.cg = true;
[~, cause] = rows(r, q);  t.verifyEqual(cause, 3);
end
function testChain(t)
% Both setup cores in a row drive the multiplexer and the demultiplexer. Overrun is counted over all allocations
clear uci_pusch_setup_hdl_mex ulsch_mux_setup_hdl_mex ulsch_mux_hdl_mex ulsch_demux_hdl_mex
S = [0 0 0; 1 0 0; 2 0 0; 4 0 0; 0 5 0; 0 20 30; 1 9 0; 2 8 0; 1 9 5; 2 30 30; 12 20 0; 30 20 40; 14 400 1100];
n = zeros(2,2);  over = [0 0];  err = 0;
for k = 1:1200
    s = S(randi(size(S,1)),:);  data = rand < 0.6;
    if ~data && s(2) == 0, continue, end
    if ~data && s(3) == 0, s(1) = max(s(1), 2); end      % padded, clause 6.3.2.1.1
    [p, G, pusch] = ulschCase(s(1), s(2), s(3), data, 10);
    b = struct('ack',pusch.BetaOffsetACK, 'cg',0, 'csi1',pusch.BetaOffsetCSI1, 'csi2',pusch.BetaOffsetCSI2);
    p.R = round(p.R*2048)/2048;
    o = struct('ack',s(1), 'cg',0, 'csi1',s(2), 'csi2',s(3));
    y = lengths(p, o, b);  t.assertEqual(y.v, modelLengths(p, o, b));
    if data && ~p.nHop1, t.assertEqual(y.v(20), double(G(1))); end   % UL-SCH bits of nrULSCHInfo
    hop = 1 + (p.nHop1 > 0);  p = ports2(p, o);  p.gAckRvd = y.v(19);  q = y.v([6 2 4 5]);
    [~, cause] = rows(p, q);  over(hop) = over(hop) + (cause == 6);
    [~, want] = modelRows(p, q);  t.assertTrue(any(cause == want), msg(p, o, b));
    if cause, err = err + 1;  continue, end
    if n(1+data, hop) >= 25 || y.v(1)*sum(p.mUlsch) > 8000, continue, end      % the bit-serial cores are slow to simulate
    in = arrayfun(@(e) randi([0 1], e, 1), [y.v(20) y.v(7)+y.v(8) y.v(9) y.v(10)], 'UniformOutput', false);
    g = ulschMultiplex38212(p, in{:});
    [x, d] = muxDemux(p, y.v(1), q, in);
    t.assertEqual(x, g, msg(p, o, b));
    w = in;                                               % HARQ-ACK of 1 or 2 bits deletes what it overwrites
    if s(1) <= 2
        r = ulschPlace38212(p, q(2:4)*p.nlqm);  own = [r.own{:}];  ord = [r.ord{:}];  hit = [r.punct{:}] > 0;
        for i = [1 4]
            z = reshape(w{i}, p.nlqm, []);  z(:, ord(hit & own == i)) = -1;  w{i} = z(:);
        end
    end
    t.assertEqual(d, w, msg(p, o, b));
    n(1+data, hop) = n(1+data, hop) + 1;
end
fprintf('chain: PUSCH without / with UL-SCH (rows), without / with hopping (columns): %s, overrun %d, other errors %d\n', ...
    mat2str(n), sum(over), err - sum(over));
t.verifyGreaterThanOrEqual(n, 20);
end
function testRtl(t)
clear uci_pusch_setup_hdl_mex ulsch_mux_setup_hdl_mex
X1 = {};  Y1 = {};  X2 = {};  Y2 = {};
for k = 1:400
    [p, o, b] = randomCase();
    [y, ~, X1{end+1}, Y1{end+1}] = lengths(p, o, b); %#ok<AGROW>
    if y.cause, continue, end
    p = ports2(p, o);
    [~, ~, ~, X2{end+1}, Y2{end+1}] = rows(p, [y.v(6) y.v(2)+y.v(3) y.v(4:5)]); %#ok<AGROW>
end
q = @(s, w) [strcat(s, {'ack','cg','csi1','csi2'}).', repmat({w},4,1)];
rtlCheck('uci_pusch_setup_hdl', [{'start',1;'m_we',1;'m_addr',8;'m_data',12;'n_sym',8;'dmrs',16;'n_hop1',8;'ulsch',1;'layers',8;'qm',8; ...
    'alpha20',8;'sum_kr',24;'r2048',16;'n_slots',8;'m_nom',16}; q('o_',16); q('b_',16)], ...
    [{'idle',1;'done',1;'err',1;'cause',8;'nlqm',8}; q('q_',16); {'q_rvd',16}; q('e_',32); q('c_',8); q('er_',32); ...
    {'g_rvd',32;'g_ulsch',32;'csi2_fits',1}], vertcat(X1{:}), vertcat(Y1{:}));
d = [strcat({'rvd','ack','csi1','csi2'},'_d'); strcat({'rvd','ack','csi1','csi2'},'_m')];
rtlCheck('ulsch_mux_setup_hdl', {'start',1;'m_we',1;'m_addr',8;'m_data',12;'n_sym',8;'dmrs',16;'n_hop1',8;'ulsch',1;'o_ack',16;'cg',1; ...
    'q_rvd',16;'q_ack',16;'q_csi1',16;'q_csi2',16;'next',1}, ...
    [{'idle',1;'done',1;'err',1;'cause',8;'out_valid',1;'out_last',1;'m',16}; [d(:), repmat({16},8,1)]], vertcat(X2{:}), vertcat(Y2{:}));
t.verifyGreaterThan(numel(X2), 200);
end

function [p, o, b] = randomCase()
% Any allocation: DM-RS anywhere, different numbers of RE per symbol, all UCI types, all modes of clause 6.3.2.4
pick = @(v) v(randi(numel(v)));
N = randi(14);  if rand < 0.7, N = randi([8 14]); end
dm = false(1,N);  dm(randi(min(N,4))) = true;  hop = 0;
if N > 1 && rand < 0.5, hop = floor(N/2);  dm(hop + randi(min(N-hop,4))) = true; end
if rand < 0.3, dm(randi(N)) = true; end
if rand < 0.2, i = find(dm,1);  dm(min(i+1,N)) = true; end
if rand < 0.03, dm(find(dm,1,'last')) = false; end
nsc = 12*pick([1 2 3 5 10 25 50 106 200 275]);
m = nsc - (rand < 0.4)*(mod(0:N-1, pick([1 2 4])) == 0)*round(nsc/24);  m(dm) = pick([0 0 nsc/2]);
if rand < 0.1, m(randi(N)) = 0; end
p = struct('mUlsch',m, 'dmrs',dm, 'nHop1',hop, 'ulsch',rand < 0.6, 'nLayers',randi(4), 'Qm',pick([1 2 4 6 8]), ...
    'alpha',pick([0.5 0.65 0.8 1]), 'R',randi([60 1896])/2048);
rate = 0.03 + 0.9*rand;  K = max(40, min(8448, ceil(rate*sum(m)*p.nLayers*p.Qm)));
p.sumKr = K*max(1, floor(rate*sum(m)*p.nLayers*p.Qm/K));
if rand < 0.2, p.numberOfSlotsTBoMS = pick([1 2 4 8]); end
if p.ulsch && rand < 0.15, p.mUciNominal = randi(14)*nsc; end
sz = [0 0 1 2 3 11 12 19 20 40 359 360 400 1012 1013 1706];
o = struct('ack',pick(sz), 'cg',0, 'csi1',pick(sz), 'csi2',0);
if o.csi1 > 0, o.csi2 = pick(sz); end
if rand < 0.15 && (p.ulsch || rand < 0.1), o.cg = randi([1 60]);  o.ack = min(o.ack, 1013); end
ack = arrayfun(@(i) betaOffset38213('cg', i), 0:20);  csi = arrayfun(@(i) betaOffset38213('csi', i, 1), 0:18);
b = struct('ack',pick(ack), 'cg',pick(ack), 'csi1',pick(csi), 'csi2',pick(csi));
end
function s = msg(varargin)
s = jsonencode(varargin);
end
function p = ports2(p, o)
p.nlqm = p.nLayers*p.Qm;  p.oAck = o.ack;  p.cg = o.cg > 0;
end
function [v, cause] = modelLengths(p, o, b)
% Outputs of the core from nlqm to csi2_fits
v = [];  cause = 0;  h = [1 p.nHop1+1; p.nHop1 numel(p.dmrs)];
if ~p.nHop1, h = [1; numel(p.dmrs)]; end
if o.cg > 0 && ~p.ulsch, cause = 3;  return, end
for x = h, if ~any(p.dmrs(x(1):x(2))), cause = 2;  return, end, end
L = uciPuschLengths38212(p, o, b);  c = @(s) [s.ack s.cg s.csi1 s.csi2];  q = p.nLayers*p.Qm;
gul = p.ulsch*(q*sum(p.mUlsch) - sum(c(L.E)) + (o.ack <= 2 && o.cg == 0)*L.E.ack);
v = [q c(L.Q) L.gAckRvd/q c(L.E) c(L.C) c(L.Er) L.gAckRvd gul L.csi2Fits];
end
function [T, want] = modelRows(p, q)
% want: accepted values of cause
T = [];
try
    T = ulschMuxConfig38212(p, q(2:4)*p.nlqm);
catch e
    want = find(strcmp(e.identifier, {'', 'ulschMux:dmrs','ulschMux:cg','ulschMux:split','ulschMux:overflow'}));
    if want == 5, want = [5 6 4]; end                    % the core can find the overrun or the bad split first
    return
end
s = ulschPlace38212(p, q(2:4)*p.nlqm);  want = 6*any(s.multi);  T = T(T(:,1) > 0, :);
if isempty(T), want = 1; end
end
function [y, cyc, X, Y] = lengths(p, o, b)
% Writes the symbols, the last one together with start, and waits for done
N = numel(p.mUlsch);  f = @(s,n,d) getOr(s,n,d);
cfg = [N, sum(2.^(find(p.dmrs)-1)), p.nHop1, p.ulsch, p.nLayers, p.Qm, round(20*p.alpha), p.sumKr, round(2048*p.R), ...
    f(p,'numberOfSlotsTBoMS',1), sum(f(p,'mUciNominal',0)), o.ack, o.cg, o.csi1, o.csi2, round(40*[b.ack b.cg b.csi1 b.csi2])];
X = zeros(3000, 23);  Y = zeros(3000, 25);  u = @uint8;  w = num2cell(uint16(cfg(11:19)));  c = cell(1,25);
m = num2cell(fi(p.mUlsch,0,12,0));                        % types once, not in every cycle: much faster
cf = [{u(cfg(1)), uint16(cfg(2)), u(cfg(3)), cfg(4) ~= 0, u(cfg(5)), u(cfg(6)), u(cfg(7)), fi(cfg(8),0,24,0), uint16(cfg(9)), u(cfg(10))}, w];
for n = 1:3000
    k = min(n, N);
    X(n,:) = [n == N, n <= N, k-1, p.mUlsch(k), cfg];
    [c{:}] = uci_pusch_setup_hdl_mex(n == N, n <= N, u(k-1), m{k}, cf{:});
    Y(n,:) = cellfun(@double, c);
    if Y(n,2) == 1, break, end
end
assert(Y(n,2) == 1, 'setup:hang', 'core did not finish');
X = X(1:n,:);  Y = Y(1:n,:);  cyc = n - N;  y.cause = Y(n,4);  y.v = Y(n,5:25);
assert(Y(n,3) == (y.cause > 0) && Y(n,1) == 1);
end
function v = getOr(s, n, d)
v = d;  if isfield(s, n), v = s.(n); end
end
function [T, cause, cyc, X, Y] = rows(p, q)
N = numel(p.mUlsch);  X = zeros(3000,15);  Y = zeros(3000,15);  T = zeros(0,9);  cyc = 0;  cause = 0;  [f, cfg] = rowStepper(p, q);
for n = 1:3000
    k = min(n, N);
    X(n,:) = [n == N, n <= N, k-1, p.mUlsch(k), cfg, rand < 0.5];
    Y(n,:) = f(n, X(n,15) ~= 0);
    if Y(n,2), cyc = n - N;  cause = Y(n,4);  assert(Y(n,3) == (cause > 0) && Y(n,5) == (cause == 0)); end
    if Y(n,5) && X(n,15), T(end+1,:) = Y(n,7:15); end %#ok<AGROW>
    if cause > 0 || (Y(n,6) && X(n,15)), break, end
end
assert(cause > 0 || Y(n,6) == 1, 'setup:hang', 'core did not finish');
X = X(1:n,:);  Y = Y(1:n,:);
end
function [f, cfg] = rowStepper(p, q)
% f(n, next): cycle n of ulsch_mux_setup_hdl. Writes the symbols, the last one together with start
N = numel(p.mUlsch);  u = @uint8;  m = num2cell(fi(p.mUlsch,0,12,0));  w = num2cell(uint16(q));
cfg = [N, sum(2.^(find(p.dmrs)-1)), p.nHop1, p.ulsch, p.oAck, p.cg, q];
c = [{u(N), uint16(cfg(2)), u(p.nHop1), logical(p.ulsch), uint16(p.oAck), logical(p.cg)}, w];  f = @go;
    function y = go(n, next)
        k = min(n, N);  o = cell(1,15);
        [o{:}] = ulsch_mux_setup_hdl_mex(n == N, n <= N, u(k-1), m{k}, c{:}, next);
        y = cellfun(@double, o);
    end
end
function [out, d] = muxDemux(p, nlqm, q, in)
% The setup core runs in the same clock as the multiplexer, then once more with the demultiplexer.
% start = out_valid and not taken, next = taken: a register that is 1 in the cycle after the row was accepted
N = numel(p.mUlsch);  nl = uint8(nlqm);  sym = num2cell(fi(0:3,0,2,0));  M = nlqm*sum(p.mUlsch);
set = rowStepper(p, q);
len = cellfun(@numel, in);  in = cellfun(@(x) [x; 0], in, 'UniformOutput', false);
out = zeros(M,1);  no = 0;  i = zeros(1,4);  taken = false;  open = 0;  last = false;
for n = 1:8*M+3000
    y = set(n, taken);  go = y(5) == 1 && ~taken;  c = num2cell(uint16(y(7:15)));
    v = i < len & rand(1,4) < 0.9;  x = arrayfun(@(k) in{k}(i(k)+1), 1:4);
    [id, r0, r1, r2, r3, o, ov, e] = ulsch_mux_hdl_mex(go, nl, p.ulsch, c{:}, x(1) == 1, v(1), sym{x(2)+1}, v(2), ...
        sym{x(3)+1}, v(3), sym{x(4)+1}, v(4));
    i = i + (v & [r0 r1 r2 r3]);  taken = go && id;  open = open + taken - e;  last = last || (taken && y(6));
    if ov, no = no + 1;  out(no) = double(o); end
    if last && open == 0, break, end
end
assert(no == M && isequal(i, len), 'chain:mux', 'wrong number of bits');
set(N+1, taken);                                          % take the last row, the core is idle again
got = {zeros(M,1), zeros(M,1), zeros(M,1), zeros(M,1)};  ng = zeros(1,4);
s = 0;  taken = false;  open = 0;  last = false;  soft = fi(0,1,6,0);
for n = 1:3*M+3000
    y = set(n, taken);  go = y(5) == 1 && ~taken;  c = num2cell(uint16(y(7:15)));
    v = s < M;  soft(:) = 0;  if v, soft(:) = 10 - 20*out(s+1); end
    [id, rdy, os, u, c1, c2, as, av, e] = ulsch_demux_hdl_mex(go, nl, p.ulsch, c{:}, soft, v);
    s = s + (v && rdy);  taken = go && id;  open = open + taken - e;  last = last || (taken && y(6));
    if u, put(1, os); end
    if av, put(2, as); end
    if c1, put(3, os); end
    if c2, put(4, os); end
    if last && open == 0, break, end
end
set(N+1, taken);
d = arrayfun(@(a) got{a}(1:ng(a)), 1:4, 'UniformOutput', false);
    function put(a, z), ng(a) = ng(a) + 1;  z = double(z);  got{a}(ng(a)) = (z < 0) - (z == 0); end
end
