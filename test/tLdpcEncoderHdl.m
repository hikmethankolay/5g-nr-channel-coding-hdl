function tests = tLdpcEncoderHdl
%tLdpcEncoderHdl ldpc_encoder_hdl against encode38212, then its Verilog against the MATLAB trace
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(3,'twister');
end
function testAllSizes(t)
clear ldpc_encoder_hdl_mex
for bgn = 1:2
    for Zc = ldpcLiftingSizes()
        c = randi([0 1], (22-12*(bgn==2))*Zc, 1);  c(end-randi([0 Zc])+1:end) = -1;
        o = runCore(@ldpc_encoder_hdl_mex, {bgn==2, uint16(Zc)}, max(c,0));
        t.verifyEqual(o, max(encode38212(c,bgn),0), sprintf('BG%d Z%d', bgn, Zc));
    end
end
end
function testRtl(~)
clear ldpc_encoder_hdl_mex
X = {};  Y = {};
for Zc = [ldpcLiftingSizes() 384]
    for bgn = 1:2
        if Zc > 60 && ~ismember(Zc, [208 240 288 320 352 384]), continue, end
        [~,~,X{end+1},Y{end+1}] = runCore(@ldpc_encoder_hdl_mex, {bgn==2, uint16(Zc)}, ...
            randi([0 1], (22-12*(bgn==2))*Zc, 1)); %#ok<AGROW>
    end
end
rtlCheck('ldpc_encoder_hdl', {'start',1;'bg2',1;'zc',16;'in_bit',1;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1}, vertcat(X{:}), vertcat(Y{:}));
end
