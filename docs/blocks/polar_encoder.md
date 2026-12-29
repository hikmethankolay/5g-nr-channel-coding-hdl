# Polar encoder

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clause 5.3.1 (code length, interleaving, encoding) and the frozen set part of 5.4.1.1; UCI settings from 6.3.1.3.1 |
| Models | `src/polarEncode38212.m`, `src/polarConstruct38212.m`, `src/polarSubblock38212.m`, `src/polarTable.m`, `src/segmentUci38212.m` (clause 5.2.1) |
| Tables | `data/polar_sequence.csv`, `data/polar_interleaver.csv`, `data/polar_subblock.csv`, extracted from the specification by `tools/extract_polar_tables.py` |
| HDL design | `hdl/polar_encoder_hdl.m` (uses `hdl/polarSetup.m`, `hdl/polarSubblock.m`, `hdl/addr10.m`, ROMs from `tools/makePolarRoms.m`) |
| Verilog | `rtl/polar_encoder_hdl/` |
| Tests | `test/tModelsPolarTx.m`, `test/tPolarTxHdl.m` |

## What it does

Polar codes protect control information: DCI (downlink control), BCH (broadcast), UCI (uplink control)
and SCI (sidelink control). The encoder takes `K` bits, CRC included, and produces `N` coded bits,
where `N` is a power of two from 32 to 1024. The [rate matcher](polar_ratematch.md) then turns
these `N` bits into the `E` bits that are transmitted.

The core needs only `K`, `E` and one mode bit. It works out `N` and all bit positions itself, so
software does not have to load any table.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/polar-encoder-dark.svg">
  <img alt="Setup marks which positions carry data. The bits are placed there and ten XOR stages compute the code word." src="../images/polar-encoder-light.svg">
</picture>

## Ports

| Name | Width | Dir | Meaning |
|---|---|---|---|
| `clk`, `reset`, `clk_enable` | 1 | in | Clock, synchronous reset (active high), stall when 0 |
| `start` | 1 | in | While `idle` is 1: sample `k`, `e`, `nmax10`, begin a block |
| `k` | 16 | in | K, bits to encode including CRC |
| `e` | 16 | in | E, rate matching output length, at most 8192. It affects N and the frozen positions |
| `nmax10` | 1 | in | 1: uplink (n_max = 10, no interleaving, parity check bits for K = 18..25). 0: DCI, BCH, SCI (n_max = 9, interleaving, K at most 164) |
| `in_bit` | 1 | in | Bits c_0, c_1, ... |
| `in_valid` | 1 | in | `in_bit` is valid; taken when `in_ready` is 1 |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Input bits are accepted |
| `out_bit`, `out_valid` | 1 | out | Coded bits d_0, d_1, ... on N consecutive cycles |
| `out_last` | 1 | out | Marks d_(N-1) |
| `ce_out` | 1 | out | Copy of `clk_enable`, added by HDL Coder |

## Timing

Measured on the cycle-accurate MEX without input gaps. Loading and construction run at the same time.

* `in_ready` rises 1 cycle after `start`.
* `start` to `out_last`: `3*N + S + 26` cycles. `S` is the number of reliability table entries read,
  counted from the most reliable one, until all K + nPC positions are found. It is at most 1024.
* The formula holds while loading is not slower than construction. With long input gaps the core waits for the
  last input bit instead.

| K | E | nmax10 | N | S | `start` to `out_last` |
|---|---|---|---|---|---|
| 56 (BCH) | 864 | 0 | 512 | 331 | 1893 |
| 36 | 36 | 0 | 64 | 1024 | 1242 |
| 140 | 432 | 0 | 512 | 514 | 2076 |
| 25 | 300 | 1 | 256 | 563 | 1357 |
| 500 | 3000 | 1 | 1024 | 500 | 3598 |
| 1023 | 1024 | 1 | 1024 | 1023 | 4121 |

## How it works

**The idea of a polar code.** The transform mixes `N` input bits `u` into `N` output bits. After this
mixing, some input positions are received much more reliably than others. The `K` information bits go
to the most reliable positions. The rest are *frozen*: always 0, and known to the receiver.
Table 5.3.1.2-1 lists all 1024 positions in order of reliability; for a smaller `N` the entries
that are `N` or larger are skipped.

**Pass 1, marking.** When `E < N`, rate matching does not send some coded bits, which makes some input
positions useless. The first pass visits `J(0)..J(N-1)` (the sub-block interleaver, see
[rate matching](polar_ratematch.md)) and writes *free* or *frozen* for each index. In puncturing mode the
positions below `ceil(3N/4 - E/2)` or `ceil(9N/16 - E/4)` are frozen too.

**Pass 2, selecting.** The second pass reads the reliability table from the best entry down and gives the first
`K + nPC` free positions their type.

