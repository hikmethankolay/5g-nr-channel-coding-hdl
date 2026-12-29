function tests = tCbgHdl
%tCbgHdl Code block group retransmission: cbg_select_hdl, cbg_merge_hdl, their Verilog, and the whole
%   chain segment -> select -> LDPC encoder -> LDPC decoder -> merge -> desegment, coupled cycle by cycle
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(14,'twister');
end
function teardown(~)                                     % the decoder may have begun another block
clear ldpc_encoder_hdl_mex ldpc_decoder_hdl_mex cb_segment_hdl_mex cb_desegment_hdl_mex
end
function testMex(t), run(t, 200); end
function testRtl(t)
[Xs, Ys, Xm, Ym] = run(t, 40);
g = {'k1',8;'k2',8;'m1',8;'cbgti',8};
rtlCheck('cbg_select_hdl', [{'start',1;'c',8}; g; {'in_bit',1;'in_valid',1;'in_last',1}], ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1}, Xs, Ys);
rtlCheck('cbg_merge_hdl', [{'start',1;'c',8;'k',16}; g; {'new_bit',1;'new_valid',1;'old_bit',1;'old_valid',1}], ...
    {'idle',1;'new_ready',1;'old_ready',1;'out_bit',1;'out_valid',1;'out_last',1}, Xm, Ym);
