function c = ldpcRateMatchConfig(bgn, Zc, F, rv, Qm, E, Nref, k0)
%ldpcRateMatchConfig Clause 5.4.2.1 parameters of one code block, and the hardware port values
%   F: filler bits in the code block, Nref: limited buffer size (Inf when I_LBRM = 0)
%   k0: starting position instead of the one that rv gives (ldpcTbomsStart38212), optional
%   c.N, c.Ncb, c.k0                         : as named in the clause
%   c.n, fs, fe, nn, first, step, qm, e      : configuration ports, see c.ports
%   c.ports: the same eight values as a cell array in port order and with port types
assert(ismember(Zc, ldpcLiftingSizes()), 'ldpc:Zc', 'Zc=%g is not in Table 5.3.2-1', Zc);
assert(ismember(Qm, [1 2 4 6 8 10]), 'ldpc:Qm', 'Qm=%g is not a modulation order', Qm);
assert(E > 0 && mod(E,Qm) == 0, 'ldpc:E', 'E must be a positive multiple of Qm (skip blocks with E=0)');
if bgn == 1, n = 66; Kb = 22; num = [0 17 33 56]; else, n = 50; Kb = 10; num = [0 13 25 43]; end
c.N   = n*Zc;
c.Ncb = min(c.N, Nref);
c.k0  = floor(num(rv+1)*c.Ncb/(n*Zc))*Zc;              % Table 5.4.2.1-2
if nargin > 7, c.k0 = k0; end
c.n   = c.N;
c.fe  = (Kb-2)*Zc;                                     % fillers are d(fs..fe-1), 0-based
c.fs  = c.fe - F;
assert(F >= 0 && c.fs > 0, 'ldpc:F', 'F=%g is out of range', F);
fillersBelow = @(x) min(max(x - c.fs, 0), F);
c.nn    = c.Ncb - fillersBelow(c.Ncb);                 % circular buffer without its fillers
c.first = mod(c.k0 - fillersBelow(c.k0), c.nn);
c.step  = mod(E/Qm, c.nn);
c.qm = Qm;  c.e = E;
c.ports = {uint16(c.n), uint16(c.fs), uint16(c.fe), uint16(c.nn), uint16(c.first), ...
    uint16(c.step), uint8(c.qm), uint32(c.e)};
end
