# Getting started

This guide goes from an empty machine to checked Verilog. Every step says what you should see.

## 1. Choose what you need

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/where-to-start-dark.svg">
  <img alt="Verilog users copy a folder of rtl, model users need only MATLAB, and developers build and test the cores." src="images/where-to-start-light.svg">
</picture>

| You want to | You need |
|---|---|
| Use the Verilog in your FPGA project | Nothing but the `rtl/` folder. Go to [step 6](#6-use-the-verilog) |
| Run the reference models | MATLAB |
| Build and simulate the HDL designs | + MATLAB Coder, Fixed-Point Designer, HDL Coder, a C compiler |
| Run all tests | + 5G Toolbox (and the Communications Toolbox it requires), Verilator 5.046, and one table file from [step 7](#7-extract-the-tables-again-optional) |
| Place and route a core | + AMD Vivado (2026.1 was used) |
| Extract the tables again | + Python 3 (standard library only), the 3GPP document |

Developed and tested with MATLAB R2026b and Verilator 5.046 on Fedora Linux. Other versions and
operating systems have not been tested.

Check your products in MATLAB:

```matlab
ver
```

Install the open source tools on Fedora:

```bash
sudo dnf install verilator gcc-c++ python3
```

On Debian or Ubuntu the package names are `verilator g++ python3`, but check the version with `verilator --version`. Version
5.046 was used. The package of Ubuntu 24.04 is 5.020, and that version cannot read the LDPC decoder. In this case
[build Verilator from its sources](https://verilator.org/guide/latest/install.html).

## 2. Get the project

Clone or copy the repository and open a terminal in its top folder, the one that contains `src` and
`hdl`. **All commands in this documentation are run from this folder.**

## 3. Run a first model (no build needed)

Start MATLAB in the project folder and type:

```matlab
addpath src
c = randi([0 1], 22*64, 1);          % 1408 random bits: base graph 1, lifting size 64
d = encode38212(c, 1);               % LDPC encoder: 4224 coded bits
y = 1 - 2*d + 0.8*randn(size(d));    % send 0 as +1 and 1 as -1, add noise
llr = max(min(round(4*y),31),-31);   % 6-bit soft values
[bits, ok, iterations] = decode38212(llr, 1, 10);
raw_errors = sum((y<0) ~= d)         % several hundred received bits are wrong ...
isequal(bits, c)                     % ... and the decoder repairs all of them: 1
```

## 4. Build all cores

```bash
matlab -batch "addpath tools; buildAll"
```

This took about five minutes on a desktop computer with 20 threads. For each core it creates a MEX file in `build/` and Verilog in `rtl/`. The LDPC decoder is the
largest one. A line like this appears for every core:

```text
ldpc_encoder_hdl: 2 Verilog file(s) in rtl/ldpc_encoder_hdl
```

To build a single core, copy its line from `tools/buildAll.m`.

## 5. Run the tests

```bash
matlab -batch "addpath tools; testAll"
```

This takes a while: 40 to 60 minutes on the same computer. For each core you see a line such as
`ldpc_encoder_hdl: RTL_PASS 447783 cycles`. The last line starts with `testAll:` and says how many tests in how many
files passed. To run the tests of one block only:

```bash
matlab -batch "assertSuccess(runtests('test/tLdpcEncoderHdl.m'))"
```

What the tests prove is described in [Verification](verification.md).

## 6. Use the Verilog

1. Copy the folder of the core, for example `rtl/ldpc_encoder_hdl/`, into your project and add all its
   `.v` files. Module names are unique, so folders of several cores can be combined.
2. Instantiate the module. The [LDPC encoder page](blocks/ldpc_encoder.md#usage-example) has a template.
3. Connect `clk`, `reset` (synchronous, active high) and tie `clk_enable` to 1.
4. Follow the [interface rules](architecture.md#interface-shared-by-all-cores).

## 7. Extract the tables again (optional)

The tables in `data/` come from the specification, not from a toolbox. To reproduce them:

1. Download `38212-k00.zip` (3GPP TS 38.212 version 20.0.0) from
   `https://www.3gpp.org/ftp/Specs/archive/38_series/38.212/`. It is free of charge, but copyrighted, so it is
   not part of this repository. `k00` is the 3GPP code for version 20.0.0.
2. Unpack it to `specs/38212-k00/38212-k00.docx` in the project folder. Git ignores `specs/`.
3. Run:

```bash
D=specs/38212-k00/38212-k00.docx
python3 tools/extract_tables.py $D data               # LDPC base graphs
python3 tools/extract_polar_tables.py $D data         # polar code tables
python3 tools/extract_small_block_table.py $D .       # small block code, data/ and hdl/
python3 tools/extract_pucch_table.py $D data          # PUCCH symbols
python3 tools/extract_dci_tables.py $D data           # antenna ports, precoding, SRS and other DCI tables
matlab -batch "addpath tools; makeRoms; makePolarRoms; makePucchRom"  # table functions in hdl/
```

The first script prints `bg1 316 edges` and `bg2 197 edges`. All scripts check the structure of the
tables and stop if anything does not fit. The files in `data/` and `hdl/` should not change.

One file is not in the repository, because it contains wording of the specification: `data/dci_meanings.csv`. Only
`dciMeaning38212`, `dciDecode38212` and their tests need it. `extract_dci_tables.py` creates it.

## 8. Build a control message (optional)

DCI, UCI and SCI messages start as a list of fields. This example builds the message that schedules an uplink
transmission, and reads it back:

```matlab
addpath src
fields = dciFormat0_0(struct('nRB',106));                  % field names and widths for a 106 block bandwidth part
bits = packFields38212(fields, struct('modulationAndCodingScheme',9));
values = unpackFields38212(fields, bits);
values.modulationAndCodingScheme                           % 9
```

The formats and their parameters are on the pages [DCI formats](blocks/dci_formats.md),
[DCI scheduling formats](blocks/dci_formats_scheduling.md), [UCI on PUCCH](blocks/uci_pucch.md),
[UCI on PUSCH](blocks/uci_pusch.md) and [Sidelink](blocks/sidelink.md).

## If something fails

See [Troubleshooting](troubleshooting.md).
