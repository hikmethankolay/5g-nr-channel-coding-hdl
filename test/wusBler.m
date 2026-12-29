%wusBler Message error rate of wusDecode38212 for both wake-up bit blocks of clause 7.4
%   OOK block: energy detection. An ON half has amplitude 1, OFF has 0, complex Gaussian noise with
%   total variance 1/SNR is added, and the soft value is minus the received energy.
%   Sequence block: +-1 per bit with real Gaussian noise of variance 1/SNR, a stand-in for the soft
%   output of a sequence detector (the sequences belong to TS 38.211). Ideal scaling to 6 bits.
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src'));  rng(1,'twister');
nb = 5000;  L1 = 4;
fprintf(' K  E_WUS  SNR(dB)  OOK block  sequence block\n');
for r = [1 28; 3 28; 5 28; 5 112].'
    K = r(1);  E = r(2);
    for snr = [-9 -6 -3 0 3]
        s2 = 10^(-snr/10);  bad = [0 0];
        for n = 1:nb
            c = randi([0 1], K, 1);
            [g0, f1] = wusEncode38212(c, E, L1);
            z = -abs(g0 + sqrt(s2/2)*(randn(2*E,1) + 1i*randn(2*E,1))).^2;
            z = z - mean(z);                            % keeps the values inside the 6-bit range
            y1 = 1 - 2*f1 + sqrt(s2)*randn(numel(f1),1);
            q = @(x) max(min(round(10*x/std(x)), 31), -32);
            [c0, c1] = wusDecode38212(q(z), K, q(y1), L1);
            bad = bad + [~isequal(c0,c), ~isequal(c1,c)];
        end
        fprintf('%2d   %4d   %5.0f     %.4f      %.4f\n', K, E, snr, bad/nb);
    end
end
