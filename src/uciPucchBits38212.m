function a = uciPucchBits38212(ack, sr, f1, f2, values)
%uciPucchBits38212 UCI bit sequences on PUCCH, TS 38.212 clauses 6.3.1.1.1 to 6.3.1.1.3
%   a = uciPucchBits38212(ack, sr)                  HARQ-ACK and SR only
%   a = uciPucchBits38212(ack, sr, f1, f2, values)  with CSI; f1, f2 from uciPucchFields38212
%   ack, sr: bits of TS 38.213 clauses 9.1 and 9.2.5.1, [] if there are none.
%   values: struct with the value of each CSI field; fields that are missing are 0.
%   A sequence with CSI gets zeros at the end until it has 3 bits (for a single RS-PAI report of 1 or 2 bits).
%   a: 1-by-1 cell with the sequence, or 1-by-2 cell if a CSI report is of two parts.
if nargin < 3, f1 = cell(0,2);  f2 = [];  values = struct; end
names = fieldnames(values);
if iscell(f2), in2 = ismember(names, f2(:,1)); else, in2 = false(size(names)); end
a = {[ack(:); sr(:); packFields38212(f1, rmfield(values, names(in2)))]};
if size(f1,1) > 0, a{1}(end+1:3,1) = 0; end
if iscell(f2)
    b = packFields38212(f2, rmfield(values, names(~in2)));
    a{2} = [b; zeros(3-numel(b), 1)];                  % at least 3 bits
end
end
