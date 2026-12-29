function tests = tPucchSetupHdl
%tPucchSetupHdl pucch_setup_hdl against uciPucchLengths38212 and pucchMuxConfig38212, its Verilog against the
%   MATLAB trace, and the core driving ulsch_mux_hdl and ulsch_demux_hdl against pucchMultiplex38212
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'));  rng(22,'twister');
end
function testEveryRow(t)
% Every row of Table 6.3.1.6-1 with all formats, modulations and spreading factors, A1 around the CRC limits
A = [1 2 11 12 19 20 1706 65535];  R = [1 8 15 25 35 45 60 80 100 255];  C = zeros(0,9);
for row = rows().'
    for f = 3:4
        for qm = 1:2
            for sf = [1 2 4]
                for a = A
                    C(end+1,:) = [f qm row(1) row(2) randi(32) sf 1 a R(randi(numel(R)))]; %#ok<AGROW>
                end
                C(end+1,:) = [f qm row(1) row(2) randi(32) sf 0 randi(1706) 0]; %#ok<AGROW>
            end
        end
    end
end
worst = run(t, C);
fprintf('every row: %d configurations, done after at most %d cycles\n', size(C,1), worst);
end
function testRandom(t)
C = randomCases(6000);
worst = run(t, C);
fprintf('random: %d configurations, done after at most %d cycles\n', size(C,1), worst);
end
function testInvalid(t)
ok = [3 2 14 2^3+2^10 4 1 1 31 25];                  % valid, then one wrong value each
bad = {1,[0 1 5 255]; 2,[0 3 4]; 3,[0 3 13 15 30 255]; 4,[0 1 2^3 2^13]; 5,[0 33 255]; 6,[0 3 5 8]; 8,0; 9,0};
clear pucch_setup_hdl_mex
C = [2 1 1 0 4 1 0 0 0; 2 2 0 0 4 1 0 0 0; 2 2 3 0 4 1 0 0 0; 2 2 14 1032 4 1 0 0 0];
for i = 1:size(bad,1)
    for v = bad{i,2}, c = ok;  c(bad{i,1}) = v;  C(end+1,:) = c; end %#ok<AGROW>