**Parity check bits.** Only uplink blocks with 18 to 25 bits have them (`nPC = 3`). They sit in the least
reliable selected positions. If `E - K + 3 > 192`, one of the three moves to the position with
the lowest row weight among the K most reliable ones; the row weight of index `j` is 2 to the number of
ones in `j`, so the hardware compares the number of ones. Ties go to the most reliable position.
The value of a parity bit is the xor of the information bits 5, 10, 15, ... positions before it. A cyclic
5-bit register computes that.

**Interleaving.** For `nmax10 = 0` the bits are first reordered with Table 5.3.1.1-1, so that parts of the CRC
come early and a decoder can stop early. The core copies the bits from the lower to the
upper half of the bit memory in the new order.

**Transform.** `d = u*G_N` consists of log2(N) steps. The step with distance `D` replaces the first half of every group
of `2D` bits by `first half xor second half`. Done serially, this needs a delay line of `D` bits and
one xor gate. The ten stages have delays 512, 256, ..., 1: 1023 flip-flops
together. For a smaller `N` the long stages pass the bits through.

**UCI segmentation.** `segmentUci38212(a, E)` splits a payload of A bits into two blocks when `A >= 1013`, or when
`A >= 360` and `E >= 1088`. It puts a 0 in front when A is odd and attaches CRC6 (A below 20)
or CRC11 to each block. In hardware [`uci_segment_hdl`](uci_segmentation.md) does this.

## Example

Run in the project root:

```matlab
addpath src test build
rng(1)
K = 56;  E = 864;                                    % the BCH sizes
c = randi([0 1], K, 1);
clear polar_encoder_hdl_mex
d = runPolarBlocks(@polar_encoder_hdl_mex, {uint16(K), uint16(E), false}, {c == 1});
isequal(d{1}, polarEncode38212(c, E, 9), nrPolarEncode(c, E))     % 1

[N, info, pc, frozen] = polarConstruct38212(20, 300, 10);
[N, numel(info), numel(pc), numel(frozen)]           % 256  20  3  233
pc.'                                                 % 231  248  252
size(segmentUci38212(randi([0 1], 401, 1), 1200))    % 212  2
```

All positions returned by `polarConstruct38212` count from 0.

Extract the tables, generate the ROMs, and rebuild the MEX file and the Verilog:

```text
python3 tools/extract_polar_tables.py specs/38212-k00/38212-k00.docx data
matlab -batch "addpath tools; makePolarRoms"
matlab -batch "addpath tools; u=uint16(0); buildCore('polar_encoder_hdl', {false,u,u,false,false,false})"
```

## Verification

| Check | Reference | Result |
|---|---|---|
| Tables are permutations; the sequence respects the partial order of polar codes (adding a one to an index never makes it less reliable) | property of the code | pass |
| Tables equal the ones used by 5G Toolbox | 5G Toolbox internal tables | equal (one-time check) |
| Construction, 27739 (K, E, n_max) triples, among them every E up to 700 for K = 18..25 | 5G Toolbox internal construction | equal (one-time check) |
| Model, downlink, every K from 36 to 164, 8 values of E each | `nrPolarEncode` | pass |
| Model, uplink, K = 18..25 and 31..1023, 8 values of E each | `nrPolarEncode` | pass |
| Model, uplink, K = 18..25, every E from K+3 to 600 | `nrPolarEncode` | pass |
| Segmentation, CRC, encoding, rate matching as one chain, A = 12..1706 | `nrUCIEncode` | pass |
| HDL design (MEX), 1421 blocks back to back with random input gaps | `polarEncode38212` | pass |
| Verilog in Verilator, 42 blocks, every output in every cycle | MATLAB trace | pass, 77565 cycles |

Three deliberate errors were put into copies of the HDL design (tie break of the row weight, the 192 limit, starting pass 2
too early). The MEX test finds each of them.
The error in the 192 limit was missed at first; the blocks with `E - K` = 189 and 190 were added to the test for that reason.

Size and clock rate from Vivado synthesis are in [FPGA results](../fpga.md).

## Limitations

* One block at a time. The next block starts after `out_last`.
* The configuration is not checked. The caller must respect `K + nPC <= E <= 8192`, `K <= 164` for
  `nmax10 = 0`, and `K <= 1023` for `nmax10 = 1`. K = 26..30 in the uplink
  never occurs: UCI has 18 to 25 bits per block with CRC6 and at least 31 with CRC11, and clause 6.3.1.3.1 defines nothing in between. The core
  encodes these sizes by clause 5.3.1 without parity check bits. This is checked against `test/polarLiteral.m`, a second version written from the text, and with the list decoder.
* The positions are computed again for every block, also when `k` and `e` did not change.
* CRC attachment and RNTI scrambling are separate cores: [uci_segmentation.md](uci_segmentation.md), [dci_crc.md](dci_crc.md).
