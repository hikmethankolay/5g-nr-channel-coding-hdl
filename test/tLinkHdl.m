function tests = tLinkHdl
%tLinkHdl Complete chains through the hardware models with a noisy channel in between.
%   Data: segmentation, LDPC encoder, rate matching, rate recovery, LDPC decoder, desegmentation
%   Control: polar encoder, rate matching, rate recovery, polar decoder
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'build'), fullfile(r,'test'));  rng(5,'twister');
end
function [ok, tberr, cberr] = link(A, R, Qm, sigma)
bgn = selectBaseGraph38212(A, R);
a = randi([0 1], A, 1);
[~, s] = segment38212(a, bgn);
sc = {uint8(s.C), uint16(s.K), uint16(s.Kp), s.tb24};
Y = runBlocks(@cb_segment_hdl_mex, sc, {a}, 5);
cb = reshape(Y(Y(:,4)==1,3), s.K, s.C);
F = s.K - s.Kp;  E = Qm*ceil(s.Kp/R/Qm);
dec = zeros(s.K, s.C);
for r = 1:s.C
    d = runCore(@ldpc_encoder_hdl_mex, {bgn==2, uint16(s.Zc)}, cb(:,r));
    p = ldpcRateMatchConfig(bgn, s.Zc, F, 0, Qm, E, Inf);
    f = runRateMatch(@ldpc_ratematch_hdl_mex, {p.ports}, {d}, false, 0.9);
    y = max(min(round(4*(1-2*f{1} + sigma*randn(E,1))), 31), -31);
    q = runRateMatch(@ldpc_raterecover_hdl_mex, {[{false}, p.ports]}, {y}, fi(0,1,6,0), 0.9);
    dec(:,r) = runCore(@ldpc_decoder_hdl_mex, {bgn==2, uint16(s.Zc), uint8(10)}, q{1});
end
Y = runBlocks(@cb_desegment_hdl_mex, sc, {dec(:)}, 9);
ok = isequal(Y(Y(:,4)==1,3), a);
cberr = Y(Y(:,6)==1,7);  tberr = Y(Y(:,8)==1,9);
end
function testGoodChannel(t)
for c = {[24 0.3 2 0.8], [1000 0.5 4 0.6], [3848 0.4 6 0.6], [8456 0.6 6 0.5]}
    [ok, tberr, cberr] = link(c{1}(1), c{1}(2), c{1}(3), c{1}(4));
    t.verifyTrue(ok, sprintf('A=%d', c{1}(1)));
    t.verifyEqual([tberr; cberr], zeros(1+numel(cberr),1));
end
end
function testBadChannelIsDetected(t)
[ok, tberr] = link(1000, 0.5, 4, 2);
t.verifyFalse(ok);  t.verifyEqual(tberr, 1);
end
function testPolarControlChannel(t)
for r = [64 108 3 0.5; 164 432 3 0.8; 56 864 2 1.4; 20 100 0 0.8; 500 1000 1 0.6].'   % K E crc_sel sigma
    [K, E, sel] = deal(r(1), r(2), r(3));  ul = sel < 2;
    P = {'6','11','24C','24C'};  L = [6 11 24 24];  rnti = 1234*(sel == 3);
    c = crc38212(randi([0 1], K-L(sel+1), 1), P{sel+1}, sel == 3);
    if sel == 3, c(K-15:K) = xor(c(K-15:K), bitget(rnti,16:-1:1).'); end
    cfg = {uint16(K), uint16(E), ul};
    d = runPolarBlocks(@polar_encoder_hdl_mex, cfg, {c == 1});
    f = runPolarBlocks(@polar_ratematch_hdl_mex, [cfg {ul}], {d{1} == 1});
    y = max(min(round(6*(1-2*f{1} + r(4)*randn(E,1))), 31), -31);
    q = runPolarBlocks(@polar_raterecover_hdl_mex, [cfg {ul}], {fi(y,1,6,0)});
    [b, ok] = polarDec(q{1}, K, E, sel, rnti);
    t.verifyEqual(b, double(c), sprintf('K=%d E=%d', K, E));
    t.verifyTrue(ok);
end
end
function [b, ok] = polarDec(q, K, E, sel, rnti)
[n, kind, pos] = polarDecodeConfig38212(K, E, 10 - (sel >= 2));
i = 1;  b = [];  started = false;  y = cell(1,6);
for t = 1:2e5
    v = i <= numel(q);  j = min(i, numel(q));
    [y{:}] = polar_decoder_hdl_mex(~started, uint8(n), uint16(K), fi(sel,0,2,0), uint16(rnti), ...
        fi(q(j),1,6,0), fi(kind(j),0,2,0), fi(pos(j),0,10,0), v);
    started = started || y{1};
    i = i + double(v && y{2});
    if y{4}, b(end+1,1) = double(y{3}); end %#ok<AGROW>
    if y{5}, break, end
end
ok = y{6} == 1;
end
