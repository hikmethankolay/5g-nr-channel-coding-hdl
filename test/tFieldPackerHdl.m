function tests = tFieldPackerHdl
%tFieldPackerHdl field_packer_hdl against packFields38212, then its Verilog against the MATLAB trace
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'));  rng(6,'twister');
end
function testModel(t)
f = {'a',3; 'b',0; 'c',1; 'd',4};
t.verifyEqual(packFields38212(f, struct('a',6,'d',1)), [1 1 0 0 0 0 0 1].');
t.verifyEqual(unpackFields38212(f, [1 1 0 0 0 0 0 1 0].'), struct('a',6,'b',0,'c',0,'d',1));
t.verifyError(@() packFields38212(f, struct('a',8)), 'fields:range');
t.verifyError(@() packFields38212(f, struct('x',0)), 'fields:unknown');
end
function testMexAndRtl(t)
clear field_packer_hdl_mex
W = [];  V = [];  L = [];  ref = [];  refLast = [];
for m = 1:200
    n = randi(30);  w = randi([0 32], n, 1);  w(end) = randi(32);
    v = arrayfun(@(x) floor(rand*2^x), w);
    names = compose('f%d', (1:n).');
    b = packFields38212([names num2cell(w)], cell2struct(num2cell(v), names));
    W = [W; w];  V = [V; v];  L = [L; (1:n).' == n];                       %#ok<AGROW>
    ref = [ref; b];  refLast = [refLast; (1:numel(b)).' == numel(b)];      %#ok<AGROW>
end
T = 2*numel(ref) + 4*numel(W);  X = zeros(T,4);  Y = zeros(T,4);  i = 1;
for c = 1:T
    v = i <= numel(W) && rand < 0.8;  j = min(i, numel(W));
    [r, b, bv, bl] = field_packer_hdl_mex(fi(V(j),0,32,0), uint8(W(j)), L(j) == 1, v);
    X(c,:) = [V(j) W(j) L(j) v];  Y(c,:) = [r b bv bl];
    i = i + (v && r);
end
t.verifyEqual(Y(Y(:,3)==1,2), ref);
t.verifyEqual(Y(Y(:,3)==1,4), refLast);
rtlCheck('field_packer_hdl', {'value',32;'width',8;'last',1;'in_valid',1}, ...
    {'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1}, X, Y);
end
function testRealFormats(t)
u = struct('resourceAllocation','type1', 'nRB',106, 'nBWP_RRC',1);
m.cells = {struct('resourceAllocation','type1','nRB',106,'numberOfBitsForRV',2,'harq_ProcessNumberSize',4), ...
           struct('resourceAllocation','type1','nRB',51,'numberOfBitsForRV',1,'harq_ProcessNumberSize',4)};
m.scheduledCellComboList = {1, [1 2]};  m.dl_DataToUL_ACK = 8;
s = struct('sl_NumSubchannel',10, 'sl_MaxNumPerReserve',3, 'sl_PSSCH_DMRS_TimePatternList',2:4, 'sl_NumReservedBits',2);
F = {dciFormat0_0(struct('nRB',106)), dciFormat1_0(struct('nRB',106)), dciFormat0_1(u), dciFormat1_1(u), ...
     dciFormat1_3(m), sciFormat1A(s), {'a',5; 'none',0; 'wide',50; 'zero',0}};
for k = 1:numel(F)
    f = F{k};  names = f(:,1);
    v = cell2struct(cellfun(@(w) floor(rand*2^min(w,50)), f(:,2), 'UniformOutput', false), names);
    [value, width, last] = packerWords38212(f, v);
    clear field_packer_hdl_mex
    b = [];  i = 1;  done = false;
    while ~done
        g = i <= numel(width);  j = min(i, numel(width));
        [r, o, ov, done] = field_packer_hdl_mex(fi(value(j),0,32,0), width(j), last(j), g);
        i = i + (g && r);
        if ov, b(end+1,1) = o; end %#ok<AGROW>
    end
    t.verifyEqual(b, packFields38212(f, v), sprintf('format %d', k));
    t.verifyEqual(unpackFields38212(f, b), v);
end
end
