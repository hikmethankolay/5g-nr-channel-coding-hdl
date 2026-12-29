# Out-of-context Vivado synthesis of one generated core.
# Usage (project root): vivado -mode batch -source tools/synth.tcl -tclargs <core> <part> <period_ns>
lassign $argv core part period
set out build/$core/synth
file mkdir $out
read_verilog [glob rtl/$core/*.v]
synth_design -top $core -part $part -mode out_of_context
create_clock -name clk -period $period [get_ports clk]
report_utilization -file $out/utilization.rpt
report_timing_summary -max_paths 5 -file $out/timing.rpt
set wns [get_property SLACK [get_timing_paths -setup]]
puts "RESULT $core $part period=$period wns=$wns fmax_est=[format %.1f [expr {1000.0/($period-$wns)}]]MHz"
foreach t {"CLB LUTs" "Slice LUTs" "LUT as Memory" "CLB Registers" "Slice Registers" "Block RAM Tile" "DSPs"} {
  foreach l [split [report_utilization -return_string] "\n"] { if {[string match "| $t*" $l]} { puts "RESULT $l"; break } }
}
