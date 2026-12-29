# Small block codes: encoder, rate matching and decoder

TS 38.212 V20.0.0 clause 5.3.3 (channel coding of small block lengths) and clause 5.4.3 (its rate matching).

Control messages of 1 to 11 bits, such as HARQ-ACK, are too short for the polar code. They use three
small codes instead. This block encodes them, repeats the result to the wanted length, and decodes it
in the receiver.

| File | Content |
|---|---|
| `src/smallBlockEncode38212.m` | Reference model: encoder and rate matching |
| `src/smallBlockDecode38212.m` | Reference model: integer maximum-likelihood decoder, bit-exact with the HDL |
| `hdl/small_block_encoder_hdl.m` | Encoder design, Verilog in `rtl/small_block_encoder_hdl/` |
| `hdl/small_block_decoder_hdl.m` | Decoder design, Verilog in `rtl/small_block_decoder_hdl/` |
| `data/small_block_basis.csv`, `hdl/smallBlockRom.m` | Table 5.3.3.3-1, written by `tools/extract_small_block_table.py` from the specification |

## How the code works

| K (message bits) | Codeword | Length N |
|---|---|---|
| 1 | `c0 y x x ...` (Table 5.3.3.1-1) | Qm |
| 2 | `c0 c1 x.. c2 c0 x.. c1 c2 x..` with `c2 = c0 xor c1` (Table 5.3.3.2-1) | 3 Qm |
| 3 to 11 | `d_i` = XOR of the message bits selected by row `i` of a 32 x 11 table | 32 |

Qm is the number of bits per modulation symbol: 1 (pi/2-BPSK), 2 (QPSK), 4, 6 or 8 (256QAM). It only
matters for K = 1 and 2. For pi/2-BPSK the codewords are simply `c0` and `c0 c1 c2`.

Rate matching repeats the codeword until E bits are sent: `f_k = d_(k mod N)`. If E < N, the tail is
not sent.

### The placeholders x and y

`x` and `y` are not bits. They tell the scrambler (TS 38.211 clause 6.3.1.1) to force the modulation
symbol to an outer constellation point, which makes the few information bits harder to confuse:

* `x`: the scrambled bit is always 1.
* `y`: the scrambled bit is a copy of the previous scrambled bit.

| Meaning | Models (same as 5G Toolbox) | Hardware `out_sym` |
|---|---|---|
| bit 0 | 0 | 0 |
| bit 1 | 1 | 1 |
| x | -1 | 2 |
| y | -2 | 3 |

So `out_sym[1]` = 1 means "placeholder", and `out_sym[0]` then selects x or y. For K >= 3 `out_sym[1]`
is always 0. The scrambler is not part of this block.

### How the decoder works

A soft bit (LLR) is a signed number: positive means "probably 0", negative "probably 1", and the size is
the confidence.

1. **Combine.** Repetitions of the same code bit are added in one of 32 accumulators. They are 12 bits
   wide and stop at +/-2047. `x` positions are skipped.
2. **Correlate.** For each of the 2^K possible messages, the accumulators are added with a plus sign where
   that message's codeword has a 0 and a minus sign where it has a 1. One message is tested per clock cycle
   in a pipelined adder tree.
3. **Pick** the message with the largest sum. This is maximum-likelihood decoding. On an exact tie the
   smallest message number wins (c0 is the least significant bit).

**Was anything sent?** The decoder always returns a message, and these codes have no CRC. If a terminal missed
its grant, it sends nothing (DTX), and the decoder sees only noise. Two outputs let the receiver notice:

* `out_peak`: the largest sum of step 2, for the message that was chosen
* `out_energy`: the sum of the squares of all soft bits that were used (`x` positions are not)

