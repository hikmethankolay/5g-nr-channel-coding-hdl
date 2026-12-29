function buildCore(name, args)
%buildCore Builds hdl/<name>.m twice: build/<name>_mex for fast cycle-accurate simulation,
%   and rtl/<name>/*.v with HDL Coder. args: cell array of example inputs, one per port.
root = char(java.io.File(fullfile(fileparts(mfilename('fullpath')), '..')).getCanonicalPath());
addpath(fullfile(root,'hdl'));
od = fullfile(root,'build',name);  if ~isfolder(od), mkdir(od); end
codegen(name, '-args', args, '-d', fullfile(od,'mex'), '-o', fullfile(root,'build',[name '_mex']));
% HDL Coder launches any vivado/quartus it finds on PATH after codegen and can hang on it
oldPath = getenv('PATH');  restore = onCleanup(@() setenv('PATH',oldPath));
setenv('PATH','/usr/local/bin:/usr/bin:/bin');
cfg = coder.config('hdl');
cfg.TargetLanguage = 'Verilog';
cfg.ResetType = 'Synchronous';
cfg.GenerateReport = false;
cfg.GenerateHDLTestBench = false;
gd = fullfile(od,'hdl');  if isfolder(gd), rmdir(gd,'s'); end
codegen('-config', cfg, name, '-args', args, '-d', gd);
v = dir(fullfile(gd,'**','*.v'));
assert(~isempty(v), 'buildCore:noRtl', 'HDL Coder produced no Verilog for %s', name);
rd = fullfile(root,'rtl',name);  if isfolder(rd), rmdir(rd,'s'); end
mkdir(rd);
% HDL Coder gives RAM modules of different cores the same name but different content, and writes
% local paths and dates into the headers: prefix the submodules, drop those two header lines.
[~, mods] = fileparts({v.name});  mods = setdiff(cellstr(mods), name);
for k = 1:numel(v)
    txt = fileread(fullfile(v(k).folder, v(k).name));  file = v(k).name;
    for m = reshape(mods,1,[])
        txt = regexprep(txt, ['\<' m{1} '\>'], [name '_' m{1}]);
        file = regexprep(file, ['^' m{1} '\.v$'], [name '_' m{1} '.v']);
    end
    txt = regexprep(txt, '// (File Name|Created):[^\n]*\n', '');
    f = fopen(fullfile(rd,file), 'w');  fwrite(f, txt);  fclose(f);
end
fprintf('%s: %d Verilog file(s) in rtl/%s\n', name, numel(v), name);
end
