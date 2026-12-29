function rtlCheck(name, inPorts, outPorts, X, Y)
%rtlCheck Replays a recorded cycle trace on the generated Verilog and compares every output
%   rtlCheck(name, {'start',1; 'zc',16}, {'idle',1; ...}, X, Y)
%   inPorts/outPorts: port name and bit width, in function argument order
%   X, Y: one row per clock cycle, one column per port, integer values (negative allowed)
%   for the MATLAB core called once per cycle from its reset state. Errors on any mismatch.
root = fullfile(fileparts(mfilename('fullpath')), '..');
od = fullfile(root,'build',name,'sim');  if ~isfolder(od), mkdir(od); end
wi = [inPorts{:,2}];  wo = [outPorts{:,2}];
writeHex(fullfile(od,'in.hex'), X, wi);  writeHex(fullfile(od,'out.hex'), Y, wo);
n = size(X,1);
decl = '';  conn = '';  p = 0;
for k = 1:numel(wi)
    conn = sprintf('%s    .%s(x[%d:%d]),\n', conn, inPorts{k,1}, p+wi(k)-1, p);  p = p + wi(k);
end
p = 0;
for k = 1:numel(wo)
    conn = sprintf('%s    .%s(y[%d:%d]),\n', conn, outPorts{k,1}, p+wo(k)-1, p);  p = p + wo(k);
end
tb = [ ...
"`timescale 1ns/1ns"
"module tb;"
sprintf("  localparam N = %d, WI = %d, WO = %d;", n, sum(wi), sum(wo))
"  reg clk = 0, reset = 1; reg [WI-1:0] x = 0; wire [WO-1:0] y; wire ce_out;"
"  reg [WI-1:0] xi [0:N-1]; reg [WO-1:0] yo [0:N-1];"
"  integer t, bad = 0;"
sprintf("  %s dut (\n    .clk(clk), .reset(reset), .clk_enable(1'b1),\n%s    .ce_out(ce_out));", name, conn)
"  initial begin"
sprintf("    $readmemh(""%s"", xi); $readmemh(""%s"", yo);", fullfile(od,'in.hex'), fullfile(od,'out.hex'))
"    repeat (3) begin #5 clk = 1; #5 clk = 0; end"
"    reset = 0;"
"    for (t = 0; t < N; t = t + 1) begin"
"      x = xi[t]; #5;"
"      if (y !== yo[t]) begin bad = bad + 1; if (bad < 6) $display(""cycle %0d: got %h expected %h"", t, y, yo[t]); end"
"      clk = 1; #5 clk = 0;"
"    end"
"    if (bad == 0) $display(""RTL_PASS %0d cycles"", N); else $display(""RTL_FAIL %0d of %0d cycles"", bad, N);"
"    $finish;"
"  end"
"endmodule"];
writelines(tb, fullfile(od,'tb.sv'));
cmd = sprintf(['cd "%s" && env -u LD_LIBRARY_PATH verilator --binary --timing -Wno-fatal -Wno-lint -O3 -j 4 --x-assign unique ' ...
    '--top-module tb tb.sv "%s"/*.v > build.log 2>&1 && ./obj_dir/Vtb'], od, fullfile(root,'rtl',name));
[s, msg] = system(cmd);
assert(s == 0 && contains(msg,'RTL_PASS'), 'rtlCheck:fail', '%s: %s (see %s/build.log)', name, msg, od);
fprintf('%s: %s\n', name, strtrim(extractBefore([msg newline], newline)));
end
function writeHex(file, X, w)
% Port 1 in the least significant bits, one hex word per cycle
B = zeros(size(X,1), sum(w), 'uint8');  p = 0;
for k = 1:numel(w)
    v = mod(double(X(:,k)), 2^w(k));
    for b = 1:w(k), B(:,p+b) = mod(floor(v/2^(b-1)),2); end
    p = p + w(k);
end
B(:, end+1:4*ceil(end/4)) = 0;
nib = reshape(double(B).', 4, []).' * [1;2;4;8];
H = reshape(nib, [], size(X,1)).';
D = '0123456789abcdef';
f = fopen(file,'w');  fwrite(f, [reshape(D(fliplr(H)+1),size(H)), repmat(newline,size(H,1),1)].');  fclose(f);
end
