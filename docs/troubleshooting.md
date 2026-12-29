# Troubleshooting

## Building

**`buildCore` hangs after "Code generation" messages.**
HDL Coder starts any `vivado` or `quartus_sh` it finds on `PATH` to read its version. A wrapper that
waits for a container or for input blocks it. `buildCore` hides everything outside `/usr/local/bin`,
`/usr/bin` and `/bin` during this step. If your wrapper is in one of these folders, move it for the build.

**`Unable to calculate synthesis tool version number`.**
Same cause, but only a warning. The Verilog is complete.

**`HDL code generation does not support variable-size matrix type`.**
You used an index range that depends on a loop variable. See the rules in the
[development guide](development.md#rules-for-hdl-designs).

**`HDL Conformance check complete with N errors`.**
The details are in `build/<core>/hdl/<core>/hdlsrc/<core>_hdl_conformance_report.html`.

**`Undefined function 'ldpc_encoder_hdl_mex'`.**
The core is not built, or `build` is not on the path. Run `buildAll`, then `addpath build`.

## Testing

**`RTL_FAIL` or `rtlCheck:fail`.**
The first differing cycles are printed with the packed outputs in hexadecimal, port 1 in the lowest
bits. Usual causes: the HDL design was changed and not rebuilt, or the MEX function was not cleared
before the trace was recorded (`clear ldpc_encoder_hdl_mex`), so MATLAB did not start from reset.

**`verilator: command not found` or an unknown option `--binary`.**
Install Verilator 5.046 or newer. The complete compiler output is in `build/<core>/sim/build.log`.

**`Unsupported: Delayed assignment to array inside for loops`.**
Verilator is too old. Version 5.020 stops with this message, version 5.046 works.

**5G Toolbox functions fail inside a test.**
Check that no file on your path shadows a toolbox function, for example with `which -all ldpcEncode`.

**`testAll:missing`.**
A test file did not run at all, usually because of a syntax error in it. Run that file alone with `runtests`.

**`gateCheck.sh` stops with "implementation failed".**
The reason is in `build/<core>/impl/vivado.log`. The script also needs `build/<core>/sim`, so run the tests of the core first.

**`Number of instances in this design ... exceed maximum allowed 50000`.**
This is a limit of the free Vivado simulator. Add `SIM=verilator` in front of the `gateCheck.sh` command.

## Control messages

**`dci:data`.**
`data/dci_meanings.csv` is not part of the repository. Create it with
[step 7 of the getting started guide](getting-started.md#7-extract-the-tables-again-optional).

**`fields:range`.**
A value does not fit into its field. The message names the field and its width.

**`fields:unknown` or `dci:config`.**
A field or parameter name is misspelled, or the field does not exist in this configuration. Look at the output of the format
function: `disp(fields)`.

**The receiver reads wrong values.**
Both sides need the same configuration. One different parameter shifts all fields after it.

## Using a core

**Verilator prints `LATCH` or `WIDTH` warnings.**
HDL Coder reuses helper variables inside a combinational block and does not set all of them on every path. They are never
read outside the block, so no latch is built: the routed netlists contain none. `WIDTH` warnings come from sums that keep
their carry bit. Turn both off with `-Wno-LATCH -Wno-WIDTH`.

**No output.**
Check that `reset` is low, `clk_enable` is high, and exactly K or N input values were accepted. A value
counts only in cycles where `in_valid` and `in_ready` are both 1.

**The LDPC decoder reports `parity_ok = 0` for a good signal.**
Check, in this order: the sign (positive means bit 0), fillers set to +31, bits that were not
transmitted set to 0, the same `bg2` and `zc` as in the encoder, and the scaling. LLRs that round to
mostly 0 or ±1 lose too much information.

**The first 2·Zc information bits are missing in the encoder output.**
That is correct. The specification never transmits them, and the decoder reconstructs them.
