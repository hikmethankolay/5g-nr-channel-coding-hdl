function tests = tModels
%tModels Verifies the MATLAB models against the spec equation H*c=0 and 5G Toolbox
tests = functiontests(localfunctions);
end
function setupOnce(~)
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src')); rng(1,'twister');
end
function testLiftingSizes(t)
t.verifyEqual(numel(ldpcLiftingSizes()), 51);
t.verifyError(@() ldpcBaseGraph(1,17), 'ldpc:Zc');
end
function testEncoderAllSizes(t)
for bgn = 1:2
    for Zc = ldpcLiftingSizes()
        [e, Kb, M] = ldpcBaseGraph(bgn, Zc);
        c = randi([0 1], Kb*Zc, 1);
        c(end-randi([0 Zc])+1:end) = -1;                    % fillers
        d = encode38212(c, bgn);
        t.verifyEqual(d, double(nrLDPCEncode(c, bgn)), sprintf('BG%d Z%d', bgn, Zc));
        r = (0:Zc-1).';                                     % H built literally from the spec
        H = sparse(r + Zc*e(:,1).' + 1, mod(r + e(:,3).', Zc) + Zc*e(:,2).' + 1, 1, M*Zc, (Kb+M)*Zc);
        t.verifyFalse(any(mod(H * max([c(1:2*Zc); d],0), 2)));
    end
end
end
function testDecoderNoisyAllSizes(t)
for bgn = 1:2
    for Zc = ldpcLiftingSizes()
        Kb = 22 - 12*(bgn==2);
        c = randi([0 1], Kb*Zc, 1);
        c(end-randi([0 Zc])+1:end) = -1;
        d = encode38212(c, bgn);
        s = 0.6;                                            % QPSK-like noise, well above threshold
        y = 1-2*max(d,0) + s*randn(size(d));
        q = max(min(round(4*y), 31), -31);  q(d<0) = 31;
        [b, ok] = decode38212(q, bgn, 20);
        t.verifyTrue(ok, sprintf('BG%d Z%d', bgn, Zc));
        t.verifyEqual(b, max(c,0), sprintf('BG%d Z%d', bgn, Zc));
    end
end
end
function testDecoderReportsFailure(t)
[~, ok, it] = decode38212(randi([-31 31], 66*64, 1), 1, 5);
t.verifyFalse(ok); t.verifyEqual(it, 5);
end
