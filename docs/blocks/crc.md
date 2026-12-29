# CRC generator and checker

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clause 5.1; the 24 leading ones of clause 7.3.2 |
| Model | `src/crc38212.m` |
| HDL design | `hdl/crc_hdl.m` (uses `hdl/crcStep.m`) |
| Verilog | `rtl/crc_hdl/crc_hdl.v` |
| Tests | `test/tModelsCrcSegPbch.m`, `test/tCrcHdl.m` |

## What it does

A cyclic redundancy check (CRC) lets the receiver find out whether a block of bits arrived without
errors. The transmitter computes `L` parity bits from the data and sends them after the data. The
receiver repeats the computation; a different result means that the block is wrong.

One core does both jobs, selected by the `check` port:

* **generate** (`check = 0`): the data bits pass through and the `L` parity bits follow.
* **check** (`check = 1`): data and parity pass through, and `out_err` comes with the last bit.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/crc-dark.svg">
  <img alt="Every input bit is combined with the top bit of a register, which holds the checksum at the end." src="../images/crc-light.svg">
</picture>

## Polynomials

| `poly` | Model name | L | Used in TS 38.212 for |
|---|---|---|---|
| 0 | `'24A'` | 24 | transport blocks with A > 3824 |
| 1 | `'24B'` | 24 | code blocks when there is more than one |
| 2 | `'24C'` | 24 | BCH |
| 3 | `'16'` | 16 | transport blocks with A <= 3824 |
| 4 | `'11'` | 11 | uplink control information (UCI) with polar coding |
| 5 | `'6'` | 6 | short UCI with polar coding |
| 6 | `'24C'` with `dciOnes = true` | 24 | DCI: 24 ones are put in front of the data for the calculation only |

## Ports

| Name | Width | Dir | Meaning |
|---|---|---|---|
| `clk`, `reset`, `clk_enable` | 1 | in | Clock, synchronous reset (active high), stall when 0 |
| `start` | 1 | in | While `idle` is 1: sample `poly` and `check`, begin a block |
| `poly` | 8 | in | Table above, 0 to 6 (larger values act as 6) |
| `check` | 1 | in | 0 generate, 1 check |
| `in_bit` | 1 | in | Input bit, a_0 first |
| `in_valid` | 1 | in | `in_bit` and `in_last` are valid; taken when `in_ready` is 1 |
| `in_last` | 1 | in | Last bit: the last data bit in generate mode, the last parity bit in check mode |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Input bits are accepted |
| `out_bit`, `out_valid` | 1 | out | Output bit |
| `out_last` | 1 | out | Last output bit of the block |
| `out_err` | 1 | out | Check mode, valid with `out_last`: 1 means CRC mismatch |
| `ce_out` | 1 | out | Copy of `clk_enable`, added by HDL Coder |

## Timing

Measured on the cycle-accurate MEX, without input gaps:

* An accepted input bit appears on `out_bit` one cycle later.
* `start` to the next `idle`: `A + L + 1` cycles in both modes (A = 100, CRC24A: 125 cycles).
* The next `start` is accepted in the first `idle` cycle, the same cycle as `out_last`.

## How it works

Read the bits as coefficients of a polynomial over GF(2), where addition is xor. The parity bits are
the remainder of dividing `data * D^L` by the generator polynomial. Long division needs one step per
bit: shift the remainder left; if the bit that leaves differs from the incoming bit, xor the
polynomial into the remainder.

The register is **left aligned**: for L = 6, 11 or 16 only the top L of its 24 bits are used. The bit
that leaves is then always bit 24, so one circuit serves all lengths.

Checking uses the same division. When the parity bits are fed in after the data, the remainder is zero
if and only if the CRC matches.

For DCI the 24 leading ones are not sent. They always leave the register in the same state
(`0x32E241`), so the core loads that constant instead of spending 24 cycles.

## Example

Run in the project root:

```matlab
addpath src build test
a = [1 0 1 1 0 0 1 0].';
b = crc38212(a, '11');                       % data followed by 11 parity bits
[~, p] = crc38212(b, '11');                  % check: p is all zero
fprintf('%d', b); fprintf('  errors: %d\n', any(p));

last = (1:numel(a)).' == numel(a);           % the same block through the hardware design
clear crc_hdl_mex
Y = runBlocks(@crc_hdl_mex, {uint8(4), false}, {[a last]}, 6);
disp(isequal(Y(Y(:,4) == 1, 3), b))
```

Output:

```text
1011001010000010111  errors: 0
   1
```

Rebuild the MEX file and the Verilog with

```text
matlab -batch "addpath tools; buildCore('crc_hdl', {false,uint8(0),false,false,false,false})"
```

## Verification

| Check | Reference | Result |
|---|---|---|
| Model, 6 polynomials, 44 sizes from 1 to 8424 bits, plus one flipped bit each | `nrCRCEncode` | pass |
| Model with 24 leading ones, A = 12 to 140 | `nrCRCEncode` on the literal sequence of clause 7.3.2 | pass |
| HDL design, 7 `poly` values, 44 sizes, generate / check good / check one wrong bit, back to back, random input gaps | model | pass |
| Verilog (Verilator), 7 `poly` values, 15 sizes, same three modes | MATLAB trace, all outputs in every cycle | pass, 52865 cycles |

## Limitations

* One bit per cycle.
* The checker passes the parity bits on together with the data. The receive cores that need the data
  alone remove them: [cb_desegment_hdl](segmentation.md), [uci_desegment_hdl](uci_segmentation.md) and
  [pbch_payload_rx_hdl](pbch_payload.md).
* The CRC of the DCI with its RNTI (clause 7.3.2) has [its own core](dci_crc.md).
* The Verilog has been simulated and synthesized, see [FPGA results](../fpga.md). It has not run on an FPGA.
