function g = concatenate38212(f)
%concatenate38212 Code block concatenation, TS 38.212 clause 5.5
%   f: cell array, f{r} is the column of E_r rate matched bits of code block r
g = vertcat(f{:});
end
