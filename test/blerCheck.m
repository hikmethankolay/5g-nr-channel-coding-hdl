%blerCheck Fixed-point decoder BLER against 5G Toolbox floating-point decoders (BG1, Zc=64, R=1/3)
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src')); rng(2,'twister');
n = 300;
fprintf('sigma  EsN0(dB)  fixed NMS  tbx NMS  tbx BP\n');
for sg = [1.00 1.05 1.10 1.15 1.20]
    f = [0 0 0];
    for k = 1:n
        c = randi([0 1], 22*64, 1);
        y = 1 - 2*encode38212(c,1) + sg*randn(66*64,1);
        L = 2*y/sg^2;
        f(1) = f(1) + any(decode38212(max(min(round(2*L),31),-31), 1, 10) ~= c);
        f(2) = f(2) + any(double(nrLDPCDecode(L,1,10,'Algorithm','Normalized min-sum','ScalingFactor',0.75)) ~= c);
        f(3) = f(3) + any(double(nrLDPCDecode(L,1,10,'Algorithm','Layered belief propagation')) ~= c);
    end
    fprintf('%.2f   %6.2f    %.3f      %.3f    %.3f\n', sg, -20*log10(sg), f/n);
end
