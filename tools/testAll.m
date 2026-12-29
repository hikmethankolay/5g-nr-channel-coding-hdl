function testAll()
%testAll Runs every test file test/t*.m and raises an error if one fails
%   runtests('test') would find nothing: MATLAB only searches folders for names with "test"
root = fullfile(fileparts(mfilename('fullpath')), '..');
f = dir(fullfile(root,'test','t*.m'));
r = runtests(fullfile({f.folder}, {f.name}));
disp(table({r.Name}', [r.Passed]', [r.Duration]', 'VariableNames', {'Test','Passed','Seconds'}));
assert(numel(unique(extractBefore({r.Name},'/'))) == numel(f), 'testAll:missing', 'a test file did not run');
assertSuccess(r);
fprintf('testAll: %d tests in %d files passed\n', numel(r), numel(f));
end
