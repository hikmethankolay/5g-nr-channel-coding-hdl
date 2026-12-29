function tests = tPolarTxHdl
%tPolarTxHdl polar_encoder_hdl, polar_ratematch_hdl and polar_raterecover_hdl against the models,
%   then their Verilog against the MATLAB traces
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(7,'twister');
end
function testEncoder(t)
C = [configs(9, 36:164, 3, 0); configs(10, 18:25, 60, 0); configs(10, [31:9:1023 1023], 2, 0)];
C = [C; configs(10, 26:30, 12, 0)];                               % refused by the toolbox, see tModelsPolarTx
K = repelem(18:25, 2).';                                         % both sides of E-K+3 > 192
C = [C; K, K + repmat([189;190], 8, 1), K*[0 0] + [10 0]];
encoderCheck(t, C, 0.1);
end
function testRateMatch(t)
C = matchConfigs();
rateMatchCheck(t, C, 0.1);
end
function testRateRecover(t)
C = matchConfigs();
rateRecoverCheck(t, C, 0);                                       % without gaps, or no hazard occurs
rateRecoverCheck(t, C, 0.1);
end
function testRtlEncoder(t)
C = [configs(9, [36 100 164], 2, 0); configs(10, [18 21 25], 4, 0); configs(10, [26 30 31 200 500 1023], 2, 0)];
[X,Y] = encoderCheck(t, C, 0.1);
rtlCheck('polar_encoder_hdl', {'start',1;'k',16;'e',16;'nmax10',1;'in_bit',1;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1}, X, Y);
end
function testRtlRateMatch(t)
C = rtlConfigs();
[X,Y] = rateMatchCheck(t, C, 0.1);
rtlCheck('polar_ratematch_hdl', {'start',1;'k',16;'e',16;'nmax10',1;'ibil',1;'in_bit',1;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1}, X, Y);
end
function testRtlRateRecover(t)
C = rtlConfigs();
[X,Y] = rateRecoverCheck(t, C, 0.1);
[X2,Y2] = rateRecoverCheck(t, C, 0);
rtlCheck('polar_raterecover_hdl', {'start',1;'k',16;'e',16;'nmax10',1;'ibil',1;'in_soft',6;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_soft',6;'out_valid',1;'out_last',1}, X, Y);
rtlCheck('polar_raterecover_hdl', {'start',1;'k',16;'e',16;'nmax10',1;'ibil',1;'in_soft',6;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_soft',6;'out_valid',1;'out_last',1}, X2, Y2);
end

function [X,Y] = encoderCheck(t, C, gap)
clear polar_encoder_hdl_mex
n = size(C,1);  cfg = cell(n,3);  in = cell(n,1);  ref = cell(n,1);
for b = 1:n
    c = randi([0 1], C(b,1), 1);  in{b} = c == 1;
    cfg(b,:) = {uint16(C(b,1)), uint16(C(b,2)), C(b,3) == 10};
    ref{b} = polarEncode38212(c, C(b,2), C(b,3));
end
[o,X,Y] = runPolarBlocks(@polar_encoder_hdl_mex, cfg, in, gap);
compare(t, o, ref, C);
end
function [X,Y] = rateMatchCheck(t, C, gap)
clear polar_ratematch_hdl_mex
n = size(C,1);  cfg = cell(n,4);  in = cell(n,1);  ref = cell(n,1);
for b = 1:n
    d = randi([0 1], polarConstruct38212(C(b,1),C(b,2),C(b,3)), 1);  in{b} = d == 1;
    cfg(b,:) = {uint16(C(b,1)), uint16(C(b,2)), C(b,3) == 10, C(b,4) == 1};
    ref{b} = rateMatchPolar38212(d, C(b,1), C(b,2), C(b,4) == 1);
end
[o,X,Y] = runPolarBlocks(@polar_ratematch_hdl_mex, cfg, in, gap);
compare(t, o, ref, C);
end
function [X,Y] = rateRecoverCheck(t, C, gap)
clear polar_raterecover_hdl_mex
n = size(C,1);  cfg = cell(n,4);  in = cell(n,1);  ref = cell(n,1);
for b = 1:n
    f = randi([-32 31], C(b,2), 1);  in{b} = fi(f,1,6,0);
    cfg(b,:) = {uint16(C(b,1)), uint16(C(b,2)), C(b,3) == 10, C(b,4) == 1};
    ref{b} = rateRecoverPolar38212(f, C(b,1), polarConstruct38212(C(b,1),C(b,2),C(b,3)), C(b,4) == 1);
end
[o,X,Y] = runPolarBlocks(@polar_raterecover_hdl_mex, cfg, in, gap);
compare(t, o, ref, C);
end
function compare(t, o, ref, C)
for b = 1:numel(o)
    t.assertEqual(o{b}, ref{b}, sprintf('block %d: K%d E%d nMax%d', b, C(b,1:3)));
end
fprintf('%d blocks equal\n', numel(o));
end
function C = configs(nMax, Ks, nE, iBIL)
%[K E nMax iBIL], random E below 1200 and up to 8192, and the shortest E
C = zeros(0,4);
for K = Ks
    nPC = 3*(K < 26 && nMax == 10);
    E = [K+nPC, randi([K+nPC, max(1200,2*K)], 1, nE-1), randi([K+nPC 8192])];
    C = [C; [K+0*E; E; nMax+0*E; iBIL+0*E].']; %#ok<AGROW>
end
end
function C = matchConfigs()
C = [configs(9, 36:4:164, 5, 0); configs(9, 36:8:164, 3, 1); configs(10, 18:30, 8, 1); ...
     configs(10, [31:31:1023 1023], 3, 1); 1023 8192 10 1; 56 864 9 0; 18 8192 10 1; 164 8192 9 0; hazards()];
end
function C = rtlConfigs()
C = [56 864 9 0; 36 36 9 0; 164 216 9 0; 40 108 9 1; 18 21 10 1; 20 300 10 1; 25 1500 10 1; ...
     26 40 10 1; 28 700 10 1; 30 41 10 1; 31 40 10 1; 200 700 10 1; 1023 1024 10 1; 600 1023 10 1; 500 3000 10 1; hazards()];
end
function C = hazards()
%Repetitions that hit one position twice within one or two transfers, where the memory still
%   holds the old sum
C = [18 277 10 1; 18 280 10 1; 300 1026 10 1; 300 1030 10 1; 300 1072 10 1];
h = false(1,2);
for c = C.'
    a = rateMatchPolarIndex(polarConstruct38212(c(1),c(2),10), c(1), c(2), true);
    h = h | [any(diff(a) == 0), any(a(1:end-2) == a(3:end))];
end
assert(all(h), 'no hazard case left');
end
