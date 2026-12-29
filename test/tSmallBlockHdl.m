function tests = tSmallBlockHdl
%tSmallBlockHdl small_block_encoder_hdl and small_block_decoder_hdl against their models, then the Verilog
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(6,'twister');
end
function testEncoder(t)
clear small_block_encoder_hdl_mex
for K = 1:11
    for Qm = [1 2 4 6 8]
        for E = [1 5 32 randi(300) 24*Qm]
            c = randi([0 1], K, 1);
            t.assertEqual(runOne(@small_block_encoder_hdl_mex, c, K, Qm, E), toSym(smallBlockEncode38212(c, E, Qm)));
        end
    end
end
end
function testDecoderAllMessages(t)
% Noise-free, every message up to K = 8, 256 random messages above
clear small_block_decoder_hdl_mex
for K = 1:11
    for m = [0 2^K-1 randperm(2^K, min(2^K, 256))-1]
        c = bitget(m, 1:K).';  Qm = 2^randi([0 3]);  E = 32;
        f = smallBlockEncode38212(c, E, Qm);  f(f < 0) = c(1);
        t.assertEqual(runOne(@small_block_decoder_hdl_mex, fi(9*(1-2*f),1,6,0), K, Qm, E), c);
    end
end
end
function testDecoderNoisy(t)
% Pure noise, short blocks, and long full-scale blocks that saturate the accumulators
clear small_block_decoder_hdl_mex
for K = 1:11
    for n = 1:30
        Qm = 2*randi([0 4]);  Qm = max(Qm,1);  E = randi(200);
        llr = randi([-32 31], E, 1);
        if n > 25, E = 5000;  llr = min(randi([-10 60], E, 1), 31); end
        [c, ~, Y] = runOne(@small_block_decoder_hdl_mex, fi(llr,1,6,0), K, Qm, E);
        [ref, peak, energy] = smallBlockDecode38212(llr, K, Qm);
        t.assertEqual(c, ref);
        t.assertEqual(unique(Y(Y(:,4) == 1, 6:7), 'rows'), [peak energy]);
    end
end
end
function testRtl(~)
clear small_block_encoder_hdl_mex small_block_decoder_hdl_mex
X = cell(1,110);  Y = X;  Xd = X;  Yd = X;  n = 0;
for r = 1:2
    for K = 1:11
        for Qm = [1 2 4 6 8]
            n = n + 1;  E = randi(150);
            [~, X{n}, Y{n}] = runOne(@small_block_encoder_hdl_mex, randi([0 1],K,1), K, Qm, E);
            llr = randi([-32 31], E, 1);
            if r == 2 && Qm == 4, E = 3000;  llr = 31*ones(E,1); end                    % saturates
            [~, Xd{n}, Yd{n}] = runOne(@small_block_decoder_hdl_mex, fi(llr,1,6,0), K, Qm, E);
        end
    end
end
out = {'idle',1;'in_ready',1;'out',1;'out_valid',1;'out_last',1};
cfg = {'start',1;'k',8;'qm',8;'e',21};
outE = out;  outE(3,:) = {'out_sym',2};  outD = out;  outD(3,:) = {'out_bit',1};
rtlCheck('small_block_encoder_hdl', [cfg; {'in_bit',1;'in_valid',1}], outE, vertcat(X{:}), vertcat(Y{:}));
rtlCheck('small_block_decoder_hdl', [cfg; {'in_llr',6;'in_valid',1}], [outD; {'out_peak',17;'out_energy',32}], vertcat(Xd{:}), vertcat(Yd{:}));
end
function s = toSym(f)
s = f;  s(f < 0) = 1 - f(f < 0);                                    % "x" -1 -> 2, "y" -2 -> 3
end
function [out, X, Y] = runOne(f, in, K, Qm, E)
% One block with random input gaps; start is raised in the first idle cycle, so blocks are back to back
if ~isfi(in), in = in ~= 0; end
idx = 1;  started = false;  X = zeros(4000,6);  m = {};  if contains(func2str(f), 'decoder'), m = {0 0}; end
Y = zeros(4000,5+numel(m));
e = fi(E,0,21,0);
for n = 1:1e5
    v = idx <= numel(in) && rand < 0.8;
    x = in(min(idx,end));
    [y1,y2,y3,y4,y5,m{:}] = f(~started, uint8(K), uint8(Qm), e, x, v);
    X(n,:) = [~started, K, Qm, E, double(x), v];  Y(n,:) = [y1 y2 double(y3) y4 y5 cellfun(@double,m)];
    started = started || y1;
    idx = idx + double(v && y2);
    if y5, break, end
end
assert(y5, 'smallBlock:hang', 'core did not finish');
X = X(1:n,:);  Y = Y(1:n,:);  out = Y(Y(:,4) == 1, 3);
end
