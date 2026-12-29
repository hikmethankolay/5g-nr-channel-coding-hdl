function bits = packFields38212(fields, values)
%packFields38212 Maps control information fields to bits a_0.. (TS 38.212 clauses 6.3, 7.3, 8.3, 8.4)
%   fields: n-by-2 cell {name, width}, in the order of the clause. Width 0 = field absent.
%   values: struct with one unsigned integer per field name; missing fields are 0.
%   Each field starts with its most significant bit. Names in values that are not fields are an error.
extra = setdiff(fieldnames(values), fields(:,1));
assert(isempty(extra), 'fields:unknown', 'unknown field: %s', strjoin(extra, ', '));
assert(numel(unique(fields(:,1))) == size(fields,1), 'fields:duplicate', 'duplicate field name');
bits = cell(size(fields,1),1);
for k = 1:size(fields,1)
    w = fields{k,2};  v = 0;
    if isfield(values, fields{k,1}), v = double(values.(fields{k,1})); end
    assert(v >= 0 && v == round(v) && v < 2^w, 'fields:range', '%s = %g does not fit in %d bits', fields{k,1}, v, w);
    bits{k} = mod(floor(v ./ 2.^(w-1:-1:0)), 2).';
end
bits = vertcat(bits{:}, zeros(0,1));
end