end
for c = C.'
    [y, r] = one(c);
    t.verifyEqual(y, [1 0 0 0], mat2str(c.'));  t.verifyEmpty(r);
    [y, r] = one(ok);                                  % the next configuration is not disturbed
    t.verifyEqual(y, [0 1152 168 984]);  t.verifySize(r, [12 10]);
end
end
function testRtl(~)
clear pucch_setup_hdl_mex
C = [randomCases(150); 3 1 5 9 8 1 1 9 30; 5 2 14 1032 4 1 1 31 25; 3 2 14 1032 32 1 1 65535 1];  X = cell(size(C,1),1);  Y = X;
for i = 1:size(C,1), [~, ~, ~, X{i}, Y{i}] = one(C(i,:)); end
u16 = @(names) [cellstr(names).', num2cell(16*ones(numel(names),1))];
rtlCheck('pucch_setup_hdl', {'start',1;'format',8;'qm',8;'n_symb',8;'dmrs',14;'n_prb',8;'sf',8;'two',1;'a1',16;'max_rate',8;'next',1}, ...
    [{'idle',1;'done',1;'err',1}; u16(["e_tot" "e1" "e2"]); {'out_valid',1;'out_last',1}; ...
    u16(["m" "rvd_d" "rvd_m" "ack_d" "ack_m" "csi1_d" "csi1_m" "csi2_d" "csi2_m"])], vertcat(X{:}), vertcat(Y{:}));
end
function testMuxDemux(t)
% The row outputs go directly to the ports of both target cores, the output of the first is the input of the second
clear pucch_setup_hdl_mex ulsch_mux_hdl_mex ulsch_demux_hdl_mex
C = randomCases(600);  C = C(C(:,1) ~= 2 & C(:,7) == 1, :);  z = fi(0,0,2,0);
for c = C.'
    p = toStruct(c);  A = [c(8) 1];
    E = uciPucchLengths38212(A, p);
    g1 = randi([0 1], E(1), 1);  g2 = randi([0 1], E(2), 1);  want = pucchMultiplex38212(g1, g2, p);
    y = one(c, false);
    t.assertEqual(y, [0 sum(E) E]);
    i1 = 0;  i2 = 0;  g = zeros(0,1);  r1 = g;  r2 = g;  k = 0;  os = z;  ov = false;  im = false;  id = false;  n = 0;
    while numel(r1) + numel(r2) < sum(E)
        n = n + 1;  assert(n < 1e5, 'mux does not finish');
        go = im && id;                                 % row valid and both cores idle
        w = cell(1,17);  [w{:}] = core(zeros(1,9), false, go);
        v = w{7} && go;  row = w(9:17);  k = k + v;
        s1 = fi(0,0,2,0);  if i1 < E(1), s1(:) = g1(i1+1); end
        s2 = fi(0,0,2,0);  if i2 < E(2), s2(:) = g2(i2+1); end
        [idd, dr, so, uv, v1, v2] = ulsch_demux_hdl_mex(v, uint8(c(2)), false, row{:}, fi(8 - 16*double(os),1,6,0), ov);
        t.assertTrue(~uv && (~ov || dr));
        [idm, ~, ~, r1y, r2y, os, ov] = ulsch_mux_hdl_mex(v, uint8(c(2)), false, row{:}, false, false, z, false, s1, i1 < E(1), s2, i2 < E(2));
        i1 = i1 + (r1y && i1 < E(1));  i2 = i2 + (r2y && i2 < E(2));
        im = idm && ~v;  id = idd && ~v;
        if ov, g(end+1,1) = double(os); end %#ok<AGROW>
        if v1, r1(end+1,1) = double(so) < 0; end %#ok<AGROW>
        if v2, r2(end+1,1) = double(so) < 0; end %#ok<AGROW>
    end
    t.assertEqual(g, want);  t.assertEqual(r1, g1);  t.assertEqual(r2, g2);
    t.assertEqual(k, numel(pucchSymbolSets38212(p)));
    w = cell(1,17);  [w{:}] = core(zeros(1,9), false, false);  t.assertTrue(w{1} && ~w{7});
end
fprintf('mux and demux: %d PUCCH with two sequences\n', size(C,1));
end
function D = rows()
T = readmatrix(fullfile(fileparts(mfilename('fullpath')), '..', 'data', 'pucch_symbols.csv'));
D = [T(:,1), (T(:,2:end) == 0)*2.^(0:13).'];
end
function C = randomCases(n)
% format, qm, n_symb, dmrs, n_prb, sf, two, a1, max_rate
D = rows();  C = zeros(n,9);
for i = 1:n
    f = randi([2 4]);  d = D(randi(size(D,1)),:);  sf = 2^randi([0 2]);  prb = min(32, ceil(2^(5*rand)));
    if f == 2, d = [randi(2) randi([0 2^14-1])]; end
    a = [randi(30) randi(1706)];
    C(i,:) = [f, max(randi(2), 2*(f == 2)), d, prb, sf, rand < 0.85, a(randi(2)), randi(80)];
end
end
function p = toStruct(c)
p = struct('format',c(1),'Qm',c(2),'nSymb',c(3),'dmrs',find(bitget(c(4),1:14))-1,'nPrb',c(5),'sf',c(6),'maxCodeRate',c(9)/100);
if c(1) == 2, p.nSymbUci = c(3); else, p.nSymbUci = numel(pucchSymbolSets38212(p)); end
end
function worst = run(t, C)
clear pucch_setup_hdl_mex
worst = 0;
for c = C.'
    p = toStruct(c);  A = c(8);  if c(7), A = [A 1]; end   %#ok<AGROW>
    [E, Etot] = uciPucchLengths38212(A, p);  want = zeros(0,10);
    if c(7) && c(1) ~= 2
        T = pucchMuxConfig38212(E(1), p);  want = [T, (1:size(T,1)).' == size(T,1)];
    end
    E(2) = Etot - E(1);
    [y, r, cyc] = one(c);
    t.assertEqual(y, [0 Etot E], mat2str(c.'));  t.assertEqual(r, want, mat2str(c.'));
    worst = max(worst, cyc);
end
end
function [y, r, cyc, X, Y] = one(c, read)
% Starts back to back, all rows taken with random gaps. y: err, e_tot, e1, e2.  r: rows and out_last
if nargin < 2, read = true; end
X = zeros(500,11);  Y = zeros(500,17);  w = cell(1,17);  T = 0;  cyc = 0;  r = zeros(0,10);  y = [];
while true
    x = [T == 0, reshape(c,1,[]), 0];
    if T > 0                                           % the ports are only sampled at start
        x(2:10) = [randi([0 255],1,3) randi([0 2^14-1]) randi([0 255],1,2) randi([0 1]) randi([0 65535]) randi([0 255])];
    end
    x(11) = read && ~isempty(y) && rand < 0.6;
    T = T + 1;  assert(T <= 500, 'core does not finish');
    [w{:}] = core(x(2:10), x(1) == 1, x(11) == 1);
    X(T,:) = x;  Y(T,:) = cellfun(@double, w);
    if w{2}, y = Y(T,3:6);  cyc = T - 1; end
    if ~isempty(y)
        assert(isequal(Y(T,3:6), y), 'the lengths must hold');
        if x(11) && w{7}, r(end+1,:) = Y(T,[9:17 8]); end %#ok<AGROW>
        if w{1} || ~read, break, end
    end
end
X = X(1:T,:);  Y = Y(1:T,:);
end
function varargout = core(c, start, next)
[varargout{1:17}] = pucch_setup_hdl_mex(start, uint8(c(1)), uint8(c(2)), uint8(c(3)), fi(c(4),0,14,0), uint8(c(5)), uint8(c(6)), ...
    c(7) == 1, uint16(c(8)), uint8(c(9)), next);
end
