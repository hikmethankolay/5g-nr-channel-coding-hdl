function tests = tPolarDecoderHdl
%tPolarDecoderHdl polar_decoder_hdl against polarDecode38212, then its Verilog against the MATLAB trace
tests = functiontests(localfunctions);
end
function setupOnce(~)
r = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(fullfile(r,'src'), fullfile(r,'tools'), fullfile(r,'build'));  rng(5,'twister');
end
function testAgainstModel(t)
% Columns: K, E, crc_sel. All N = 32..1024, puncturing, shortening, repetition, parity check bits.
C = [18 25 0; 18 30 0; 19 60 0; 20 100 0; 21 128 0; 22 256 0; 23 250 0; 24 300 0; 25 1000 0; ...
     31 34 1; 31 64 1; 40 130 1; 56 432 1; 100 128 1; 128 256 1; 200 432 1; 300 1024 1; 500 1000 1; ...
     864 1000 1; 1013 1024 1; 56 864 2; 36 50 3; 40 108 3; 64 108 3; 70 216 3; 100 432 3; 140 256 3; 164 432 3; 164 864 3];
clear polar_decoder_hdl_mex
seen = [0 0];
for r = 1:size(C,1)
    for noise = [0 1 2]                            % clean, near threshold, hopeless
        [q, c, rnti] = block(C(r,1), C(r,2), C(r,3), noise);
        [m, ok] = polarDecode38212(q, C(r,1), C(r,2), C(r,3), rnti);
        [b, okh] = drive(q, C(r,1), C(r,2), C(r,3), rnti);
        t.verifyEqual(b, m, sprintf('K%d E%d crc%d noise%d', C(r,:), noise));
        t.verifyEqual(okh, ok);
        if noise == 0, t.verifyEqual(b, c);  t.verifyTrue(ok); end
        seen(1+ok) = seen(1+ok) + 1;
    end
end
t.verifyGreaterThan(seen, [15 40]);                 % both outcomes were exercised
end
function testRtl(~)
clear polar_decoder_hdl_mex
C = [18 25 0; 20 100 0; 25 256 0; 31 64 1; 100 432 1; 864 1000 1; 56 864 2; 64 108 3; 164 432 3; 40 72 3];
X = {};  Y = {};
for r = 1:size(C,1)
    for noise = [0 1 2]
        if noise ~= 1 && C(r,1) > 200, continue, end
        [q, ~, rnti] = block(C(r,1), C(r,2), C(r,3), noise);
        [~,~,X{end+1},Y{end+1}] = drive(q, C(r,1), C(r,2), C(r,3), rnti); %#ok<AGROW>
    end
end
rtlCheck('polar_decoder_hdl', {'start',1;'n',8;'k',16;'crc_sel',2;'rnti',16;'in_llr',6;'in_kind',2;'in_pos',10;'in_valid',1}, ...
    {'idle',1;'in_ready',1;'out_bit',1;'out_valid',1;'out_last',1;'crc_ok',1}, vertcat(X{:}), vertcat(Y{:}));
end
function [q, c, rnti] = block(K, E, crcSel, noise)
% Encodes with 5G Toolbox, so the decoder is checked against an independent encoder
P = {'6','11','24C','24C'};  L = [6 11 24 24];  ul = crcSel < 2;
rnti = randi([0 65535]) * (crcSel == 3);
c = crc38212(randi([0 1], K-L(crcSel+1), 1), P{crcSel+1}, crcSel == 3);
if crcSel == 3, c(K-15:K) = xor(c(K-15:K), bitget(rnti, 16:-1:1).'); end
if ul, d = nrPolarEncode(c, E, 10, false); else, d = nrPolarEncode(c, E); end
x = 1 - 2*double(nrRateMatchPolar(d, K, E, ul));
s = [0 0.85/sqrt(2*K/E) 4];                        % the middle one gives a mix of good and failed blocks
l = nrRateRecoverPolar(x + min(s(noise+1),4)*randn(E,1), K, numel(d), ul);
q = max(min(round(8*l/mean(abs(l(l ~= 0 & abs(l) < 1e6)))), 31), -32);
end
function [b, ok, X, Y] = drive(q, K, E, crcSel, rnti)
% One block through the MEX with random input gaps
[n, kind, pos] = polarDecodeConfig38212(K, E, 10 - (crcSel >= 2));
idx = 1;  started = false;  N = 2^n;  T = 2e5;
X = zeros(T,9);  Y = zeros(T,6);  y = cell(1,6);
cfg = {uint8(n), uint16(K), fi(crcSel,0,2,0), uint16(rnti)};
none = {fi(0,1,6,0), fi(0,0,2,0), fi(0,0,10,0), false};
for t = 1:T
    x = none;  xr = [0 0 0 0];
    if idx <= N && rand < 0.9
        x = {fi(q(idx),1,6,0), fi(kind(idx),0,2,0), fi(pos(idx),0,10,0), true};
        xr = [q(idx) kind(idx) pos(idx) 1];
    end
    [y{:}] = polar_decoder_hdl_mex(~started, cfg{:}, x{:});
    X(t,:) = [~started n K crcSel rnti xr];
    Y(t,:) = [y{:}];
    started = started || y{1};
    idx = idx + double(xr(4) && y{2});
    if y{5}, break, end
end
assert(y{5} == 1, 'polar:hang', 'core did not finish');
X = X(1:t,:);  Y = Y(1:t,:);
b = Y(Y(:,4) == 1, 3);  ok = Y(t,6) == 1;
end
