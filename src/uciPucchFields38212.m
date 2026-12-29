function [f1, f2] = uciPucchFields38212(reports)
%uciPucchFields38212 Order of several CSI reports, TS 38.212 Tables 6.3.1.1.2-12, -13 and -14
%   reports: cell array in increasing order of the priority value of TS 38.214 clause 5.2.5. Each element
%            is a result of csiFieldsReport38212, or the field list of csiFieldsBeam38212.
%   f1: fields of the first (or only) UCI bit sequence.
%   f2: fields of the second sequence; [] if no report is of two parts.
%   The fields of report n get the prefix "n<n>_". Give both lists to uciPucchBits38212.
f1 = cell(0,2);  wb = cell(0,2);  sb = cell(0,2);  two = false;
for n = 1:numel(reports)
    r = reports{n};
    if iscell(r), r = struct('twoPart', false, 'part1', {r}, 'wideband', {cell(0,2)}, 'subband', {cell(0,2)}); end
    p = @(f) [strcat(sprintf('n%d_', n), f(:,1)), f(:,2)];
    f1 = [f1; p(r.part1)];  wb = [wb; p(r.wideband)];  sb = [sb; p(r.subband)]; %#ok<AGROW>
    two = two || r.twoPart;
end
if two, f2 = [wb; sb]; else, f2 = []; end
end
