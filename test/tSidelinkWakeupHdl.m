function tests = tSidelinkWakeupHdl
%tSidelinkWakeupHdl slsch_mux/demux_hdl and wus_encoder/decoder_hdl against their models, then the
%   Verilog against the MATLAB trace
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(10,'twister');
end
function testWakeup(t)
clear wus_encoder_hdl_mex
cfg = {};  in = {};  ref = [];
for K = 1:5
    for q = 0:5
        for E = [1 2 7 33 randi(200)]
            c = randi([0 1], K, 1);
            [g0, f1] = wusEncode38212(c, E, 2^q);
            cfg(end+1,:) = {uint8(K), uint16(E), uint8(q)};  in{end+1} = c; %#ok<AGROW>
            ref = [ref; g0, 0*g0, (1:2*E).' == 2*E; f1, 0*f1+1, (1:E*q).' == E*q]; %#ok<AGROW>
        end
    end
end
[Y, X] = runBlocks(@wus_encoder_hdl_mex, cfg, in, 6);
t.verifyEqual(Y(Y(:,5) == 1, [3 4 6]), ref);
t.verifyEqual(size(cfg,1), 150);
rtlCheck('wus_encoder_hdl', {'start',1;'k',8;'e',16;'seq_bits',8;'in_bit',1;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_seq',1;'out_valid',1;'out_last',1}, X, Y);
end
function testMultiplexer(t)
clear slsch_mux_hdl_mex
X = {};  Y = {};
for n = 1:120
    two = mod(n,2) == 0;  Qm = 2*randi(4);
    s = randi([0 1], Qm*randi([0 40]), 1);  u = randi([0 1], randi(400), 1);
    if n == 5, s = randi([0 1], 4096, 1);  Qm = 2;  u = 1; end
    g = slschMultiplex38212(u, s, 1+two, Qm);
    cfg = {two, uint8(Qm), uint16(numel(s)), fi(numel(u),0,21,0)};
    x = zeros(3*numel(g)+100, 9);  y = zeros(size(x,1), 6);  started = false;  is = 1;  iu = 1;
    for k = 1:size(x,1)
        vs = is <= numel(s) && rand < 0.8;  vu = iu <= numel(u) && rand < 0.8;
        bs = rand < 0.5;  bu = rand < 0.5;                     % random data while not valid
        if vs, bs = s(is) == 1; end
        if vu, bu = u(iu) == 1; end
        [i, rs, ru, o, v, l] = slsch_mux_hdl_mex(~started, cfg{:}, bs, vs, bu, vu);
        x(k,:) = [~started two Qm numel(s) numel(u) bs vs bu vu];
        y(k,:) = [i rs ru double(o) v l];
        started = started || i;  is = is + (vs && rs);  iu = iu + (vu && ru);
        if l, break, end
    end
    t.assertTrue(l);
    x = x(1:k,:);  y = y(1:k,:);
    g(g < 0) = 2;
    t.verifyEqual(y(y(:,5) == 1, 4), g);
    X{n} = x;  Y{n} = y; %#ok<AGROW>
end
rtlCheck('slsch_mux_hdl', {'start',1;'two_layers',1;'qm_sci2',8;'g_sci2',16;'g_slsch',21;'sci2_bit',1; ...
    'sci2_valid',1;'slsch_bit',1;'slsch_valid',1}, ...
    {'idle',1;'sci2_ready',1;'slsch_ready',1;'out_sym',2;'out_valid',1;'out_last',1}, vertcat(X{:}), vertcat(Y{:}));
end
function testDemultiplexer(t)
clear slsch_demux_hdl_mex
cfg = {};  in = {};  sci = [];  data = [];
for n = 1:120
    nl = 1 + (mod(n,2) == 0);  Qm = 2*randi(4);  gs = Qm*randi([0 40]);  gd = randi(400);
    if n == 5, gs = 4096;  Qm = 2;  gd = 1; end
    y = randi([-32 31], nl*gs + gd, 1);                         % full range, so that the sums clip
    [a, b] = slschDemultiplex38212(y, gs, nl, Qm);
    cfg(end+1,:) = {nl == 2, uint8(Qm), uint16(gs), fi(gd,0,21,0)};  in{end+1} = y; %#ok<AGROW>
    sci = [sci; a, (1:gs).' == gs];  data = [data; b, (1:gd).' == gd]; %#ok<AGROW>
end
[Y, X] = runSoft(@slsch_demux_hdl_mex, cfg, in, 7, [4 6], 0.8);
t.verifyEqual(Y(Y(:,4) == 1, [3 5]), sci);
t.verifyEqual(Y(Y(:,6) == 1, [3 7]), data);
t.verifyFalse(any(Y(:,4) & Y(:,6)));
t.verifyTrue(any(sci(:,1) == 31) && any(sci(:,1) == -32));
rtlCheck('slsch_demux_hdl', {'start',1;'two_layers',1;'qm_sci2',8;'g_sci2',16;'g_slsch',21;'in_llr',6;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_llr',6;'sci2_valid',1;'sci2_last',1;'slsch_valid',1;'slsch_last',1}, X, Y);
end
function testWakeupReceiver(t)
% Clean, noisy, random and full-scale (accumulators saturate) soft values
clear wus_decoder_hdl_mex
cfg = {};  in = {};  ref = [];
for K = 1:5
    for q = 0:5
        for E = [1 2 7 33 randi(200) 1500]
            if E == 1500 && q ~= K, continue, end
            c = randi([0 1], K, 1);
            [g0, f1] = wusEncode38212(c, E, 2^q);
            s = 1 - 2*[g0; f1];
            for y = [20*s, round(6*s + 9*randn(size(s))), randi([-32 31], size(s))]
                x = max(min(y, 31), -32);
                if E == 1500, x = 31*s; end
                [c0, c1] = wusDecode38212(x(1:2*E), K, x(2*E+1:end), 2^q);
                if E >= 33 && isequal(y, 20*s), t.assertEqual(c0, c);  if q, t.assertEqual(c1, c); end, end
                cfg(end+1,:) = {uint8(K), uint16(E), uint8(q)};  in{end+1} = x; %#ok<AGROW>
                e = (1:K).' == K;
                ref = [ref; c0, 0*c0, e; c1, 0*c1+1, e(1:numel(c1))]; %#ok<AGROW>
            end
        end
    end
end
[Y, X] = runSoft(@wus_decoder_hdl_mex, cfg, in, 6, 5, 0.9);
t.verifyEqual(Y(Y(:,5) == 1, [3 4 6]), ref);
rtlCheck('wus_decoder_hdl', {'start',1;'k',8;'e',16;'seq_bits',8;'in_llr',6;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_seq',1;'out_valid',1;'out_last',1}, X, Y);
end
