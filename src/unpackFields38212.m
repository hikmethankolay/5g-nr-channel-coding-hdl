function values = unpackFields38212(fields, bits)
%unpackFields38212 Inverse of packFields38212. bits may be longer (padding), not shorter.
values = struct;  p = 0;
assert(numel(bits) >= sum([fields{:,2}]), 'fields:short', 'not enough bits');
for k = 1:size(fields,1)
    w = fields{k,2};
    values.(fields{k,1}) = sum(double(bits(p+(1:w))) .* 2.^(w-1:-1:0).');
    p = p + w;
end
end
