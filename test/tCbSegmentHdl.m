function tests = tCbSegmentHdl
%tCbSegmentHdl cb_segment_hdl and cb_desegment_hdl against segment38212, then their Verilog,
%   then cb_segment_hdl driving ldpc_encoder_hdl
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(7,'twister');
end
function testSegment(t), runSeg(t, sizes(true)); end
function testDesegment(t), runDeseg(t, sizes(true)); end
function testSegmentRtl(t)
[X, Y] = runSeg(t, sizes(false));
rtlCheck('cb_segment_hdl', cfgPorts(), ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1}, X, Y);
end
function testDesegmentRtl(t)
[X, Y] = runDeseg(t, sizes(false));
rtlCheck('cb_desegment_hdl', cfgPorts(), {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1; ...
    'out_last',1;'cb_done',1;'cb_err',1;'tb_done',1;'tb_err',1}, X, Y);
end
function testChainToEncoder(t)
% The segmenter holds its output while the encoder is busy (clk_enable low in hardware)
clear cb_segment_hdl_mex ldpc_encoder_hdl_mex
for S = [20 2; 300 2; 3824 1; 3848 2; 8456 1; 25608 1].'
    A = S(1);  bgn = S(2);
    a = randi([0 1], A, 1);  [c, s] = segment38212(a, bgn);
    cfg = {uint8(s.C), uint16(s.K), uint16(s.Kp), s.tb24};
    i = 0;  started = false;  held = false;  o = false;  ov = false;  d = zeros(0,1);  nl = 0;
    while nl < s.C
        if ~held
            v = started && i < A && rand < 0.9;
            x = false;  if v, x = a(i+1) == 1; end
            [id, rdy, o, ov] = cb_segment_hdl_mex(~started, cfg{:}, x, v);
            started = started || id;  i = i + (v && rdy);
        end
        [~, er, eb, ev, el] = ldpc_encoder_hdl_mex(ov, bgn == 2, uint16(s.Zc), o, ov);
        held = ov && ~er;
        if ev, d(end+1,1) = eb; nl = nl + el; end %#ok<AGROW>
    end
    want = zeros(0,1);
    for r = 1:s.C, want = [want; max(encode38212(c(:,r), bgn), 0)]; end %#ok<AGROW>
    t.verifyEqual(d, want, sprintf('A%d BG%d', A, bgn));
end
end
function testChainRtl(t)
% Same chain in Verilog, wired as shown in docs/blocks/segmentation.md
A = 8456;  a = randi([0 1], A, 1);  [c, s] = segment38212(a, 1);
want = [encode38212(c(:,1),1); encode38212(c(:,2),1)];
r = fullfile(fileparts(mfilename('fullpath')), '..');
od = fullfile(r,'build','seg_enc_chain');  if ~isfolder(od), mkdir(od); end
writelines(string(a), fullfile(od,'a.txt'));  writelines(string(max(want,0)), fullfile(od,'d.txt'));
writelines([
"`timescale 1ns/1ns"
"module tb;"
"  reg clk = 0, reset = 1, start = 0; reg a [0:" + (A-1) + "]; reg d [0:" + (numel(want)-1) + "];"
"  integer i = 0, n = 0, bad = 0;"
"  wire idle, in_ready, b, v, enc_ready, eb, ev, el;"
"  wire in_valid = i < " + A + ";"
"  wire seg_ce = enc_ready | ~v;"
"  cb_segment_hdl seg (.clk(clk), .reset(reset), .clk_enable(seg_ce), .start(start), .c(8'd" + s.C + "),"
"    .k(16'd" + s.K + "), .kp(16'd" + s.Kp + "), .tb24(1'b" + double(s.tb24) + "), .in_bit(a[i]), .in_valid(in_valid),"
"    .ce_out(), .idle(idle), .in_ready(in_ready), .out_bit(b), .out_valid(v), .out_last());"
"  ldpc_encoder_hdl enc (.clk(clk), .reset(reset), .clk_enable(1'b1), .start(v), .bg2(1'b0),"
"    .zc(16'd" + s.Zc + "), .in_bit(b), .in_valid(v), .ce_out(), .idle(), .in_ready(enc_ready),"
"    .out_bit(eb), .out_valid(ev), .out_last(el));"
"  always @(posedge clk) if (!reset) begin"
"    if (idle) start <= (i == 0) & ~start;"
"    if (seg_ce & in_ready & in_valid) i <= i + 1;"
"    if (ev) begin if (eb !== d[n]) bad <= bad + 1; n <= n + 1; end"
"    if (n == " + numel(want) + ") begin"
"      if (bad == 0) $display(""CHAIN_PASS %0d bits"", n); else $display(""CHAIN_FAIL %0d"", bad);"
"      $finish; end"
"  end"
"  always #5 clk = ~clk;"
"  initial begin $readmemb(""a.txt"", a); $readmemb(""d.txt"", d); #32 reset = 0; #2000000 $display(""CHAIN_TIMEOUT""); $finish; end"
"endmodule"], fullfile(od,'tb.sv'));
[~, msg] = system(sprintf(['cd "%s" && env -u LD_LIBRARY_PATH verilator --binary --timing -Wno-fatal -Wno-lint ' ...
    '-j 4 --x-assign unique --top-module tb tb.sv "%s"/cb_segment_hdl/*.v "%s"/ldpc_encoder_hdl/*.v ' ...
    '> build.log 2>&1 && ./obj_dir/Vtb'], od, fullfile(r,'rtl'), fullfile(r,'rtl')));
