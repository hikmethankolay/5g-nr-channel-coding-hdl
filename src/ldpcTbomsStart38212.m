function k0 = ldpcTbomsStart38212(bgn, Zc, F, rv, Nref, H)
%ldpcTbomsStart38212 Starting positions with TB processing over multiple slots (TBoMS), TS 38.212 clause 6.2.5
%   H : coded bits available in each of the N_s slots, assuming no UCI multiplexing. A TBoMS transport block has
%       one code block (clause 6.2.3), so H is also its length E in the slot unless UCI takes bits away
%   k0: starting position in each slot, last argument of rateMatchLdpc38212, rateRecoverLdpc38212 and
%       ldpcRateMatchConfig. Slot 1 follows Table 5.4.2.1-2, later slots continue where the previous one ended.
c = ldpcRateMatchConfig(bgn, Zc, F, rv, 1, 1, Nref);
k0 = repmat(c.k0, 1, numel(H));
for s = 2:numel(H)
    k = 0;  tau = 0;                                   % tau: fillers skipped by the bit selection of slot s-1
    while k < H(s-1)
        p = mod(k0(s-1) + k + tau, c.Ncb);
        if p >= c.fs && p < c.fe, tau = tau + 1; else, k = k + 1; end
    end
    k0(s) = mod(k0(s-1) + H(s-1) + tau, c.Ncb);
end
end
