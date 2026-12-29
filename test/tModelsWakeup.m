function tests = tModelsWakeup
%tModelsWakeup Wake-up information models against hand-worked bits of clause 7.4 and nrUCIEncode
tests = functiontests(localfunctions);
end
function setupOnce(~)
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src'));  rng(9,'twister');
end
function testInfoBits(t)
t.verifyEqual([wusInfoBits38212(1,1) wusInfoBits38212(2,1) wusInfoBits38212(4,1)], [1 1 2]);
t.verifyEqual([wusInfoBits38212(1,2) wusInfoBits38212(1,3) wusInfoBits38212(1,4) wusInfoBits38212(4,7)], [2 2 3 5]);
t.verifyError(@() wusInfoBits38212(4,8), 'wus:K');             % 36 codepoints need 6 bits
t.verifyError(@() wusInfoBits38212(3,1), 'wus:nPO');
end
function testCodepoint(t)
% TS 38.213 clause 10.4C: 2 occasions with 3 subgroups each. Codepoints 0..2 and 4..6, 3 and 7 for all subgroups
v = zeros(2,4);
for i = 0:1, for s = 0:3, v(i+1,s+1) = [4 2 1]*wusCodepoint38213(i, s, 2, 3); end, end
t.verifyEqual(v, [0:3; 4:7]);
t.verifyEqual(wusCodepoint38213(2, 0, 4, 1), [1; 0]);          % one subgroup: the occasion itself
t.verifyEqual(wusCodepoint38213(0, 2, 1, 4), [0; 1; 0]);       % c_0 is the most significant bit
t.verifyError(@() wusCodepoint38213(2, 0, 2, 3), 'wus:iPO');
t.verifyError(@() wusCodepoint38213(0, 4, 2, 3), 'wus:subgroup');
end
function testHandWorked(t)
[g, f] = wusEncode38212(1, 3, 1);
t.verifyEqual(g, [0 1 0 1 0 1].');  t.verifyEmpty(f);
[g, f] = wusEncode38212([1;0], 4, 8);                          % f0 = 1 0 1 1, d1 = 0 c0 c1
t.verifyEqual(g, [0 1 1 0 0 1 0 1].');
t.verifyEqual(f, [0 1 0 0 1 0 0 1 0 0 1 0].');
[~, f] = wusEncode38212([1;0;0;1;1], 5, 4);                    % one padding bit, N1 = 6
t.verifyEqual(f, [0 1 0 0 1 1 0 1 0 0].');
[~, f] = wusEncode38212([1;0], 3, 2);                          % no padding for one bit per symbol
t.verifyEqual(f, [1 0 1].');
end
function testAgainstToolbox(t)
for K = 1:5
    for E = [32 56 84 224]
        c = randi([0 1], K, 1);
        g = wusEncode38212(c, E, 1);
        f0 = double(nrUCIEncode(c, E, 'pi/2-BPSK'));
        t.verifyEqual(g(2:2:end), f0);  t.verifyEqual(g(1:2:end), 1-f0);
    end
end
end
function testReceiver(t)
% Every message, soft values with noise and a common offset that the pair difference removes
for K = 1:5
    for m = 0:2^K-1
        c = bitget(m, 1:K).';
        g = wusEncode38212(c, 32, 1);
        y = round(6*(1-2*g) + 5 + 2*randn(64,1));
        t.verifyEqual(wusDecode38212(max(min(y,31),-31), K), c);
    end
end
end
function testSequenceReceiver(t)
% The second block is uncoded, so with r repetitions per bit the error rate per message is known:
% 1 - (1 - Q(sqrt(r)/sigma))^K. The measured rate must agree within 4 standard deviations.
K = 2;  L1 = 4;  E = 8;  sigma = 2;  n = 4000;  bad = 0;       % 16 bits, 8 per information bit
for k = 1:n
    c = randi([0 1], K, 1);
    [~, f1] = wusEncode38212(c, E, L1);
    y = round(4*(1 - 2*f1 + sigma*randn(E*2,1)));
    [~, c1] = wusDecode38212(zeros(2*E,1), K, max(min(y,31),-32), L1);
    bad = bad + ~isequal(c1, c);
end
p = 1 - (1 - erfc(sqrt(8)/sigma/sqrt(2))/2)^K;
t.verifyLessThan(abs(bad/n - p), 4*sqrt(p*(1-p)/n));
for m = 0:31                                                    % every message, with a padding bit
    c = bitget(m, 1:5).';  [g0, f1] = wusEncode38212(c, 32, 4);
    [c0, c1] = wusDecode38212(20*(1-2*g0), 5, 20*(1-2*f1), 4);
    t.verifyEqual([c0 c1], [c c]);
end
end