fprintf('%s', msg);
t.verifyTrue(contains(msg, 'CHAIN_PASS'), msg);
end
function p = cfgPorts()
p = {'start',1;'c',8;'k',16;'kp',16;'tb24',1;'in_bit',1;'in_valid',1};
end
function S = sizes(full)
% Columns [A; bgn]: smallest sizes, Kb and CRC switch points, K' = K, 1/2/many code blocks
S = [1 2; 8 1; 24 2; 176 2; 177 2; 544 2; 545 2; 624 2; 625 2; 3824 1; 3824 2; 336 1; ...
     3848 2; 7608 2; 3840 1; 8424 1; 8456 1; 25224 1].';
if full
    S = [S, [1:97:3824; 1+mod(1:40,2)], [3849:8:3857 11448; 1 1 2], [63528 159880 1277992; 1 1 1]];
end
end
function [X, Y] = runSeg(t, S)
[cfg, in, c] = blocks(S);
clear cb_segment_hdl_mex
[Y, X] = runBlocks(@cb_segment_hdl_mex, cfg, in, 5);
o = Y(Y(:,4) == 1, :);
all_ = cellfun(@(x) max(x(:),0), c, 'UniformOutput', false);
t.verifyEqual(o(:,3), vertcat(all_{:}));
ends = cellfun(@(x) repmat(size(x,1), size(x,2), 1), c, 'UniformOutput', false);
t.verifyEqual(find(o(:,5)), cumsum(vertcat(ends{:})));
end
function [X, Y] = runDeseg(t, S)
% Each transport block twice: clean, then with one code block bit wrong and random filler values
S = repelem(S, 1, 2);
[cfg, a, c] = blocks(S);
in = cell(size(c));  cbErr = [];  tbErr = [];
for i = 1:numel(c)
    [K, C] = size(c{i});  Kp = double(cfg{i,3});  w = c{i};  e = zeros(C,1);  bad = mod(i,2) == 0;
    if bad
        r = randi(C);  k = randi(Kp);  w(k,r) = 1 - w(k,r);  e(r) = 1;
        w(Kp+1:K,:) = randi([0 1], K-Kp, C);
        nd = Kp - 24*(C>1);
        a{i} = reshape(w(1:nd,:), [], 1);  a{i} = a{i}(1:S(1,i));
        bad = k <= nd;                               % an error in the CRC24B only leaves the TB good
    end
    in{i} = max(w(:),0);  tbErr = [tbErr; bad]; %#ok<AGROW>
    if C > 1, cbErr = [cbErr; e]; end %#ok<AGROW>
end
clear cb_desegment_hdl_mex
[Y, X] = runBlocks(@cb_desegment_hdl_mex, cfg, in, 9);
o = Y(Y(:,4) == 1, :);
t.verifyEqual(o(:,3), vertcat(a{:}));
t.verifyEqual(find(o(:,5)), cumsum(S(1,:)).');
t.verifyEqual(Y(Y(:,6) == 1, 7), cbErr);
t.verifyEqual(Y(Y(:,8) == 1, 9), double(tbErr));
end
function [cfg, a, c] = blocks(S)
n = size(S,2);  cfg = cell(n,4);  a = cell(1,n);  c = cell(1,n);
for i = 1:n
    a{i} = randi([0 1], S(1,i), 1);
    [c{i}, s] = segment38212(a{i}, S(2,i));
    cfg(i,:) = {uint8(s.C), uint16(s.K), uint16(s.Kp), s.tb24};
end
end
