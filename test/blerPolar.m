%blerPolar Block error rate of polarDecode38212 (list 4, 6 bit input) against nrPolarDecode, same noise
%   BPSK symbols, noise variance per real dimension sg^2; the toolbox gets unquantized LLRs.
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'src'));  rng(1,'twister');
nb = 2000;                                             % blocks per point
P = {'6','11','24C','24C'};  Lc = [6 11 24 24];
%      K    E  crcSel  Es/N0 = -20*log10(sg) in dB
C = {  64  108  3  [1 2 3]
       64  216  3  [-3 -2 -1]
       56  864  2  [-9.5 -8.5]
       20  100  0  [-4 -2]
      111  432  1  [-3 -2]
      500 1000  1  [1 1.5] };
fprintf('   K     E  crc  EsN0   fixed L=4  tbx L=4  tbx L=8   false crc_ok\n');
for r = 1:size(C,1)
    [K, E, cs] = C{r,1:3};  ul = cs < 2;
    for snr = C{r,4}
        sg = 10^(-snr/20);  f = zeros(1,4);
        for n = 1:nb
            rnti = randi([0 65535]) * (cs == 3);
            c = crc38212(randi([0 1], K-Lc(cs+1), 1), P{cs+1}, cs == 3);
            if cs == 3, c(K-15:K) = xor(c(K-15:K), bitget(rnti, 16:-1:1).'); end
            if ul, d = nrPolarEncode(c, E, 10, false); else, d = nrPolarEncode(c, E); end
            y = 1 - 2*double(nrRateMatchPolar(d, K, E, ul)) + sg*randn(E,1);
            l = nrRateRecoverPolar(2*y/sg^2, K, numel(d), ul);
            % Input scaling: mean magnitude of the received LLRs -> 8; shortened bits saturate
            q = max(min(round(8*l/mean(abs(l(l ~= 0 & abs(l) < 1e6)))), 31), -31);
            [b, ok] = polarDecode38212(q, K, E, cs, rnti);
            wrong = ~isequal(b, c);
            f(1) = f(1) + wrong;  f(4) = f(4) + (wrong && ok);
            for L = [4 8]
                if ul, b = nrPolarDecode(l, K, E, L, 10, false, Lc(cs+1));
                else,  b = nrPolarDecode(l, K, E, L, cs == 3, rnti); end
                f(1+L/4) = f(1+L/4) + ~isequal(double(b), c);
            end
        end
        fprintf('%4d  %4d  %d   %5.1f    %.4f    %.4f   %.4f   %.4f\n', K, E, cs, snr, f/nb);
    end
end
