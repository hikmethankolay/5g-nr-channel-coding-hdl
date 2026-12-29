function tests = tModelsCrcSegPbch
%tModelsCrcSegPbch crc38212, segment38212, selectBaseGraph38212, pbchPayload38212 against 5G Toolbox
tests = functiontests(localfunctions);
end
function setupOnce(~)
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src'), fileparts(mfilename('fullpath')));  rng(5,'twister');
end
function testCrcAllPolynomials(t)
for poly = {'24A','24B','24C','16','11','6'}
    for A = [1:40 100 1706 8424]
        a = randi([0 1], A, 1);
        b = crc38212(a, poly{1});
        t.verifyEqual(b, double(nrCRCEncode(a, poly{1})), sprintf('%s A%d', poly{1}, A));
        [~,p] = crc38212(b, poly{1});
        t.verifyFalse(any(p));
        k = randi(numel(b));  b(k) = 1 - b(k);
        [~,p] = crc38212(b, poly{1});
        t.verifyTrue(any(p));
    end
end
t.verifyError(@() crc38212(1,'8'), 'crc38212:poly');
end
function testCrcDciOnes(t)
for A = 12:140
    a = randi([0 1], A, 1);
    b = double(nrCRCEncode([ones(24,1); a], '24C'));     % clause 7.3.2 literally
    t.verifyEqual(crc38212(a, '24C', true), b(25:end));
end
end
function testSegmentationAllTbs(t)
[A, R] = allTbs();
for i = 1:numel(A)
    info = nrDLSCHInfo(A(i), R(i));
    bgn = selectBaseGraph38212(A(i), R(i));
    s = segmentConfig38212(A(i), bgn);
    t.verifyEqual([bgn s.C s.Zc s.K s.K-s.Kp 16+8*s.tb24], ...
        double([info.BGN info.C info.Zc info.K info.F info.L]), sprintf('A%d', A(i)));
end
t.verifyEqual(selectBaseGraph38212(292,0.9), 2);   t.verifyEqual(selectBaseGraph38212(293,0.9), 1);
t.verifyEqual(selectBaseGraph38212(3824,0.67), 2); t.verifyEqual(selectBaseGraph38212(3825,0.67), 1);
t.verifyEqual(selectBaseGraph38212(1e5,0.25), 2);  t.verifyEqual(selectBaseGraph38212(1e5,0.2501), 1);
t.verifyError(@() segmentConfig38212(8425,1), 'segment:size');
end
function testSegmentationBits(t)
A = [1:16:3824, 3825:8:8424];  A(2,:) = 0;                % single code block, any size
[S, R] = allTbs();
A = [A, [S(S > 3824); R(S > 3824)]];
A = A(:, [1:20:end, end]);
for i = 1:size(A,2)
    for bgn = 1:2
        a = randi([0 1], A(1,i), 1);
        if A(1,i) > 3824, crc = '24A'; else, crc = '16'; end
        try s = segmentConfig38212(A(1,i), bgn); catch e  % size not valid for this base graph
            t.verifyEqual(e.identifier, 'segment:size');  continue
        end
        c = segment38212(a, bgn);
        t.verifyEqual(size(c), [s.K s.C]);
        t.verifyEqual(c, double(nrCodeBlockSegmentLDPC(nrCRCEncode(a,crc), bgn)), ...
            sprintf('A%d BG%d', A(1,i), bgn));
    end
