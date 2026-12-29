function tests = tDciCrcHdl
%tDciCrcHdl dciCrc38212 against nrDCIEncode, dci_crc_hdl against dciCrc38212, then its Verilog and the
%   chain field_packer_hdl -> dci_crc_hdl -> polar_encoder_hdl
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(12,'twister');
end
function testModelAgainstToolbox(t)
for A = 12:140
    a = randi([0 1], A, 1);  rnti = randi([0 65535]);
    c = dciCrc38212(a, rnti);
    ref = nrCRCEncode([ones(24,1); a], '24C', rnti);
    t.verifyEqual(c, double(ref(25:end)));
    for E = 108*[1 2 4 8 16]                               % aggregation levels 1 to 16
        if E < A + 24, continue, end
        f = rateMatchPolar38212(polarEncode38212(c, E, 9), A+24, E, false);
        t.verifyEqual(f, double(nrDCIEncode(a, rnti, E)), sprintf('A%d E%d', A, E));
    end
end
t.verifyError(@() dciCrc38212(zeros(11,1), 0), 'dci:size');
end
function testMex(t), run(t, 12:140); end
function testRtl(t)
[X, Y] = run(t, [12 13 39 64 140]);
rtlCheck('dci_crc_hdl', {'start',1;'rnti',16;'in_bit',1;'in_valid',1;'in_last',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1}, X, Y);
end
function testChainFromFields(t)
% DCI format 1_0 from field values to coded bits. The two later cores hold their input while they are busy.
clear field_packer_hdl_mex dci_crc_hdl_mex polar_encoder_hdl_mex
f = dciFormat1_0(struct('nRB',48));  f = f([f{:,2}] > 0, :);  E = 216;
A = sum([f{:,2}]);
for m = 1:5
    v = cellfun(@(w) floor(rand*2^w), f(:,2));  rnti = randi([0 65535]);
    want = polarEncode38212(dciCrc38212(packFields38212(f, cell2struct(num2cell(v), f(:,1))), rnti), E, 9);
    i = 1;  d = zeros(0,1);  done = false;  started = false;  held = false;  o = false;  ov = false;  t0 = 0;
    pv = false;  pb = false;  pl = false;
    while ~done
        t0 = t0 + 1;  assert(t0 < 1e4, 'chain does not finish');
        if ~held                                           % clk_enable of packer and CRC core
            if started
                w = min(i, size(f,1));
                [r, pb, pv, pl] = field_packer_hdl_mex(fi(v(w),0,32,0), uint8(f{w,2}), w == size(f,1), i <= size(f,1));
                i = i + (r && i <= size(f,1));
            end
            [id, ~, o, ov] = dci_crc_hdl_mex(~started, uint16(rnti), pb, pv, pl);
            started = started || id;
        end
        [~, r, b, bv, done] = polar_encoder_hdl_mex(ov, uint16(A+24), uint16(E), false, o, ov);
        held = ov && ~r;
        if bv, d(end+1,1) = b; end %#ok<AGROW>
    end
    t.verifyEqual(d, want);
end
end
function testReceive(t)
% Receive side: polar_decoder_hdl with crc_sel = 3 removes the RNTI and checks the CRC. The first A output
% bits are the payload. The right RNTI must be accepted, a wrong one rejected.
clear polar_decoder_hdl_mex
for m = 1:6
    f = dciFormat1_0(struct('nRB', 24*m));  A = sum([f{:,2}]);  K = A + 24;  E = 216;
    v = cell2struct(cellfun(@(w) floor(rand*2^w), f(:,2), 'UniformOutput', false), f(:,1));
    rnti = randi([0 65535]);
    cw = nrDCIEncode(packFields38212(f, v), rnti, E);
    [n, kind, pos] = polarDecodeConfig38212(K, E, 9);
    q = rateRecoverPolar38212(max(min(round(8*(1 - 2*double(cw) + 0.4*randn(E,1))), 31), -31), K, 2^n, false);
    [b, ok] = decode(q, n, K, rnti, kind, pos);
    t.verifyTrue(ok);
    t.verifyEqual(unpackFields38212(f, b), v);
    [~, ok] = decode(q, n, K, bitxor(rnti, 2^randi([0 15])), kind, pos);
    t.verifyFalse(ok);
end
end
function [b, ok] = decode(q, n, K, rnti, kind, pos)
i = 1;  b = zeros(0,1);  started = false;  y = cell(1,6);  y{5} = false;  t0 = 0;
while ~y{5}
    t0 = t0 + 1;  assert(t0 < 1e5, 'decoder does not finish');
    j = min(i, numel(q));  v = i <= numel(q);
    [y{:}] = polar_decoder_hdl_mex(~started, uint8(n), uint16(K), fi(3,0,2,0), uint16(rnti), ...
        fi(q(j),1,6,0), fi(kind(j),0,2,0), fi(pos(j),0,10,0), v);
    started = started || y{1};  i = i + (v && y{2});
    if y{4}, b(end+1,1) = double(y{3}); end %#ok<AGROW>
end
ok = y{6} == 1;
end
function [X, Y] = run(t, sizes)
cfg = {};  in = {};  want = {};
R = [0 65535 1 32768];
for n = 1:numel(sizes)
    a = randi([0 1], sizes(n), 1);  rnti = randi([0 65535]);  if n <= 4, rnti = R(n); end
    cfg(n,1) = {uint16(rnti)};  in{n} = [a, (1:numel(a)).' == numel(a)];  want{n} = dciCrc38212(a, rnti); %#ok<AGROW>
end
clear dci_crc_hdl_mex
[Y, X] = runBlocks(@dci_crc_hdl_mex, cfg, in, 5);
o = Y(Y(:,4) == 1, :);
t.verifyEqual(o(:,3), vertcat(want{:}));
t.verifyEqual(find(o(:,5)), cumsum(cellfun(@numel, want)).');
end
