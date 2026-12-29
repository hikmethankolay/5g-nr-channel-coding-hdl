function tests = tSci2SetupHdl
%tSci2SetupHdl sci2_setup_hdl against sci2CodedSymbols38212, its Verilog, and slsch_mux/demux_hdl driven by its outputs
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(22,'twister');
end
function testEveryResourceMap(t)
% Every l_d, DM-RS count, PSCCH length and PT-RS density, with a length that ends early and three that end late
C = zeros(0,20);
for ld = 6:13, for nd = 2:4, for T = 2:3, for L = [0 1 2 4], for K = [2 4], for far = [0 1 1 1] %#ok<ALIGN>
    b = randi([10 14]);
    C(end+1,:) = [35, 18 + 142*far, 1400 - 1200*far, 100 - far*randi([10 50]), b, 12, 0, 0, 0, ld, nd, T, randi([b-3 b]), ...
        0, L, K, randi([0 65535]), rand < 0.5, 4, 0]; %#ok<AGROW>
end, end, end, end, end, end
check(t, C);
end
function testRandom(t)
check(t, randomCases(5000));
end
function testRejected(t)
g = [35 18 800 100 50 12 0 0 0 0 2 3 10 0 0 0 0 0 2 0];                   % good, then one wrong value each
w = [1 0; 2 0; 3 0; 3 2049; 4 0; 4 101; 5 0; 5 276; 6 4; 6 13; 7 3; 7 5; 9 12; 10 5; 10 14; 11 1; 11 5; 12 1; 12 4; ...
     13 51; 14 41; 15 3; 19 0; 19 10];
C = repmat(g, size(w,1)+4, 1);
for i = 1:size(w,1), C(i,w(i,1)) = w(i,2); end
C(end-3,[15 16]) = [1 3];  C(end-2,[3 2]) = [60 160];                     % PT-RS every 3 blocks; G > 4096
C(end-1,[5 13]) = 5;  C(end-1,[6 9]) = [5 3];                             % PSCCH covers everything
P = ports(C);  P(:,20) = {fi(12*12*50*2,0,21,0)};
P{end,20} = fi(12*12*50*2 - 1,0,21,0);                                    % not a multiple of Q_m
[res, ~, ~] = runSetup(@sci2_setup_hdl_mex, P, 6, []);
t.verifyEqual(res(:,3), ones(size(C,1),1));
[res, ~, ~] = runSetup(@sci2_setup_hdl_mex, [P(1,1:end); ports(g)], 6, []);
t.verifyEqual(res(:,3), [1; 0]);
end
function testRtl(t)
clear sci2_setup_hdl_mex
[res, ~, ~, X, Y] = runSetup(@sci2_setup_hdl_mex, ports(randomCases(300)), 6, []);
t.verifyGreaterThan(nnz(res(:,3) == 0), 150);
rtlCheck('sci2_setup_hdl', {'start',1;'o_sci2',8;'beta8',8;'r2048',16;'alpha100',8;'n_prb',16;'n_sh',8;'psfch_period',8; ...
    'psfch_ind',1;'n_prs',8;'ld',8;'n_dmrs',8;'t_pscch',8;'n_pscch',16;'pscch_first',16;'ptrs_l',8;'ptrs_k',8;'n_id',16; ...
    'two_layers',1;'qm',8;'g_pssch',21}, {'idle',1;'done',1;'err',1;'q_sci2',16;'g_sci2',16;'g_slsch',21}, X, Y);
end
function testChain(t)
% The outputs of the core drive slsch_mux_hdl and slsch_demux_hdl
for two = 0:1
    C = [35 18 800 100 20 12 0 0 0 13 2 3 10 0 2 2 1234 two 4 0];
    P = ports(C);  [~, map] = psschResourceMap38211(params(C));
    P{20} = fi((1+two)*4*nnz(map(:) == 0), 0, 21, 0);
    res = runSetup(@sci2_setup_hdl_mex, P, 6, []);  t.assertEqual(res(3), 0);
    [~, ~, ~, q, g2, gd] = sci2_setup_hdl_mex(false, P{:});                % outputs hold
    gd = fi(double(gd), 0, 21, 0);
    [Q, G] = sci2CodedSymbols38212(params(C));  t.verifyEqual(double([q g2]), [Q G]);
    s = randi([0 1], double(g2), 1);  u = randi([0 1], double(gd), 1);
    clear slsch_mux_hdl_mex
    x = [];  i = 1;  j = 1;  run = false;  last = false;
    while ~last
        [id, rs, ru, o, v, last] = slsch_mux_hdl_mex(~run, two == 1, uint8(2), g2, gd, s(min(i,end)) == 1, i <= numel(s), ...
            u(min(j,end)) == 1, j <= numel(u));
        run = run || id;  i = i + (rs && i <= numel(s));  j = j + (ru && j <= numel(u));
        if v, x(end+1,1) = double(o); end %#ok<AGROW>
    end
    m = slschMultiplex38212(u, s, 1+two, 2);  m(m < 0) = 2;  t.verifyEqual(x, m);
    t.verifyEqual(numel(x), (1+two)*(2*Q + 4*(nnz(map(:) == 0) - Q)));      % fills PSSCH exactly
    h = find(x == 2);  x(h) = x(h-2);
    Y = runSoft(@slsch_demux_hdl_mex, {two == 1, uint8(2), g2, gd}, {10*(1-2*x)}, 7, [4 6], 0.9);
    t.verifyEqual(double(Y(Y(:,4) == 1, 3) < 0), s);  t.verifyEqual(double(Y(Y(:,6) == 1, 3) < 0), u);
