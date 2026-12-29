function f = rateMatchLdpc38212(d, bgn, rv, Qm, E, Nref, varargin)
%rateMatchLdpc38212 LDPC rate matching of one code block, TS 38.212 clause 5.4.2
%   d: N-by-1 encoder output, <NULL> = -1.  f: E-by-1 bits.  Nref: Inf when I_LBRM = 0
%   A last argument k0 replaces the starting position that rv gives (ldpcTbomsStart38212)
c = ldpcRateMatchConfig(bgn, numel(d)/(66-16*(bgn==2)), nnz(d<0), rv, Qm, E, Nref, varargin{:});
e = zeros(E,1);  k = 0;  j = 0;
while k < E                                            % 5.4.2.1 bit selection
    b = d(mod(c.k0+j, c.Ncb) + 1);
    if b >= 0
        e(k+1) = b;  k = k + 1;
    end
    j = j + 1;
end
f = reshape(reshape(e, E/Qm, Qm).', [], 1);            % 5.4.2.2: f(i+j*Qm) = e(i*E/Qm+j)
end
