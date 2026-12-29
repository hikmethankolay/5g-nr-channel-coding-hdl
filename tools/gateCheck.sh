#!/bin/bash
# Replays the trace recorded by rtlCheck on the placed and routed netlist (functional, without delays).
# Usage (project root): VIVADO=/path/to/Vivado/bin tools/gateCheck.sh <core> [part] [period_ns]
# Run the tests of the core first (they write build/<core>/sim).
# SIM=verilator  simulates with Verilator. Needed for ldpc_decoder_hdl: the free Vivado simulator stops at 50000 instances.
# REUSE=1        keeps the netlist of the last run and only simulates.
set -euo pipefail
core=$1; part=${2:-xczu7ev-ffvc1156-2-e}; period=${3:-5}
root=$(cd "$(dirname "$0")/.." && pwd); bin=${VIVADO:-$(dirname "$(command -v vivado)")}
out="$root/build/$core/impl"; mkdir -p "$out"; cd "$out"   # Vivado leaves files in the current folder
[ -n "${REUSE:-}" ] || "$bin/vivado" -mode batch -nojournal -log "$out/vivado.log" -source "$root/tools/implement.tcl" -tclargs "$core" "$part" "$period" \
  | grep -E "^ROUTED|^ERROR|^CRITICAL" || { echo "$core: implementation failed, see $out/vivado.log"; exit 1; }
# the primitives of the netlist are held in reset for the first 100 ns
sed 's/repeat (3)/repeat (20)/; s/RTL_/GATE_/g' ../sim/tb.sv > tb.sv
grep -q 'repeat (20)' tb.sv
if [ "${SIM:-xsim}" = verilator ]; then
  rm -rf vsim
  ulimit -v 16000000   # kB for each process, a large netlist can otherwise use up the memory of the machine
  verilator --binary --timing -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN -O3 -j 3 --output-split 20000 --top-module tb --Mdir vsim \
    "$root/tools/gate_models.v" tb.sv netlist.v -y "$(dirname "$bin")/../data/verilog/src/unisims" +libext+.v > vsim.log 2>&1 \
    || { grep -m5 %Error vsim.log; echo "$core: Verilator failed, see $out/vsim.log"; exit 1; }
  ./vsim/Vtb > xsim.log
else
"$bin/xvlog" -sv tb.sv > xvlog.log
"$bin/xvlog" netlist.v "$(dirname "$bin")/../data/verilog/src/glbl.v" >> xvlog.log
"$bin/xelab" -L unisims_ver -L secureip -timescale 1ns/1ps work.tb work.glbl -s gate > xelab.log
"$bin/xsim" gate -R > xsim.log
fi
grep -E "GATE_(PASS|FAIL)|^cycle" xsim.log | sed "s/^/$core: /"
grep -q GATE_PASS xsim.log
