# UCI receive chain

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clauses 5.2.1, 5.5, 6.3.1 (PUCCH) and 6.3.2 (coding steps only), receive side |
| Models | `src/uciDecode38212.m` (one UCI sequence), `src/uciPucchDecode38212.m` (a whole PUCCH), `src/csiReportedValues38212.m` |
| HDL designs | `hdl/uci_desegment_hdl.m`, `hdl/uci_concat_hdl.m` |
| Verilog | `rtl/uci_desegment_hdl/`, `rtl/uci_concat_hdl/` |
| Test | `test/tUciReceive.m` |

## What it does

The phone sends uplink control information (UCI) as described in [uci_pucch.md](uci_pucch.md) and [uci_segmentation.md](uci_segmentation.md).
The base station has to go back from soft values to bits, and from bits to field values.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/uci-receive-dark.svg">
  <img alt="After demultiplexing, long messages take the polar path and short ones the small block path." src="../images/uci-receive-light.svg">
</picture>

The specification defines only the transmitter. Every step here undoes one step of it. The decoding algorithms are described in
[polar_decoder.md](polar_decoder.md) and [small_block_codes.md](small_block_codes.md).

## One sequence: `[a, ok] = uciDecode38212(llr, A, Qm)`

| Argument | Meaning |
|---|---|
| `llr` | E_UCI integers from -31 to 31, positive = bit 0, after descrambling |
| `A` | number of bits that were sent, 1 to 1706 |
| `Qm` | modulation order, only used for 1 or 2 bits |
| `a` | the A bits |
| `ok` | CRC result of each code block, one or two values. Sequences of up to 11 bits have no CRC: `ok` is empty |

* From 12 bits: split into one or two blocks of `floor(E/C)` values, ignore the padding bit of an odd E, then rate recovery, list decoder and CRC.
  With two blocks and an odd A, the leading 0 is removed.
* Up to 11 bits: maximum likelihood decoder. It always returns something, also for pure noise.
* With 1 or 2 bits, the positions called "y" in clause 5.3.3 repeat the *scrambled* bit before them. Descramble them with the scrambling bit of that
  position. Positions called "x" are ignored.

## A whole PUCCH: `[v, ok] = uciPucchDecode38212(llr, p, nAck, nSr, cfgs)`

A CSI report of two parts cannot be decoded in one go. How many bits part 2 has depends on the reported rank, and the rank
is in part 1. The function therefore works in two steps:

1. The size of part 1 is fixed by the configuration. This also gives E1, the number of its coded bits. Demultiplex and decode it.
2. Read CRI and RI from it. `csiReportedValues38212` turns them into ranks.
3. `csiFieldsReport38212` now gives the field list of part 2 and with it A2. Decode the rest and unpack it.

In a one-part report the size is fixed too, but the position of the fields still depends on the rank. The same
functions handle that.

