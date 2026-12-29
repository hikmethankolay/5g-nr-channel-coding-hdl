function tests = tUciSegmentHdl
%tUciSegmentHdl uci_segment_hdl against segmentUci38212 and 5G Toolbox CRC, its Verilog, and the chain
%   uci_segment_hdl -> polar_encoder_hdl
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(13,'twister');
end
function testEverySize(t)
A = 12:1706;  E = randi([1088 1e5], size(A));  E(1:2:end) = randi([1 1087], 1, ceil(numel(A)/2));
for i = 1:100:numel(A)                                 % groups, runBlocks allocates 20000 cycles per block
    g = i:min(i+99, numel(A));  run(t, [A(g); E(g)]);
end
end
function testRtl(t)
[X, Y] = run(t, [12 19 20 359 360 361 360 1012 1013 1014 1706 25; 1e5 100 100 5000 1088 1088 1087 1087 1087 2000 16384 300]);
rtlCheck('uci_segment_hdl', {'start',1;'a',16;'e',32;'in_bit',1;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1;'out_k',16}, X, Y);
end
function testDesegmentEverySize(t)
A = 12:1706;  E = randi([1088 1e5], size(A));  E(1:2:end) = randi([1 1087], 1, ceil(numel(A)/2));
for i = 1:100:numel(A)
    g = i:min(i+99, numel(A));  runRx(t, [A(g); E(g)]);
end
end
function testDesegmentRtl(t)
[X, Y] = runRx(t, [12 19 20 359 360 361 360 1012 1013 1014 1706 25; 1e5 100 100 5000 1088 1088 1087 1087 1087 2000 16384 300]);
rtlCheck('uci_desegment_hdl', {'start',1;'a',16;'e',32;'in_bit',1;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1;'cb_done',1;'cb_err',1}, X, Y);
end
function testReference(t)
% Clause 5.2.1 and 6.3.1.2.1 written with nrCRCEncode, independent of crc38212
for S = [12 19 20 361 1013; 500 500 500 1088 1100]
    a = randi([0 1], S(1), 1);
    if S(1) < 20, p = '6'; else, p = '11'; end
    if S(1) < 360, want = nrCRCEncode(a, p); else, want = nrCRCEncode(reshape([0; a], [], 2), p); end
    t.verifyEqual(segmentUci38212(a, S(2)), double(want));
end
end
function testChainToPolarEncoder(t)
% The segmenter holds its output while the encoder is busy (clk_enable low in hardware)
clear uci_segment_hdl_mex polar_encoder_hdl_mex
for S = [12 19 40 361 1013 1706; 100 300 200 1500 4000 16000]
    a = randi([0 1], S(1), 1);  c = segmentUci38212(a, S(2));  C = size(c,2);  Er = floor(S(2)/C);
    want = zeros(0,1);
    for r = 1:C, want = [want; polarEncode38212(c(:,r), Er, 10)]; end %#ok<AGROW>
    i = 0;  started = false;  held = false;  o = false;  ov = false;  k = uint16(0);  d = zeros(0,1);  nl = 0;  n = 0;
    while nl < C
        n = n + 1;  assert(n < 1e5, 'chain does not finish');
        if ~held
            v = started && i < S(1);
            x = false;  if v, x = a(i+1) == 1; end
            [id, r, o, ov, ~, k] = uci_segment_hdl_mex(~started, uint16(S(1)), uint32(S(2)), x, v);
            started = started || id;  i = i + (v && r);
        end
        [~, r, b, bv, bl] = polar_encoder_hdl_mex(ov, k, uint16(Er), true, o, ov);
        held = ov && ~r;
        if bv, d(end+1,1) = b;  nl = nl + bl; end %#ok<AGROW>
    end
    t.verifyEqual(d, want, sprintf('A%d', S(1)));
end
end
function [X, Y] = run(t, S)
n = size(S,2);  cfg = cell(n,2);  in = cell(1,n);  want = in;  last = in;  K = in;
for i = 1:n
    in{i} = randi([0 1], S(1,i), 1);  c = segmentUci38212(in{i}, S(2,i));
    cfg(i,:) = {uint16(S(1,i)), uint32(S(2,i))};
    want{i} = c(:);  last{i} = repmat((1:size(c,1)).' == size(c,1), size(c,2), 1);  K{i} = 0*c(:) + size(c,1);
end
clear uci_segment_hdl_mex
[Y, X] = runBlocks(@uci_segment_hdl_mex, cfg, in, 6);
o = Y(Y(:,4) == 1, :);
t.verifyEqual(o(:,[3 5 6]), [vertcat(want{:}), vertcat(last{:}), vertcat(K{:})]);
end
function [X, Y] = runRx(t, S)
% Clean blocks and blocks with one wrong bit in turn
n = size(S,2);  cfg = cell(n,2);  in = cell(1,n);  want = in;  err = in;
for i = 1:n
    a = randi([0 1], S(1,i), 1);  c = segmentUci38212(a, S(2,i));
    e = false(1, size(c,2));
    if mod(i,2) == 0
        k = randi(numel(c));  c(k) = 1 - c(k);  e(ceil(k/size(c,1))) = true;
    end
    [want{i}, ok] = desegmentUci38212(c, S(1,i));
    t.verifyEqual(ok, ~e);
    if ~any(e), t.verifyEqual(want{i}, a); end
    cfg(i,:) = {uint16(S(1,i)), uint32(S(2,i))};  in{i} = c(:);  err{i} = double(e.');
end
clear uci_desegment_hdl_mex
[Y, X] = runBlocks(@uci_desegment_hdl_mex, cfg, in, 7);
o = Y(Y(:,4) == 1, :);
t.verifyEqual(o(:,3), vertcat(want{:}));
t.verifyEqual(find(o(:,5)), cumsum(S(1,:)).');
t.verifyEqual(Y(Y(:,6) == 1, 7), vertcat(err{:}));
end
