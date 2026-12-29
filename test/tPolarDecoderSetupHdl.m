function tests = tPolarDecoderSetupHdl
%tPolarDecoderSetupHdl polar_decoder_setup_hdl against polarDecodeConfig38212, its Verilog against the MATLAB
%   trace, and the core in front of polar_decoder_hdl as MEX and as connected Verilog modules
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(21,'twister');
end
function testCorners(t)
% Every K of the downlink and of the parity check range, E at the edges of the code length and rate matching rules
C = zeros(0,3);
for ul = [0 1]
    if ul, Ks = [1 11 12 17:26 31 32 100 359 360 512 1013 1019 1023 1024]; else, Ks = [1:164 165 200]; end
    for K = Ks
        n = 2.^(5:9+ul);  p = 3*(ul && K >= 18 && K <= 25);
        E = unique([K+p, K+p+1, K+189, K+190, n-1, n, n+1, floor(9*n/8), floor(9*n/8)+1, 3*n/4-1, 3*n/4, floor(16*K/9)+(0:1), ...
            floor(16*K/7)+(0:1), 8192]);
        if ~ul, E = E(randperm(numel(E), 6)); end
        C = [C; repmat(K,numel(E),1), E(:), repmat(ul,numel(E),1)]; %#ok<AGROW>
    end
