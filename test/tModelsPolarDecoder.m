function tests = tModelsPolarDecoder
%tModelsPolarDecoder polarDecode38212 against blocks encoded by 5G Toolbox
tests = functiontests(localfunctions);
end
function setupOnce(~)
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src'));  rng(4,'twister');
end
function testNoiseFree(t)
% Uplink and downlink over K and E: puncturing, shortening, repetition, parity check bits, N = 32..1024
S = {0, 18:25; 1, [31 40 56 100 164 300 500 864 1013]; 2, 56; 3, [36 40 56 64 100 140 164]};
Ns = [];
for r = 1:4
    for K = S{r,2}
        for E = unique(round([K+3, K*[1.2 1.5 2 2.3 3 5 9], 432 864]))
            if E < K+3 || E < 25 || E > 8192, continue, end
            [x, c, rnti, N, ul] = encodeBlock(K, E, S{r,1});
            l = nrRateRecoverPolar(31*x, K, N, ul);
            [b, ok] = polarDecode38212(max(min(l,31),-31), K, E, S{r,1}, rnti);
            t.verifyEqual(b, c, sprintf('K%d E%d crc%d', K, E, S{r,1}));
            t.verifyTrue(ok);
            Ns(end+1) = N; %#ok<AGROW>
        end
    end
end
t.verifyEqual(unique(Ns), 2.^(5:10));
end
function testCorrectsErrors(t)
% Every block has raw channel errors; the list decoder must remove them all
for r = {[20 100 0], [100 300 1], [500 1024 1], [56 864 2], [64 216 3]}
    K = r{1}(1);  E = r{1}(2);
    for n = 1:20
        [x, c, rnti, N, ul] = encodeBlock(K, E, r{1}(3));
        y = x + 0.6*randn(E,1);
        t.assertTrue(any((y < 0) ~= (x < 0)));
        l = nrRateRecoverPolar(8*y, K, N, ul);
        [b, ok] = polarDecode38212(max(min(round(l),31),-31), K, E, r{1}(3), rnti);
        t.verifyEqual(b, c);  t.verifyTrue(ok);
    end
end
end
function testReportsFailure(t)
% Pure noise and a wrong RNTI must not pass the 24 bit CRC
for n = 1:20
    [~, ok] = polarDecode38212(randi([-31 31], 256, 1), 64, 256, 3, 1);
    t.verifyFalse(ok);
    [x, ~, rnti] = encodeBlock(64, 256, 3);
    [~, ok] = polarDecode38212(31*x, 64, 256, 3, bitxor(rnti, 1));
    t.verifyFalse(ok);
end
t.verifyError(@() polarDecode38212(zeros(100,1), 64, 256, 3), 'polar:llr');
end
function [x, c, rnti, N, ul] = encodeBlock(K, E, crcSel)
% x: E-by-1 +-1 symbols after rate matching
P = {'6','11','24C','24C'};  L = [6 11 24 24];  ul = crcSel < 2;
rnti = randi([0 65535]) * (crcSel == 3);
ones24 = ones(24*(crcSel == 3), 1);
c = double(nrCRCEncode([ones24; randi([0 1], K-L(crcSel+1), 1)], P{crcSel+1}, rnti));
c = c(numel(ones24)+1:end);
if ul, d = nrPolarEncode(c, E, 10, false); else, d = nrPolarEncode(c, E); end
N = numel(d);
x = 1 - 2*double(nrRateMatchPolar(d, K, E, ul));
end
