# LDPC rate matching (`ldpc_ratematch_hdl`)

Implements TS 38.212 V20.0.0 clause 5.4.2: bit selection (5.4.2.1) and bit interleaving (5.4.2.2) for one
code block. It sits between the LDPC encoder and code block concatenation.

The encoder always produces N bits (66·Zc or 50·Zc). The radio resources allocated to the block hold
E bits, where E can be smaller or larger than N. Rate matching picks the E bits to send and orders
them for the modulator.

| File | Content |
|---|---|
| `src/rateMatchLdpc38212.m` | Reference model, a direct copy of the loops in the clause |
| `src/ldpcRateMatchLengths.m` | E_r of every code block, including blocks not scheduled by CBGTI |
| `src/ldpcRateMatchConfig.m` | Ncb, k0 and the values of the configuration ports |
| `src/ldpcNref38212.m` | Limited buffer size Nref from the higher layer configuration, with TBS_LBRM |
| `src/cbgScheduled38214.m` | Code blocks that the CBGTI bits schedule |
| `src/ldpcTbomsStart38212.m` | Starting positions with TB processing over multiple slots (clause 6.2.5) |
| `hdl/ldpc_ratematch_hdl.m`, `hdl/rmRing.m` | HDL design |
| `rtl/ldpc_ratematch_hdl/` | Generated Verilog |
| `test/tLdpcRateMatch.m` | Tests, shared with [rate recovery](ldpc_raterecover.md) |

The configuration ports can also be computed in hardware, with [`sch_setup_hdl`](sch_setup.md).

## How it works

**Circular buffer.** The N encoder bits are seen as a ring of length Ncb. Normally Ncb = N. With
limited buffer rate matching (LBRM) it is min(N, Nref), because the receiver may have less memory.
Bits are read from the ring starting at k0, wrapping at the end, until E bits have been read. If E is
larger than the ring, bits are repeated.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/rate-matching-buffer-dark.svg">
  <img alt="The coded bits of base graph 1 form a ring of 66 Zc positions. The redundancy version chooses one of four starting positions." src="../images/rate-matching-buffer-light.svg">
</picture>

**Redundancy version (rv).** `rv` selects one of four starting points k0. A retransmission with
another rv sends mostly different bits of the same codeword, which gives the decoder new information.

**Fillers.** Filler bits are known to both sides and are never sent, so the read skips them. The
hardware does not store them at all. The ring then has `nn` = Ncb minus the fillers inside it, and
reading it is a plain count modulo `nn`.

**Interleaver.** The selected bits e are written row by row into a table of Qm rows and E/Qm columns,
and read column by column: `f(i+j*Qm) = e(i*E/Qm+j)`. Each group of Qm output bits becomes one
modulation symbol. The hardware needs no second memory for this. Row i starts E/Qm bits after row
i-1, so it keeps Qm read pointers and uses them in turn, adding one to each pointer after use.
Pointer i starts at `(first + i*step) mod nn`.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/ldpc-ratematch-dark.svg">
  <img alt="Bits are stored without the fillers. A ring of pointers then reads them in the interleaved order." src="../images/ldpc-ratematch-light.svg">
</picture>

## Ports

`clk`, `reset` (synchronous, active high), `clk_enable` and `ce_out` are added by HDL Coder.
The eight configuration ports are sampled together with `start`; use
`ldpcRateMatchConfig(...).ports` to compute them.

| Port | Width | Dir | Meaning |
|---|---|---|---|
| `start` | 1 | in | Starts a block when `idle` is 1 |
| `n` | 16 | in | N, number of input bits |
| `fs` | 16 | in | Index in d of the first filler |
| `fe` | 16 | in | Index in d after the last filler (`fe == fs`: no fillers) |
| `nn` | 16 | in | Ring length without fillers |
| `first` | 16 | in | k0 converted to an index in that ring |
| `step` | 16 | in | (E/Qm) mod nn |
| `qm` | 8 | in | Modulation order: 1, 2, 4, 6, 8 or 10 |
| `e` | 32 | in | E, number of output bits, a multiple of Qm and not 0 |
| `in_bit` | 1 | in | d_0, d_1, ... with any value at filler positions |
| `in_valid` | 1 | in | `in_bit` is valid |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Input is accepted when `in_valid && in_ready` |
| `out_bit` | 1 | out | f_0, f_1, ... |
| `out_valid` | 1 | out | `out_bit` is valid |
| `out_last` | 1 | out | Marks f_{E-1} |

`out_bit`, `out_valid`, `out_last` and `in_bit`, `in_valid` match the encoder outputs, so
`ldpc_encoder_hdl` can be connected directly. Start this block no later than the encoder.

## Timing

`in_ready` rises one cycle after `start`. Without input gaps, with `start` in cycle 0:

| Event | Cycle | Example: N=25344, E=12000 (measured) |
|---|---|---|
| First input | 1 | 1 |
| Last input | N | 25344 |
| First output (3 cycles after the last input) | N + 3 | 25347 |
| `out_last` | N + E + 2 | 37346 |

