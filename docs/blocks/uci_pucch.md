# UCI on PUCCH

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clause 6.3.1, PUCCH formats 2, 3 and 4; CSI dropping and resource blocks from TS 38.213 V20.0.0 clause 9.2 and TS 38.214 V20.0.0 clause 5.2 |
| Field widths | `src/csiFieldWidths38212.m` |
| Field order | `src/csiFieldsReport38212.m`, `src/csiFieldsBeam38212.m`, `src/uciPucchFields38212.m` |
| Bit sequences | `src/uciPucchBits38212.m`, `src/uciPucchPriority38212.m` |
| Lengths and coding | `src/uciPucchLengths38212.m`, `src/uciEncode38212.m` |
| Priority, dropping, resource blocks | `src/csiPriority38214.m`, `src/pucchSelectCsi38213.m`, `src/pucchPrbs38213.m` |
| Multiplexing | `src/pucchMultiplex38212.m`, `src/pucchSymbolSets38212.m`, `src/pucchMuxConfig38212.m` |
| Table | `data/pucch_symbols.csv` (Table 6.3.1.6-1), extracted by `tools/extract_pucch_table.py` |
| HDL | No separate core. See [Hardware](#hardware) |
| Receiver | [uci_receive.md](uci_receive.md) |
| Tests | `test/tUciPucch.m` |

The lengths can also be computed in hardware, with [`pucch_setup_hdl`](pucch_setup.md).

## What it does

Uplink control information (UCI) is what the phone tells the base station: did the data arrive (HARQ-ACK),
does it want to send (SR, scheduling request), and how good is the channel (CSI, channel state
information). When there is no data channel to carry it, it goes on the PUCCH.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/uci-pucch-dark.svg">
  <img alt="Reports and acknowledgements become one or two bit sequences. Each is coded on its own, and both are multiplexed." src="../images/uci-pucch-light.svg">
</picture>

There are **two** sequences in two cases:

* A CSI report is *of two parts*. The size of part 2 depends on the rank, which the receiver only learns from part 1.
  So part 1 is coded on its own.
* HARQ-ACK bits of two priorities share one PUCCH (`uci-MuxWithDiffPrio`).

## Example

Run in the project root. One report of two parts, together with 3 HARQ-ACK bits and 1 SR bit:

```matlab
addpath src
c = struct('reportQuantity','cri-RI-PMI-CQI', 'nPorts',32, 'N1',4, 'N2',4, 'O1',4, 'O2',4, ...
    'pmiFormatIndicator','subbandPMI', 'cqiFormatIndicator','subbandCQI', 'nSubbands',10);
r = csiFieldsReport38212(c, struct('rank',5));            % fields for reported rank 5
disp(r.wideband)
[f1, f2] = uciPucchFields38212({r});                      % all reports, by priority
v = struct('n1_RI',4, 'n1_CQI1',9, 'n1_i11',7, 'n1_CQI2',11);   % rank 5 is the fifth allowed rank
a = uciPucchBits38212([1;1;0], 1, f1, f2, v);             % HARQ-ACK, SR, CSI
A = cellfun(@numel, a)

p = struct('format',3, 'nSymb',14, 'dmrs',[3 10], 'nPrb',4, 'Qm',2, 'maxCodeRate',0.25);
p.nSymbUci = numel(pucchSymbolSets38212(p));              % 12 of the 14 symbols carry UCI
E = uciPucchLengths38212(A, p)
g = pucchMultiplex38212(uciEncode38212(a{1}, E(1), p.Qm), uciEncode38212(a{2}, E(2), p.Qm), p);
numel(g)                                                  % 14-2 symbols * 48 elements * 2 bits
```

Output:

```text
    {'CQI2'}    {[4]}
    {'i11' }    {[4]}
    {'i12' }    {[4]}
A =
    31    42
E =
   168   984
ans =
        1152
```

## CSI fields

### Describing a report

A field list is an n-by-2 cell `{name, width}` in the order of the clause. A width of 0 means that the field exists in
the table but needs no bits. PMI fields that are "N/A" in the table are left out. The help text of the functions lists all config fields.
Names follow the RRC parameters where possible, without the characters MATLAB does not allow.

Names in the field lists:

| Name | Field |
|---|---|
| `CRI`, `RI`, `LI` | resource, rank (or rank combination) and layer indicator |
| `i11`, `i12`, `i13`, `i2`, ... | PMI, with the index names of the tables: `i122` is i_1,2,2 |
| `CQI1`, `CQI2` | wideband CQI for the first and second transport block |
| `SBCQI1_sb3` | subband differential CQI, subband 3 |
| `M0`, `M1` | number of non-zero wideband amplitude coefficients, layers 0 and 1 |
| `pad` | zero padding bits O_P, leave them 0 |
| `RSRP1`, `dRSRP2` | the absolute value of the first beam and the differential value of the second |
| suffix `_r1`, `_r2` | first and second resource of a resource pair |
| suffix `_c1`, `_m1`, `_s1` | single-resource report, reported CRI of `valueOfM`, sub-report |
| prefix `n2_` | second CSI report of the PUCCH, added by `uciPucchFields38212` |

### One part or two

A report is of two parts if it has subband PMI or subband CQI, if it uses `csiReportMode` 2, if it uses `csiReportMode` 1 with
single-resource reports, or if the codebook is Type II.

### Why padding exists

The PMI, CQI and LI widths change with the rank. In a one-part report the receiver does not know the rank before
decoding, so all ranks must give the same size. The clause fills short reports with zeros up to the longest one.
Example with 8 ports (4 x 1), 2 resources, all ranks allowed: 1 + 3 + 13 = 17 bits for every rank, of which 3 are padding for rank 1.

### Even and odd subbands

In part 2, all even subbands come before all odd ones. If the report does not fit, the UE drops its end, and half of the
subbands survive. See [What fits](#what-fits).

### Inputs from other specifications

| Input | Where it comes from |
|---|---|
| `allowedRanks`, `allowedRankCombinations` | rank restriction, TS 38.214 clauses 5.2.2.2 and 5.2.1.4.2 |
| `N1`, `N2`, `Ng`, `O1`, `O2` | TS 38.214 clause 5.2.2.2 |
| order of the reports | `csiPriority38214`, TS 38.214 clause 5.2.5: smallest value first |
| `ack`, `sr` | bit sequences of TS 38.213 clauses 9.1 and 9.2.5.1 |
| `nPrb` | `pucchSelectCsi38213`, TS 38.213 clause 9.2 |
| `sf`, `maxCodeRate` | RRC configuration. `maxCodeRate` values: TS 38.213 Table 9.2.5.2-1 |

### Short sequences

V20.0.0 adds zeros behind the CSI bits until the sequence has 3 bits. This only happens with one RS-PAI report of 1 or 2 bits,
alone or behind one HARQ-ACK or SR bit. `uciPucchBits38212` does it.

## What fits

`[p, reports, n] = pucchSelectCsi38213(p, nAck, nSr, reports)` answers two questions of the terminal:

* **How many resource blocks?** A resource has `nrofPRBs` blocks, but the UE uses only as many as it needs to stay at or below
  the code rate `maxCodeRate`. In format 3 only the numbers 1, 2, 3, 4, 5, 6, 8, 9, 10, 12, 15, 16 are allowed.
* **What if it does not fit?** HARQ-ACK and SR always stay. CSI is dropped from the end of this list, until the rest fits:

| Order | Content |
|---|---|
| kept longest | part 1 (or the whole one-part report) of report 1, of report 2, ... |
| then | wideband part 2 of all reports together |
| then | even subbands of report 1, odd subbands of report 1, even subbands of report 2, ... |

With sub-reports, each group is dropped sub-report by sub-report. With `valueOfM`, each reported CRI has its own even and odd group.

`p` is one resource, or a struct array with the resources of `multi-CSI-PUCCH-ResourceList`. In the second case the smallest resource that holds
everything is used, with all its blocks. For HARQ-ACK of two priorities use `pucchPrbs38213` with `maxCodeRateLP`.
Interlaced resources are given as `p.interlace`.

TS 38.213 counts "Part 2 CSI reports" and TS 38.214 counts priority levels. The function counts levels, because the order in clause 5.2.4 refers to them.
If all of part 2 is dropped, the second sequence consists of the three zeros that TS 38.212 appends, and part 1 keeps its length E1. The receiver cannot
know yet that part 2 is missing when it cuts out part 1.

```matlab
addpath src
c = struct('reportQuantity','cri-RI-PMI-CQI', 'nPorts',32, 'N1',4, 'N2',4, 'O1',4, 'O2',4, ...
    'pmiFormatIndicator','subbandPMI', 'cqiFormatIndicator','subbandCQI', 'nSubbands',10);
r = csiFieldsReport38212(c, struct('rank',5));
p = struct('format',3, 'Qm',2, 'nSymbUci',12, 'maxCodeRate',0.25, 'nPrb',4);
q = pucchSelectCsi38213(p, 3, 1, {r});
q.nPrb                                     % 2 of the 4 blocks are enough
p.nPrb = 1;
[~, kept, n] = pucchSelectCsi38213(p, 3, 1, {r});
n, isempty(kept{1}.subband)                % one block: part 1 and the wideband part 2 stay, the subbands are dropped
```

Output:

```text
ans =
     2
n =
     1     1
ans =
  logical
   1
```

## Lengths

`E_tot` is the number of coded bits that the PUCCH can carry. With two sequences, the first gets just enough bits to stay below the
configured maximum code rate R, and the second gets the rest:

```text
E1 = min(E_tot, ceil((A1 + L)/R/Qm)*Qm)        E2 = E_tot - E1
```

`L` is the CRC length: 0 up to 11 bits, 6 for 12 to 19 bits, 11 from 20 bits.
The function computes with hundredths of R. In floating point, a quotient that should be a whole number can come out
slightly larger, and `ceil` would then give one step too much.

## Multiplexing

The first sequence is the more important one, so it goes next to the DM-RS symbols, where the channel estimate is best. Table 6.3.1.6-1 sorts
the UCI symbols into sets 1 to 3 by distance from the DM-RS. The first sequence fills set 1, then set 2, then set 3.
In the set where it ends, its elements are spread evenly over the symbols. The second sequence takes everything that is left.

```text
14 symbols, DM-RS in 3 and 10, 3 elements per symbol, first sequence = 6 elements
symbol      0  1  2  3  4  5  6  7  8  9 10 11 12 13
set         3  2  1  D  1  2  3  3  2  1  D  1  2  3
sequence 1  0  0  2     2  0  0  0  0  1     1  0  0      elements
```

In PUCCH format 2 the two sequences are sent one after the other. A single sequence is sent as it is.

## Hardware

Every step already has a core:

| Step | Core |
|---|---|
| Fields to bits | `field_packer_hdl`: one (value, width) pair per field, in the order of the field list |
| Segmentation and CRC | [`uci_segment_hdl`](uci_segmentation.md) |
| Coding, 12 bits or more | [`polar_encoder_hdl`](polar_encoder.md) and [`polar_ratematch_hdl`](polar_ratematch.md) with `nmax10 = 1`, `ibil = 1` |
| Padding bit for an odd E with two code blocks | [`uci_concat_hdl`](uci_receive.md#core-uci_concat_hdl) |
| Coding, up to 11 bits | [small block encoder](small_block_codes.md) |
| Multiplexing, formats 3 and 4 | [`ulsch_mux_hdl`](ulsch_mux.md) |

In each PUCCH symbol the first sequence takes the first n elements and the second takes the others. `ulsch_mux_hdl` does exactly
that when the first sequence is connected to its `csi1` input and the second to `csi2`:

* `nlqm = Qm`, `ulsch_en = 0`, one `start` per UCI symbol
* the ports `m` to `csi2_m` from one row of `pucchMuxConfig38212(G1, p)`, where `G1` is the length of the first sequence

So a separate PUCCH multiplexer would be a copy of a special case. There is no top level that connects these cores for PUCCH.

## Coverage

| Clause or table | Function | Status |
|---|---|---|
| 6.3.1 UEIRI, joint SR and UEIRI | `uciPucchBits38212` | covered: pass these bits as `sr` |
| 6.3.1.1.1 HARQ-ACK/SR only | `uciPucchBits38212` | covered |
| 6.3.1.1.2 `cqi-BitsPerSubband` | `csiFieldWidths38212` | covered |
| Tables -1, -1A, -1B, -2, -2A (PMI) | `csiFieldWidths38212` | covered |
| Tables -3, -3A, -3B, -3C, -4, -5 (RI, LI, CQI, CRI) | `csiFieldWidths38212` | covered |
| Tables -6, -6A, -6B, -6C, -6D (beams, interference, prediction) | `csiFieldWidths38212` | covered |
| Tables -7, -9, -10, -11 | `csiFieldsReport38212` | covered |
| Tables -7A, -9A, -9B, -10A, -10B, -11A, -11B (resource pairs) | `csiFieldsReport38212`, `csiReportMode` | covered |
| Tables -7B, -9C, -10C, -11D (`valueOfM`) | `csiFieldsReport38212`, `valueOfM` | covered |
| Table -11C and sub-reports in Tables -12 to -14 | `csiFieldsReport38212`, `sub` | covered |
| Tables -8 to -8H | `csiFieldsBeam38212` | covered |
| Tables -12, -13, -14 | `uciPucchFields38212` | covered |
| 6.3.1.1.3 HARQ-ACK/SR and CSI | `uciPucchBits38212` | covered |
| 6.3.1.1.4 different priority indexes | `uciPucchPriority38212` | covered |
| Zeros up to 3 bits (V20.0.0) | `uciPucchBits38212` | covered |
| `Early-CSI-MeasConfig` (V20.0.0) | `csiFieldsReport38212` | covered: leave out `codebookType`, Tables -1 and -3 apply |
| 6.3.1.2, 6.3.1.3, 6.3.1.5 CRC, coding, concatenation | `uciEncode38212` | covered |
| 6.3.1.4 lengths, both tables | `uciPucchLengths38212` | covered |
| 6.3.1.6 multiplexing | `pucchMultiplex38212` | covered |
| TS 38.213 9.2.3, 9.2.5.1 to 9.2.5.3 number of resource blocks | `pucchPrbs38213` | covered |
| TS 38.213 9.2.5.2, TS 38.214 5.2.4 dropping of CSI | `pucchSelectCsi38213` | covered |
| CSI reports for PUSCH (clause 6.3.2), enhanced Type II codebooks | [uci_pusch.md](uci_pusch.md) | not part of this clause |

## Where the text leaves room

* **Type II on PUCCH.** The tables for PUCCH contain no Type II PMI. `csiFieldsReport38212` therefore gives Type II reports only a part 1.
  Set `part2 = true` in the config to get the CQI and LI fields of part 2 as well.
* **Empty part 2.** The clause says to append zeros until the second sequence has 3 bits. This is applied
  literally: if part 2 has no bits at all, three zeros are sent. A PUCCH with exactly as many coded bits as part 1 needs has no room for them.
* **`typeI-SinglePanel-r19` ModeA, ranks 5 to 8.** The PMI width depends on the value of i_1,3, given as `rep.i13`. The two values give different
  widths only when N2 = 1. The padding then assumes the longer one, and the receiver cannot always tell the two apart. See [uci_receive.md](uci_receive.md#a-size-that-depends-on-itself).
* **`cri-RI-CQI`.** No PMI is reported, so `pmiFormatIndicator` does not make this report two-part.

## Verification

All results from `runtests('tUciPucch')`: 24 tests, all pass.

| Check | Reference | Result |
|---|---|---|
| PMI widths, 39 rows of config and rank for Table -1, all ranks for -1A and -1B, 10 rows for -2, 2 for -2A | worked out by hand from the tables | pass |
| RI, LI, CQI, CRI, RS-PAI widths and M_1, M_2 | worked out by hand | pass |
| Field lists of every mapping table -7 to -11D | complete lists written by hand | pass |
| Tables -12 to -14, HARQ-ACK and SR in front, zeros up to 3 bits | bits written by hand | pass |
| Pack and unpack with random values, ranks 1 to 8, three reports | same values back | pass |
| Lengths, 7 code rates, 2 modulations, 43 sizes | search for the smallest multiple of Qm that satisfies the rate | pass |
| `uciEncode38212`, 550 sequences, 3 to 1706 bits | `nrUCIEncode` | pass |
| `uciEncode38212`, every 1 and 2 bit message, 5 modulations, 4 lengths, with placeholders | `nrUCIEncode` | pass |
| Zeros up to 3 bits, priority values, number of resource blocks, dropping of CSI | worked out by hand | pass |
| Multiplexing, three cases | placement written by hand | pass |
| `ulsch_mux_hdl_mex` with `pucchMuxConfig38212`, 819 blocks, all 17 rows of the table, random input gaps | `pucchMultiplex38212` | pass |
| `ulsch_mux_hdl` Verilog in Verilator with PUCCH configurations, 34 blocks | MATLAB trace | pass, 9834 cycles |
| Values to PUCCH bits and back, HARQ-ACK + SR + two-part CSI | `nrUCIDecode` on noiseless soft values | pass |

5G Toolbox has no function for the CSI field tables, so the field lists rest on the hand-written references only. The formulas in the tables were
read from the page images of V19.2.0. None of them changed in V20.0.0; the new version renamed some RRC parameters, and the config fields follow the new names.

## Limitations

* The functions build and check the format. They do not compute CSI and do not check that a value is allowed (for example a PMI outside
  the codebook, or `M1` not 0 for rank 1).
* Invalid combinations are refused only where the tables would have no answer.
* The PUCCH resource itself (which resource set, which index, PUCCH repetition) is chosen by TS 38.213 clauses 9.2.1 and 9.2.3 and is an input here.
* With one or two bits, `uciEncode38212` returns the placeholders -1 and -2 of clause 5.3.3. These sizes occur on PUCCH only with different priority indexes.
