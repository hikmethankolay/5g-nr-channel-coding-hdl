function [g, left] = cbgNext(g, left, k1, k2, m1)
%cbgNext Moves to the next code block: g = code block group, left = blocks left in it
%#codegen
left = left - 1;
if left == 0
    g = g + 1;
    if g < m1, left = k1; else, left = k2; end
end
end
