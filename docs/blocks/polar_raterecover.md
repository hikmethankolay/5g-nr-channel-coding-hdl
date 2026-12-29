# Polar rate recovery

| | |
|---|---|
| Specification | Receiver side of TS 38.212 clause 5.4.1 |
| Models | `src/rateRecoverPolar38212.m`, `src/rateMatchPolarIndex.m` |
| HDL design | `hdl/polar_raterecover_hdl.m` (uses `hdl/polarSetup.m`, `hdl/polarRmIndex.m`, `hdl/polarSubblock.m`, `hdl/addr10.m`) |
| Verilog | `rtl/polar_raterecover_hdl/` |
| Tests | `test/tModelsPolarTx.m`, `test/tPolarTxHdl.m` |

## What it does

It undoes the [polar rate matcher](polar_ratematch.md). The input is one *soft value* per received bit: a signed number whose sign
says which bit is more likely (positive = 0, negative = 1) and whose size says how sure the receiver is. The output is one soft value
for each of the `N` coded bits, in the order the polar decoder needs.

| Coded bit was | Output |
|---|---|
| sent once | the received value |
| sent several times | the sum of the received values, clipped to -32..31 after each addition |
| punctured (not sent, unknown) | 0 |
| shortened (not sent, always 0) | +31, the strongest "this is a 0" |

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/polar-raterecover-dark.svg">
  <img alt="Received values are added at the position of their coded bit. Bits that were not sent start with 0 or +31." src="../images/polar-raterecover-light.svg">
</picture>

## Ports

| Name | Width | Dir | Meaning |
|---|---|---|---|
| `clk`, `reset`, `clk_enable` | 1 | in | Clock, synchronous reset (active high), stall when 0 |
| `start` | 1 | in | While `idle` is 1: sample `k`, `e`, `nmax10`, `ibil`, begin a block |
| `k` | 16 | in | K, bits before encoding including CRC |
| `e` | 16 | in | E, number of soft values, at most 8192 |
| `nmax10` | 1 | in | 1: n_max = 10 (uplink), 0: n_max = 9 |
| `ibil` | 1 | in | I_BIL, 1 for UCI and second-stage SCI |
| `in_soft` | 6 | in | Signed integer -32..31, f_0 first, positive means bit 0 |
| `in_valid` | 1 | in | `in_soft` is valid; taken when `in_ready` is 1 |
| `idle` | 1 | out | Ready for `start`. Rises 1 cycle before `out_last` |
| `in_ready` | 1 | out | Soft values are accepted |
| `out_soft` | 6 | out | Signed soft value for d_0, d_1, ... |
| `out_valid` | 1 | out | High for N consecutive cycles |
| `out_last` | 1 | out | Marks d_(N-1) |
| `ce_out` | 1 | out | Copy of `clk_enable`, added by HDL Coder |

## Timing

Measured on the cycle-accurate MEX without input gaps, 12 configurations:

* `in_ready` rises `N + 4` cycles after `start`. The memory is initialised in this time.
* One soft value per cycle is accepted.
* `start` to `out_last`: `2*N + E + 9` cycles. Example BCH, N = 512, E = 864: 1897 cycles.
* Because `idle` rises 1 cycle early, use `out_last` to separate the output blocks.

## How it works

The address generator is the one of the rate matcher: the k-th received value belongs to the coded bit that the transmitter
read for output bit k. The core first writes 0 (or +31 for shortened positions) into the memory, then adds every received value to
its position, then reads the memory from 0 to N-1.

**Order of the additions.** Clipping makes the result depend on the order: 31 + 5 - 10 gives 21, because the
first sum is clipped to 31, while 31 - 10 + 5 gives 26. The model and the hardware both add in arrival order, that is, in the order f_0, f_1, ...

**Reading a sum that is still on its way.** Reading, adding and writing back takes three cycles. The triangular interleaver
can hit the same position again after one or two values (for example K = 18, E = 277). The memory
then still holds the old sum, so the core takes the new one from the pipeline registers.

**Model clipping limit.** `rateRecoverPolar38212(f, K, N, iBIL, lim)` clips to `-lim-1..lim`; the default 31 is the hardware
range. A very large `lim` gives the exact sums, which is how the model is compared with the toolbox.

## Example

Run in the project root:

```matlab
addpath src test build
K = 56;  E = 864;                                    % the BCH sizes, N = 512
d = polarEncode38212(randi([0 1], K, 1), E, 9);
f = rateMatchPolar38212(d, K, E, false);
soft = fi(10*(1-2*f), 1, 6, 0);                      % bit 0 -> +10, bit 1 -> -10
cfg = {uint16(K), uint16(E), false, false};          % k, e, nmax10, ibil
clear polar_raterecover_hdl_mex
r = runPolarBlocks(@polar_raterecover_hdl_mex, cfg, {soft});
isequal(r{1} < 0, d == 1)                            % 1: all signs are right
unique(abs(r{1})).'                                  % 10  20: sent once or twice
```

Rebuild the MEX file and the Verilog with

```text
matlab -batch "addpath tools; u=uint16(0); buildCore('polar_raterecover_hdl', {false,u,u,false,false,fi(0,1,6,0),false})"
```

## Verification

| Check | Reference | Result |
|---|---|---|
| Model without clipping, n_max = 9 and 10, K = 18..1023, 8 values of E each, `ibil` 0 and 1 | `nrRateRecoverPolar` | pass |
| Model clipping order, both signs, and shortened positions | values worked out by hand | pass |
| HDL design (MEX), 528 blocks back to back, full input range -32..31, once without and once with random input gaps | `rateRecoverPolar38212` | pass |
| Verilog in Verilator, 20 blocks, with and without gaps, every output in every cycle | MATLAB trace | pass, 34230 + 32724 cycles |

Both test sets contain five configurations that hit one position twice within one or two values. Disabling either of the
two register shortcuts in a copy of the design makes the MEX test fail, as it should.

Size and clock rate from Vivado synthesis are in [FPGA results](../fpga.md).

## Limitations

* One block at a time. Input is accepted only after the memory is initialised.
* The configuration is not checked: `E` must be 1 to 8192 and `K + nPC <= E`.
* The output can be -32, which has no positive counterpart in 6 bits. A decoder that negates values must handle it.
* The toolbox uses 1e20 for shortened positions; this core uses +31.