end
end
function C = randomCases(n)
C = zeros(n,20);  beta = [9 10 11 13 14 16 18 20 23 25 28 32 40 50 64 80 101 127 160];
al = [50 65 80 100];  per = [0 1 2 4];  Rs = [240 314 386 502 616 758 898 1028 1204 1356 1365 1552 1833 1896];
for i = 1:n
    np = randi([10 275]);  if rand < 0.5, np = randi([10 40]); end
    nc = min([10 12 15 20 25], np);  nc = nc(randi(5));
    L = [0 0 1 2 4];  r = Rs(randi(end));  if rand < 0.2, r = randi(2048); end
    C(i,:) = [randi([20 140]), beta(randi(end)), r, al(randi(end)), np, randi([5 12]), per(randi(4)), randi([0 1]), ...
        randi([0 4])*(rand < 0.3), randi([6 13])*(rand < 0.4), randi([2 4]), randi([2 3]), nc, ...
        randi([0 np-nc])*(rand < 0.3), L(randi(5)), 2*randi(2), randi([0 65535]), randi([0 1]), 2*randi(4), 0];
    if rand < 0.5, C(i,11) = 2; end
end
end
function p = ports(C)
ty = {@uint8,@uint8,@uint16,@uint8,@uint16,@uint8,@uint8,@logical,@uint8,@uint8,@uint8,@uint8,@uint16,@uint16, ...
    @uint8,@uint8,@uint16,@logical,@uint8,@(x) fi(x,0,21,0)};
C(C(:,20) == 0, 20) = (1 + C(C(:,20) == 0,18)) .* C(C(:,20) == 0,19) * 6000;
p = cell(size(C));
for k = 1:numel(p), [~, j] = ind2sub(size(C), k);  p{k} = ty{j}(C(k)); end
end
function p = params(C)
p = struct('oSci2',C(1), 'betaOffset',C(2)/8, 'Qm',2, 'R1024',C(3)/2, 'sl_Scaling',C(4)/100, 'nPrb',C(5), 'nSh',C(6), ...
    'sl_PSFCH_Period',C(7), 'psfchOverheadIndication',C(8), 'nSlPrs',C(9), 'nDmrs',C(11), 'sl_TimeResourcePSCCH',C(12), ...
    'sl_FreqResourcePSCCH',C(13));
if C(10) > 0, p.lD = C(10); end
if C(14) > 0, p.pscchPrb = C(14) + (0:C(13)-1); end
if C(15) > 0, p.ptrs = struct('L',C(15), 'K',C(16), 'nId',C(17), 'nLayers',1+C(18)); end
end
function check(t, C)
clear sci2_setup_hdl_mex
P = ports(C);
[res, ~, cyc] = runSetup(@sci2_setup_hdl_mex, P, 6, []);
bad = 0;  good = res(:,3) == 0;
for i = 1:size(C,1)
    try
        [Q, G] = sci2CodedSymbols38212(params(C(i,:)));
        g = double(P{i,20}) - (1+C(i,18))*C(i,19)*Q;
        e = g < 1;
    catch err
        assert(any(strcmp(err.identifier, {'sci2:length','sci2:space','pssch:dmrs','MATLAB:badsubscript'})), err.message);
        e = true;
    end
    if res(i,3) ~= e || (~e && ~isequal(res(i,4:6), [Q G g])), bad = bad + 1;  fprintf('wrong: %s\n', mat2str(C(i,:))); end
end
t.verifyEqual(bad, 0);
fprintf('sci2_setup_hdl: %d configurations, %d valid, cycles %d to %d, median %d\n', size(C,1), nnz(good), ...
    min(cyc(good)), max(cyc(good)), median(cyc(good)));
end