`cfgs` holds the CSI configurations in priority order, `nAck` and `nSr` are the numbers of HARQ-ACK and SR bits. `v` has `ack`, `sr` and
one value per CSI field, with the names of [uci_pucch.md](uci_pucch.md#describing-a-report).
If a CRC fails, `ok` contains a false. After an error in part 1, `v` has only `ack` and `sr`, which are then not reliable. After an error in part 2, its fields are missing.

`p.nPrb` is the number of resource blocks the terminal really used. If `p.maxCodeRate` is given, the function assumes that the terminal dropped the
CSI that does not fit, as described in [uci_pucch.md](uci_pucch.md#what-fits), and leaves out the same fields.

**Resource pairs with `csiReportMode` 2.** The CRI counts the M single resources first and then the N pairs (TS 38.214 clause 5.2.1.4.2).

### A size that depends on itself

With `typeI-SinglePanel-r19` ModeA and a rank above 4, the widths behind i_1,3 depend on the value of i_1,3. With N2 = 1 even the total changes:

* In a report of two parts, the size of part 2 depends on a field inside part 2. The function tries both sizes and takes the one where the CRC
  holds and i_1,3 agrees. In rare cases both CRCs hold, because the polar code with fewer bits is contained in the one with more.
* In a report of one part, the padding in front of the PMI depends on it, so i_1,3 itself moves. The function tries both layouts: i_1,3 must agree and
  the padding must be zero. Sometimes both fit. Then the bits do not say which one was meant. In the test this
  happens in 25 of 200 random reports of this kind.

When both fit, the function gives the warning `csi:ambiguous` and leaves the undecided fields out: all CSI fields in the one-part case, those of part 2
otherwise.

The text gives no rule for the receiver in either case.

HARQ-ACK of two priorities (clause 6.3.1.1.4) needs no two-step decoding, because both lengths are known: use `uciPucchLengths38212`, `pucchDemultiplex38212` and
`uciDecode38212` twice.

### Example

The PUCCH of [uci_pucch.md](uci_pucch.md#example), with noise, decoded without telling the receiver the rank. Run in the project root:

```matlab
addpath src
c = struct('reportQuantity','cri-RI-PMI-CQI', 'nPorts',32, 'N1',4, 'N2',4, 'O1',4, 'O2',4, ...
    'pmiFormatIndicator','subbandPMI', 'cqiFormatIndicator','subbandCQI', 'nSubbands',10);
[f1, f2] = uciPucchFields38212({csiFieldsReport38212(c, struct('rank',5))});
a = uciPucchBits38212([1;1;0], 1, f1, f2, struct('n1_RI',4, 'n1_CQI1',9, 'n1_i11',7, 'n1_CQI2',11));
p = struct('format',3, 'nSymb',14, 'dmrs',[3 10], 'nPrb',4, 'Qm',2, 'maxCodeRate',0.25, 'nSymbUci',12);
E = uciPucchLengths38212(cellfun(@numel, a), p);
g = pucchMultiplex38212(uciEncode38212(a{1}, E(1), 2), uciEncode38212(a{2}, E(2), 2), p);

rng(1);
llr = max(min(round(10*(1 - 2*g + 0.5*randn(size(g)))), 31), -31);
[v, ok] = uciPucchDecode38212(llr, p, 3, 1, {c});
ok, ack = v.ack.', values = [v.n1_RI v.n1_CQI1 v.n1_i11 v.n1_CQI2]
```

Output:

```text
ok =
     1     1
ack =
     1     1     0
values =
     4     9     7    11
```

## Core `uci_desegment_hdl`

Joins one or two decoded code blocks, removes the CRC bits and the leading 0, and checks the CRC. It is the counterpart of `uci_segment_hdl`.

`clk`, `reset`, `clk_enable` and `ce_out` as in all cores.

| Port | Width | Dir | Meaning |
|---|---|---|---|
| `start` | 1 | in | With `idle` = 1: take `a` and `e` |
| `a` | 16 | in | A, 12 to 1706 |
| `e` | 32 | in | E_UCI, total number of coded bits |
| `in_bit`, `in_valid` | 1, 1 | in | Decoded bits of code block 0, then 1, each with its CRC |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | 1 until all C*K bits are in |
| `out_bit`, `out_valid`, `out_last` | 1 each | out | The A payload bits |
| `cb_done` | 1 | out | One pulse per code block, after its last bit |
| `cb_err` | 1 | out | With `cb_done`: 1 = CRC error |

An output bit appears one cycle after its input bit. `start` to the next `idle` takes `C*K + 1` cycles without input gaps. The payload
leaves the core before the CRC result is known, so store it and drop it if `cb_err` comes.

`in_ready` never falls inside a message. `out_bit` and `out_valid` of `polar_decoder_hdl` can therefore be wired straight to `in_bit` and `in_valid`.

## Core `uci_concat_hdl`

With two code blocks, each gets `floor(E/2)` coded bits. If E is odd, one position is left, and clause 5.5 fills it with a 0. E can be odd with pi/2-BPSK.
The rate matcher does not produce this bit, and [the multiplexer](ulsch_mux.md) would wait for it. This core adds it. In the receiver it
removes the soft value of that position.

| Port | Width | Dir | Meaning |
|---|---|---|---|
| `start` | 1 | in | With `idle` = 1: take `rx`, `a`, `e` |
| `rx` | 1 | in | 0: transmitter, 1: receiver |
| `a`, `e` | 16, 32 | in | as above |
| `in_soft`, `in_valid` | 6, 1 | in | Transmitter: the bit, 0 or 1. Receiver: the soft value |
| `idle`, `in_ready` | 1, 1 | out | as above. `in_ready` is 0 in the cycle of the added bit |
| `out_soft`, `out_valid` | 6, 1 | out | Output values |
| `out_last` | 1 | out | Last output value of the sequence |

One cycle of latency, `E + 1` cycles per sequence without input gaps. If E is always even or messages stay below 360 bits, the core is not needed.
Everything else in clause 5.5 is only "block 0, then block 1", which happens by itself when the cores run one block after the other.

## Resources

Estimates for the cores alone with Yosys and nextpnr (Lattice ECP5-85, speed grade 8, no I/O), after routing:

| Core | Logic cells | Flip-flops | Block RAM | Clock |
|---|---|---|---|---|
| `uci_desegment_hdl` | 425 | 53 | 0 | 157 MHz |
| `uci_concat_hdl` | 189 | 43 | 0 | 214 MHz |

## Rebuild and test

```matlab
addpath tools test
buildCore('uci_desegment_hdl', {false,uint16(0),uint32(0),false,false})
buildCore('uci_concat_hdl', {false,false,uint16(0),uint32(0),fi(0,1,6,0),false})
runtests('tUciReceive')
```

## Verification

All results from `runtests('tUciReceive')`: 9 tests, all pass.

| Check | Reference | Result |
|---|---|---|
| `uciDecode38212`, 262 sequences of 3 to 1706 bits with noise, 23 of them with two blocks and odd E | bits encoded by `nrUCIEncode` | all correct, all CRCs hold |
| `uciDecode38212`, every message of 1 and 2 bits, 5 modulations, 3 lengths, with placeholders | bits sent | all correct |
| Noise only, 100 blocks of 100 bits; damage in the second of two blocks | CRC must fail | at most 2 pass; only the second block is reported |
| Reported values to ranks: restrictions, resource pairs, `valueOfM`, sub-reports, reserved values | worked out by hand | pass |
| `uciPucchDecode38212`: 330 PUCCHs with noise, 21 kinds of report sets, random values, 86 of them with dropped CSI | values sent | all equal; part 2 left out as ambiguous in 1 |
| One-part reports whose padding depends on i_1,3, 200 reports | values sent | 175 equal, 25 left out as ambiguous, none wrong |
| `uci_desegment_hdl` MEX, every A from 12 to 1706, 2715 code blocks, 892 with a CRC error, back to back, random gaps | `segmentUci38212`, `crc38212` | pass |
| `uci_desegment_hdl` Verilog (Verilator), 12 messages around the limits | MATLAB trace, all outputs in every cycle | pass, 7182 cycles |
| `uci_concat_hdl` MEX and Verilog, both directions, 24 sequences, 10 of them with odd E and two blocks | clause 5.5 by hand; MATLAB trace | pass, 68055 cycles |
| All cores of the transmitter, then all cores of the receiver, one after the other (MEX), 9 code blocks | `nrUCIEncode` for the coded bits; bits sent | pass |

## Limitations

* No receiver top level in Verilog: the chain was simulated with the MEX files of the cores, one after the other.
* Splitting bits into field values is done in software, `uciPucchDecode38212`. The widths depend on decoded values, and the tables are too irregular for a circuit.
* The error rate over noise is measured for the polar decoder and the small block decoder on their own pages, not again for this chain.
* The cores do not check that A is in the range 12 to 1706.
