# UCI code block segmentation and CRC, transmit and receive

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clauses 5.2.1, 6.3.1.2.1 and 6.3.2.2.1 |
| Models | `src/segmentUci38212.m` (transmit), `src/desegmentUci38212.m` (receive) |
| HDL designs | `hdl/uci_segment_hdl.m` (transmit), `hdl/uci_desegment_hdl.m` (receive), both use `hdl/crcStep.m` |
| Verilog | `rtl/uci_segment_hdl/`, `rtl/uci_desegment_hdl/` |
| Test | `test/tUciSegmentHdl.m` |

## What it does

Uplink control information (UCI) of 12 to 1706 bits is polar coded. Before that:

1. Long messages are cut into two halves: if A >= 1013, or if A >= 360 and E >= 1088, where E is the total
   number of bits after rate matching.
2. If A is odd and there are two halves, one zero is put in front, so that both have the same length.
3. Each half, or the single block, gets its own CRC: 6 bits for A <= 19, 11 bits otherwise.

Messages of up to 11 bits get no CRC and use [the small block codes](small_block_codes.md) instead.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/uci-segmentation-dark.svg">
  <img alt="A zero is put in front if the length is odd. Then each block gets its checksum." src="../images/uci-segmentation-light.svg">
</picture>

The receive side joins the decoded blocks again. It removes the CRC bits and the leading zero, and reports for
each block whether its CRC was correct.

## Ports of the transmit core

| Name | Width | Dir | Meaning |
|---|---|---|---|
| `clk`, `reset`, `clk_enable` | 1 | in | Clock, synchronous reset (active high), stall when 0 |
| `start` | 1 | in | While `idle` is 1: sample `a` and `e` |
| `a` | 16 | in | A, 12 to 1706 |
| `e` | 32 | in | E, total rate matching output length of the UCI |
| `in_bit`, `in_valid` | 1 | in | Payload bit, taken when `in_ready` is 1 |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Input bits are accepted |
| `out_bit`, `out_valid` | 1 | out | Code block 0, then code block 1 if there is one |
| `out_last` | 1 | out | Last bit of each code block |
| `out_k` | 16 | out | K, bits per code block with CRC. Stable from the first to the last output bit |
| `ce_out` | 1 | out | Copy of `clk_enable`, added by HDL Coder |

## Ports of the receive core

| Name | Width | Dir | Meaning |
|---|---|---|---|
| `clk`, `reset`, `clk_enable` | 1 | in | Clock, synchronous reset (active high), stall when 0 |
| `start` | 1 | in | While `idle` is 1: sample `a` and `e` |
| `a`, `e` | 16, 32 | in | A and E, the same values as in the transmitter |
| `in_bit`, `in_valid` | 1 | in | C K decoded bits including CRC, taken when `in_ready` is 1 |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Stays 1 from the cycle after `start` until the last bit |
| `out_bit`, `out_valid` | 1 | out | A payload bits, one cycle after the input bit |
| `out_last` | 1 | out | Last payload bit |
| `cb_done` | 1 | out | One-cycle pulse after the last bit of each code block |
| `cb_err` | 1 | out | Valid with `cb_done`: 1 means that the CRC failed |
| `ce_out` | 1 | out | Copy of `clk_enable`, added by HDL Coder |

The payload leaves before the CRC result is known. Wait for the last `cb_done` before you use it.
`polar_decoder_hdl` can drive `in_bit` and `in_valid` directly. It reports the same CRC at `crc_ok`.

## Timing

Measured without input gaps: an input bit appears on the output one cycle later. `start` to the next `idle`
takes `C*K + 1` cycles: 20 for A = 13 (K = 19), 1037 for A = 1013 (C = 2, K = 518).
The receive core needs the same number (20 for A = 13).

## Connecting the polar encoder

The encoder works on one code block at a time. Stall the segmenter while it shows a bit that the encoder has
not taken. In Verilog:

```verilog
wire seg_ce = enc_ready | ~v;             // clk_enable of uci_segment_hdl
// polar_encoder_hdl: start = v, in_valid = v, in_bit = b, k = out_k, nmax10 = 1, e = E_r
```

`e` of the encoder is the length for one code block, `floor(E/C)`. [segmentation.md](segmentation.md)
explains the same connection for LDPC.

## How it works

The threshold comparisons are done in the `start` cycle. A counter tracks the bits of the current code
block. Every bit that leaves also goes through the CRC register. When A'/C bits are out, the register is
shifted out as parity, then the core starts the second code block or returns to idle. Halving A is a shift,
so there is no division.

## Example

Run in the project root:

```matlab
addpath src build test
A = 361;  E = 2000;
a = randi([0 1], A, 1);
c = segmentUci38212(a, E);                               % one column per code block
disp(size(c))
clear uci_segment_hdl_mex
Y = runBlocks(@uci_segment_hdl_mex, {uint16(A), uint32(E)}, {a}, 6);
disp(isequal(Y(Y(:,4) == 1, 3), c(:)))

c(7,2) = 1 - c(7,2);                                     % receive side, one wrong bit in the second block
[~, ok] = desegmentUci38212(c, A);  disp(ok)
clear uci_desegment_hdl_mex
Y = runBlocks(@uci_desegment_hdl_mex, {uint16(A), uint32(E)}, {c(:)}, 7);
fprintf('%d payload bits, %d wrong, cb_err: %d %d\n', nnz(Y(:,4)), nnz(Y(Y(:,4) == 1, 3) ~= a), Y(Y(:,6) == 1, 7));
```

Output:

```text
   192     2
   1
   1   0
361 payload bits, 1 wrong, cb_err: 0 1
```

Rebuild the MEX files and the Verilog with

```text
matlab -batch "addpath tools; x = {false,uint16(0),uint32(0),false,false}; buildCore('uci_segment_hdl',x); buildCore('uci_desegment_hdl',x)"
```

## Verification

| Check | Reference | Result |
|---|---|---|
| Model, 5 sizes with one and two code blocks, even and odd | clause 5.2.1 written with `nrCRCEncode` | pass |
| HDL design, every A from 12 to 1706, E below 1088 for half of the sizes and above for the others, back to back, random input gaps | model | pass |
| Segmenter driving `polar_encoder_hdl` (MEX), 6 messages with one and two code blocks | models | pass |
| Verilog (Verilator), 12 messages around the limits (19/20, 359/360, 1087/1088, 1012/1013, 1706) | MATLAB trace, all outputs in every cycle | pass, 7176 cycles |
| Receive core, every A from 12 to 1706, every second message with one wrong bit | transmitted payload, block that must fail | pass |
| Receive Verilog (Verilator), 12 messages around the same limits | MATLAB trace, all outputs in every cycle | pass, 7175 cycles |

## Limitations

* The cores do not check that A is in the range 12 to 1706.
* The chain with the polar encoder was simulated with the MEX files, not in Verilog. The receive core was not
  simulated together with the polar decoder.
* The Verilog has been simulated. It has not run on an FPGA.
