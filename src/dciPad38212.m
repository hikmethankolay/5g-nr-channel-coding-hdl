function fields = dciPad38212(fields, n)
%dciPad38212 Zero padding of a DCI field list to n bits, and to at least 12 bits (TS 38.212 clause 7.3.1)
%   The bits go into the field 'padding' where the list has one (format 0_0 has it before the
%   UL/SUL indicator), otherwise at the end. More than n bits is an error.
if nargin < 2, n = 0; end
A = sum([fields{:,2}]);
assert(n == 0 || A <= n, 'dci:size', '%d information bits do not fit in a DCI size of %d', A, n);
k = find(strcmp(fields(:,1), 'padding'));
if isempty(k), fields(end+1,:) = {'padding', 0};  k = size(fields,1); end
fields{k,2} = fields{k,2} + max(max(n,12) - A, 0);
end
