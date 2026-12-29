function c = dciConfig38212(cfg, def)
%dciConfig38212 Fills missing fields of the configuration struct of a DCI format function
%   def: default values, [] marks a field that must be given. Unknown names in cfg are an error.
c = def;
for n = fieldnames(cfg).'
    assert(isfield(def, n{1}), 'dci:config', 'unknown configuration field %s', n{1});
    c.(n{1}) = cfg.(n{1});
end
for n = fieldnames(def).'
    assert(~isempty(c.(n{1})), 'dci:config', 'configuration field %s is required', n{1});
end
end
