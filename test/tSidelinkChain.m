function tests = tSidelinkChain
%tSidelinkChain Complete sidelink chains through the hardware models with noise in between
%   SCI fields to coded bits and back (both stages), SL-BCH, and PSSCH with SL-SCH and second-stage SCI
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'build'), fullfile(r,'test'));  rng(11,'twister');
end
function testFirstStageSci(t)
a1 = struct('sl_NumSubchannel',10, 'sl_MaxNumPerReserve',3, 'sl_PSSCH_DMRS_TimePatternList',2:4, 'sl_NumReservedBits',3);
b1 = struct('sl_SRC_ID_LenDedicatedSL_PRS_RP',24, 'sl_MaxNumPerReserveDedicatedSL_PRS_RP',3, ...
    'sl_PRS_ResourcesDedicatedSL_PRS_RP',1:5, 'sl_NumReservedBitsSCI1B_DedicatedSL_PRS_RP',1);
for f = {sciFormat1A(a1), sciFormat1B(b1)}
    for E = [216 720]
        v = randomValues(f{1});
        [g, ref] = sciTx(f{1}, v, E, false);
        t.verifyEqual(g, ref);
        [w, ok] = sciRx(f{1}, soft(1-2*g, 0.5, 6), false);
        t.verifyTrue(ok);  t.verifyEqual(w, v);
    end
end
end
function testBroadcast(t)
for E = [1386 1782]
    a = randi([0 1], 32, 1);
    c = runCrc(2, false, a);                                   % no leading ones, no scrambling
    g = polarTx(c, E, false);
    t.verifyEqual(g, rateMatchPolar38212(polarEncode38212(crc38212(a,'24C'), E, 9), 56, E, false));
    [b, ok] = polarRx(soft(1-2*g, 1.2, 4), 56, 2, false);
    [~, err] = runCrc(2, true, b);
    t.verifyTrue(ok);  t.verifyEqual(err, 0);  t.verifyEqual(b(1:32), a);
end
end
function testSharedChannel(t)
% Columns: A, code rate, Q_m of the data, layers, noise. Second-stage formats 2-A to 2-D in turn
c2 = struct('providingRequestingIndicator',0, 'mu',1, 'sl_NumSubchannel',10);
d2 = struct('embeddedSciFormat',1, 'sl_PRS_ResourcesSharedSL_PRS_RP',1:7);
F = {sciFormat2A(), sciFormat2B(), sciFormat2C(c2), sciFormat2D(d2)};
P = [1000 0.5 4 1 0.5; 3848 0.4 6 2 0.5; 24 0.3 2 2 0.6; 8456 0.6 2 1 0.45];
for r = 1:4
    [A, R, Qm, NL, sigma] = deal(P(r,1), P(r,2), P(r,3), P(r,4), P(r,5));
    f = F{r};  v = randomValues(f);
    p = struct('oSci2',sum([f{:,2}]), 'betaOffset',2.25, 'Qm',2, 'R1024',1024*R, 'sl_Scaling',1, ...
        'nSh',12, 'nPrb',100, 'nDmrs',1+r-3*(r==4), 'sl_TimeResourcePSCCH',3, 'sl_FreqResourcePSCCH',10);
    [~, G2] = sci2CodedSymbols38212(p);
    [g2, ref] = sciTx(f, v, G2, true);
    t.verifyEqual(g2, ref);

    a = randi([0 1], A, 1);                                    % SL-SCH, I_LBRM = 0
    bgn = selectBaseGraph38212(A, R);
    [cr, s] = segment38212(a, bgn);
    seg = {uint8(s.C), uint16(s.K), uint16(s.Kp), s.tb24};
    Y = runBlocks(@cb_segment_hdl_mex, seg, {a}, 5);
    cb = reshape(Y(Y(:,4)==1,3), s.K, s.C);
    t.verifyEqual(cb, max(cr,0));
    E = ldpcRateMatchLengths(NL*Qm*ceil(s.C*s.Kp/R/(NL*Qm)), NL, Qm, true(s.C,1));
    ports = cell(1,s.C);  g = [];
    for b = 1:s.C
        d = runCore(@ldpc_encoder_hdl_mex, {bgn==2, uint16(s.Zc)}, cb(:,b));
        rm = ldpcRateMatchConfig(bgn, s.Zc, s.K-s.Kp, 0, Qm, E(b), Inf);  ports{b} = rm.ports;
        o = runRateMatch(@ldpc_ratematch_hdl_mex, ports(b), {d}, false, 0.9);
        g = [g; o{1}]; %#ok<AGROW>
    end

    x = runMux(g2, g, NL, 2);
    m = slschMultiplex38212(g, g2, NL, 2);  m(m < 0) = 2;
    t.verifyEqual(x, m);
    h = find(x == 2);                                          % the modulator repeats the first layer
    x(h) = x(h - 2);
    s1 = psschScramblingSequence38211(randi([0 65535]), G2, numel(g), NL);
    x = mod(x + s1, 2);
    t.verifyEqual(x(h), x(h - 2));                             % the scrambled bits are repeated
    y = soft(1-2*x, sigma, 5) .* (1-2*s1);

    cfg = {NL == 2, uint8(2), uint16(G2), fi(numel(g),0,21,0)};
    Y = runSoft(@slsch_demux_hdl_mex, cfg, {y}, 7, [4 6], 0.9);
    [w, ok] = sciRx(f, Y(Y(:,4)==1,3), true);
    t.verifyTrue(ok);  t.verifyEqual(w, v);

    q = mat2cell(Y(Y(:,6)==1,3), E, 1);  dec = zeros(s.K, s.C);
    for b = 1:s.C
        l = runRateMatch(@ldpc_raterecover_hdl_mex, {[{false}, ports{b}]}, q(b), fi(0,1,6,0), 0.9);
        dec(:,b) = runCore(@ldpc_decoder_hdl_mex, {bgn==2, uint16(s.Zc), uint8(15)}, l{1});
    end
    Y = runBlocks(@cb_desegment_hdl_mex, seg, {dec(:)}, 9);
    t.verifyEqual(Y(Y(:,4)==1,3), a);
    t.verifyEqual(Y(Y(:,8)==1,9), 0);                          % transport block CRC
    t.verifyEqual(Y(Y(:,6)==1,7), zeros((s.C > 1)*s.C,1));     % code block CRCs
