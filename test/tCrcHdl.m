function tests = tCrcHdl
%tCrcHdl crc_hdl against crc38212, then its Verilog against the MATLAB trace
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(6,'twister');
end
function testGenerateAndCheck(t), run(t, [1:40 100 3840 8424]); end
function testRtl(t)
[X, Y] = run(t, [1:9 23:26 140 1706]);
rtlCheck('crc_hdl', {'start',1;'poly',8;'check',1;'in_bit',1;'in_valid',1;'in_last',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1;'out_err',1}, X, Y);
end
function [X, Y] = run(t, sizes)
% Every polynomial and size: generate, check the good word, check a word with one wrong bit
name = {'24A','24B','24C','16','11','6','24C'};
cfg = {};  in = {};  want = {};  err = [];
for A = sizes
    for p = 0:6
        a = randi([0 1], A, 1);  b = crc38212(a, name{p+1}, p == 6);
        w = b;  k = randi(numel(b));  w(k) = 1 - w(k);
        cfg = [cfg; {uint8(p) false; uint8(p) true; uint8(p) true}]; %#ok<AGROW>
        in = [in {a b w}];  want = [want {b b w}];  err = [err 0 0 1]; %#ok<AGROW>
    end
end
in = cellfun(@(x) [x, (1:numel(x)).' == numel(x)], in, 'UniformOutput', false);
clear crc_hdl_mex
[Y, X] = runBlocks(@crc_hdl_mex, cfg, in, 6);
o = Y(Y(:,4) == 1, :);
t.verifyEqual(o(:,3), vertcat(want{:}));
t.verifyEqual(find(o(:,5)), cumsum(cellfun(@numel, want)).');
t.verifyEqual(o(o(:,5) == 1, 6), err.');
end
