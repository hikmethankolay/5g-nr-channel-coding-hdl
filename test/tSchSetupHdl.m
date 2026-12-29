function tests = tSchSetupHdl
%tSchSetupHdl sch_setup_hdl against the models that compute the same values, its Verilog, and the LDPC data chain
%   in both directions with nothing but the outputs of the core on the configuration ports
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(21,'twister');
end
function testEveryLiftingSize(t)
% One code block at and just above the capacity of every lifting size and at the limits of clauses 5.2.2, 6.2.2
C = zeros(0,11);
for Z = ldpcLiftingSizes()
    for Kb = [6 8 9 10 22]
        for A = Kb*Z - [24 16] + (0:1).'
            C = [C; A(:), repmat([500 100 1 2 0 0 0 0 0 0], numel(A), 1)]; %#ok<AGROW>
        end
    end
end
for A = [1 2 176 177 292 293 544 545 624 625 3816 3817 3824 3825 3832 8424 8425 16800]
    for R = [512 513 1372 1373], C(end+1,:) = [A R 100 1 2 0 0 0 0 0 0]; end %#ok<AGROW>
end
C = C(C(:,1) >= 1, :);
Z = check(t, C, 1);
all_ = ldpcLiftingSizes();
t.verifyEqual(unique(Z(Z(:,1)==1,2)).', all_(2:end));    % Zc = 2 would need less than one payload bit
end
function testRandom(t)
check(t, randomCases(4000), 0.7);
end
function testRejected(t)
%    A    R   G    nl qm rv lbrm N ti use k0
C = [0    500 100  1 2 0 0 0 0 0 0;    100  0    100 1 2 0 0 0 0 0 0;  100 2049 100 1 2 0 0 0 0 0 0
     100  500 0    1 2 0 0 0 0 0 0;    100  500  101 1 2 0 0 0 0 0 0;  100 500 100 0 2 0 0 0 0 0 0
     100  500 100  5 2 0 0 0 0 0 0;    100  500  100 1 3 0 0 0 0 0 0;  100 500 100 1 12 0 0 0 0 0 0
     100  500 100  1 2 0 0 3 1 0 0;    100  500  100 1 2 0 0 2 4 0 0;  100 500 100 1 2 0 0 4 7 0 0
     9001 1500 9e4 1 2 0 0 0 0 0 0;    1e6+24 100 1e6 1 2 0 0 0 0 0 0; 100 500 100 1 2 0 0 0 0 1 1000
     16824-24 1500 2 1 2 0 0 0 0 0 0;  4*3816-24 400 2e4 1 2 0 2 0 0 0 0];
res = runSetup(@sch_setup_hdl_mex, ports(C), 25, 1);
t.verifyEqual(res(:,3), ones(size(C,1),1));
for i = 1:size(C,1), t.verifyTrue(expected(C(i,:)).err); end
end
function testRtl(t)
clear sch_setup_hdl_mex
C = randomCases(150);
[res, ~, ~, X, Y] = runSetup(@sch_setup_hdl_mex, ports(C), 25, 0.7);
t.verifyGreaterThan(nnz(res(:,3) == 0), 80);
rtlCheck('sch_setup_hdl', {'start',1;'a',21;'r2048',16;'g',21;'nl',8;'qm',8;'rv',2;'tbs_lbrm',21;'cbg_n',8;'cbgti',8; ...
    'use_k0',1;'k0',16;'next',1}, {'idle',1;'done',1;'err',1;'bg2',1;'zc',16;'k',16;'kp',16;'c',8;'tb24',1;'k1',8;'k2',8; ...
    'm1',8;'cbg_ti',8;'c_sched',8;'out_valid',1;'out_last',1;'row_block',8;'row_n',16;'row_fs',16;'row_fe',16; ...
    'row_nn',16;'row_first',16;'row_step',16;'row_qm',8;'row_e',32}, X, Y);
end
function testChain(t)
% One small block, three blocks of base graph 1, and five blocks in four groups with limited buffer, three of them sent
%    A         R    G     nl qm rv lbrm   N ti use k0
C = [100       600  400   1  2  0  0      0 0  0  0
     3*8424-24 1400 45018 1  6  0  0      0 0  0  0
     5*3816-24 500  39996 2  2  0  32000  4 10 0  0];
want = {1, 1:3, [1 2 4]};
for i = 1:3
    A = C(i,1);  a = randi([0 1], A, 1);
    P = ports(C(i,:));  [res, rows] = runSetup(@sch_setup_hdl_mex, P, 25, 1);
    o = cell(1,25);  [o{:}] = sch_setup_hdl_mex(false, P{:}, false);    % outputs hold, with their port types
    [bg2, zc, k, ~, c] = o{4:8};  seg = [o(8), o(6:7), o(9)];  cbg = o(10:13);
    t.assertEqual(res(3), 0);  R = rows{1};  t.assertEqual(R(:,3).' + 1, want{i});

    % Transmitter, the reference is the model chain with the same numbers of clause 5.4.2.1
    Y = runBlocks(@cb_segment_hdl_mex, seg, {a}, 5);
    in = Y(Y(:,4) == 1, [3 5]);  t.verifyEqual(size(in,1), double(c)*double(k));
    clear cbg_select_hdl_mex
    Y = runBlocks(@cbg_select_hdl_mex, [o(8), cbg], {in}, 5);
    cb = reshape(Y(Y(:,4) == 1, 3), double(k), []);
    [bgn, s, sched, E] = model(C(i,:));  Nref = Inf;
    if C(i,7) > 0, Nref = floor(3*C(i,7)/(2*s.C)); end
    cr = segment38212(a, bgn);  sel = find(sched);  dec = zeros(size(cb));
    t.assertEqual(size(cb,2), numel(sel));
    G = 0;
    for b = 1:numel(sel)
        d = runCore(@ldpc_encoder_hdl_mex, {bg2, zc}, cb(:,b));
        p = [num2cell(uint16(R(b,4:9))), {uint8(R(b,10)), uint32(R(b,11))}];
        f = runRateMatch(@ldpc_ratematch_hdl_mex, {p}, {d}, false, 0.95);
        ref = rateMatchLdpc38212(encode38212(cr(:,sel(b)), bgn), bgn, C(i,6), C(i,5), E(sel(b)), Nref);
        t.verifyEqual(f{1}, double(ref));
        y = max(min(round(4*(1 - 2*f{1} + 0.3*randn(size(f{1})))), 31), -31);  G = G + numel(y);
        q = runRateMatch(@ldpc_raterecover_hdl_mex, {[{false}, p]}, {y}, fi(0,1,6,0), 0.95);
        dec(:,b) = runCore(@ldpc_decoder_hdl_mex, {bg2, zc, uint8(20)}, q{1});
    end
    t.verifyEqual(G, C(i,3));

    % Receiver. The blocks that were not sent come from the memory
    old = max(cr(:, ~sched), 0);
    m = merge([o(8), o(6), cbg], dec(:), old(:), double(c)*double(k));
    Y = runBlocks(@cb_desegment_hdl_mex, seg, {m}, 9);
    t.verifyEqual(Y(Y(:,4) == 1, 3), a);  t.verifyEqual(Y(Y(:,8) == 1, 9), 0);
end
end
function m = merge(cfg, new, old, n)
clear cbg_merge_hdl_mex
m = zeros(0,1);  i = 1;  j = 1;  run = false;
while numel(m) < n
    [id, rn, ro, x, v] = cbg_merge_hdl_mex(~run, cfg{:}, new(min(i,end)) == 1, run && i <= numel(new), ...
        ~isempty(old) && old(min(j,max(end,1))) == 1, run && j <= numel(old));
    i = i + (run && rn && i <= numel(new));  j = j + (run && ro && j <= numel(old));
    if v, m(end+1,1) = x; end %#ok<AGROW>
    assert(~id || ~run || numel(m) >= n - 1, 'cbg_merge_hdl stopped early');
    run = true;
end
end
function C = randomCases(n)
C = zeros(n, 11);
G = 1277992;
for i = 1:n
    R = randi(1900);  nl = randi(4);  qms = [1 2 4 6 8 10];  qm = qms(randi(6));
    if rand < 0.4
        A = randi(3824);
    else                                                 % a size that can be split into C blocks
        cap = 8424;  if R <= 512, cap = 3816; end
        c = randi(1 + randi(min(254, floor(G/cap))));
        q = randi([floor((c-1)/c*cap) + 1, cap]);  q = q - mod(q, 8)*(rand < 0.9);
        A = max(c*q - 24, 1);
        if A <= 3824, A = A + 3824; end
    end
    N = 2*randi([0 4]);  ti = 0;  if N > 0, ti = randi([1 2^N-1]); end
    g = nl*qm*ceil(A/(R/2048)*(0.3 + rand)/(nl*qm));  g = min(g, floor((2^21-1)/(nl*qm))*nl*qm);
    lbrm = 0;  if rand < 0.5, lbrm = min(ceil(A*(0.02 + 1.5*rand)), 2^21-1); end
    use = rand < 0.15;
    C(i,:) = [A R g nl qm randi([0 3]) lbrm N ti use use*floor(26000*rand^3)];
end
C(1,:) = [1277992 1896 2e6-mod(2e6,40) 4 10 3 1605768 8 255 0 0];
end
function p = ports(C)
p = cell(size(C));  ty = {@u21, @uint16, @u21, @uint8, @uint8, @(x) fi(x,0,2,0), @u21, @uint8, @uint8, @logical, @uint16};
for k = 1:numel(p), [~, j] = ind2sub(size(C), k);  p{k} = ty{j}(C(k)); end
end
function y = u21(x), y = fi(x,0,21,0); end
function [bgn, s, sched, E, cp] = model(C)
bgn = selectBaseGraph38212(C(1), C(2)/2048);
s = segmentConfig38212(C(1), bgn);
if C(8) > 0, [sched, cp] = cbgConfig38212(s.C, C(8), C(9)); else, sched = true(s.C,1);  cp = {s.C, s.C, s.C, 0, 128}; end
E = ldpcRateMatchLengths(C(3), C(4), C(5), sched);
end
function x = expected(C)
% Ranges that the models do not check are checked here
x.err = true;  x.res = [];  x.rows = [];
if C(1) < 1 || C(2) < 1 || C(2) > 2048 || C(3) < 1 || C(4) < 1 || C(4) > 4, return, end
try
    [bgn, s, sched, E, cp] = model(C);
    if s.C > 255 || ~any(sched), return, end
    Nref = Inf;  if C(7) > 0, Nref = floor(3*C(7)/(2*s.C)); end
    if Nref == 0, return, end
    k0 = {};  if C(10), k0 = {C(11)}; end
    for r = find(sched).'
        c = ldpcRateMatchConfig(bgn, s.Zc, s.K - s.Kp, C(6), C(5), E(r), Nref, k0{:});
        if c.k0 >= c.Ncb, return, end
        x.rows(end+1,:) = [1, 0, r-1, cellfun(@double, c.ports)];
    end
catch e
    assert(any(strcmp(e.identifier, {'segment:size','ldpc:G','ldpc:E','ldpc:Qm','cbg:N'})), e.message);
    return
end
x.rows(end,2) = 1;  x.err = false;
x.res = [bgn==2, s.Zc, s.K, s.Kp, s.C, s.tb24, cellfun(@double, cp(2:5)), nnz(sched)];
end
function z = check(t, C, pNext)
clear sch_setup_hdl_mex
[res, rows, cyc] = runSetup(@sch_setup_hdl_mex, ports(C), 25, pNext);
z = zeros(0,2);  bad = 0;
for i = 1:size(C,1)
    x = expected(C(i,:));
    ok = res(i,3) == x.err;
    if ok && ~x.err
        ok = isequal(res(i,4:14), x.res) && isequal(rows{i}, x.rows);
        z(end+1,:) = res(i,4:5); %#ok<AGROW>
    end
    if ok && x.err, ok = isempty(rows{i}); end
    if ~ok, bad = bad + 1;  fprintf('wrong: %s\n', mat2str(C(i,:))); end
end
t.verifyEqual(bad, 0);
fprintf('sch_setup_hdl: %d configurations, %d valid, cycles %d to %d\n', size(C,1), size(z,1), ...
    min(cyc(res(:,3)==0)), max(cyc(res(:,3)==0)));
end
