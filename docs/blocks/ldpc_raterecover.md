# LDPC rate recovery with HARQ combining (`ldpc_raterecover_hdl`)

The receiver side of TS 38.212 V20.0.0 clause 5.4.2. It undoes [rate matching](ldpc_ratematch.md) for one code
block and prepares the input of the LDPC decoder. The specification defines only the transmitter;
the receiver follows from it, and the word lengths and saturation are choices of this project.

| File | Content |
|---|---|
| `src/rateRecoverLdpc38212.m` | Reference model, bit-exact with the hardware |
| `src/ldpcRateMatchConfig.m` | Values of the configuration ports, same as for rate matching |
| `hdl/ldpc_raterecover_hdl.m`, `hdl/rmRing.m` | HDL design |
| `rtl/ldpc_raterecover_hdl/` | Generated Verilog |
| `test/tLdpcRateMatch.m` | Tests, shared with rate matching |

The configuration ports can also be computed in hardware, with [`sch_setup_hdl`](sch_setup.md).

## How it works

The input is one soft value (LLR) per transmitted bit. The sign is the likely bit value (positive
means 0) and the magnitude is the confidence. The block has three jobs:

1. **Deinterleave.** The k-th input belongs to a known position of the codeword. The address is made
   by the same ring of Qm pointers as in the transmitter, now used to write instead of read.
2. **Combine.** If a bit was sent several times, its values are added. This happens when E is larger
   than the ring (repetition), and across transmissions of the same block (HARQ).
3. **Fill the gaps.** The decoder wants all N values. Filler bits are known zeros and get +31, the
   strongest value. Bits that were never sent get 0, which means "unknown".

**Saturation.** Each stored value has 6 bits and stays within [-31, 31]. The limit is applied after
every single addition, in arrival order. The order matters: 31 + 31 - 31 gives 0, while
31 - 31 + 31 gives 31. Model and hardware use the same order.

**HARQ.** When decoding fails, the transmitter sends the block again, usually with another rv. Start
the second transmission with `keep = 1`: the soft buffer is not cleared and new values are added to
the old ones. Outputs are always the complete combined block.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/ldpc-raterecover-dark.svg">
  <img alt="Each received value is added to the stored one. At the output, fillers become +31 and bits that were never sent become 0." src="../images/ldpc-raterecover-light.svg">
</picture>

A write reaches the memory two cycles after its read. When consecutive inputs belong to the same bit
(for example when E/Qm equals the ring length), the design takes the value from the last two writes
instead of the memory. Clearing writes all 8 banks at once, so it takes nn/8 cycles instead of nn.

## Ports

`clk`, `reset` (synchronous, active high), `clk_enable` and `ce_out` are added by HDL Coder.

