function tests = tUlschDemuxHdl
%tUlschDemuxHdl ulschDemultiplex38212 against ulschMultiplex38212 and 5G Toolbox, ulsch_demux_hdl against
%   the model for PUSCH and PUCCH, then its Verilog against the MATLAB trace
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(9,'twister');
end
function testByHand(t)
% One symbol of 6 elements after the DM-RS: 3 reserved, 2 punctured by HARQ-ACK. Values are 10*element + bit
p = struct('mUlsch',[0 6],'dmrs',[true false],'nlqm',2,'nHop1',0,'oAck',1,'gAckRvd',6,'ulsch',true);
r = reshape(10*(1:6) + [1;2], [], 1);
[u, a, c1, c2] = ulschDemultiplex38212(p, [4 4 0], r);           % reserved 1 3 5, CSI part 1 on 2 4, HARQ-ACK on 1 3
t.verifyEqual(a, [11 12 31 32].');
t.verifyEqual(c1, [21 22 41 42].');
t.verifyEqual(u, [0 0 0 0 51 52 61 62].');
t.verifyEmpty(c2);
t.verifyError(@() ulschDemultiplex38212(p, [4 4 0], r(1:end-1)), 'ulschMux:length');
end
function testModelAndHdl(t)
clear ulsch_demux_hdl_mex
% HARQ-ACK, CSI part 1, CSI part 2, CG-UCI information bits, as in tUlschMuxHdl
cases = [0 0 0 0; 1 0 0 0; 2 0 0 0; 4 0 0 0; 0 5 0 0; 0 20 30 0; 1 9 0 0; 2 8 0 0; 1 9 5 0; 2 30 30 0; 12 20 0 0; 30 20 40 0; ...
    0 0 0 18; 1 20 30 18; 30 20 40 18];
X = {};  n = struct('hdl',0,'over',0,'toolbox',0,'punct',0);
for data = [true false]
    for o = cases.'
        if ~data && (o(2) == 0 || o(4) > 0), continue, end
        if ~data && o(3) == 0, o(1) = max(o(1), 2); end    %#ok<FXSET> padded, clause 6.3.2.1.1
        for k = 1:20
            [p, G, pusch, tcr, tbs, cw] = ulschCase(o(1)+o(4), o(2), o(3), data, 10);
            p.oAck = o(1);  p.cg = o(4) > 0;
            try
                [T, order] = ulschMuxConfig38212(p, G(2:4));
            catch e
                t.assertEqual(e.identifier, 'ulschMux:overflow');  continue
            end
            s = ulschPlace38212(p, G(2:4));  msg = mat2str([o.' data k]);
            % Label every coded bit, multiplex, demultiplex: same label back, or 0 if it was not sent
            in = mat2cell((1:sum(G)).', G, 1);
            r = ulschMultiplex38212(p, in{:});  x = cell(1,4);
            [x{:}] = ulschDemultiplex38212(p, G(2:4), r);
            for i = 1:4, t.assertEqual(x{i}, in{i}.*ismember(in{i}, r), msg); end
            lost = ~ismember(vertcat(in{[1 4]}), r);  n.punct = n.punct + any(lost);
            % Soft values
            r = randi([-32 31], numel(r), 1);
            [x{:}] = ulschDemultiplex38212(p, G(2:4), r);
            if ~p.cg && ~hopOverrun(p, G)
                t.assertEqual(x, toolbox(pusch, tcr, tbs, o, cw, r), msg);  n.toolbox = n.toolbox + 1;
            end
            [y, xx] = runDemux(p.nlqm, p.ulsch, T, r);
            for i = 1:3                                    % the core delivers groups in the sequence of order
                g = reshape(x{i+1}, p.nlqm, []);  x{i+1} = reshape(g(:,order{i}), [], 1);
            end
            t.assertEqual(y, x, msg);
            n.hdl = n.hdl + 1;  n.over = n.over + any(s.multi);
            if (k == 1 || any(s.multi)) && size(xx,1) < 2e4 && sum(cellfun(@(c) size(c,1), X)) < 3e5, X{end+1} = xx; end %#ok<AGROW>
        end
    end
end
disp(n);
t.verifyGreaterThan([n.over n.toolbox n.punct], 0);
replay(X);
end
function testPucch(t)
% Two UCI sequences on PUCCH format 3 or 4, all rows of the table: sequence 1 on csi1, sequence 2 on csi2
clear ulsch_demux_hdl_mex
D = readmatrix(fullfile(fileparts(mfilename('fullpath')), '..', 'data', 'pucch_symbols.csv'));  X = {};  n = 0;
for row = D.'
    for Qm = 1:2
        for sf = [1 2 4]
            p = struct('format',3,'nSymb',row(1),'dmrs',find(row(2:end) == 0)-1,'nPrb',1,'sf',sf,'Qm',Qm);
            [set, nRe] = pucchSymbolSets38212(p);  tot = numel(set)*nRe;
            for e = unique([0 1 tot randi([0 tot], 1, 3)])
                r = randi([-32 31], tot*Qm, 1);  n = n + 1;
                [g1, g2] = pucchDemultiplex38212(r, e*Qm, p);
                t.assertEqual(pucchMultiplex38212(g1, g2, p), r);
                [y, xx] = runDemux(Qm, false, pucchMuxConfig38212(e*Qm, p), r);
                t.assertEqual(y, {zeros(0,1), zeros(0,1), g1, g2}, sprintf('%d symbols Qm%d sf%d %d', row(1), Qm, sf, e));
            end
            X{end+1} = xx; %#ok<AGROW>
        end
    end
end
fprintf('ulsch_demux_hdl_mex: %d PUCCH blocks equal to the model\n', n);
replay(X);
end

function replay(X)
% Verilog starts from reset, so record the kept inputs again as one continuous trace
clear ulsch_demux_hdl_mex
X = vertcat(X{:});  Y = zeros(size(X,1), 9);
for n = 1:size(X,1), Y(n,:) = step1(X(n,:)); end
rtlCheck('ulsch_demux_hdl', {'start',1;'nlqm',8;'ulsch_en',1;'m',16;'rvd_d',16;'rvd_m',16;'ack_d',16;'ack_m',16; ...
    'csi1_d',16;'csi1_m',16;'csi2_d',16;'csi2_m',16;'in_soft',6;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_soft',6;'ulsch_valid',1;'csi1_valid',1;'csi2_valid',1;'ack_soft',6;'ack_valid',1;'out_last',1}, X, Y);
end
function [y, X] = runDemux(q, ue, T, r)
% All rows of one codeword back to back, random gaps. y: UL-SCH, HARQ-ACK, CSI part 1, CSI part 2
T = T(T(:,1) > 0, :);  L = size(T,1);  l = 1;  i = 0;  done = 0;  nmax = 4*numel(r) + 100;
X = zeros(nmax, 14);  Y = zeros(nmax, 9);  b = [r; 0];
for n = 1:nmax
    v = i < numel(r) && rand < 0.9;  d = b(i+1);  if ~v, d = randi([-32 31]); end
    X(n,:) = [l <= L, q, ue, T(min(l,L),:), d, v];
    Y(n,:) = step1(X(n,:));
    l = l + (l <= L && Y(n,1));  i = i + (v && Y(n,2));  done = done + Y(n,9);
    if done == L, break, end
end
assert(done == L && i == numel(r), 'ulschDemux:hang', 'core did not finish');
X = X(1:n,:);  Y = Y(1:n,:);
y = {Y(Y(:,4) == 1, 3), Y(Y(:,8) == 1, 7), Y(Y(:,5) == 1, 3), Y(Y(:,6) == 1, 3)};
end
function y = step1(x)
c = num2cell(uint16(x(4:12)));
[a,b,s,u,c1,c2,k,kv,l] = ulsch_demux_hdl_mex(x(1) ~= 0, uint8(x(2)), x(3) ~= 0, c{:}, fi(x(13),1,6,0), x(14) ~= 0);
y = [a b double(s) u c1 c2 double(k) kv l];
end
function yes = hopOverrun(p, G)
% As in tModelsUci: the toolbox follows the text differently when the UCI of the first hop does not fit into it
yes = false;
if p.nHop1 == 0, return, end
k = find(p.dmrs, 1);  l = k - 1 + find(~p.dmrs(k:end), 1);
m = p.mUlsch .* ~p.dmrs;  s = ulschPlace38212(p, G(2:4));
yes = any(s.multi) || sum(m(l:p.nHop1)) < floor(max(G(2), p.gAckRvd*(p.oAck <= 2))/p.nlqm/2);
end
function x = toolbox(pusch, tcr, tbs, o, cw, r)
% With two codewords, the one without UCI carries zeros here
if numel(tbs) == 2 || pusch.NumLayers > 4
    carrier = nrCarrierConfig;  carrier.NSizeGrid = 106;
    [~, info] = nrPUSCHIndices(carrier, pusch);
    c = {zeros(info.G(1),1), zeros(info.G(2),1)};  c{cw} = r;
else
    c = r;
end
x = cell(1,4);
[x{:}] = nrULSCHDemultiplex(pusch, tcr, tbs, o(1), o(2), o(3), c);
if iscell(x{1}), x{1} = x{1}{cw}; end
x = cellfun(@(a) reshape(double(a), [], 1), x, 'UniformOutput', false);
end
