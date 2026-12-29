function tests = tUlschMuxHdl
%tUlschMuxHdl ulsch_mux_hdl against ulschMultiplex38212, then its Verilog against the MATLAB trace
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(7,'twister');
end
function testWidestAllocation(t)
% 275 resource blocks, the largest counters that occur
clear ulsch_mux_hdl_mex
p = struct('mUlsch',[3300 3300 0 3300*ones(1,11)],'dmrs',(1:14) == 3,'nlqm',1,'nHop1',0,'oAck',2,'gAckRvd',4000,'ulsch',true);
in = {randi([0 1],13*3300-3500-10,1), randi([0 1],3999,1), randi([0 1],3500,1), randi([0 1],10,1)};
[T, order] = ulschMuxConfig38212(p, [3999 3500 10]);
t.verifyEqual(runPusch(p, T, order, in), ulschMultiplex38212(p, in{:}));
end
function testTwoCodewords(t)
% More than 4 layers: both codewords from ulschCodewords38212 through the core, against nrULSCHMultiplex
clear ulsch_mux_hdl_mex
qms = [1 2 4 6 8];  mods = {'pi/2-BPSK','QPSK','16QAM','64QAM','256QAM'};  n = 0;  which = [0 0];
while n < 12
    [p, G, pusch, tcr, tbs, cw] = ulschCase(4*mod(n,2), 20, 30, true, 10);
    if numel(tbs) == 1, continue, end
    qm = [qms(strcmp(mods, pusch.Modulation{1})) qms(strcmp(mods, pusch.Modulation{2}))];
    p.nlqm = qm .* [floor(pusch.NumLayers/2) ceil(pusch.NumLayers/2)];
    r = nrULSCHInfo(pusch, tcr, tbs, p.oAck, 20, 30);
    uci = {randi([-2 1],G(2),1), randi([0 1],G(3),1), randi([0 1],G(4),1)};
    u = arrayfun(@(m) randi([0 1], double(m), 1), r.GULSCH, 'UniformOutput', false);
    ref = nrULSCHMultiplex(pusch, tcr, tbs, {int8(u{1}), int8(u{2})}, uci{:});
    [T, order, k] = ulschCodewords38212(p, G(2:4), qm + tcr);      % rises with I_MCS
    t.assertEqual(k, cw);
    for c = 1:2
        q = p;  q.nlqm = p.nlqm(c);  in = [u(c), uci];
        if c ~= k, in(2:4) = {zeros(0,1)}; end
        g = double(ref{c});  g(g < 0) = 1 - g(g < 0);
        t.assertEqual(runPusch(q, T{c}, order{c}, in), g);
    end
    n = n + 1;  which(k) = which(k) + 1;
end
fprintf('two codewords: %d PUSCH equal to nrULSCHMultiplex, UCI on codeword 1 in %d and 2 in %d\n', n, which);
t.verifyTrue(all(which > 0));
[~, ~, k] = ulschCodewords38212(p, [], [9 9]);   t.verifyEqual(k, 1);
[~, ~, k] = ulschCodewords38212(p, [], [9 10]);  t.verifyEqual(k, 2);
end
function testMexAndRtl(t)
clear ulsch_mux_hdl_mex
% HARQ-ACK, CSI part 1, CSI part 2, CG-UCI information bits
cases = [0 0 0 0; 1 0 0 0; 2 0 0 0; 4 0 0 0; 0 5 0 0; 0 20 30 0; 1 9 0 0; 2 8 0 0; 1 9 5 0; 2 30 30 0; 12 20 0 0; 30 20 40 0; ...
    0 0 0 18; 1 20 30 18; 30 20 40 18];