| Port | Width | Dir | Meaning |
|---|---|---|---|
| `start` | 1 | in | Starts a transmission when `idle` is 1 and samples `keep` and `n`..`e` |
| `keep` | 1 | in | 0: new block, clear the soft buffer. 1: combine with the previous transmission |
| `n`, `fs`, `fe`, `nn`, `first`, `step` | 16 each | in | See [rate matching](ldpc_ratematch.md#ports) |
| `qm` | 8 | in | Modulation order: 1, 2, 4, 6, 8 or 10 |
| `e` | 32 | in | Number of input values, a multiple of Qm and not 0 |
| `llr` | 6, signed | in | Soft values of f_0, f_1, ... |
| `in_valid` | 1 | in | `llr` is valid |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Input is accepted when `in_valid && in_ready` |
| `out_llr` | 6, signed | out | Soft values of d_0, d_1, ..., d_{N-1} |
| `out_valid` | 1 | out | `out_llr` is valid |
| `out_last` | 1 | out | Marks d_{N-1} |

The outputs have the format of the `llr` and `in_valid` ports of `ldpc_decoder_hdl`. There is no
back-pressure, so the decoder must already be waiting for input when the first output appears.

## Timing

Preparation takes P cycles: P = max(Qm, ceil(nn/8)) with `keep = 0` and P = Qm with `keep = 1`.
Without input gaps, with `start` in cycle 0:

| Event | Cycle | N=25344, nn=25144, E=12000, Qm=6, `keep`=0 / 1 (measured) |
|---|---|---|
| First input | P + 1 | 3144 / 7 |
| Last input | P + E | 15143 / 12006 |
| First output (3 cycles after the last input) | P + E + 3 | 15146 / 12009 |
| `out_last` | P + E + N + 2 | 40489 / 37352 |

Outputs come on consecutive cycles. `idle` returns one cycle before `out_last`.

## Usage example

From the project root in MATLAB, after building:

```matlab
addpath src hdl build test tools
b = false;  u = uint16(0);
buildCore('ldpc_raterecover_hdl', {b,b,u,u,u,u,u,u,uint8(0),uint32(0),fi(0,1,6,0),b})   % once

Zc = 384;  bgn = 1;  F = 200;  Qm = 6;  E = 12000;
c = [randi([0 1], 22*Zc-F, 1); -ones(F,1)];                  % -1 = filler
d = encode38212(c, bgn);
cfg = {};  y = {};  m = [];
for rv = [0 2]                                               % two transmissions of one block
    f = rateMatchLdpc38212(d, bgn, rv, Qm, E, Inf);
    y{end+1} = max(min(round(4*(1-2*f + 0.8*randn(E,1))), 31), -31);
    p = ldpcRateMatchConfig(bgn, Zc, F, rv, Qm, E, Inf);
    cfg{end+1} = [{rv ~= 0}, p.ports];                       % keep = 1 for the second one
    m = rateRecoverLdpc38212(y{end}, bgn, Zc, F, rv, Qm, Inf, m);
end
clear ldpc_raterecover_hdl_mex                               % reset state
g = runRateMatch(@ldpc_raterecover_hdl_mex, cfg, y, fi(0,1,6,0), 1);
isequal(g{2}, m)                                             % 1
[~, ok1] = decode38212(g{1}, bgn, 10);
[bits, ok2] = decode38212(g{2}, bgn, 10);
disp([ok1 ok2 isequal(bits, max(c,0))])                      % 0 1 1: only the combined block decodes
```

## Verification

Run `runtests('test/tLdpcRateMatch.m')`. Results with MATLAB R2026b:

| Test | Compared with | Coverage | Result |
|---|---|---|---|
| `testRecoverModel` | `nrRateRecoverLDPC` | 392 code blocks: 12 transport block sizes, 3 code rates, rv 0..3, LBRM, repetition | Pass |
| `testRecoverSaturationOrder` | Values worked out by hand | Order of saturation, -32 at the input, HARQ | Pass |
| `testRecoverHdl` | Reference model | 572 transmissions back to back: all 51 Zc, both base graphs, HARQ with changed rv, Qm and E, random input gaps | Pass |
| `testHarqLink` | Transmitted bits | Encoder, rate matching and recovery designs with noise and the decoder model: rv 0 fails, rv 0 + rv 2 decodes | Pass |
| `testRecoverRtl` | MATLAB trace, Verilator | Zc 2, 7, 16, 60, 384: 303722 cycles, every output in every cycle | Pass |

The toolbox does not saturate. The comparison uses inputs small enough not to saturate, and inputs of
one sign, where the clipped toolbox sum equals the saturating sum in any order.

The cases with colliding addresses were checked by removing each of the two pending-write paths from
a copy of the design: 4 and 9 of 38 blocks then came out wrong.

Size and clock rate from Vivado synthesis are in [FPGA results](../fpga.md).

## Limitations

* The buffer holds one code block. `keep = 1` always refers to the block processed just before. For several code blocks or
  HARQ processes run this block with `keep = 0` and put [`harq_buffer_hdl`](harq_buffer.md) behind it.
* A retransmission must have the same N, fillers and Nref as the first one. rv, Qm and E may change.
* Configuration ports are not checked by the hardware. `e = 0` is not allowed.
* One value per cycle.
