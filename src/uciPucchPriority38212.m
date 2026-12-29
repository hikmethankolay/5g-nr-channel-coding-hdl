function a = uciPucchPriority38212(ackHP, srHP, ackLP)
%uciPucchPriority38212 UCI with different priority indexes on one PUCCH, TS 38.212 clause 6.3.1.1.4
%   ackHP, srHP: HARQ-ACK and SR bits of priority index 1 (srHP = [] if there is no SR).
%   ackLP: HARQ-ACK bits of priority index 0.  a: 1-by-2 cell with the two sequences.
a = {[ackHP(:); srHP(:)], ackLP(:)};
end