Compare `out_peak^2 / out_energy` with a threshold T. Without a signal the ratio is small. It does not depend
on the scale of the soft bits, and only a little on E. To avoid the division, test
`out_peak^2 > T * out_energy`. The core does not contain this comparison. Suggested values for T are
[below](#detecting-that-nothing-was-sent).

**What the descrambler must do.** For a normal position, flip the LLR sign when the scrambling bit is 1.
For a `y` position, use the scrambling bit of the position *before* it, because the transmitter copied that
bit. The `y` LLR is then a second observation of c0 and the decoder uses it.

**Scaling.** `in_llr` is a 6-bit integer from -32 to 31. Scale the LLRs so that they use this range without
clipping most of the time; the table below used `round(4*LLR)`. Apart from rounding
and clipping the scale has no effect, because the decoder only compares sums.

## Block diagram

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/small-block-encoder-dark.svg">
  <img alt="Every coded bit is the XOR of the message bits that one table row selects." src="../images/small-block-encoder-light.svg">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/small-block-decoder-dark.svg">
  <img alt="All possible messages are compared with the received values. The one with the largest sum wins." src="../images/small-block-decoder-light.svg">
</picture>

## Ports

`clk`, `reset` (synchronous, active high), `clk_enable` (0 stalls the core) and `ce_out` are added by
HDL Coder.

### small_block_encoder_hdl

| Port | Width | Dir | Meaning |
|---|---|---|---|
| `start` | 1 | in | With `idle` = 1: take `k`, `qm`, `e` and begin a block |
| `k` | 8 | in | Number of message bits, 1 to 11 |
| `qm` | 8 | in | 1, 2, 4, 6 or 8. Ignored for k >= 3 |
| `e` | 21 | in | Output length E, at least 1 |
| `in_bit` | 1 | in | c0 first, taken when `in_valid` and `in_ready` are both 1 |
| `in_valid` | 1 | in | `in_bit` is valid |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Accepts message bits |
| `out_sym` | 2 | out | f0 first, coding as in the table above |
| `out_valid` | 1 | out | `out_sym` is valid |
| `out_last` | 1 | out | Last of the E values |

### small_block_decoder_hdl

| Port | Width | Dir | Meaning |
|---|---|---|---|
| `start`, `k`, `qm` | 1, 8, 8 | in | As for the encoder |
| `e` | 21 | in | Number of soft bits, at least 1 |
| `in_llr` | 6, signed | in | Soft bit, positive = 0, taken when `in_valid` and `in_ready` are both 1 |
| `in_valid` | 1 | in | `in_llr` is valid |
| `idle`, `in_ready` | 1, 1 | out | As for the encoder |
| `out_bit` | 1 | out | c0 first |
| `out_valid`, `out_last` | 1, 1 | out | `out_bit` is valid; last of the K bits |
| `out_peak` | 17, signed | out | Correlation of the chosen message. Valid while `out_valid` is 1 |
| `out_energy` | 32 | out | Sum of the squared soft bits. Valid while `out_valid` is 1 |

## Timing

Measured in simulation without input gaps. The next `start` is accepted in the cycle of `out_last`.

| | Encoder | Decoder |
|---|---|---|
| Cycles from `start` to first output | K + 2 | E + 2^K + 9 |
| Cycles from `start` to `out_last` (= cycles per block) | K + E + 1 | E + 2^K + K + 8 |
| Example K = 11, E = 32 | 44 | 2099 |

Vivado results are in [FPGA results](../fpga.md). Second estimate, for a different device, from the open-source flow (Yosys and nextpnr, Lattice ECP5-85, speed grade 8, core
only without I/O). Other devices and tools give other numbers.

| | Logic cells (TRELLIS_COMB) | Flip-flops | Block RAM | Fmax |
|---|---|---|---|---|
| Encoder | 364 | 106 | 0 | 207 MHz |
| Decoder | 4089 | 1433 | 0 | 111 MHz |

The decoder also uses one 18 x 18 multiplier, for the energy.

## Usage

MATLAB, from the project root:

```matlab
addpath src
c = [1 0 1 1].';                                   % 4 message bits
f = smallBlockEncode38212(c, 40, 2);               % 40 coded bits, QPSK
llr = 8*(1 - 2*f) + round(4*randn(40,1));          % noisy soft bits
[d, peak, energy] = smallBlockDecode38212(max(min(llr,31),-31), 4, 2);
isequal(d, c)                                      % 1
peak^2/energy                                      % about 30, it varies with the noise. Noise alone is rarely above 11

smallBlockEncode38212(1, 6, 6).'                   % 1 -2 -1 -1 -1 -1
smallBlockEncode38212([1; 0], 12, 4).'             % 1 0 -1 -1 1 1 -1 -1 0 1 -1 -1
```

Rebuild the Verilog and run the tests:

```matlab
addpath tools test
b = false;  u = uint8(0);  e = fi(0,0,21,0);
buildCore('small_block_encoder_hdl', {b,u,u,e,b,b})
buildCore('small_block_decoder_hdl', {b,u,u,e,fi(0,1,6,0),b})
runtests({'tModelsUci','tSmallBlockHdl'})
smallBlockBler                                     % error rate table below
smallBlockDtx                                      % table about missing signals below
```

Regenerate the table from the specification: `python3 tools/extract_small_block_table.py specs/38212-k00/38212-k00.docx .`

## Verification

| Check | Result |
|---|---|
| Table extraction: 32 rows, and minimum distance of the resulting (32,11) code is 10 | pass |
| Encoder model equals `nrUCIEncode`: every message of every K, 5 modulations, random E | 20470 codewords equal |
| Decoder model, noise-free: every message of every K, 5 values of Qm, 3 values of E | all correct |
| Decoder model against `nrUCIDecode` on the same noisy soft bits, 150 blocks per K | all 1650 equal (for ties: one of the answers `nrUCIDecode` returns) |
| Encoder HDL (MEX) equals model: K = 1..11, all Qm, 5 lengths | 275 blocks equal |
| Decoder HDL (MEX), noise-free, every message | K = 1..8 in `tSmallBlockHdl`; K = 9, 10, 11 (512, 1024, 2048 messages) in a separate run, 0 wrong |
| Decoder HDL (MEX) equals model on random soft bits, with saturating blocks of E = 5000; message, peak and energy | 330 blocks equal |
| Encoder Verilog against MATLAB trace (Verilator), 110 back-to-back blocks, random input gaps | pass, 9445 cycles |
| Decoder Verilog against MATLAB trace, 110 back-to-back blocks, random input gaps, saturating blocks included | pass, 93409 cycles |

Block error rate over AWGN with QPSK and scrambling, 20000 blocks per row. The integer decoder got 6-bit
soft bits; `nrUCIDecode` got the same values in floating point.

| K | E | Es/N0 (dB) | Integer decoder | `nrUCIDecode` |
|---|---|---|---|---|
| 1 | 12 | -2 | 0.00260 | 0.00260 |
| 2 | 12 | 0 | 0.00700 | 0.00705 |
| 3 | 32 | -4 | 0.02990 | 0.02955 |
| 6 | 32 | -2 | 0.02785 | 0.02815 |
| 11 | 32 | -2 | 0.26585 | 0.26515 |
| 11 | 32 | 0 | 0.05655 | 0.05610 |
| 11 | 32 | 1 | 0.01700 | 0.01670 |

### Detecting that nothing was sent

Measured with `test/smallBlockDtx.m` (QPSK, AWGN, 40000 blocks per number). T is set so that noise alone exceeds it
in 1% of blocks. The false alarm rate was then measured on new blocks.

| K | E | Es/N0 (dB) | T | False alarm | Missed: sent, but below T | Accepted with a wrong message |
|---|---|---|---|---|---|---|
| 1 | 12 | -2 | 5.70 | 0.0095 | 0.6056 | 0.0000 |
| 1 | 12 | 1 | 5.60 | 0.0100 | 0.2340 | 0.0000 |
| 1 | 48 | -8 | 6.27 | 0.0110 | 0.4592 | 0.0000 |
| 2 | 12 | 0 | 6.31 | 0.0102 | 0.4829 | 0.0000 |
| 2 | 12 | 3 | 6.27 | 0.0107 | 0.1001 | 0.0000 |
| 2 | 48 | -6 | 7.49 | 0.0096 | 0.3075 | 0.0001 |
| 3 | 32 | -4 | 8.16 | 0.0112 | 0.3783 | 0.0011 |
| 3 | 32 | -1 | 8.24 | 0.0107 | 0.0491 | 0.0001 |
| 3 | 96 | -9 | 8.90 | 0.0106 | 0.3645 | 0.0022 |
| 6 | 32 | -2 | 11.08 | 0.0095 | 0.3428 | 0.0003 |
| 6 | 32 | 1 | 11.19 | 0.0092 | 0.0203 | 0.0000 |
| 6 | 96 | -7 | 12.37 | 0.0089 | 0.2717 | 0.0015 |
| 11 | 32 | -2 | 15.14 | 0.0102 | 0.7295 | 0.0043 |
| 11 | 32 | 1 | 15.07 | 0.0107 | 0.1681 | 0.0010 |
| 11 | 32 | 3 | 15.09 | 0.0120 | 0.0079 | 0.0000 |
| 11 | 96 | -4 | 18.09 | 0.0074 | 0.0734 | 0.0082 |

Reading a signal reliably *and* noticing that it is missing needs more signal power than decoding alone. For K = 1 and
E = 12 at -2 dB the message is wrong in 0.3% of blocks, but with a 1% false alarm rate 61% of the blocks are thrown
away. T is a trade between the two errors: choose it for your system.

## Limitations

* No scrambler, descrambler or modulator.
* The decision "nothing was sent" is left to the receiver, see above. The table covers QPSK over AWGN only.
* `out_energy` keeps growing after an accumulator has saturated, so the ratio is too small in that case.
* Decoding time grows with 2^K because messages are tested one by one. K = 11 needs about 2100 cycles.
* The accumulators saturate only when a combined value reaches 2047, that is after at least 64 repetitions of
  full-scale soft bits.
* Configuration values outside the ranges above are not checked in hardware.
