# LDPC encoder (`ldpc_encoder_hdl`)

Implements TS 38.212 V20.0.0 clause 5.3.2 for both base graphs and all 51 lifting sizes (102 codes), selected
at run time, one code block at a time.

| File | Content |
|---|---|
| `src/encode38212.m` | Reference model |
| `src/ldpcBaseGraph.m`, `src/ldpcLiftingSizes.m` | Tables 5.3.2-1 to 5.3.2-3 |
| `hdl/ldpc_encoder_hdl.m` | HDL design (helpers `modZ.m`, `rotStage.m`, table `encRom.m`) |
| `rtl/ldpc_encoder_hdl/` | Generated Verilog |
| `test/tModels.m`, `test/tLdpcEncoderHdl.m` | Tests |

New to LDPC? Read [the primer](../background.md) first.

The configuration ports can also be computed in hardware, with [`sch_setup_hdl`](sch_setup.md).

## What goes in and out

| | Base graph 1 | Base graph 2 |
|---|---|---|
| Input bits K | 22·Zc | 10·Zc |
| Output bits N | 66·Zc | 50·Zc |
| Largest block (Zc = 384) | 8448 → 25344 | 3840 → 19200 |

The code word has N + 2·Zc bits. The spec never transmits the first 2·Zc information bits, so the
output starts at information bit 2·Zc and continues with the parity bits.

## Ports

`clk`, `reset` (synchronous, active high), `clk_enable` and `ce_out` are added by HDL Coder.

| Port | Width | Dir | Meaning |
|---|---|---|---|
| `start` | 1 | in | Starts a block when `idle` is 1. Samples `bg2` and `zc` |
| `bg2` | 1 | in | 0: base graph 1, 1: base graph 2 |
| `zc` | 16 | in | Lifting size, one of the 51 values of Table 5.3.2-1 |
| `in_bit` | 1 | in | Bits c_0, c_1, … Filler bits are sent as 0 |
| `in_valid` | 1 | in | `in_bit` is valid. It is taken when `in_ready` is also 1 |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Ready for input bits |
| `out_bit` | 1 | out | Bits d_0, d_1, … Filler positions carry 0 |
| `out_valid` | 1 | out | `out_bit` is valid |
| `out_last` | 1 | out | Marks d_{N-1} |

There is no `out_ready`. To pause the output, drive `clk_enable` low, which freezes the whole core.

## Timing

1. Cycle 0: `idle` = 1 and `start` = 1.
2. From cycle 1: `in_ready` = 1. K input bits are taken, one per cycle.
3. The core computes the parity bits.
4. N output bits leave on consecutive cycles.

Measured cycles from `start` to `out_last`, without input gaps:

| | Total cycles | Zc = 384 |
|---|---|---|
| Base graph 1 | K + N + 364 | 34156 |
| Base graph 2 | K + N + 220 | 23260 |

Almost all of the time is the bit-serial input and output. The computation itself does not depend on
Zc because all Zc rows of a base graph row are processed at once.

## How it works

**The matrix.** The parity check matrix H is a small table (the base graph) in which every entry
stands for a Zc × Zc block. An empty entry is a zero block. An entry with value P is an identity
matrix shifted right by P columns. Multiplying such a block by a vector x only rotates it:
`y(r) = x((r+P) mod Zc)`. So all the hardware needs is a rotator and XOR gates.

**Solving for the parity.** The spec only says H·c = 0. The base graphs are built so that this can be
solved without a matrix inversion:

1. Add rows 0 to 3. The parity columns p1, p2, p3 appear twice and cancel. The column p0 appears three
   times, twice with the same shift, so one shifted copy of p0 is left. Rotating the sum back gives p0.
2. Row 0 then has one unknown, p1. Row 1 gives p2, and row 3 gives p3.
3. Every further row (4 to 45, or 4 to 41) has exactly one new parity column with shift 0.

**One schedule for everything.** Each step above is "rotate some columns, XOR them, store the result
in the next column". `tools/makeRoms.m` turns the base graph into a list of (column, shift, last)
entries, 319 for base graph 1 and 175 for base graph 2. For step 1 it subtracts the shift of p0 from
every shift in advance, so the hardware does not need a separate "rotate back" operation. The core
reads one entry per clock cycle.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/ldpc-encoder-dark.svg">
  <img alt="Columns of data bits are rotated and added up row by row. The sums are the parity bits and go back into the memory." src="../images/ldpc-encoder-light.svg">
</picture>

**Rotating by any size.** A normal barrel shifter only rotates by its full width. For a word of Zc
bits, the core shifts right by P and left by Zc−P, combines both, and clears everything above bit
Zc−1.

**Shift modulo Zc.** The table holds V, and the shift is V mod Zc. Instead of a divider, four pipeline
stages subtract Zc·128, Zc·64, … Zc whenever the value is large enough.

**Waiting.** The first four results are needed by later rows. The core stops issuing entries until
each of them is written back.

## Usage example

From the project root in MATLAB, after [building](../getting-started.md):

```matlab
addpath src test build
c = randi([0 1], 22*64, 1);                                       % base graph 1, Zc = 64
d = encode38212(c, 1);                                            % reference model
hw = runCore(@ldpc_encoder_hdl_mex, {false, uint16(64)}, c);      % cycle-accurate hardware model
isequal(hw, d)                                                    % 1
```

In Verilog:

```verilog
ldpc_encoder_hdl enc (
  .clk(clk), .reset(reset), .clk_enable(1'b1), .ce_out(),
  .start(start), .bg2(1'b0), .zc(16'd64),
  .in_bit(in_bit), .in_valid(in_valid), .in_ready(in_ready), .idle(idle),
  .out_bit(out_bit), .out_valid(out_valid), .out_last(out_last));
```

## Verification

| Check | Compared with | Coverage | Result |
|---|---|---|---|
| Model | `nrLDPCEncode` (5G Toolbox) | 102 codes, random fillers | identical |
| Model | H·c = 0, with H built from the definition in the spec | 102 codes | holds |
| HDL design | Model | 102 codes, random input gaps, back to back | identical |
| Verilog in Verilator | HDL design, all outputs in every cycle | both base graphs, every Zc up to 60 and six larger ones up to 384; 447783 cycles | 0 mismatches |

## Limitations

* The ports are not checked. A `zc` that is not in Table 5.3.2-1 gives a meaningless result.
* The input of the next block is accepted only after the output of the current one.
* Size and clock rate are in [FPGA results](../fpga.md).
* 1 bit per cycle in and out. The internal computation could serve a much wider interface.
