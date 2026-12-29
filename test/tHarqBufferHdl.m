function tests = tHarqBufferHdl
%tHarqBufferHdl Soft buffer for transport blocks with several code blocks and several HARQ processes
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'), fullfile(r,'test'));  rng(7,'twister');
end
function [out, X, Y] = run(blocks, pValid)
% blocks: struct array keep, base, llr. start is raised as soon as idle allows
clear harq_buffer_hdl_mex
nb = numel(blocks);  b = 0;  idx = 1;  s = 1;  out = cell(1,nb);  o = [];  done = 0;  X = [];  Y = [];
ab = fi(0,0,18,0);  z = fi(0,1,6,0);  t = 0;
while done < nb
    t = t + 1;  assert(t < 1e6, 'harq:hang', 'core stopped');
    v = b > 0 && idx <= numel(blocks(b).llr) && rand < pValid;  x = 0;
    if v, x = blocks(b).llr(idx); end
    s = min(b+1, nb);  st = b < nb;  q = blocks(s);
    [y1,y2,y3,y4] = harq_buffer_hdl_mex(st, q.keep, cast(q.base,'like',ab), uint16(numel(q.llr)), cast(x,'like',z), v);
    if mod(t,65536) == 1, X(t+65535,6) = 0;  Y(t+65535,4) = 0; end %#ok<AGROW>
    X(t,:) = [st q.keep q.base numel(q.llr) x v];  Y(t,:) = double([y1 y2 y3 y4]); %#ok<AGROW>
    if v, idx = idx + 1; end
    if y3, o(end+1,1) = double(y2); end %#ok<AGROW>
    if y4, done = done + 1;  out{done} = o;  o = []; end
    if st && y1, b = b + 1;  idx = 1; end
end
X = X(1:t,:);  Y = Y(1:t,:);
end
function [blocks, ref] = traffic(n)
% Random transmissions into 6 slots of different size, two of them touching each other and one at the end
base = [0 100 1500 2^17 2^17+3 2^18-333];  len = [100 1300 3 3 2000 333];  mem = cell(1,6);
blocks = struct('keep',{},'base',{},'llr',{});  ref = {};
for k = 1:n
    s = randi(6);  keep = ~isempty(mem{s}) && rand < 0.7;
    x = randi([-31 31], len(s), 1);
    if ~keep, mem{s} = []; end
    mem{s} = harqCombine38212(mem{s}, x);
    blocks(k) = struct('keep',keep,'base',base(s),'llr',x);  ref{k} = mem{s}; %#ok<AGROW>
end
end
function testRandomTraffic(t)
[blocks, ref] = traffic(150);
t.verifyEqual(run(blocks, 0.8), ref);
end
function testRtl(~)
[~, X, Y] = run(traffic(60), 0.9);
rtlCheck('harq_buffer_hdl', {'start',1;'keep',1;'base',18;'n',16;'llr',6;'in_valid',1}, ...
    {'idle',1;'out_llr',6;'out_valid',1;'out_last',1}, X, Y);
end
function testTransportBlocks(t)
% Two HARQ processes with 3 and 2 code blocks, interleaved. rv 0 at a rate that fails, rv 2 into the same
% addresses. ldpc_raterecover_hdl feeds the buffer directly, both cores clocked together
P = struct('C',{3 2}, 'bgn',{1 2}, 'Zc',{40 52}, 'F',{33 60}, 'Qm',{4 2}, 'E',{960 560}, 'sigma',{0.55 0.68});
base = 0;  c = cell(3,2);  d = c;  addr = zeros(3,2);
for p = 1:2
    q = P(p);  K = (22-12*(q.bgn==2))*q.Zc;
    for r = 1:q.C
        c{r,p} = [randi([0 1], K-q.F, 1); -ones(q.F,1)];  d{r,p} = encode38212(c{r,p}, q.bgn);
        addr(r,p) = base;  base = base + numel(d{r,p});
    end
end
tx = [];
for rv = [0 2], for p = 1:2, for r = 1:P(p).C
    q = P(p);  f = rateMatchLdpc38212(d{r,p}, q.bgn, rv, q.Qm, q.E, Inf);
    y = max(min(round(5*(1-2*f + q.sigma*randn(q.E,1))),31),-31);
    g = ldpcRateMatchConfig(q.bgn, q.Zc, q.F, rv, q.Qm, q.E, Inf);
    tx = [tx struct('p',p,'r',r,'rv',rv,'y',y,'ports',{g.ports})]; %#ok<AGROW>
end, end, end
out = chain(tx, addr);
ok = false(3,2,2);
for k = 1:numel(tx)
    q = P(tx(k).p);  new = rateRecoverLdpc38212(tx(k).y, q.bgn, q.Zc, q.F, tx(k).rv, q.Qm, Inf, []);
    if tx(k).rv == 0, prev = []; else, prev = out{k - 5}; end
    t.verifyEqual(out{k}, harqCombine38212(prev, new));
    [b, parity] = decode38212(out{k}, q.bgn, 20);
    ok(tx(k).r, tx(k).p, 1 + (tx(k).rv > 0)) = parity && isequal(b, max(c{tx(k).r,tx(k).p},0));
end
used = [true true; true true; true false];
t.verifyFalse(any(ok(:,:,1),'all'));
t.verifyEqual(ok(:,:,2), used);
end
function out = chain(tx, addr)
clear ldpc_raterecover_hdl_mex harq_buffer_hdl_mex
n = numel(tx);  out = cell(1,n);  o = [];  done = 0;  a = 0;  h = 0;  idx = 1;  t = 0;
rl = fi(0,1,6,0);  rv = false;                        % ldpc_raterecover_hdl outputs of the previous cycle
while done < n
    t = t + 1;  assert(t < 1e6, 'harq:hang', 'cores stopped');
    % One buffer start for every start of ldpc_raterecover_hdl
    sb = h < a;  hs = max(h + sb, 1);  T = tx(hs);
    [bi2, b2, b3, b4] = harq_buffer_hdl_mex(sb, T.rv > 0, fi(addr(T.r,T.p),0,18,0), T.ports{1}, rl, rv);
    if sb && bi2, h = h + 1; end
    v = a > 0 && idx <= numel(tx(a).y);  x = rl;  x(:) = 0;
    if v, x(:) = tx(a).y(idx); end
    s = min(a+1, n);  st = a < n;
    [y1, y2, y3, y4, ~] = ldpc_raterecover_hdl_mex(st, false, tx(s).ports{:}, x, v);
    if v && y2, idx = idx + 1; end
    if st && y1, a = a + 1;  idx = 1; end
    rl = removefimath(y3);  rv = y4;
    if b3, o(end+1,1) = double(b2); end %#ok<AGROW>
    if b4, done = done + 1;  out{done} = o;  o = []; end
end
end
