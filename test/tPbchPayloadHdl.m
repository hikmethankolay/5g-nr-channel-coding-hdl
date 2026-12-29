function tests = tPbchPayloadHdl
%tPbchPayloadHdl pbch_payload_hdl against pbchPayload38212, then its Verilog against the MATLAB trace
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(8,'twister');
end
function testAllSfnAndLmax(t), run(t, 5); end
function testRtl(t)
[X, Y] = run(t, 1);
rtlCheck('pbch_payload_hdl', {'start',1;'sfn',16;'hrf',1;'ext',8;'nssb',8;'ncellid',16;'in_bit',1;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1}, X, Y);
end
function testRx(t), runRx(t, 5); end
function testRxRtl(t)
[X, Y] = runRx(t, 1);
rtlCheck('pbch_payload_rx_hdl', {'start',1;'nssb',8;'ncellid',16;'in_bit',1;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1;'sfn',16;'hrf',1;'ext',8;'crc_ok',1}, X, Y);
end
function [X, Y] = runRx(t, rep)
% All SFN LSBs with all Lmax; every third block has one wrong bit
Lmax = [4 8 10 20 64];  nssb = [0 0 1 2 3];  cfg = {};  in = {};  want = [];
for n = 1:rep
    for lsb = 0:15
        for L = 1:5
            mib = randi([0 1], 24, 1);  x = [bitget(lsb,4:-1:1).'; randi([0 1], 4, 1)];  id = randi([0 1007]);
            b = pbchReference([mib; x], Lmax(L), id);
            if mod(numel(in),3) == 2, k = randi(56);  b(k) = 1 - b(k); end
            p = pbchPayloadDecode38212(b, Lmax(L), id);
            cfg(end+1,:) = {uint8(nssb(L)), uint16(id)};  in{end+1} = b; %#ok<AGROW>
            want = [want; p.mib, repmat([p.sfn p.hrf p.ext*[4;2;1] p.crcOk], 24, 1)]; %#ok<AGROW>
        end
    end
end
clear pbch_payload_rx_hdl_mex
[Y, X] = runBlocks(@pbch_payload_rx_hdl_mex, cfg, in, 9);
t.verifyEqual(Y(Y(:,4) == 1, [3 6:9]), want);
end
function [X, Y] = run(t, rep)
% Every value of the 4 SFN LSBs with every Lmax, other inputs random; cell identities 0 and 1007 included
Lmax = [4 8 10 20 64];  nssb = [0 0 1 2 3];
cfg = {};  in = {};  want = {};
for n = 1:rep
    for sfn = 0:15
        for L = 1:5
            mib = randi([0 1], 24, 1);  s = sfn + 16*randi([0 63]);  hrf = randi([0 1]);  ext = randi([0 7]);
            id = randi([0 1007]);  if sfn == 0, id = 1007*(L > 2); end
            cfg(end+1,:) = {uint16(s), hrf == 1, uint8(ext), uint8(nssb(L)), uint16(id)}; %#ok<AGROW>
            in{end+1} = mib;  want{end+1} = pbchPayload38212(mib, s, hrf, bitget(ext,3:-1:1), Lmax(L), id); %#ok<AGROW>
        end
    end
end
clear pbch_payload_hdl_mex
[Y, X] = runBlocks(@pbch_payload_hdl_mex, cfg, in, 5);
o = Y(Y(:,4) == 1, :);
t.verifyEqual(o(:,3), vertcat(want{:}));
t.verifyEqual(find(o(:,5)), (56:56:size(o,1)).');
end
