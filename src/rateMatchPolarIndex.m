function a = rateMatchPolarIndex(N, K, E, iBIL)
%rateMatchPolarIndex 0-based positions with f_k = d_a(k), TS 38.212 clauses 5.4.1.1 to 5.4.1.3
J = polarSubblock38212(N);
if E >= N                                              % repetition
    e = J(mod(0:E-1, N) + 1);
elseif K/E <= 7/16                                     % puncturing: the first N-E are not sent
    e = J(N-E+1:N);
else                                                   % shortening: the last N-E are not sent
    e = J(1:E);
end
if iBIL                                                % written by rows, read by columns
    T = ceil((sqrt(8*E+1)-1)/2);
    v = nan(T);
    k = 0;
    for i = 0:T-1
        m = min(T-i, max(E-k,0));
        v(i+1, 1:m) = e(k+1:k+m);
        k = k + T-i;
    end
    e = v(~isnan(v));
end
a = e(:);
end
