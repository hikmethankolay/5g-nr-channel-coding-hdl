function tests = tModelsUci
%tModelsUci Small block code and UL-SCH/UCI multiplexing models against 5G Toolbox
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'test'));  rng(5,'twister');
end
function testEncode(t)
mods = {'pi/2-BPSK','QPSK','16QAM','64QAM','256QAM'};  qms = [1 2 4 6 8];
for K = 1:11
    msg = mod(floor((0:2^K-1) ./ 2.^(0:K-1).'), 2);
    for im = 1:5
        E = qms(im)*randi([ceil(max(K,8)/qms(im)) 40]);
        f = smallBlockEncode38212(msg, E, qms(im));
        for n = 1:2^K
            t.assertEqual(f(:,n), double(nrUCIEncode(msg(:,n), E, mods{im})), sprintf('K%d %s E%d', K, mods{im}, E));
        end
    end
end
end
function testDecodeNoiseFree(t)
for K = 1:11
    msg = mod(floor((0:2^K-1) ./ 2.^(0:K-1).'), 2);
    for Qm = [1 2 4 6 8]
        for E = [32 96 500]*(1 + (Qm-1)*(K <= 2))
            f = smallBlockEncode38212(msg, E, Qm);
            llr = randi([1 31], size(f)) .* (1 - 2*f);
            llr(f == -1) = randi([-31 31], nnz(f == -1), 1);        % "x" is noise to the decoder
            [i, n] = find(f == -2);
            llr(f == -2) = 5*(1 - 2*msg(1,n)).' + 0*i;              % "y" repeats c_0
            t.assertEqual(smallBlockDecode38212(llr, K, Qm), msg, sprintf('K%d Qm%d E%d', K, Qm, E));
        end
    end
end
end
function testDecodeNoisy(t)
% Same soft bits into both decoders. A tie has several maximum-likelihood answers: nrUCIDecode returns all.
mods = {'pi/2-BPSK','QPSK','16QAM','64QAM','256QAM'};  qms = [1 2 4 6 8];  wrong = 0;
for K = 1:11
    for n = 1:150
        im = randi(5);  E = qms(im)*ceil((24 + randi(60))/qms(im));
        c = randi([0 1], K, 1);
        f = smallBlockEncode38212(c, E, qms(im));
        f(f == -2) = c(1);  f(f == -1) = randi([0 1], nnz(f == -1), 1);
        llr = max(min(round(4*(1 - 2*f) + 6*randn(E,1)), 31), -31);
        ref = double(nrUCIDecode(llr, K, mods{im}));
        got = smallBlockDecode38212(llr, K, qms(im));
        t.assertTrue(ismember(got.', ref.', 'rows'), sprintf('K%d %s E%d', K, mods{im}, E));
        wrong = wrong + ~isequal(got, c);
    end
end
t.verifyGreaterThan(wrong, 50);                                     % the noise really caused errors
end
function testMultiplex(t)
% [HARQ-ACK, CSI part 1, CSI part 2] information bits, with and without UL-SCH. Every case is compared with
% the literal loops of the clause, and with nrULSCHMultiplex unless the UCI of the first hop overruns it.
cases = [0 0 0; 1 0 0; 2 0 0; 4 0 0; 0 5 0; 0 20 30; 1 9 0; 2 8 0; 1 9 5; 2 30 30; 12 20 0; 30 20 40];
same = 0;  overrun = 0;  differs = 0;  refused = 0;
for data = [true false]
    for o = cases.'
        if ~data && o(2) == 0, continue, end                        % UCI-only PUSCH always has CSI part 1
        if ~data && o(3) == 0, o(1) = max(o(1), 2); end             %#ok<FXSET> padded, clause 6.3.2.1.1
        for n = 1:100
            [p, G, pusch, tcr, tbs, cw] = ulschCase(o(1), o(2), o(3), data, 52);
            u = randi([0 1], G(1), 1);
            a = randi([-2 1], G(2), 1);  c1 = randi([-2 1], G(3), 1);  c2 = randi([0 1], G(4), 1);
            try
                g = ulschMultiplex38212(p, u, a, c1, c2);
            catch e
                t.assertEqual(e.identifier, 'ulschMux:overflow');  refused = refused + 1;
                t.assertError(@() ulschLiteral(p, u, a, c1, c2), 'ulschMux:overflow');
                continue
            end
            t.assertEqual(g, ulschLiteral(p, u, a, c1, c2), mat2str([o.' data]));
            uAll = int8(u);
            if numel(tbs) == 2
                r = nrULSCHInfo(pusch, tcr, tbs, o(1), o(2), o(3));
                uAll = {zeros(r.GULSCH(1),1,'int8'), zeros(r.GULSCH(2),1,'int8')};  uAll{cw} = int8(u);
            end
            [ref, info] = nrULSCHMultiplex(pusch, tcr, tbs, uAll, a, c1, c2);
            if iscell(ref), t.assertEqual(info.QUCI+1, cw);  ref = ref{cw}; end
            if hopOverrun(p, G)
                overrun = overrun + 1;  differs = differs + ~isequal(g, double(ref));
            else
                t.assertEqual(g, double(ref), mat2str([o.' data]));  same = same + 1;
            end
        end
    end
end
fprintf('multiplexer: %d configurations equal to nrULSCHMultiplex; first hop overrun in %d, %d of them differ; %d do not fit\n', ...
    same, overrun, differs, refused);
t.verifyGreaterThan(same, 1800);
end
function yes = hopOverrun(p, G)
% True if the first hop has fewer elements after its DM-RS than half of the HARQ-ACK or reserved elements
yes = false;
if p.nHop1 == 0, return, end
k = find(p.dmrs, 1);  l = k - 1 + find(~p.dmrs(k:end), 1);
m = p.mUlsch .* ~p.dmrs;  s = ulschPlace38212(p, G(2:4));
yes = any(s.multi) || sum(m(l:p.nHop1)) < floor(max(G(2), p.gAckRvd*(p.oAck <= 2))/p.nlqm/2);
end
function testMultiplexCgUci(t)
% CG-UCI or UTO-UCI alone (o_ACK = 0) and jointly coded with HARQ-ACK, against the literal loops only
n = 0;  nOver = 0;
for o = [0 0 0; 0 5 0; 0 20 30; 1 0 0; 2 20 30; 30 20 40].'
    for k = 1:100
        [p, G] = ulschCase(18 + o(1), o(2), o(3), true, 52);        % lengths of an 18 bit CG-UCI
        p.cg = true;  p.oAck = o(1);
        in = {randi([0 1],G(1),1), randi([0 1],G(2),1), randi([0 1],G(3),1), randi([0 1],G(4),1)};
        try
            g = ulschMultiplex38212(p, in{:});
        catch e
            t.assertEqual(e.identifier, 'ulschMux:overflow');  continue
        end
        t.assertEqual(g, ulschLiteral(p, in{:}));
        n = n + 1;  nOver = nOver + any(ulschPlace38212(p, G(2:4)).multi);
    end
end
fprintf('multiplexer with CG-UCI: %d configurations equal to the literal loops, %d with overrun\n', n, nOver);
t.verifyGreaterThan(n, 550);
p = struct('mUlsch',12*ones(1,6),'dmrs',(1:6)==2,'nlqm',2,'nHop1',0,'oAck',0,'gAckRvd',0,'ulsch',false,'cg',true);
in = {zeros(0,1), randi([0 1],26,1), randi([0 1],10,1), randi([0 1],84,1)};
t.verifyEqual(ulschMultiplex38212(p, in{:}), ulschLiteral(p, in{:}));     % without UL-SCH: defined without hopping
p.nHop1 = 3;
t.verifyError(@() ulschMuxConfig38212(p, [26 10 84]), 'ulschMux:cg');
end