Outputs come on consecutive cycles. `idle` returns one cycle before `out_last`, so the next block can
start while the last bits leave the pipeline.

## Usage example

From the project root in MATLAB, after building:

```matlab
addpath src hdl build test tools
b = false;  u = uint16(0);
buildCore('ldpc_ratematch_hdl', {b,u,u,u,u,u,u,uint8(0),uint32(0),b,b})     % once

Zc = 384;  bgn = 1;  F = 200;  rv = 2;  Qm = 6;  E = 12000;
c = [randi([0 1], 22*Zc-F, 1); -ones(F,1)];                  % -1 = filler
d = encode38212(c, bgn);
p = ldpcRateMatchConfig(bgn, Zc, F, rv, Qm, E, Inf);         % Inf: no LBRM
clear ldpc_ratematch_hdl_mex                                 % reset state
f = runRateMatch(@ldpc_ratematch_hdl_mex, {p.ports}, {max(d,0)}, false, 1);
isequal(f{1}, rateMatchLdpc38212(d, bgn, rv, Qm, E, Inf))    % 1
```

Here `p` holds Ncb = 25344, k0 = 12672, fs = 7480, fe = 7680, nn = 25144, first = 12472, step = 2000.

For a transport block, compute the lengths first. `sched` is false for code blocks that CBGTI does
not schedule; they get E_r = 0 and must not be started in the hardware:

```matlab
E = ldpcRateMatchLengths(G, NL, Qm, sched);
```

`sched` follows from the CBGTI bits of the DCI (grouping of TS 38.214 clauses 5.1.7.1 and 6.1.5.1), first bit first:

```matlab
sched = cbgScheduled38214([1 0 0 1], 6);                     % code blocks 1, 2 and 6: groups of 2, 2, 1, 1
```

### Limited buffer (LBRM)

`ldpcNref38212` evaluates clause 5.4.2.1: number of layers, modulation order, n_PRB,LBRM of Table 5.4.2.1-1, the transport
block size TBS_LBRM with the rounding steps of TS 38.214 clause 5.1.3.2, and Nref = floor(TBS_LBRM / (C·2/3)).

```matlab
[Nref, x] = ldpcNref38212('DL-SCH', 7, struct('nPRB',106, 'maxMIMO_Layers',2, 'mcsTable','qam256'));   % C = 7
[Nref x.nPRB_LBRM x.TBS_LBRM]                                % 52709 107 245976
```

Use it always for DL-SCH, and for UL-SCH only if `rateMatching` is `limitedBufferRM`. Otherwise pass Inf.

### TB processing over multiple slots (TBoMS)

One code block is sent over several slots. The first slot starts at the usual k0, each later slot where the previous one
ended (clause 6.2.5). `ldpcTbomsStart38212` returns all starting positions. Pass one of them as the last argument of
`ldpcRateMatchConfig`, `rateMatchLdpc38212` or `rateRecoverLdpc38212`:

```matlab
H = [1200 900 1200];                                         % coded bits of the three slots, without UCI
k0 = ldpcTbomsStart38212(1, 60, 100, 0, Inf, H);             % 0 1300 2200
p = ldpcRateMatchConfig(1, 60, 100, 0, 4, H(2), Inf, k0(2)); % ports for the second slot
```

## Verification

Run `runtests('test/tLdpcRateMatch.m')`. Results with MATLAB R2026b:

| Test | Compared with | Coverage | Result |
|---|---|---|---|
| `testMatchModel` | `nrRateMatchLDPC` | 372 configurations: both base graphs, all 51 Zc, rv 0..3, Qm 1..10, LBRM, repetition | Pass |
| `testLengths` | `nrRateMatchLDPC` | 200 transport blocks, 1..12 code blocks, 1..4 layers, uneven G | Pass |
| `testCbgTransmission` | `nrDLSCH` with CBGTI | 4 CBGTI patterns on a 60000 bit transport block | Pass |
| `testCbgGroups` | Values worked out by hand | Fewer code blocks than groups, equal and uneven groups | Pass |
| `testNref` | `nrTBS`, values worked out by hand | TBS_LBRM for every row of Table 5.4.2.1-1, 1 to 4 layers, 64QAM to 1024QAM; the rules for layers and modulation | Pass |
| `testTboms`, `testTbomsHdl` | One transmission of the total length, reference model | 300 random cases: the slots joined together equal one long transmission. 4 slots through both HDL cores, combined and decoded | Pass |
| `testMatchHdl` | Reference model | The same kind of 372 configurations, back to back, random input gaps, latency checked | Pass |
| `testMatchRtl` | MATLAB trace, Verilator | Zc 2, 7, 16, 60, 384: 242536 cycles, every output in every cycle | Pass |

Corner cases on Zc up to 16: E/Qm equal to nn (all rows start on the same bit), E = Qm, no fillers,
and Ncb ending inside or right before the fillers.

Size and clock rate from Vivado synthesis are in [FPGA results](../fpga.md).

## Limitations

* One bit per cycle and one buffer: the next block is accepted after the current one has been read.
* Configuration ports are not checked by the hardware. `e = 0` is not allowed.
