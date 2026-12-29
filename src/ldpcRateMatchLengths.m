function E = ldpcRateMatchLengths(G, NL, Qm, sched)
%ldpcRateMatchLengths Output length E_r of every code block, TS 38.212 clause 5.4.2.1
%   G    : coded bits available for the transport block (multiple of NL*Qm)
%   sched: C-by-1 logical, false = not scheduled by CBGTI (E_r = 0). true(C,1) without CBGTI
assert(mod(G, NL*Qm) == 0, 'ldpc:G', 'G must be a multiple of NL*Qm');
Cs = nnz(sched);                                       % C'
E = zeros(numel(sched), 1);
j = 0;
for r = 1:numel(sched)
    if ~sched(r), continue, end
    if j <= Cs - mod(G/(NL*Qm), Cs) - 1
        E(r) = NL*Qm*floor(G/(NL*Qm*Cs));
    else
        E(r) = NL*Qm*ceil(G/(NL*Qm*Cs));
    end
    j = j + 1;
end
end
