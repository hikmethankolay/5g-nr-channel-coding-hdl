# Development guide: how a block is built

Every block follows the same path from the specification to checked Verilog.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/dev-steps-dark.svg">
  <img alt="Tables, model, model test, HDL design, build, design test and Verilog test, in this order." src="images/dev-steps-light.svg">
</picture>

| Step | File | Rule |
|---|---|---|
| 1. Tables | `data/*.csv` | Extracted from the 3GPP document (`.docx`) by a script in `tools/`, never typed or copied from a toolbox |
| 2. Reference model | `src/<name>38212.m` | Plain MATLAB, readable next to the clause it implements. No 5G Toolbox calls |
| 3. Model test | `test/tModels*.m` | Compared with 5G Toolbox (an independent implementation) and/or the spec equations |
| 4. HDL design | `hdl/<name>_hdl.m` | One function call = one clock cycle, state in `persistent` variables |
| 5. Build | `tools/buildCore.m` | Produces `build/<name>_hdl_mex` (fast simulation) and `rtl/<name>_hdl/*.v` |
| 6. HDL design test | `test/t<Name>Hdl.m` | MEX output compared with the reference model over all sizes and corner cases |
| 7. RTL test | `tools/rtlCheck.m` | Verilator replays the MATLAB trace on the Verilog, every output compared every cycle |

`hdl/ldpc_encoder_hdl.m` and `test/tLdpcEncoderHdl.m` are the worked example of steps 4 to 7.

Message formats have no HDL design. A format is a function that returns `fields`, an n-by-2 cell with names and widths in
the order of the clause, and `field_packer_hdl` does the rest. `src/dciFormat0_0.m` is a short example.

After step 7, `tools/gateCheck.sh` can place and route the core and replay the same trace on the routed netlist, see
[FPGA results](fpga.md#place-and-route-a-core-yourself).

Add a new core to `tools/buildAll.m`, a new test file `test/t*.m` is found by `testAll` on its own.

## Documentation and diagrams

The diagrams are drawn by a script, so that they are easy to change and to compare in a pull request. Never edit
`docs/images/` by hand.

1. Edit `docs/diagrams/content.py`. A diagram is a list of boxes with column and row, and a list of arrows. The arrows find
   their way on their own.
2. Run `python3 docs/diagrams/generate.py`. It writes a light and a dark file, and stops if a label does not fit.
3. Look at the result, then put it into the page with a `<picture>` element, as on the existing pages. GitHub then shows the
   version that fits the reader's theme.
4. Run `python3 tools/checkDocs.py`. It finds broken links, missing files, unused diagrams and cores without documentation.

## Checks on GitHub

Every pull request runs `.github/workflows/checks.yml`: Verilator reads all cores, the documentation is checked, the diagrams
must match their sources, and the commit messages must follow [CONTRIBUTING](../CONTRIBUTING.md#commit-messages). MATLAB is
not available there, so **the MATLAB tests must be run on your computer**, and their output belongs in the pull request.

## Naming

* The suffix `38212` on models avoids shadowing toolbox functions. `ldpcEncode` in this project
  once shadowed the Communications Toolbox function of that name and broke `nrLDPCEncode`.
* Rules from other specifications carry the number of their document, for example `betaOffset38213`.
* Configuration fields use the RRC parameter names of the specification, with `-` replaced by `_`.
* HDL designs end in `_hdl`, and the Verilog module has the same name.
* `<NULL>` filler bits are `-1` in models, `0` in hardware bit streams.

## Rules for HDL designs

* Interface: `start` (with `idle` high, samples the configuration ports), `in_*`/`in_valid`/`in_ready`
  for input, `out_*`/`out_valid`/`out_last` for output. There is no `out_ready`: HDL Coder's
  `clk_enable` stalls the whole core.
* Write the pipeline from the last stage to the first, so that every stage reads the registers
  written in the previous cycle.
* Memories: `hdl.RAM('RAMType','Simple dual port')`, read data arrives in the next call.
* Fixed sizes only. `x(i:32:384)` with a loop variable `i` is rejected as variable-size: index
  element by element instead. Shift amounts used as slice bounds need `coder.unroll`/`coder.const`.
* Use integer types for counters and `fi(...,hdlfimath)` for datapath words. No division or
  modulo by a run-time value: use iterative subtraction, or take a precomputed value as a port.
* Constant tables are literal arrays in generated functions (`tools/makeRoms.m`).

## Known tool behaviour

* After generating code, HDL Coder starts any `vivado` or `quartus_sh` found on `PATH` to read its
  version. A slow or interactive wrapper there makes it hang. `buildCore` therefore narrows `PATH`
  during code generation.
* A MEX function keeps its `persistent` state between calls. Call `clear <name>_hdl_mex` before
  recording a trace, because the RTL starts from reset.
* `runtests('test')` finds no tests in this project and still reports success, because MATLAB only searches folders for file
  names that contain "test". Use `testAll`.
* LibreOffice could not convert the Word file of TS 38.212 V20.0.0 to PDF. `tools/spec_docx.py` therefore reads the tables
  directly from the `.docx` file.

## Moving to a newer version of the specification

1. Download the new version next to the old one in `specs/` and compare the texts, for example with `pandoc -t plain` and `diff`.
2. Run all extraction scripts with the new document. `data/` changes only where a table changed.
3. Update the models of the changed clauses, then the cores, tests and pages.

Between V19.2.0 and V20.0.0, clause 5 with all codes and tables did not change. The changes were in control information.