end
function testRetransmissionChain(t)
% C = 5 blocks of base graph 2 in 4 groups (2 1 1 1). First reception: blocks 2 and 4 wrong, so groups
% 0 and 2 are sent again. No channel noise, the LDPC decoder gets the hard encoder output.
clear cb_segment_hdl_mex cbg_select_hdl_mex ldpc_encoder_hdl_mex ldpc_decoder_hdl_mex cbg_merge_hdl_mex cb_desegment_hdl_mex
A = 5*3816 - 24;  a = randi([0 1], A, 1);
[c, s] = segment38212(a, 2);  c = max(c,0);  t.assertEqual(s.C, 5);
[sched, p] = cbgConfig38212(5, 4, 10);  t.assertEqual(find(sched), [1 2 4].');
mem = c;  mem(100,2) = 1 - mem(100,2);  mem(3000,4) = 1 - mem(3000,4);
seg = {uint8(s.C), uint16(s.K), uint16(s.Kp), s.tb24};  z = uint16(s.Zc);

% Transmitter: clk_enable of segmenter and selector is low while the encoder does not take the bit shown
i = 0;  run = false;  held = false;  x = {false, false, false};  o = false;  ov = false;  d = zeros(0,1);  nl = 0;  n = 0;
while nl < nnz(sched)
    n = n + 1;  assert(n < 1e6, 'transmitter does not finish');
    if ~held
        v = run && i < A;  b = false;  if v, b = a(i+1) == 1; end
        [~, r, x{1}, x{2}, x{3}] = cb_segment_hdl_mex(~run, seg{:}, b, v);
        [~, ~, o, ov] = cbg_select_hdl_mex(~run, p{:}, x{:});
        i = i + (v && r);  run = true;
    end
    [~, r, eb, ev, el] = ldpc_encoder_hdl_mex(ov, true, z, o, ov);
    held = ov && ~r;
    if ev, d(end+1,1) = eb;  nl = nl + el; end %#ok<AGROW>
end
want = arrayfun(@(r) encode38212(c(:,r), 2), find(sched), 'UniformOutput', false);
t.verifyEqual(d, vertcat(want{:}));

% Receiver: clk_enable of the decoder is low while the merger does not take the bit shown
old = mem(:, ~sched);  old = old(:);  llr = 31*(1 - 2*d);
i = 1;  j = 1;  run = false;  held = false;  o = false;  ov = false;  m = [false false];  got = zeros(0,1);
stat = zeros(0,2);  done = false;  n = 0;
while ~done
    n = n + 1;  assert(n < 1e6, 'receiver does not finish');
    if ~held
        v = i <= numel(llr);
        [~, r, o, ov] = ldpc_decoder_hdl_mex(true, true, z, uint8(5), fi(llr(min(i,end)),1,6,0), v);
        i = i + (v && r);
    end
    vj = j <= numel(old) && rand < 0.9;
    [~, rn, ro, m1, m2] = cbg_merge_hdl_mex(~run, p{1}, uint16(s.K), p{2:5}, o, ov, old(min(j,end)) == 1, vj);
    held = ov && ~rn;  j = j + (vj && ro);
    [~, ~, b, bv, ~, cd, ce, td, te] = cb_desegment_hdl_mex(~run, seg{:}, m(1), m(2));
    m = [m1 m2];  run = true;
    if bv, got(end+1,1) = b; end %#ok<AGROW>
    if cd, stat(end+1,:) = [0 ce]; end %#ok<AGROW>
    if td, stat(end+1,:) = [1 te];  done = true; end %#ok<AGROW>
end
t.verifyEqual(got, a);  t.verifyEqual(stat(:,2), zeros(size(stat,1),1));
end
function [Xs, Ys, Xm, Ym] = run(t, nb)
cfg = cell(nb,5);  in = cell(1,nb);  want = in;  bits = in;  Ks = zeros(1,nb);  S = in;  old = in;
for b = 1:nb
    C = randi(20);  if b == 1, C = 255; end
    N = 2*randi(4);  K = randi([2 12]);  Ks(b) = K;
    [S{b}, cfg(b,:)] = cbgConfig38212(C, N, randi([0 2^N-1]));
    bits{b} = randi([0 1], K, C);  old{b} = bits{b}(:, ~S{b});
    in{b} = [bits{b}(:), repmat((1:K).' == K, C, 1)];
    x = bits{b}(:, S{b});  want{b} = [x(:), repmat((1:K).' == K, size(x,2), 1)];
end
clear cbg_select_hdl_mex cbg_merge_hdl_mex
[Ys, Xs] = runBlocks(@cbg_select_hdl_mex, cfg, in, 5);
t.verifyEqual(Ys(Ys(:,4) == 1, [3 5]), vertcat(want{:}));

Xm = zeros(2e5,11);  Ym = zeros(2e5,6);  y = cell(1,6);  b = 0;  i = 1;  j = 1;  new = [];  mem = [];  n = 0;
while true
    n = n + 1;  assert(n <= 2e5, 'merger does not finish');
    q = min(b+1, nb);
    vn = i <= numel(new) && rand < 0.8;  vo = j <= numel(mem) && rand < 0.8;
    bn = rand < 0.5;  if vn, bn = new(i) == 1; end
    bo = rand < 0.5;  if vo, bo = mem(j) == 1; end
    x = [{b < nb, cfg{q,1}, uint16(Ks(q))}, cfg(q,2:5), {bn, vn, bo, vo}];
    [y{:}] = cbg_merge_hdl_mex(x{:});
    Xm(n,:) = cellfun(@double, x);  Ym(n,:) = cellfun(@double, y);
    i = i + (vn && y{2});  j = j + (vo && y{3});
    if y{1}
        t.assertTrue(i > numel(new) && j > numel(mem));
        if b == nb
            if ~y{5}, break, end
        else
            b = b + 1;  new = bits{b}(:, S{b});  new = new(:);  mem = old{b}(:);  i = 1;  j = 1;
        end
    end
end
Xm = Xm(1:n,:);  Ym = Ym(1:n,:);
last = arrayfun(@(b) repmat((1:Ks(b)).' == Ks(b), size(bits{b},2), 1), 1:nb, 'UniformOutput', false);
all_ = cellfun(@(x) x(:), bits, 'UniformOutput', false);
t.verifyEqual(Ym(Ym(:,5) == 1, [4 6]), [vertcat(all_{:}), vertcat(last{:})]);
end