end
[bad, worst] = run(t, C);
t.verifyGreaterThan(bad, 100);                         % impossible sizes were in the list
fprintf('corners: %d configurations, %d with err, done after at most %d cycles\n', size(C,1), bad, worst);
end
function testRandom(t)
n = 1000;  ul = randi([0 1], n, 1);
K = randi([1 164], n, 1);  K(ul == 1) = randi([1 1024], sum(ul), 1);
E = min(8192, K + round(2.^(13*rand(n,1))));
[bad, worst] = run(t, [K E ul]);
fprintf('random: %d configurations, %d with err, done after at most %d cycles\n', n, bad, worst);
end
function testInvalid(t)
C = [0 100 0; 0 100 1; 65535 65535 1; 65535 65535 0; 165 8192 0; 20 22 1; 20 19 0; 1025 8192 1; 1 0 0];
clear polar_decoder_setup_hdl_mex
for c = C.'
    [done, err] = config(c);
    t.verifyEqual([done err], [true true], mat2str(c.'));
    y = cell(1,8);  [y{:}] = polar_decoder_setup_hdl_mex(false, uint16(0), uint16(0), false, true);
    t.verifyEqual([y{1} y{7}], [true false]);
end
end
function testRtl(~)
clear polar_decoder_setup_hdl_mex
C = [18 25 1; 25 256 1; 20 100 1; 24 8192 1; 31 34 1; 864 1000 1; 1013 1024 1; 500 1000 1; 36 50 0; 40 108 0; 140 256 0; ...
     164 432 0; 56 864 0; 165 432 0; 20 22 1; 12 32 0; 40 45 1];
X = {};  Y = {};
for c = C.'
    [~, ~, ~, ~, ~, X{end+1}, Y{end+1}] = config(c); %#ok<AGROW>
    if ~Y{end}(end,3), [~, X{end+1}, Y{end+1}] = stream(1.5); end %#ok<AGROW>
end
rtlCheck('polar_decoder_setup_hdl', {'start',1;'k',16;'e',16;'nmax10',1;'next',1}, ...
    {'idle',1;'done',1;'err',1;'n',8;'out_kind',2;'out_pos',10;'out_valid',1;'out_last',1}, vertcat(X{:}), vertcat(Y{:}));
end
function testChainMex(t)
% Transmit cores, noise, then rate recovery and this core side by side in front of the decoder
C = sizes();  nOk = 0;
clear polar_encoder_hdl_mex polar_ratematch_hdl_mex polar_raterecover_hdl_mex polar_decoder_hdl_mex polar_decoder_setup_hdl_mex
for r = C.'
    [K, E, sel, sigma, keep] = deal(r(1), r(2), r(3), r(4), r(5));  ul = sel < 2;
    [c, rnti] = block(K, sel);
    d = runPolarBlocks(@polar_encoder_hdl_mex, {uint16(K), uint16(E), ul}, {c == 1});
    b = runPolarBlocks(@polar_ratematch_hdl_mex, {uint16(K), uint16(E), ul, ul}, {d{1} == 1});
    y = max(min(round(6*(1 - 2*b{1} + sigma*randn(E,1))), 31), -31);
    if ~keep
        [done, err, n] = config([K E ul]);
        t.assertEqual([done err], [true false]);
    end
    started = [false false];  i = 0;  q = zeros(0,1);  h = zeros(0,1);  last = false;  cyc = 0;
    while ~last
        cyc = cyc + 1;  assert(cyc < 1e5, 'chain does not finish');
        v = started(1) && i < E;
        [idR, rdy, s, sv] = polar_raterecover_hdl_mex(~started(1), uint16(K), uint16(E), ul, ul, fi(y(min(i+1,E)),1,6,0), v);
        [~, ~, ~, ~, kind, pos, pv] = polar_decoder_setup_hdl_mex(false, uint16(0), uint16(0), false, sv);
        [idD, dr, hb, hv, last, ok] = polar_decoder_hdl_mex(~started(2), n, uint16(K), fi(sel,0,2,0), uint16(rnti), removefimath(s), kind, pos, sv);
        t.assertTrue(~sv || (pv && dr));
        started = started | [idR idD];  i = i + (v && rdy);
        if sv, q(end+1,1) = double(s); end %#ok<AGROW>
        if hv, h(end+1,1) = hb; end %#ok<AGROW>
    end
    [want, wok] = polarDecode38212(q, K, E, sel, rnti);
    t.verifyEqual(h, double(want));  t.verifyEqual(ok, wok);
    if ok, t.verifyEqual(h, c); end
    nOk = nOk + ok;
end
t.verifyGreaterThan(nOk, size(C,1) - 3);
fprintf('MEX chain: %d blocks, %d decoded with correct CRC\n', size(C,1), nOk);
end
function testChainRtl(t)
% Rate recovery, setup core and decoder wired in test/polar_setup_tb.sv
C = sizes();  cfg = [];  bits = [];  soft = [];
for r = C.'
    [K, E, sel, sigma, keep] = deal(r(1), r(2), r(3), r(4), r(5));  ul = sel < 2;
    [c, rnti] = block(K, sel);
    d = polarEncode38212(c, E, 9 + ul);
    x = 1 - 2*rateMatchPolar38212(d, K, E, ul);
    cfg = [cfg; K; E; ul; sel; rnti; keep];  bits = [bits; c]; %#ok<AGROW>
    soft = [soft; max(min(round(6*(x + 0.8*sigma*randn(E,1))), 31), -31)]; %#ok<AGROW>
end
root = fullfile(fileparts(mfilename('fullpath')), '..');
o = fullfile(root, 'build', 'polar_setup_chain');  if ~isfolder(o), mkdir(o); end
hex = @(f, v, w) writelines(string(dec2hex(mod(v, 2^w))), fullfile(o, f));
hex('cfg.hex', cfg, 16);  hex('bits.hex', bits, 1);  hex('soft.hex', soft, 6);
v = join('"' + fullfile(root, 'rtl', "polar_" + ["raterecover" "decoder_setup" "decoder"] + "_hdl") + '"/*.v');
[s, m] = system(sprintf(['cd "%s" && env -u LD_LIBRARY_PATH verilator --binary --timing -Wno-fatal -Wno-lint -O3 -j 4 ' ...
    '--top-module tb -GCASES=%d "%s/test/polar_setup_tb.sv" %s > build.log 2>&1 && ./obj_dir/Vtb'], o, size(C,1), root, v));
t.verifyTrue(s == 0 && contains(m,'CHAIN_PASS'), sprintf('%s (see %s/build.log)', m, o));
fprintf('%s\n', extractBefore(m, newline));
end
function C = sizes()
% K, E, crc_sel, noise, 1: keep the table of the block before (second code block, next blind decode)
C = [64 108 3 0.4 0; 64 108 3 0.4 1; 64 108 3 0.4 1; 164 432 3 0.6 0; 140 216 3 0.35 0; 36 50 3 0.3 0; 40 1728 3 1.2 0; ...
     56 864 2 1.2 0; 56 864 2 1.2 1; 18 25 0 0.2 0; 20 100 0 0.5 0; 25 60 0 0.4 0; 25 1000 0 1.2 0; 31 34 1 0.1 0; ...
     191 600 1 0.6 0; 191 600 1 0.6 1; 518 1000 1 0.4 0; 518 1000 1 0.4 1; 864 1000 1 0.15 0; 1013 1024 1 0.05 0; 111 8192 1 1.5 0];
end
function [c, rnti] = block(K, sel)
P = {'6','11','24C','24C'};  L = [6 11 24 24];  rnti = randi([0 65535])*(sel == 3);
c = crc38212(randi([0 1], K-L(sel+1), 1), P{sel+1}, sel == 3);
if sel == 3, c(K-15:K) = xor(c(K-15:K), bitget(rnti,16:-1:1).'); end
end
function [bad, worst] = run(t, C)
clear polar_decoder_setup_hdl_mex
bad = 0;  worst = 0;
for i = 1:size(C,1)
    msg = sprintf('K%d E%d uplink%d', C(i,:));
    possible = true;
    try
        [n, kind, pos] = polarDecodeConfig38212(C(i,1), C(i,2), 9 + C(i,3));
    catch
        possible = false;
    end
    [done, err, nh, valid, cyc] = config(C(i,:));
    t.assertEqual([done err valid], [true ~possible possible], msg);
    worst = max(worst, cyc);
    if ~possible, bad = bad + 1;  continue, end
    t.assertEqual(double(nh), n, msg);
    rep = 1 + (mod(i,5) == 0);                         % the table can be read again without a new start
    want = [kind pos (1:2^n).' == 2^n];
    t.assertEqual(stream(rep), repmat(want, rep, 1), msg);
end
end
function [done, err, n, valid, cyc, X, Y] = config(c)
% One start, given while the rows of the last configuration are still there. The other ports are random after it.
X = zeros(4000,5);  Y = zeros(4000,8);  y = cell(1,8);  done = false;  cyc = 0;
while ~done
    x = [false, randi([0 65535],1,2), randi([0 1]), cyc < 3];
    if cyc == 0, x(1:4) = [true, c(1), c(2), c(3)]; end
    cyc = cyc + 1;  assert(cyc <= 4000, 'core does not finish');
    [y{:}] = polar_decoder_setup_hdl_mex(x(1) == 1, uint16(x(2)), uint16(x(3)), x(4) == 1, x(5) == 1);
    X(cyc,:) = x;  Y(cyc,:) = cellfun(@double, y);
    done = y{2};
end
X = X(1:cyc,:);  Y = Y(1:cyc,:);  err = y{3};  n = y{4};  valid = y{7};  cyc = cyc - 1;
end
function [rows, X, Y] = stream(rep)
% Reads the table rep times with random gaps. rows: kind, pos, last
y = cell(1,8);  i = 0;  T = 0;  N = 1024;
rows = zeros(ceil(rep*N),3);  X = zeros(5*N,5);  Y = zeros(5*N,8);
while i < rep*N
    nx = rand < 0.8;  T = T + 1;
    [y{:}] = polar_decoder_setup_hdl_mex(false, uint16(0), uint16(0), false, nx);
    N = 2^double(y{4});
    X(T,:) = [0 0 0 0 nx];  Y(T,:) = cellfun(@double, y);
    assert(y{7}, 'the rows must be there without gaps');
    if nx, i = i + 1;  rows(i,:) = Y(T,[5 6 8]); end
end
rows = rows(1:i,:);  X = X(1:T,:);  Y = Y(1:T,:);
end
