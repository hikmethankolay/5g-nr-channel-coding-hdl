# Uplink control information on PUSCH

TS 38.212 V20.0.0 clause 6.3.2. A terminal that has control information (UCI) to send while it also has a PUSCH puts the
UCI into that PUSCH. This page covers everything between "the terminal knows what to report" and "the coded
bits go into the [multiplexer](ulsch_mux.md)":

1. **Fields to bits.** Which fields a report has, how wide they are and in which order they are sent.
2. **Sequences.** Which bits take which of the three places in the PUSCH.
3. **Lengths.** How many coded bits each place gets.
4. **Coding.** CRC, polar code or small block code, rate matching.

All of it is MATLAB models. There is no new hardware: steps 1 to 3 are done once per slot in software, and the
cores for step 4 exist already (see [Which cores do the work](#which-cores-do-the-work)).

| File | Content |
|---|---|
| `src/csiFieldsPusch38212.m` | Fields of one CSI report, part 1 and part 2 (6.3.2.1.2) |
| `src/csiPmiTypeII38212.m` | Precoder fields of all type II codebooks, used by the file above |
| `src/cgUciFields38212.m` | Fields of CG-UCI (6.3.2.1.3) |
| `src/ueiriBits38212.m` | UEIRI bit sequence (6.3.2.1.3B) |
| `src/uciPuschSequences38212.m` | The three bit sequences and their beta offsets, for one or two priority indexes (6.3.2.1.1, .3 to .5) |
| `src/uciPuschLengths38212.m` | Coded symbols Q' and coded bits E_UCI (6.3.2.4) |
| `src/betaOffset38213.m` | Beta offsets from the configured indexes (TS 38.213 clause 9.3) |
| `src/csiCodebook38214.m` | L, K1, M_v, N3, beta, d and Q from the RRC codebook parameters (TS 38.214 clause 5.2.2.2) |
| `src/csiCoefficientOrder38214.m` | Priority order of type II coefficients (TS 38.214 clause 5.2.3) |
| `src/csiPart2Omit38214.m` | Drops CSI part 2 that has no room (TS 38.214 clause 5.2.3) |

Shared with UCI on PUCCH: `csiFieldWidths38212`, `csiFieldsReport38212` and `csiFieldsBeam38212` (field widths and
reports that are the same on both channels), `uciPucchFields38212` (joins several reports) and `uciEncode38212`
(coding).

The lengths can also be computed in hardware, with [`uci_pusch_setup_hdl`](uci_pusch_setup.md).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/pusch-grid-dark.svg">
  <img alt="One resource block over 14 symbols. HARQ-ACK sits right after the reference signal, CSI fills the first free places, and user data takes the rest." src="../images/pusch-grid-light.svg">
</picture>

## The three places

A PUSCH has a place for HARQ-ACK, one for CSI part 1 and one for CSI part 2. They differ in protection and
position: HARQ-ACK sits right after the first DM-RS and is served first, CSI part 2 last.

With one priority index, every type uses its own place. CG-UCI, UTO-UCI and UEIRI use the HARQ-ACK place, and only one
of the three can be in a PUSCH. If HARQ-ACK is there as well, both are coded together, with the HARQ-ACK bits last.

With two priority indexes (`uci-MuxWithDiffPrio`), types move. LP and HP are HARQ-ACK of priority index 0 and 1:

| PUSCH priority | UCI to send | HARQ-ACK place | CSI part 1 place | CSI part 2 place |
|---|---|---|---|---|
| 1 | LP | - | LP | - |
| 1 | LP, CSI part 1 | - | CSI part 1 | LP |
| 1 | LP, HP and/or CG-UCI | HP, CG-UCI, or both | LP | - |
| 1 | LP, HP and/or CG-UCI, CSI part 1 | HP, CG-UCI, or both | CSI part 1 | LP |
| 0 | HP, CSI | HP | CSI part 1 | CSI part 2 |
| 0 | LP, HP | HP | LP | CSI part 1, if any |
| 0 | HP, CG-UCI, LP if any | HP | CG-UCI, then LP | CSI part 1, if any |

`uciPuschSequences38212` applies this table and picks the right beta offset for each place. Because of that,
lengths, coding and multiplexing need no special cases for priorities.

A PUSCH without data that has CSI part 1 but no CSI part 2 always gets at least two HARQ-ACK bits: missing ones are 0.

## Usage

Complete chain from report values to the codeword:

```matlab
addpath src
% CSI report: type I codebook, 8 ports, wideband, reported rank 2
cfg = struct('reportQuantity','cri-RI-PMI-CQI', 'nPorts',8, 'N1',4, 'N2',1, 'O1',4, 'O2',1);
r = csiFieldsPusch38212(cfg, struct('rank',2));
[f1, f2] = uciPucchFields38212({r})                % one report; more reports: {r1, r2, ...}
csi1 = packFields38212(f1, struct('n1_RI',1, 'n1_CQI1',9)).'
csi2 = packFields38212(f2, struct('n1_i11',5, 'n1_i13',2, 'n1_i2',1)).'

% PUSCH: 7 symbols, 10 resource blocks, DM-RS in the third symbol, QPSK, data with one code block of K = 1056
p = struct('mUlsch',[120 120 0 120 120 120 120], 'dmrs',(1:7) == 3, 'nHop1',0, 'ulsch',true, ...
           'nLayers',1, 'Qm',2, 'alpha',1, 'sumKr',1056, 'priority',0);
beta = struct('ack',5, 'csi1',2, 'csi2',2);
s = uciPuschSequences38212(struct('ack0',[1 0 1], 'csi1',csi1, 'csi2',csi2), p, beta);
L = uciPuschLengths38212(p, s.o, s.beta);
E = [L.E.ack + L.E.cg, L.E.csi1, L.E.csi2]
g = cell(1,3);
for k = 1:3, if E(k) > 0, g{k} = uciEncode38212(s.bits{k}, E(k), p.Qm); end, end
p.nlqm = p.nLayers*p.Qm;  p.oAck = s.oAck;  p.cg = s.cg;  p.gAckRvd = L.gAckRvd;
gUlsch = randi([0 1], 2*720 - sum(E), 1);           % rate matched data
codeword = ulschMultiplex38212(p, gUlsch, g{:});
size(codeword)
T = ulschMuxConfig38212(p, E)
```

Result (shortened):

```text
f1 (part 1):  n1_CRI 0, n1_RI 3, n1_CQI1 4 bits
f2 (part 2):  n1_CQI2 0, n1_i11 4, n1_i12 0, n1_i13 2, n1_i2 1 bits
csi1 = 0 0 1 1 0 0 1
csi2 = 0 1 0 1 1 0 1
E = 22 20 20
size(codeword) = 1440 1
T =
   120     1     0     1     0    12    10    11    10
   120     1     0     1     0     1     0     1     0
     0     1     0     1     0     1     0     1     0
   120     1     0    10    11     1     0     1     0
   120     1     0     1     0     1     0     1     0
   120     1     0     1     0     1     0     1     0
   120     1     0     1     0     1     0     1     0
```

`T` goes to [`ulsch_mux_hdl`](ulsch_mux.md), one row per OFDM symbol.

CG-UCI:

```matlab
f = cgUciFields38212(struct('cgCOTSharingList',5, 'ulToDLCOTSharingEDThreshold',true));
cg = packFields38212(f, struct('HARQProcessNumber',9, 'NewDataIndicator',1));     % 4+2+1+3 bits
s = uciPuschSequences38212(struct('ack0',[1 0 1], 'cg',cg), p, struct('ack',5, 'cg',5));   % 13 bits, coded together
```

Two rules for the HARQ-ACK place:

* With 1 or 2 HARQ-ACK bits, and no CG-UCI, HARQ-ACK overwrites data. Do not subtract its length from that of
  the data.
* `L.E` of 0 means that nothing is left for that type. It is then not sent.

`help <function>` lists every input. Names follow the RRC parameters without hyphens. An input that is missing
means "not configured".

### CSI reports

`csiFieldsPusch38212(cfg, rep)` takes the configuration and those reported values that change field widths (the
rank and, for type II, the number of nonzero coefficients). It returns three lists:

* `part1`: fixed size, so that the base station can decode it first and learn the size of part 2
* `wideband`: CSI part 2 wideband, or group 0
* `subband`: CSI part 2 subband (even subbands first), or groups 1 and 2

`uciPucchFields38212({r1, r2, ...})` joins the reports: part 1 of all reports, then `wideband` of all reports,
then `subband` of each. Sort the reports by `csiPriority38214` first.

If CSI part 2 has too little room, whole low priority parts are dropped. Do this before joining the reports:

```matlab
o = struct('ack',3, 'cg',0, 'csi1',7);                 % payload sizes of the other types
[kept, n] = csiPart2Omit38214({r}, p, o, beta);        % n priority levels are left
```

The base station knows the size of part 2 from part 1 and gets the same result from the same call.

For the type II codebooks, `csiCodebook38214` turns the RRC parameters into the values that the widths depend on:

```matlab
c = struct('reportQuantity','cri-RI-PMI-CQI', 'codebookType','typeII-r16', 'paramCombination',4, ...
           'N1',4, 'N2',2, 'csiReportingBand',true(1,13));
c = csiCodebook38214(c);                               % adds O1 O2 N3 nSubbands numberOfBeams beta M
r = csiFieldsPusch38212(c, struct('rank',2, 'kNZ',17));
```

From Release 16 on, single amplitudes, phases and bitmap bits are sent in a priority order. The lists have one field
for each of them (`i24_1`, `i24_2`, ...), where 1 has the highest priority. `csiCoefficientOrder38214` tells which
coefficient that is.

CSI feedback based on a pairing ID (`codebookConfig-r20`) is `codebookType = 'pairingID-r20'`:

```matlab
c = struct('reportQuantity','RI-PMI-CQI-RelInd', 'codebookType','pairingID-r20', 'paramCombination',3);
r = csiFieldsPusch38212(c, struct('rank',2));          % fields i1_0 ... i1_63, i2_0 ... i2_63 of 2 bits
```

### Beta offsets

`betaOffset38213` picks the index that fits the number of bits and looks up the value:

```matlab
b1 = betaOffset38213('ack', [9 11 13], 3)              % 20:  second index, 3 to 11 bits
b2 = betaOffset38213('joint', [9 11 13], 13)           % 50:  with CG-UCI, UTO-UCI or UEIRI; 13 bits in total
b3 = betaOffset38213('csi', [5 7], 7)                  % 2
```

### UEIRI

`ueiriBits38212` gives one bit per PUCCH resource for UEIRI. Pass them as `ueiri`:

```matlab
u = ueiriBits38212([7 2 5], [true false false]);       % resource 7 is positive: 0 0 1
s = uciPuschSequences38212(struct('ueiri',u, 'ack0',[1 0]), p, struct('ack',b1));
```

## Coverage

| Clause or table (6.3.2.1.2-x unless noted) | Function | Status |
|---|---|---|
| 6.3.2.1.1 HARQ-ACK | `uciPuschSequences38212` | covered |
| 6.3.2.1.2, type I codebooks incl. r19, 1 CSI-RS port, `cqi-BitsPerSubband` | `csiFieldsPusch38212` | covered |
| `Early-CSI-MeasConfig` | `csiFieldsPusch38212` without `codebookType` | covered |
| -1, -1A, -1B, -1C, -2, -2A, -2B, -2C, -2D type II PMI | `csiPmiTypeII38212` | covered |
| -2F, -3L, -5K, -8E `codebookConfig-r20` | `csiFieldsPusch38212` | covered |
| -2E MRI and SRS-RSRP widths, -3J | `csiFieldsPusch38212` | covered |
| -3, -4, -5 one report | `csiFieldsPusch38212` | covered |
| -3A, -3B, -4A, -4B, -5C, -5D `csi-ReportMode` 1 and 2 | `csiFieldsPusch38212` | covered |
| -3C TDCP, -3E to -3H CJT calibration, -3I event reports, -3K CSI-PAI | `csiFieldsPusch38212` | covered |
| -3D, -4C, -5I, -5J `valueOfM`, with and without `mrSelectedResources` | `csiFieldsPusch38212` | covered |
| -5A, -5B, -5E, -5F, -5G groups 0, 1 and 2 | `csiPmiTypeII38212`, `csiCoefficientOrder38214` | covered |
| -5H sub-reports | `csiFieldsPusch38212` | covered |
| -6, -7 order of the reports | `uciPucchFields38212` | covered. `csiPriority38214` gives the priority value of a report |
| -8 to -15 other widths | `csiFieldsPusch38212` | covered |
| 6.3.1.1.2-7 to -8H, reports of one part | `csiFieldsPusch38212` | covered, through the PUCCH functions |
| 6.3.2.1.3 CG-UCI | `cgUciFields38212` | covered |
| 6.3.2.1.3A UTO-UCI | input `cg` | the `nrofBitsInUTO-UCI` bits come from TS 38.213 clause 9.3.1 |
| 6.3.2.1.3B UEIRI | `ueiriBits38212` | covered |
| 6.3.2.1.4 joint coding with CG-UCI, UTO-UCI or UEIRI | `uciPuschSequences38212` | covered |
| 6.3.2.1.5 different priority indexes | `uciPuschSequences38212` | covered |
| 6.3.2.2, 6.3.2.3, 6.3.2.5 CRC, coding, concatenation | `uciEncode38212` | covered |
| 6.3.2.4.1, 6.3.2.4.2 lengths, all sub-clauses | `uciPuschLengths38212` | covered |
| 6.3.2.6, 6.3.2.7 multiplexing | `uciPuschSequences38212` with [ulsch_mux](ulsch_mux.md) | covered |
| TS 38.213 clause 9.3, Tables 9.3-1 and 9.3-2 | `betaOffset38213` | covered; the choice between several configured sets (indicator field, DCI format, priority) is up to the caller |
| TS 38.214 clause 5.2.2.2, values that widths depend on | `csiCodebook38214` | covered; forbidden combinations of parameters are not checked |
| TS 38.214 clause 5.2.3, function Pri and omission of CSI part 2 | `csiCoefficientOrder38214`, `csiPart2Omit38214` | covered |

## Points where the text leaves a choice

* Table -3H (phase offsets) lists CSI-RS resources #0 to #(N_TRP - 1), but its note leaves out the reference
  resource. The model sends N_TRP - 1 entries, as in tables -3E to -3G.
* The titles of tables -5A, -5B and -5F do not name the r19 codebooks, while the width tables do. The model uses the
  table of the older codebook with the same fields.
* The formulas for CG-UCI have no version for PUSCH repetition type B, but unlike those for the other types they do not
  exclude it either ("For CG-UCI transmission on PUSCH with UL-SCH"). The model uses them with the resource elements of
  the actual repetition.
* Clauses 6.2.7 and 6.3.2.1.4 of TS 38.212 describe UEIRI together with HARQ-ACK only. TS 38.213 clause 9.3 has the
  resources "for multiplexing the UEIRI bits and HARQ-ACK information, if any" follow from beta of HARQ-ACK. The model
  treats UEIRI without HARQ-ACK like CG-UCI without HARQ-ACK, but with that beta.
* Table -3I does not say when the report configuration indicator is present. The model gives it the width
  ceil(log2(number of configurations)), so it disappears with one configuration.

## Values from other specifications

These are inputs, not computed: HARQ-ACK bits and the priority index (TS 38.213), CSI values such as rank, PMI, CQI
and L1-RSRP, transport block size and code rate (TS 38.214), and everything configured by RRC (TS 38.331).

`p.sumKr` is the sum of the code block sizes. Use 0 for blocks that the terminal does not send because of CBGTI.

## Which cores do the work

| Step | Core |
|---|---|
| Fields to a serial bit stream | [`field_packer_hdl`](../../hdl/field_packer_hdl.m), fields of 0 to 32 bits; the last field must not have width 0 |
| Code blocks and CRC, 12 bits or more | [`uci_segment_hdl`](uci_segmentation.md) |
| Coding of 12 bits or more | [`polar_encoder_hdl`](polar_encoder.md), [`polar_ratematch_hdl`](polar_ratematch.md), [`uci_concat_hdl`](uci_receive.md) |
| Coding of 1 to 11 bits | [`small_block_encoder_hdl`](small_block_codes.md) |
| Placement in the PUSCH | [`ulsch_mux_hdl`](ulsch_mux.md) |

The receive side is [`ulsch_demux_hdl`](ulsch_demux.md) and the [UCI receive chain](uci_receive.md).

`test/tPuschChain.m` sends data and UCI through all of these cores except the field packer, one after the other, and
back to the original bits, with scrambling and noise in between. It uses the MEX files of the cores. The chain was not
simulated in Verilog.

## Verification

`runtests('tUciPusch')` from the folder `test`. "By hand" means that the expected numbers were worked out from the
tables and written into the test.

| Check | Result |
|---|---|
| Lengths equal `nrULSCHInfo`: random allocations, all UCI types, with and without UL-SCH | 1458 of 1458 |
| The same, first hop ends with its DM-RS | 40 of 42 equal. In the other 2, elements reserved in both hops coincide; the text counts them once |
| Lengths by hand: CG-UCI, joint coding, `numberOfSlotsTBoMS`, repetition type B, scaling limits | pass |
| Sequences and beta offsets by hand: 14 combinations of two priority indexes, 8 with one | pass |
| Bits to codeword, then back with `nrULSCHDemultiplex` and `nrUCIDecode`, without noise; coded bits equal `nrUCIEncode` | 126 of 126 PUSCH |
| UEIRI with and without HARQ-ACK: sequence, beta, length, by hand | pass |
| Beta offsets by hand, limits of 2 and 11 bits, reserved indexes | pass |
| Codebook values by hand, one or two configurations of each table, N3 at both edges of the bandwidth part | pass |
| Order of coefficients: function Pri evaluated for every element, 200 random bitmaps | pass |
| Omission of CSI part 2 by hand, with and without UL-SCH | pass |
| `codebookConfig-r20`, all combinations and ranks by hand | pass |
| CG-UCI fields, all 64 combinations of the parameters | pass |
| Type I: field widths by hand, wideband and subband, every rank of each codebook, both modes | pass |
| Type II: group 0 widths and total size of groups 1 and 2 by hand, all 12 codebooks, every rank | pass |
| Type II: field names, order and group limits by hand, for at least one configuration of each PMI table | pass |
| Resource pairs, `valueOfM`, sub-reports, reports of one part, order of several reports | pass |
| Pack and unpack of a CSI part 2 with 420 bits | equal |

`runtests('tPuschChain')` takes about three minutes. The noise has a standard deviation of 0.4 or 0.5 (0.6 on PUCCH) for
a signal of +1 and -1.

| Chain through the cores | Result |
|---|---|
| 6 PUSCH with data and 2 without, 4 of the 8 with frequency hopping. HARQ-ACK of 1 to 30 bits, CSI part 1 of 7 to 40, CSI part 2 of 5 to 1706, 1 or 2 layers, Q_m 1, 2, 4 and 6 | all bits correct, all CRCs good |
| of these: CSI part 2 in two polar code blocks | 5, one of them with odd E_UCI |
| Every transmitted sequence and codeword equals the model | yes |
| PUCCH format 3 with sequences of 25 and 70 bits through the same multiplexer and demultiplexer | all bits correct, both CRCs good |
| PUSCH with noise of standard deviation 4 | errors in data and all UCI, every CRC reports them |

## Limitations

* The CSI and CG-UCI field lists have no outside reference: 5G Toolbox has no function for them. The expected numbers
  come from the tables, for one or two antenna layouts per codebook.
* The functions taken from TS 38.213 and TS 38.214 have no outside reference here either.
* Lengths for CG-UCI, UEIRI, repetition type B and `numberOfSlotsTBoMS` were checked by hand only.
* `uciPuschLengths38212` stops with an error for CG-UCI, UTO-UCI and UEIRI in a PUSCH without UL-SCH. All formulas in
  6.3.2.4.1.4 and 6.3.2.4.1.5 are "on PUSCH with UL-SCH". TS 38.213 clause 9.3 has CG-UCI and UTO-UCI only in a PUSCH
  "configured by a ConfiguredGrantConfig", and gives no length for the case without UL-SCH.
* UEIRI together with HARQ-ACK of the other priority index stops with an error: clause 6.3.2.1.5 names CG-UCI and
  UTO-UCI, but not UEIRI.
* Dropping of UCI when types collide is decided in TS 38.213 and must be done before `uciPuschSequences38212`.
