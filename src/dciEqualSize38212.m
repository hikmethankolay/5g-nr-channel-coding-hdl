function varargout = dciEqualSize38212(varargin)
%dciEqualSize38212 Zero padding of field lists of one DCI format to the size of the largest
%   [a, b, ..] = dciEqualSize38212(a, b, ..) for
%     format 0_1, 0_2, 1_1 or 1_2 on the primary cell and on an SCell that schedules the primary cell,
%     format 1_1 or 1_2 in several search spaces of one bandwidth part (TS 38.212 clauses 7.3.1.1.2 to 7.3.1.2.3).
%   Call it before dciSizeAlign38212, and again with the aligned list afterwards: padding of steps 4B and 4C applies to
%   both cells.
n = max(cellfun(@(f) sum([f{:,2}]), varargin));
varargout = cellfun(@(f) dciPad38212(f, n), varargin, 'UniformOutput', false);
end
