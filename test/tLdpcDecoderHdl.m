function tests = tLdpcDecoderHdl
%tLdpcDecoderHdl ldpc_decoder_hdl against decode38212, then its Verilog against the MATLAB trace
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(4,'twister');
end
function [q, c] = noisyBlock(bgn, Zc, s)
c = randi([0 1], (22-12*(bgn==2))*Zc, 1);  c(end-randi([0 Zc])+1:end) = -1;
d = encode38212(c, bgn);
q = max(min(round(4*(1-2*max(d,0) + s*randn(size(d)))), 31), -31);  q(d<0) = 31;
end
function check(t, bgn, Zc, q, it)
[b, ok, n] = decode38212(q, bgn, it);
[o, info] = runCore(@ldpc_decoder_hdl_mex, {bgn==2, uint16(Zc), uint8(it)}, q);
id = sprintf('BG%d Z%d', bgn, Zc);
t.verifyEqual(o, b, id);
t.verifyEqual([info.ok info.iter], double([ok n]), id);
end
function testAllSizes(t)
clear ldpc_decoder_hdl_mex
for bgn = 1:2
    for Zc = ldpcLiftingSizes()
        check(t, bgn, Zc, noisyBlock(bgn, Zc, 0.8), 8);       % converges after several iterations
    end
end
end
function testNearAndBelowThreshold(t)
clear ldpc_decoder_hdl_mex
for Zc = [2 7 36 104 384]
    for s = [1.1 1.6]
        check(t, 1, Zc, noisyBlock(1, Zc, s), 5);
        check(t, 2, Zc, noisyBlock(2, Zc, s), 5);
    end
    check(t, 1, Zc, randi([-31 31], 66*Zc, 1), 3);            % garbage must not hang or "pass"
end
end
function testRtl(~)
clear ldpc_decoder_hdl_mex
X = {};  Y = {};
for z = [2 1; 3 2; 5 1; 7 2; 9 1; 11 2; 13 1; 15 2; 36 1; 64 2; 104 1; 384 2; 384 1; 6 1].'
    [~,~,X{end+1},Y{end+1}] = runCore(@ldpc_decoder_hdl_mex, {z(2)==2, uint16(z(1)), uint8(6)}, ...
        noisyBlock(z(2), z(1), 1.0)); %#ok<AGROW>
end
rtlCheck('ldpc_decoder_hdl', {'start',1;'bg2',1;'zc',16;'max_iter',8;'llr',6;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1;'parity_ok',1;'iters',8}, ...
    vertcat(X{:}), vertcat(Y{:}));
end