end
end
function testBadChannelIsDetected(t)
f = sciFormat2B();
g = sciTx(f, randomValues(f), 200, true);
[~, ok] = sciRx(f, soft(1-2*g, 5, 4), true);
t.verifyFalse(ok);
end
function v = randomValues(f)
w = [f{:,2}].';
v = cell2struct(num2cell(floor(rand(size(w)).*2.^w)), f(:,1));
end
function y = soft(x, sigma, scale)
y = max(min(round(scale*(x + sigma*randn(size(x)))), 31), -31);
end
function [g, ref] = sciTx(f, v, E, second)
% Field packer, CRC with 24 leading ones, polar encoder, rate matching; ref is the model
[val, wid, last] = packerWords38212(f, v);
clear field_packer_hdl_mex
a = [];  i = 1;  done = false;
while ~done
    k = min(i, numel(wid));
    [r, b, bv, done] = field_packer_hdl_mex(fi(val(k),0,32,0), wid(k), last(k), i <= numel(wid));
    if bv, a(end+1,1) = double(b); end %#ok<AGROW>
    i = i + double(r);
end
g = polarTx(runCrc(6, false, a), E, second);
ref = sciEncode38212(packFields38212(f, v), E, 1 + second);
end
function [v, ok] = sciRx(f, y, second)
K = sum([f{:,2}]) + 24;
[b, ok] = polarRx(y, K, 3, second);
[~, err] = runCrc(6, true, b);
assert(err == ~ok, 'crc_hdl and polar_decoder_hdl disagree');
v = unpackFields38212(f, b(1:K-24));
end
function [c, err] = runCrc(poly, chk, a)
Y = runBlocks(@crc_hdl_mex, {uint8(poly), chk}, {[a, (1:numel(a)).' == numel(a)]}, 6);
c = Y(Y(:,4)==1, 3);  err = Y(Y(:,5)==1, 6);
end
function f = polarTx(c, E, ibil)
cfg = {uint16(numel(c)), uint16(E), false};
d = runPolarBlocks(@polar_encoder_hdl_mex, cfg, {c == 1});
f = runPolarBlocks(@polar_ratematch_hdl_mex, [cfg {ibil}], {d{1} == 1});
f = f{1};
end
function [b, ok] = polarRx(y, K, sel, ibil)
E = numel(y);
q = runPolarBlocks(@polar_raterecover_hdl_mex, {uint16(K), uint16(E), false, ibil}, {fi(y,1,6,0)});
q = q{1};
[n, kind, pos] = polarDecodeConfig38212(K, E, 9);
i = 1;  b = [];  started = false;  o = cell(1,6);  o{5} = false;
for t = 1:1e5
    v = i <= numel(q);  j = min(i, numel(q));
    [o{:}] = polar_decoder_hdl_mex(~started, uint8(n), uint16(K), fi(sel,0,2,0), uint16(0), ...
        fi(q(j),1,6,0), fi(kind(j),0,2,0), fi(pos(j),0,10,0), v);
    started = started || o{1};
    i = i + double(v && o{2});
    if o{4}, b(end+1,1) = double(o{3}); end %#ok<AGROW>
    if o{5}, break, end
end
assert(o{5} == 1, 'polar decoder did not finish');
ok = o{6} == 1;
end
function x = runMux(s, u, NL, Qm)
x = [];  is = 1;  iu = 1;  started = false;  last = false;
cfg = {NL == 2, uint8(Qm), uint16(numel(s)), fi(numel(u),0,21,0)};
while ~last
    vs = is <= numel(s) && rand < 0.9;  vu = iu <= numel(u) && rand < 0.9;
    [i, rs, ru, o, v, last] = slsch_mux_hdl_mex(~started, cfg{:}, s(min(is,end)) == 1, vs, u(min(iu,end)) == 1, vu);
    started = started || i;  is = is + (vs && rs);  iu = iu + (vu && ru);
    if v, x(end+1,1) = double(o); end %#ok<AGROW>
end
end
