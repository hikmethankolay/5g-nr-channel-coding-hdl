# Out-of-context synthesis, placement and routing of one core. Writes the routed netlist for gateCheck.sh.
# Usage (project root): vivado -mode batch -source tools/implement.tcl -tclargs <core> <part> <period_ns>
lassign $argv core part period
set root [file normalize [file join [file dirname [info script]] ..]]
set out $root/build/$core/impl
file mkdir $out
read_verilog [glob $root/rtl/$core/*.v]
synth_design -top $core -part $part -mode out_of_context
create_clock -name clk -period $period [get_ports clk]
opt_design
place_design
phys_opt_design
route_design
report_utilization -file $out/utilization.rpt
report_timing_summary -max_paths 5 -file $out/timing.rpt
write_verilog -force -mode funcsim $out/netlist.v
set wns [get_property SLACK [get_timing_paths -setup]]
set whs [get_property SLACK [get_timing_paths -hold]]
set unrouted [llength [get_nets -quiet -hierarchical -filter {ROUTE_STATUS == UNROUTED || ROUTE_STATUS == CONFLICTS}]]
puts "ROUTED $core wns=$wns whs=$whs fmax=[format %.0f [expr {1000.0/($period-$wns)}]]MHz unrouted=$unrouted"
foreach t {"CLB LUTs" "CLB Registers" "Block RAM Tile" "DSPs"} {
  foreach l [split [report_utilization -return_string] "\n"] { if {[string match "| $t*" $l]} { puts "ROUTED $core $l"; break } }
}
