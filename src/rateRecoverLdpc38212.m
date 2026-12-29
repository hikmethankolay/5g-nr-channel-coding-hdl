function llr = rateRecoverLdpc38212(f, bgn, Zc, F, rv, Qm, Nref, prev, varargin)
%rateRecoverLdpc38212 Inverse of clause 5.4.2 for one code block, bit-exact model of ldpc_raterecover_hdl
%   f   : E-by-1 integers in [-32,31], positive = bit 0
%   prev: result of the previous transmission of this block (HARQ combining), [] for a new block
%   A last argument k0 replaces the starting position that rv gives (ldpcTbomsStart38212)
%   llr : N-by-1 in [-31,31] in the order of d, fillers +31, never received 0
%   Values for the same bit are added in arrival order with saturation after every addition.
E = numel(f);
c = ldpcRateMatchConfig(bgn, Zc, F, rv, Qm, E, Nref, varargin{:});
assert(all(f >= -32 & f <= 31 & f == round(f)), 'ldpc:llr', 'LLRs must be integers in [-32,31]');
pos = mod(c.k0 + (0:c.Ncb-1).', c.Ncb);                % circular buffer read order
pos(pos >= c.fs & pos < c.fe) = [];
e = reshape(reshape(0:E-1, E/Qm, Qm).', [], 1);        % f(n) carries e(e(n)+1)
idx = pos(mod(e, numel(pos)) + 1) + 1;
if isempty(prev), llr = zeros(c.N,1); else, llr = prev; end
for n = 1:E
    llr(idx(n)) = max(min(llr(idx(n)) + f(n), 31), -31);
end
llr(c.fs+1:c.fe) = 31;
end
