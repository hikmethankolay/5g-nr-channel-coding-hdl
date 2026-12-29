# LDPC decoder (`ldpc_decoder_hdl`)

Decodes the codes of TS 38.212 V20.0.0 clause 5.3.2: both base graphs, all 51 lifting sizes, selected at run
time. The spec defines only the encoder. The decoding algorithm, layered normalized min-sum, is a
design choice of this project.

| File | Content |
|---|---|
| `src/decode38212.m` | Integer reference model, bit-exact with the hardware |
| `hdl/ldpc_decoder_hdl.m` | HDL design (helpers `modZ.m`, `rotStage.m`, table `decRom.m`) |
| `rtl/ldpc_decoder_hdl/` | Generated Verilog |
| `test/tModels.m`, `test/tLdpcDecoderHdl.m` | Tests |
| `test/blerCheck.m` | Block error rate against 5G Toolbox |

New to LDPC? Read [the primer](../background.md) first.

The configuration ports can also be computed in hardware, with [`sch_setup_hdl`](sch_setup.md).

## Input: soft values (LLRs)

The decoder does not take bits. It takes a confidence value for each received bit, the log-likelihood
ratio, as an integer from -31 to +31:

| Value | Meaning |
|---|---|
| +31 | surely a 0 |
| +3 | probably a 0 |
| 0 | no information (bit not received) |
| -31 | surely a 1 |

Two positions have fixed values: filler bits are +31 (known zeros), and bits that were not transmitted
are 0. `ldpc_raterecover_hdl` produces exactly this format. To get integers from real channel LLRs,
scale, round and limit them: `max(min(round(2*llr),31),-31)`. The factor 2 is the one used in
`test/blerCheck.m`.

## Ports

`clk`, `reset` (synchronous, active high), `clk_enable` and `ce_out` are added by HDL Coder.

| Port | Width | Dir | Meaning |
|---|---|---|---|
| `start` | 1 | in | Starts a block when `idle` is 1. Samples `bg2`, `zc`, `max_iter` |
| `bg2` | 1 | in | 0: base graph 1, 1: base graph 2 |
| `zc` | 16 | in | Lifting size, one of the 51 values of Table 5.3.2-1 |
| `max_iter` | 8 | in | Largest number of iterations. 0 behaves like 1 |
| `llr` | 6, signed | in | Soft value of d_0, d_1, … (N values). -32 is treated as -31 |
| `in_valid` | 1 | in | `llr` is valid. It is taken when `in_ready` is also 1 |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Ready for input values |
| `out_bit` | 1 | out | Decoded bits c_0, c_1, … (K bits, fillers included) |
| `out_valid` | 1 | out | `out_bit` is valid |
| `out_last` | 1 | out | Marks the last bit |
| `parity_ok` | 1 | out | 1: the result is a valid code word. Read it while `out_valid` is 1 |
| `iters` | 8 | out | Iterations used. Read it while `out_valid` is 1 |

## Timing

Measured cycles from `start` to `out_last`, without input gaps, for `iters` = I iterations:

| | Total cycles | Zc = 384, I = 10 |
|---|---|---|
| Base graph 1 | K + N + 1460·I + 6 | 48398 |
| Base graph 2 | K + N + 1150·I + 6 | 34546 |

The formula was measured for I = 1 and 2 at Zc = 2, 64 and 384. The I = 10 column is calculated from it.
Decoding stops early when the result is a valid code word, so good channels need fewer cycles.

## How it works

Each row of H is a rule: "these bits have an even number of ones". The decoder visits the rules again
and again. For each rule it asks every bit what the *other* bits of the rule say about it, and
corrects the soft value of the bit accordingly.

For one base graph row (a *layer*, Zc rules handled in parallel):

1. For every bit of the rule, take its soft value L and remove what this same rule said last time:
   `Q = L - R_old`.
2. Find the smallest and the second smallest |Q|, and the product of the signs.
3. The new message to each bit is the smallest |Q| among the *other* bits, times 3/4, with the sign
   that makes the rule true. For the bit that holds the minimum, the other minimum is used.
4. Store `L = Q + R_new`. The next layer already uses the improved value. This is what "layered" means,
   and it needs about half as many iterations as updating everything at the end.

The factor 3/4 ("normalized") compensates for min-sum being too optimistic compared with the exact
formula. It costs one adder.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/ldpc-decoder-dark.svg">
  <img alt="For each layer the old message is subtracted, the smallest values are found, and the improved values are written back." src="../images/ldpc-decoder-light.svg">
</picture>

**Only one rotator.** Values go back to memory rotated. A small register per column remembers by how
much, and the next access rotates only by the difference.

**When is it finished?** `parity_ok` is set when, during one complete iteration, every rule was
satisfied and no hard decision changed. Both together prove that the output satisfies H·c = 0.

**Word lengths**

| Value | Bits | Range |
|---|---|---|
| Input LLR | 6 | ±31 |
| Posterior L | 8 | ±127, saturating |
| Q | 9 | exact |
| Magnitude in the minimum search | 5 | 0…31, saturating |
| Message R | 6 | ±23 |

## Error rate

`test/blerCheck.m`: base graph 1, Zc = 64 (1408 bits, rate 1/3), BPSK over a noisy channel, 10
iterations, 300 blocks per point, same noise for all decoders.

| Es/N0 | This decoder (fixed point) | 5G Toolbox normalized min-sum | 5G Toolbox layered belief propagation |
|---|---|---|---|
| 0.00 dB | 0.000 | 0.000 | 0.000 |
| -0.42 dB | 0.003 | 0.057 | 0.000 |
| -0.83 dB | 0.243 | 0.560 | 0.000 |
| -1.21 dB | 0.887 | 0.963 | 0.243 |
| -1.58 dB | 1.000 | 1.000 | 0.870 |

Belief propagation uses the exact formula and is better, by about 0.4 dB in this table. That
is the price of the simpler hardware. 300 blocks per point are enough to see this gap, but not to
state error rates below about 1 %.

## Usage example

From the project root in MATLAB, after [building](../getting-started.md):

```matlab
addpath src test build
c   = randi([0 1], 10*64, 1);                                     % base graph 2, Zc = 64
d   = encode38212(c, 2);
y   = 1 - 2*d + 0.8*randn(size(d));                               % BPSK plus noise
llr = max(min(round(4*y), 31), -31);
[bits, ok, it] = decode38212(llr, 2, 10);                         % reference model
[hw, info] = runCore(@ldpc_decoder_hdl_mex, {true, uint16(64), uint8(10)}, llr);
[isequal(bits,c), isequal(hw,bits), info.iter == it]              % 1 1 1
```

## Verification

| Check | Compared with | Coverage | Result |
|---|---|---|---|
| Model | Transmitted bits | 102 codes, noisy | all decoded |
| Model | Random input | must report failure | reports failure |
| HDL design | Model: bits, `parity_ok`, `iters` | 102 codes, moderate noise | identical |
| HDL design | Model | noise near and below the limit, random input | identical |
| Verilog in Verilator | HDL design, all outputs in every cycle | 14 blocks incl. Zc = 384, 176250 cycles | 0 mismatches |

Comparing `iters` matters. During development the message RAM was read one cycle too early. The bits
were still decoded correctly, and only the higher iteration count showed the error.

## Limitations

* All rows of the base graph are processed, even if only few parity bits were transmitted. High code
  rates decode correctly but could need fewer cycles.
* The datapath is 384 lanes wide for every Zc. See [FPGA results](../fpga.md) for the size.
* The ports are not checked. A `zc` that is not in Table 5.3.2-1 gives a meaningless result.
