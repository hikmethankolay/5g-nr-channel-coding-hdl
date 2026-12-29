function t = polarTable(name)
%polarTable Column vector from data/polar_<name>.csv: 'sequence', 'interleaver' or 'subblock'
persistent T
if isempty(T)
    d = fullfile(fileparts(mfilename('fullpath')), '..', 'data');
    for f = ["sequence" "interleaver" "subblock"]
        T.(f) = readmatrix(fullfile(d, "polar_" + f + ".csv"));
    end
end
t = T.(name);
end
