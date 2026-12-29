function [start, len] = riv38214(riv, N)
%riv38214 Start and length for a resource indication value, TS 38.214 clauses 5.1.2.2.2, 6.1.2.2.2 and 6.1.2.2.3
%   N: number of units (resource blocks, RBGs, interlaces or RB sets). start and len are [] for an unused value.
start = [];  len = [];
if riv >= N*(N+1)/2, return, end
len = floor(riv/N) + 1;  start = mod(riv, N);
if start + len > N                                     % second branch of the definition
    len = N - len + 2;  start = N - 1 - start;
end
end
