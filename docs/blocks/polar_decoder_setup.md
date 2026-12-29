# Polar decoder setup (`polar_decoder_setup_hdl`)

Works out the ports `n`, `in_kind` and `in_pos` of `polar_decoder_hdl` from K and E. No processor and no table in
software is needed.

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clauses 5.3.1, 5.3.1.1, 5.3.1.2, 5.4.1.1 |
| Model | `src/polarDecodeConfig38212.m`, `src/polarConstruct38212.m` |
| HDL | `hdl/polar_decoder_setup_hdl.m`, with the helpers and tables of `polar_encoder_hdl` |
| Tests | `test/tPolarDecoderSetupHdl.m`, `test/polar_setup_tb.sv` |

## What it does

The decoder needs the role of every position i of the code: frozen, information or parity check. For an information
position it also needs the index of the output bit. The core works in three passes over one memory:

1. Mark every index that rate matching makes useless (`Q_F,tmp`).
2. Read Table 5.3.1.2-1 from the most reliable index down and take the first K + nPC free ones. For the uplink with
   K = 18 to 25, pick the parity check positions.
3. Number the information positions. For the downlink the number goes through the interleaver of clause 5.3.1.1.

Then the N rows can be read at one row per clock cycle.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/polar-decoder-setup-dark.svg">
  <img alt="The core marks the positions lost by rate matching, takes the most reliable remaining ones for data, and shows one role per position." src="../images/polar-decoder-setup-light.svg">
</picture>

## Ports

`clk`, `reset` (synchronous), `clk_enable` and `ce_out` are added by HDL Coder.

| Name | Width | Direction | Meaning |
|---|---|---|---|
| `start` | 1 | in | With `idle` = 1, samples `k`, `e`, `nmax10` |
| `k` | 16 | in | K, bits of the code block including CRC. Downlink: at most 164 |
| `e` | 16 | in | E, rate matching output length of this code block |
| `nmax10` | 1 | in | 1: uplink (UCI). 0: downlink (DCI, BCH) |
| `next` | 1 | in | Takes the current row |
| `idle` | 1 | out | A new `start` is accepted. Also high while the rows can be read |
| `done` | 1 | out | High for one cycle when `n`, `err` and the first row are valid |
| `err` | 1 | out | Valid with `done`, holds until the next start. 1: no such code, no rows follow |
| `n` | 8 | out | log2 of N, 5 to 10. Not valid when `err` = 1 |
| `out_kind` | 2 | out | 0 frozen, 1 information, 2 parity check |
| `out_pos` | 10 | out | Index of the output bit, 0 for the other roles |
| `out_valid` | 1 | out | The rows can be read |
| `out_last` | 1 | out | The current row is the last one, i = N-1 |

`err` = 1 for K = 0, K + nPC > E, downlink with K > 164, and sizes where rate matching leaves too few positions.

## Connection to the decoder

| From | To |
|---|---|
| `polar_raterecover_hdl.out_valid` | `next`, and `in_valid` of the decoder |
| `n`, `out_kind`, `out_pos` | `n`, `in_kind`, `in_pos` of the decoder |
| `done` and not `err` | `start` of `polar_raterecover_hdl` and `polar_decoder_hdl` |

`polar_raterecover_hdl` sends N values without a gap. The current row stays until `next` = 1 and the next row is there one
cycle later, so nothing has to wait.

**Same size again.** After the last row the core goes back to row 0. The second code block of a UCI and the next blind
decode with the same K and E need no new `start` here. Start only rate recovery and the decoder.

Do not give `start` before the last row is taken. It replaces the rows.

## Timing

`done` comes 2N + S + 12 cycles after `start` or a few cycles less. S is the number of table entries read in pass 2, at
most 1032. The largest value measured is 3090 cycles. K = 64, E = 216 on the downlink (N = 256) takes 1232 cycles.

## Example

Run in the project root after building the core:

```matlab
addpath src build
[n, kind, pos] = polarDecodeConfig38212(64, 216, 9);              % DCI, K = 64 with CRC, E = 216
clear polar_decoder_setup_hdl_mex
step = @(start, next) polar_decoder_setup_hdl_mex(start, uint16(64), uint16(216), false, next);
step(true, false);  done = false;  cycles = 0;
while ~done, [~, done, err, nh] = step(false, false);  cycles = cycles + 1; end
rows = zeros(2^n, 2);
for i = 1:2^n, [~, ~, ~, ~, k, p] = step(false, true);  rows(i,:) = [double(k) double(p)]; end
fprintf('err %d, n = %d, done after %d cycles, rows equal to the model: %d\n', err, nh, cycles, isequal(rows, [kind pos]));
```

Output:

```text
err 0, n = 8, done after 1232 cycles, rows equal to the model: 1
```

To build and test:

```matlab
addpath tools src test
buildCore('polar_decoder_setup_hdl', {false, uint16(0), uint16(0), false, false});
runtests('test/tPolarDecoderSetupHdl.m')
```

## Verification

| Test | Result |
|---|---|
| Against the model: K = 1..164, 165, 200 downlink, 23 values of K uplink, E at the limits of the code length and rate matching rules | 2141 sizes, 553 of them impossible in model and core |
| Against the model: random K and E | 1000 sizes (4000 in one longer run) |
| Impossible sizes, for example K = 0 or K = 1025 | 9 sizes, `err` = 1 |
| Verilog against MATLAB, every output in every cycle | 33186 cycles |
| Encoder, rate matching, noise, rate recovery, this core, decoder (MEX) | 21 blocks, all equal to the decoder model, all with correct CRC |
| Rate recovery, this core and decoder as connected Verilog modules | 21 blocks, 19113 noisy values, no error and no stall |
| Same vectors on the placed and routed netlist | 33186 cycles |

The 21 blocks are DCI, BCH and UCI sizes, N = 32 to 1024. 5 of them use the rows of the block before again.

## FPGA result

Placed and routed for `xczu7ev-ffvc1156-2-e` with a 5 ns clock: 703 LUTs, 284 registers, 1.5 block RAM, no DSP, 278 MHz.

## Limitations

* One set of rows at a time. A receiver that changes between two sizes needs a new `start` each time, or two cores.
* The construction reads the full sequence table also for a small N. `polar_decoder_hdl` takes longer than this for
  one block from N = 64 on.
