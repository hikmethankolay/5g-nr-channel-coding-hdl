function [value, width, last] = packerWords38212(fields, values)
%packerWords38212 Input sequence of field_packer_hdl for one message
%   Same arguments as packFields38212. Absent fields are dropped and fields above 32 bits are cut into
%   words of up to 32 bits. value is uint32, width uint8, last is true for the final word.
packFields38212(fields, values);                       % checks names and ranges
value = zeros(0,1,'uint32');  width = zeros(0,1,'uint8');
for k = find([fields{:,2}] > 0)
    b = packFields38212(fields(k,:), onlyField(values, fields{k,1}));
    while ~isempty(b)
        n = min(32, numel(b));
        value(end+1,1) = sum(b(1:n).' .* 2.^(n-1:-1:0));  width(end+1,1) = n; %#ok<AGROW>
        b(1:n) = [];
    end
end
last = (1:numel(width)).' == numel(width);
end
function s = onlyField(values, name)
s = struct;
if isfield(values, name), s.(name) = values.(name); end
end