X = {};  ran = 0;  over = 0;  keptOver = 0;
for data = [true false]
    for o = cases.'
        if ~data && (o(2) == 0 || o(4) > 0), continue, end
        if ~data && o(3) == 0, o(1) = max(o(1), 2); end    %#ok<FXSET> padded, clause 6.3.2.1.1
        for n = 1:20
            [p, G] = ulschCase(o(1)+o(4), o(2), o(3), data, 10);
            p.oAck = o(1);  p.cg = o(4) > 0;
            in = {randi([0 1],G(1),1), randi([-2 1],G(2),1), randi([-2 1],G(3),1), randi([0 1],G(4),1)};
            try
                [T, order] = ulschMuxConfig38212(p, G(2:4));
            catch e
                t.assertEqual(e.identifier, 'ulschMux:overflow');  continue
            end
            isOver = any(getfield(ulschPlace38212(p, G(2:4)),'multi')); %#ok<GFLD>
            if n > 5 && ~isOver, continue, end              % the core is slow to simulate, overrun is rare
            g = ulschMultiplex38212(p, in{:});
            [s, x] = runPusch(p, T, order, in);
            g(g < 0) = 1 - g(g < 0);
            t.assertEqual(s, g, mat2str([o.' data]));
            ran = ran + 1;  over = over + isOver;
            keep = n == 1 || (isOver && keptOver < 3);  keptOver = keptOver + (keep && isOver);
            if keep && size(x,1) < 3e4, X{end+1} = x; end %#ok<AGROW>
        end
    end
end
fprintf('ulsch_mux_hdl_mex: %d PUSCH codewords equal to the model, %d with overrun of the first hop\n', ran, over);
t.verifyGreaterThan(keptOver, 0);
% Verilog starts from reset, so record the kept inputs again as one continuous trace
clear ulsch_mux_hdl_mex
X = vertcat(X{:});  Y = zeros(size(X,1), 8);
for n = 1:size(X,1), Y(n,:) = step1(X(n,:)); end
rtlCheck('ulsch_mux_hdl', {'start',1;'nlqm',8;'ulsch_en',1;'m',16;'rvd_d',16;'rvd_m',16;'ack_d',16;'ack_m',16; ...
    'csi1_d',16;'csi1_m',16;'csi2_d',16;'csi2_m',16;'ulsch_bit',1;'ulsch_valid',1;'ack_sym',2;'ack_valid',1; ...
    'csi1_sym',2;'csi1_valid',1;'csi2_sym',2;'csi2_valid',1}, ...
    {'idle',1;'ulsch_ready',1;'ack_ready',1;'csi1_ready',1;'csi2_ready',1;'out_sym',2;'out_valid',1;'out_last',1}, X, Y);
end
function [out, X] = runPusch(p, T, order, in)
% All OFDM symbols of one codeword, back to back, with random gaps on all four input streams
T = T(T(:,1) > 0, :);
for k = 1:3, x = reshape(in{k+1}, p.nlqm, []);  in{k+1} = reshape(x(:,order{k}), [], 1); end
for k = 2:4, in{k}(in{k} < 0) = 1 - in{k}(in{k} < 0); end
len = cellfun(@numel, in);  buf = cellfun(@(x) [x; 0], in, 'UniformOutput', false);
idx = ones(1,4);  l = 1;  done = 0;  X = zeros(5e5,20);  Y = zeros(5e5,8);
for n = 1:3e6
    v = idx <= len & rand(1,4) < 0.9;
    r = min(l, size(T,1));
    x = [l <= size(T,1), p.nlqm, p.ulsch, T(r,:), buf{1}(idx(1)), v(1), buf{2}(idx(2)), v(2), buf{3}(idx(3)), v(3), buf{4}(idx(4)), v(4)];
    y = step1(x);
    X(n,:) = x;  Y(n,:) = y;
    l = l + (x(1) && y(1));
    idx = idx + (v & y(2:5));
    done = done + y(8);
    if done == size(T,1), break, end
end
assert(done == size(T,1), 'ulschMux:hang', 'core did not finish');
assert(isequal(idx-1, len), 'ulschMux:leftover', 'input bits left over');
X = X(1:n,:);  Y = Y(1:n,:);  out = Y(Y(:,7) == 1, 6);
end
function y = step1(x)
c = num2cell(uint16(x(4:12)));  s = @(v) fi(v,0,2,0);
[a,b,c1,d,e,o,v,l] = ulsch_mux_hdl_mex(x(1) ~= 0, uint8(x(2)), x(3) ~= 0, c{:}, x(13) ~= 0, x(14) ~= 0, ...
    s(x(15)), x(16) ~= 0, s(x(17)), x(18) ~= 0, s(x(19)), x(20) ~= 0);
y = [a b c1 d e double(o) v l];
end
