function tests = tChainRtl
%tChainRtl The generated Verilog of encoder, rate matching, rate recovery and decoder connected to each other
%   with noise in between (test/chain_tb.sv). The decoder must return the bits that went into the encoder.
tests = functiontests(localfunctions);
end
function setupOnce(~)
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src'));  rng(12,'twister');
end
function testLdpc(t)
cfg = [];  bits = [];  noise = [];
%     bg Zc  F   rv Qm rate sigma
for r = [1  2   0  0 2 0.4 0.3; 2  2   3  0 1 0.3 0.3; 1 36  50 0 4 0.5 0.6; 2 52  77 0 6 0.4 0.6; ...
         1 384 0  0 6 0.7 0.4; 2 384 9  0 2 0.3 0.8; 1 208 11 3 8 0.4 0.5; 2 15  0  0 10 0.3 0.4].'
    [bg, Zc, F] = deal(r(1), r(2), r(3));  K = (22 - 12*(bg==2))*Zc;
    E = r(5)*ceil((K-F)/r(6)/r(5));
    p = ldpcRateMatchConfig(bg, Zc, F, r(4), r(5), E, Inf);
    cfg = [cfg; K; 4; bg==2; Zc; double([p.ports{:}]).'];                          %#ok<AGROW>
    bits = [bits; randi([0 1], K-F, 1); zeros(F,1)];                               %#ok<AGROW>
    noise = [noise; round(4*r(7)*randn(E,1))];                                     %#ok<AGROW>
end
run(t, 0, cfg, bits, noise, 0);
end
function testPolar(t)
cfg = [];  bits = [];  noise = [];  role = [];
for r = [64 108 3 0.5; 164 432 3 0.7; 140 216 3 0.4; 56 864 2 1.3; 20 100 0 0.6; 25 60 0 0.4; 500 1000 1 0.6; ...
         1000 2000 1 0.3; 100 8192 1 1.5].'                                       % K E crc_sel sigma
    [K, E, sel] = deal(r(1), r(2), r(3));  ul = sel < 2;
    P = {'6','11','24C','24C'};  L = [6 11 24 24];  rnti = 4321*(sel == 3);
    c = crc38212(randi([0 1], K-L(sel+1), 1), P{sel+1}, sel == 3);
    if sel == 3, c(K-15:K) = xor(c(K-15:K), bitget(rnti,16:-1:1).'); end
    [n, kind, pos] = polarDecodeConfig38212(K, E, 9 + ul);
    cfg = [cfg; K; 6; E; ul; n; sel; rnti; zeros(5,1)];                            %#ok<AGROW>
    bits = [bits; c];  noise = [noise; round(6*r(4)*randn(E,1))];                  %#ok<AGROW>
    role = [role; 4*double(pos(:)) + double(kind(:))];                             %#ok<AGROW>
end
run(t, 1, cfg, bits, noise, role);
end
function run(t, polar, cfg, bits, noise, role)
root = fullfile(fileparts(mfilename('fullpath')), '..');
d = fullfile(root, 'build', sprintf('chain%d', polar));  if ~isfolder(d), mkdir(d); end
hex = @(f, v, w) writelines(string(dec2hex(mod(v, 2^w))), fullfile(d, f));
hex('cfg.hex', cfg, 32);  hex('bits.hex', bits, 1);
hex('noise.hex', max(min(noise,127),-127), 8);  hex('role.hex', role, 12);
base = ["encoder" "ratematch" "raterecover" "decoder"];  fam = ["ldpc_" "polar_"];
v = join('"' + fullfile(root, 'rtl', fam(1+polar) + base + "_hdl") + '"/*.v');
[s, m] = system(sprintf(['cd "%s" && env -u LD_LIBRARY_PATH verilator --binary --timing -Wno-fatal -Wno-lint -O3 -j 4 ' ...
    '--top-module tb -GCASES=%d -GPOLAR=%d "%s/test/chain_tb.sv" %s > build.log 2>&1 && ./obj_dir/Vtb'], ...
    d, numel(cfg)/12, polar, root, v));
t.verifyTrue(s == 0 && contains(m,'CHAIN_PASS'), sprintf('%s (see %s/build.log)', m, d));
fprintf('%s\n', extractBefore(m, newline));
end
