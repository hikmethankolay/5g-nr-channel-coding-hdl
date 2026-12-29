function tests = tModelsPolarTx
%tModelsPolarTx Polar construction, encoder, rate matching and UCI segmentation against 5G Toolbox
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'test'));  rng(5,'twister');
end
function testEncodeDownlink(t)
for K = 36:164
    for E = lengths(K, 0)
        c = randi([0 1], K, 1);
        t.assertEqual(polarEncode38212(c,E,9), nrPolarEncode(c,E), sprintf('K%d E%d',K,E));
    end
end
end
function testEncodeUplink(t)
for K = [18:25 31:1023]
    for E = lengths(K, 3*(K<26))
        c = randi([0 1], K, 1);
        t.assertEqual(polarEncode38212(c,E,10), nrPolarEncode(c,E,10,false), sprintf('K%d E%d',K,E));
    end
end
end
function testUplinkK26To30(t)
%Refused by the toolbox. Reference: test/polarLiteral.m, written separately from the text and checked here
%against the toolbox at sizes it accepts
for K = [31:7:80 200 26:30]
    for E = [lengths(K, 0) K+1:K+40 max(60,K):7:250 1024]
        c = randi([0 1], K, 1);  m = sprintf('K%d E%d',K,E);
        [f, d] = polarLiteral(c, E, true);
        if K > 30, t.assertEqual(f, nrRateMatchPolar(nrPolarEncode(c,E,10,false), K, E, true), m); end
        t.assertEqual(polarEncode38212(c,E,10), d, m);
        t.assertEqual(rateMatchPolar38212(d,K,E,true), f, m);
        if K > 30 || E < 60, continue, end
        c(end-10:end) = crcOf(c(1:end-11));               % any payload with CRC11 through the list decoder
        q = rateRecoverPolar38212(20*(1-2*rateMatchPolar38212(polarEncode38212(c,E,10),K,E,true)), K, numel(d), true);
        [b, ok] = polarDecode38212(q, K, E, 1);
        t.assertTrue(ok, m);  t.assertEqual(b, c, m);
    end
end
end
function p = crcOf(a)
c = crc38212(a, '11');  p = c(end-10:end);
end
function testParityCheckAllE(t)
%The parity check positions depend on E only through N, puncturing and the E-K+3 > 192 rule
for K = 18:25
    for E = K+3:600
        c = randi([0 1], K, 1);
        t.assertEqual(polarEncode38212(c,E,10), nrPolarEncode(c,E,10,false), sprintf('K%d E%d',K,E));
    end
end
end
function testRateMatch(t)
for nMax = [9 10]
    Ks = [18:25 31:7:1023 1023];
    if nMax == 9, Ks = 36:164; end
    for K = Ks
        for E = lengths(K, 3*(K<26 && nMax==10))
            N = polarConstruct38212(K, E, nMax);
            d = randi([0 1], N, 1);  r = randi([-9 9], E, 1);
            for iBIL = [false true]
                if ~iBIL && K < 36, continue, end                 % refused by the toolbox
                m = sprintf('K%d E%d N%d iBIL%d',K,E,N,iBIL);
                t.assertEqual(rateMatchPolar38212(d,K,E,iBIL), nrRateMatchPolar(d,K,E,iBIL), m);
                t.assertEqual(rateRecoverPolar38212(r,K,N,iBIL,1e20), nrRateRecoverPolar(r,K,N,iBIL), m);
            end
        end
    end
end
end
function testRecoverClipping(t)
%One position repeated: order of arrival matters once a sum has been clipped
N = 64;  E = 192;  f = zeros(E,1);  f([1 N+1 2*N+1]) = [31 5 -10];
d = rateRecoverPolar38212(f, 18, N, false);
t.verifyEqual(d(1), 21);                                         % not 31+5-10 = 26
f([1 N+1 2*N+1]) = [-32 -5 10];
d = rateRecoverPolar38212(f, 18, N, false);
t.verifyEqual(d(1), -22);
d = rateRecoverPolar38212(zeros(60,1), 40, N, false);            % shortened
t.verifyEqual(d, 31*double(ismember((0:63).', [60:63].'))); %#ok<NBRAK2>
end
function testUciChain(t)
%Segmentation, CRC, encoder and rate matching together against nrUCIEncode
for A = [12:40 100:37:1706 359:361 1012:1014 1706]
    for E = [randi([2*A+60, 16384], 1, 3), 1087, 1088]
        C = 1 + (A >= 1013 || (A >= 360 && E >= 1088));
        if A/C + 14 > floor(E/C) || floor(E/C) > 8192, continue, end
        a = randi([0 1], A, 1);
        c = segmentUci38212(a, E);
        t.assertEqual(size(c,2), C);
        g = zeros(E,1);  Er = floor(E/C);
        for r = 1:C
            d = polarEncode38212(c(:,r), Er, 10);
            g((r-1)*Er+1:r*Er) = rateMatchPolar38212(d, size(c,1), Er, true);
        end
        t.assertEqual(g, nrUCIEncode(a,E), sprintf('A%d E%d',A,E));
    end
end
end
function E = lengths(K, nPC)
%Shortest, random short, random long and longest output length, and the 7/16 and 9/16 rate limits
E = [K+nPC, randi([K+nPC, 3*K]), randi([K+nPC, 8192]), 8192, ceil(K*16/7)+(-1:0), ceil(K*16/9)+(0:1)];
end