end
end
function testCbgSchedule(t)
% C = 11 blocks in 4 groups: 3 3 3 2, group 0 is the MSB of CBGTI
[s, p] = cbgConfig38212(11, 4, 5);                       % 0101: groups 1 and 3
t.verifyEqual(find(s), [4 5 6 10 11].');
t.verifyEqual(cellfun(@double, p), [11 3 2 3 80]);       % c k1 k2 m1, 0101 0000
t.verifyEqual(cbgConfig38212(3, 8, 160), [true; false; true]);   % fewer blocks than groups: 1010 0000
t.verifyEqual(cbgConfig38212(8, 4, 8), (1:8).' <= 2);
t.verifyError(@() cbgConfig38212(8, 3, 1), 'cbg:N');
end
function testConcatenation(t)
t.verifyEqual(concatenate38212({[1;0],1,[0;0;1]}), [1;0;1;0;0;1]);
end
function testPbchAgainstToolbox(t)
% Polar coding with E = 864 > N = 512 is one to one, so equal codewords mean equal 56 bits
for Lmax = [4 8 64]
    for n = 1:200
        mib = randi([0 1], 24, 1);  sfn = randi([0 1023]);  hrf = randi([0 1]);  id = randi([0 1007]);
        if Lmax == 64, x = randi([0 63]);  ext = bitget(x, 6:-1:4);      % SS/PBCH block index
        else,          x = randi([0 31]);  ext = [bitget(x,5) 0 0];      % k_SSB
        end
        b = pbchPayload38212(mib, sfn, hrf, ext, Lmax, id);
        t.verifyEqual(double(nrRateMatchPolar(nrPolarEncode(b,864), 56, 864)), ...
            nrBCH(mib, sfn, hrf, Lmax, x, id));
    end
end
end
function testPbchAgainstClause(t)
% All Lmax, all values of the timing bits, against the step by step transcription in pbchReference
for Lmax = [4 8 10 20 64]
    for n = 0:255                                         % 4 SFN LSBs, half frame bit, ext
        x = bitget(n, 8:-1:1).';  mib = randi([0 1], 24, 1);  id = randi([0 1007]);
        sfn = 2.^(9:-1:0) * [mib(2:7); x(1:4)];
        b = pbchPayload38212(mib, sfn, x(5), x(6:8), Lmax, id);
        t.verifyEqual(b, pbchReference([mib; x], Lmax, id), sprintf('Lmax%d n%d', Lmax, n));
        p = pbchPayloadDecode38212(b, Lmax, id);
        t.verifyTrue(p.crcOk);
        t.verifyEqual([p.mib; p.sfn; p.hrf; p.ext.'], [mib; sfn; x(5:8)]);
        k = randi(56);  b(k) = 1 - b(k);
        t.verifyFalse(getfield(pbchPayloadDecode38212(b, Lmax, id), 'crcOk'));
    end
end
end
function testPbchDecodeAgainstToolbox(t)
% Codewords of nrBCH through the toolbox polar decoder, fields against nrBCHDecode
for Lmax = [4 8 64]
    for n = 1:20
        mib = randi([0 1], 24, 1);  hrf = randi([0 1]);  id = randi([0 1007]);  lsb = randi([0 15]);
        x = randi([0 31 + 32*(Lmax==64)]);
        cw = nrBCH(mib, 2.^(9:-1:0) * [mib(2:7); bitget(lsb,4:-1:1).'], hrf, Lmax, x, id);
        dec = nrPolarDecode(nrRateRecoverPolar(1-2*cw, 56, 512), 56, 864, 8);
        p = pbchPayloadDecode38212(double(dec), Lmax, id);
        [~, err, tb, sfn4, hrf2, msb] = nrBCHDecode(1-2*cw, 8, Lmax, id);
        t.verifyTrue(p.crcOk);  t.verifyEqual(double(err), 0);
        t.verifyEqual(p.mib, double(tb));
        t.verifyEqual(mod(p.sfn,16), double(bit2int(sfn4, 4)));
        t.verifyEqual(p.hrf, double(hrf2));
        if Lmax == 64, got = bitget(p.ssbIndexMsb, 3:-1:1).'; else, got = p.kssbMsb; end
        t.verifyEqual(got, double(msb));
    end
end
end
function [A, R] = allTbs()
% Transport block sizes of TS 38.214 for all layers, PRB counts and a spread of code rates
A = [];  R = [];
for q = {'QPSK','16QAM','64QAM','256QAM'}
    for r = [0.12 0.19 0.25 0.30 0.44 0.60 0.67 0.75 0.85 0.93]
        for nl = 1:4
            a = arrayfun(@(p) nrTBS(q{1}, nl, p, 156, r), [1:12 15:20:273 273]);
            A = [A a];  R = [R r*ones(size(a))]; %#ok<AGROW>
        end
    end
end
[~, i] = unique([A.' R.'], 'rows');  A = A(i);  R = R(i);
end
