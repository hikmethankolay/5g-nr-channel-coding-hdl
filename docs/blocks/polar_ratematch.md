# Polar rate matcher

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clause 5.4.1: sub-block interleaving, bit selection, interleaving of coded bits |
| Models | `src/rateMatchPolar38212.m`, `src/rateMatchPolarIndex.m`, `src/polarSubblock38212.m` |
| HDL design | `hdl/polar_ratematch_hdl.m` (uses `hdl/polarSetup.m`, `hdl/polarRmIndex.m`, `hdl/polarSubblock.m`, `hdl/addr10.m`) |
| Verilog | `rtl/polar_ratematch_hdl/` |
| Tests | `test/tModelsPolarTx.m`, `test/tPolarTxHdl.m` |

## What it does

The [polar encoder](polar_encoder.md) produces `N` bits, a power of two. The channel has room for `E` bits. The rate
matcher reorders the `N` bits and then repeats some of them or leaves some out:

| Condition | Mode | Bits sent, after sub-block interleaving |
|---|---|---|
| E >= N | repetition | all N, then again from the start until E bits are sent |
| E < N and K/E <= 7/16 | puncturing | the last E; the first N-E are not sent |
| E < N and K/E > 7/16 | shortening | the first E; the last N-E are not sent and are always 0 |

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/polar-ratematch-dark.svg">
  <img alt="The coded bits are stored and read again in the order of two interleavers." src="../images/polar-ratematch-light.svg">
</picture>

## Ports

| Name | Width | Dir | Meaning |
|---|---|---|---|
| `clk`, `reset`, `clk_enable` | 1 | in | Clock, synchronous reset (active high), stall when 0 |
| `start` | 1 | in | While `idle` is 1: sample `k`, `e`, `nmax10`, `ibil`, begin a block |
| `k` | 16 | in | K, bits before encoding including CRC (not N) |
| `e` | 16 | in | E, output length, at most 8192 |
| `nmax10` | 1 | in | 1: n_max = 10 (uplink), 0: n_max = 9. Use the value given to the encoder |
| `ibil` | 1 | in | I_BIL, interleaving of the coded bits, see the table below |
| `in_bit` | 1 | in | N coded bits d_0, d_1, ... |
| `in_valid` | 1 | in | `in_bit` is valid; taken when `in_ready` is 1 |
| `idle` | 1 | out | Ready for `start`. Rises 2 cycles before `out_last` |
| `in_ready` | 1 | out | Input bits are accepted |
| `out_bit`, `out_valid` | 1 | out | Bits f_0, f_1, ... on E consecutive cycles |
| `out_last` | 1 | out | Marks f_(E-1) |
| `ce_out` | 1 | out | Copy of `clk_enable`, added by HDL Coder |

| Channel | `nmax10` | `ibil` |
|---|---|---|
| BCH, DCI, first-stage SCI | 0 | 0 |
| Second-stage SCI | 0 | 1 |
| UCI | 1 | 1 |

## Timing

Measured on the cycle-accurate MEX without input gaps, 12 configurations:

* `in_ready` rises 4 cycles after `start`.
* `start` to `out_last`: `N + E + 7` cycles. Example BCH, N = 512, E = 864: 1383 cycles.
* Because `idle` rises 2 cycles early, the next block can start while the last two bits leave the core.
  Use `out_last`, not `idle`, to separate the output blocks.

## How it works

**No bits are moved.** The three steps of the clause only change the order. The core stores the input once and
computes for each output bit `k` the address of the input bit to send. The [receiver](polar_raterecover.md)
uses the same address generator.

**Sub-block interleaver.** The N bits are cut into 32 pieces of N/32 bits, and the pieces are reordered with
Table 5.4.1.1-1: `J(n) = P(floor(32n/N))*N/32 + mod(n, N/32)`. N is a power of two, so this is a 32-entry table
and some shifting.

**Bit selection.** Repetition is counting modulo N. Puncturing starts counting at N-E. Shortening needs nothing: the count
stops after E.

**Triangular interleaver (`ibil = 1`).** The bits are written row by row into a triangle whose rows get shorter by one, and read
column by column. T is the smallest size with `T(T+1)/2 >= E`:

```text
E = 8, T = 4:    0 1 2 3
                 4 5 6          read by columns: 0 4 7 1 5 2 6 3
                 7
```

Row `i` holds `T-i` bits, so the bit below is always `T-i` places further. The core adds that number until the
column ends and then goes to the top of the next column: one addition per bit, no multiplication. T is found by adding
1 + 2 + 3 + ... while the input is loaded, at most 128 cycles for E = 8192.

## Example

Run in the project root:

```matlab
addpath src test build
K = 56;  E = 864;                                    % the BCH sizes, N = 512
d = polarEncode38212(randi([0 1], K, 1), E, 9);
cfg = {uint16(K), uint16(E), false, false};          % k, e, nmax10, ibil
clear polar_ratematch_hdl_mex
f = runPolarBlocks(@polar_ratematch_hdl_mex, cfg, {d == 1});
isequal(f{1}, rateMatchPolar38212(d, K, E, false), nrRateMatchPolar(d, K, E))   % 1
```

Rebuild the MEX file and the Verilog with

```text
matlab -batch "addpath tools; u=uint16(0); buildCore('polar_ratematch_hdl', {false,u,u,false,false,false,false})"
```

## Verification

| Check | Reference | Result |
|---|---|---|
| Model, n_max = 9 and 10, K = 18..1023, 8 values of E each, `ibil` 0 and 1 | `nrRateMatchPolar` | pass |
| Segmentation, CRC, encoding and rate matching as one chain | `nrUCIEncode` | pass |
| HDL design (MEX), 528 blocks back to back with random input gaps | `rateMatchPolar38212` | pass |
| Verilog in Verilator, 20 blocks, every output in every cycle | MATLAB trace | pass, 24054 cycles |

The toolbox refuses K below 36 with `ibil = 0`, so that combination is not compared. No channel uses it.

Removing the "position is below E" test from the interleaver in a copy of the design makes the MEX test fail, as it should.

Size and clock rate from Vivado synthesis are in [FPGA results](../fpga.md).

## Limitations

* One block at a time; the output starts only after all N bits are loaded.
* The configuration is not checked: `E` must be 1 to 8192 and `K + nPC <= E`.
* Joining code blocks (clause 5.5) needs no hardware except for one padding bit when E is odd: `uci_concat_hdl` in [uci_receive.md](uci_receive.md).
