# DCI formats 0_1, 0_2, 0_3, 1_1, 1_2 and 1_3

TS 38.212 V20.0.0 clauses 7.3.1.1.2 to 7.3.1.1.4 (uplink) and 7.3.1.2.2 to 7.3.1.2.4 (downlink). These formats schedule data
once the connection is configured. Nearly every field width depends on RRC parameters, so there is one function for each
format: it takes a configuration struct and returns the list of field names and widths in the order of the clause.

| Format | Function | Schedules |
|---|---|---|
| 0_1 | `dciFormat0_1` | One or several PUSCH in one cell, or carries configured grant feedback (CG-DFI) |
| 0_2 | `dciFormat0_2` | PUSCH in one cell, most widths configurable down to 0 |
| 0_3 | `dciFormat0_3` | PUSCH in several cells |
| 1_1 | `dciFormat1_1` | One or several PDSCH in one cell |
| 1_2 | `dciFormat1_2` | PDSCH in one cell, most widths configurable down to 0 |
| 1_3 | `dciFormat1_3` | PDSCH in several cells |

## Quick start

```matlab
addpath src
c = struct('resourceAllocation','type1', 'nRB',106, 'nBWP_RRC',1, 'txConfig','codebook', 'nSRS',2, ...
    'nrofSRS_Ports',2, 'maxRank',2, 'codebookSubset','fullyAndPartialAndNonCoherent', 'reportTriggerSize',2);
fields = dciFormat0_1(c);
disp(fields([fields{:,2}] > 0, :))           % the 17 fields that are present
sum([fields{:,2}])                           % 48 bits
bits = packFields38212(fields, struct('modulationAndCodingScheme',19, 'harqProcessNumber',11, 'ulSchIndicator',1));
values = unpackFields38212(fields, bits);    % values.modulationAndCodingScheme = 19
```

A value that you leave out of the second struct is sent as 0. The identifier is the exception to remember: it is 0 in the
uplink formats but **must be 1 in 1_1, 1_2 and 1_3**, so set `identifierForDciFormats` to 1 there.

Several cells: `cells` is a cell array with one struct for each cell. Assign it with a dot, because `struct(...)` turns a
cell array into a struct array.

```matlab
m.cells = {struct('resourceAllocation','type1','nRB',106,'numberOfBitsForRV',2,'harq_ProcessNumberSize',4), ...
           struct('resourceAllocation','type1','nRB',51,'numberOfBitsForRV',1,'harq_ProcessNumberSize',4)};
m.scheduledCellComboList = {1, [1 2]};       % this DCI (entry 1) schedules the first cell only
m.dl_DataToUL_ACK = 8;
f = dciFormat1_3(m);                         % frequencyDomainResourceAssignment_1: 13 bits, padding: 22 bits
```

## Configuration rules

* Names are the RRC names with `-` replaced by `_` and without the format suffix: `maxRank` in `dciFormat0_2` is
  `maxRankDCI-0-2`. A few inputs summarize several RRC parameters. They are explained in the function header.
* A field that you leave out means "not configured" and gives the default of the clause. Fields that have no sensible
  default (`nRB`, `resourceAllocation`, ...) are required. Unknown names raise `dci:config`, so typing errors show up.
* A list parameter is given as its number of entries.
* `help dciFormat0_1` and the others list the parameters of the format, `help dciWidthDefaults` the shared ones.
* With two HARQ-ACK codebooks give both values. They count only if `priorityIndicator` is configured, and the smaller
  width is then padded to the larger.

## From fields to the PDCCH

1. `dciFormatX_Y` gives the fields. The last one, `padding`, holds the zeros of the format's own size rules and brings the
   DCI to at least 12 bits.
2. `dciSizeAlign38212` aligns the sizes of all formats of the cell (clause 7.3.1.0).
3. `packFields38212` gives the bits, `unpackFields38212` reads them back.
4. In hardware, `field_packer_hdl` serializes the values. Its `width` input takes 0 to 32, so split a longer `padding` into
   two fields, and mark the last field that has at least one bit. CRC attachment and the polar cores follow, see
   [crc.md](crc.md) and [polar_encoder.md](polar_encoder.md).

There is no HDL core for each format. The widths change only when RRC changes the configuration, so software
computes them once and the serializer does the rest.

Example for step 2:

```matlab
c = struct('resourceAllocation','type1', 'nRB',106, 'nBWP_RRC',1);
d.f0_1 = dciFormat0_1(c);
d.f1_1 = dciFormat1_1(c);
d.uss0_0 = dciFormat0_0(struct('nRB',106));  d.uss1_0 = dciFormat1_0(struct('nRB',106));
d.ini0_0 = dciFormat0_0(struct('nRB',48));   d.ini1_0 = dciFormat1_0(struct('nRB',48));
d.css1_0 = d.ini1_0;
[a, info] = dciSizeAlign38212(d);            % 41 and 43 bits, all formats 0_0 and 1_0 have 39
```

## Coverage, uplink formats

"yes" = the width rule is implemented. "input" = another specification or a configured value gives the width directly.
"-" = the format does not have the field.

| Field | 0_1 | 0_2 | 0_3 | Helper or remark |
|---|---|---|---|---|
| Identifier | yes | yes | yes | |
| Scheduled cell set indicator, scheduled cells indicator | - | - | yes | |
| Carrier indicator | yes (`cif`) | input | - | |
| DFI flag; CG-DFI with 16 or 32 bit bitmap | yes | - | - | `indicateCG_DFI` |
| UL/SUL indicator | yes | yes | - | |
| Bandwidth part indicator | yes | yes | yes, maximum over cells | `dciWidthCommon` |
| Frequency domain resource assignment | yes | yes, granularity K1 | yes, block per cell, K1 | `dciWidthFrequency` |
| Interlaced resource allocation | yes | - | yes | `dciWidthFrequency` |
| Time domain resource assignment | yes | yes | yes | number of entries |
| Frequency hopping flag | yes | yes | yes | |
| MCS, NDI, RV of transport block 1 | yes, 1 to 8 PUSCH | yes | yes, block per cell | |
| MCS, NDI, RV of transport block 2 | yes | - | - | maxRank or maxMIMO-Layers > 4 |
| Transform precoder indicator | yes | yes | - | `dciWidthMimo` |
| HARQ process number | yes | input | input, block per cell | |
| 1st, 2nd, 3rd downlink assignment index | yes | yes | 1st, 2nd | `dciWidthUlDai` |
| TPC command, second TPC command | yes | yes | first, block per cell | |
| SRS resource set indicator | yes | yes | - | `dciWidthMimo` |
| SRS resource indicator, second one | yes | yes | first, type 1a and 2 | `dciWidthSri` |
| Precoding information, 2, 3, 4, 8 ports | yes | yes | 2 and 4 ports, type 1a and 2 | `dciWidthPrecoding` |
| Second precoding information | yes | yes | - | `dciWidthPrecoding` |
| Antenna ports | yes | yes | yes, type 1a and 2 | `dciWidthAntennaPorts` |
| SRS request, SRS offset indicator | yes | yes | yes, list entries | |
| CSI request | input | input | input | `reportTriggerSize` |
| CBG transmission information | yes | - | - | |
| PTRS-DMRS association, second one | yes | yes | first, block per cell | `dciWidthPtrs` |
| beta_offset indicator | yes | yes, 1 or 2 bits | yes | |
| DMRS sequence initialization | yes | yes | yes | |
| UL-SCH indicator | yes | yes | yes | |
| ChannelAccess-CPext-CAPC | yes | yes | yes, maximum over cells | `dciWidthCommon` |
| Open-loop power control parameter set | yes | yes | yes, maximum over cells | `dciWidthOlpc` |
| Priority indicator | yes | yes | yes | |
| Invalid symbol pattern indicator | yes | yes | - | |
| Minimum applicable scheduling offset | yes | - | yes | |
| SCell dormancy indication | yes | - | yes | |
| Sidelink assignment index | yes | - | - | |
| PDCCH monitoring adaptation, measurement gap cancellation | yes | yes | yes | |
| Padding: one against several PUSCH | yes | - | - | |
| Padding: largest entry of the cell combinations | - | - | yes | `dciWidthCells` |

## Coverage, downlink formats

| Field | 1_1 | 1_2 | 1_3 | Helper or remark |
|---|---|---|---|---|
| Identifier | yes | yes | yes | |
| Scheduled cell set indicator, scheduled cells indicator | - | - | yes | |
| Carrier indicator | yes (`cif`) | input | - | |
| Bandwidth part indicator | yes | yes | yes, maximum over cells | `dciWidthCommon` |
| Frequency domain resource assignment | yes | yes, granularity K2 | yes, block per cell, K2 | `dciWidthFrequency` |
| Time domain resource assignment | yes | yes | yes | number of entries |
| VRB-to-PRB mapping, PRB bundling size indicator | yes | yes | yes | |
| Rate matching indicator, ZP CSI-RS trigger | yes | yes | yes, list entries | |
| MCS, NDI, RV of transport block 1 | yes, 1 to 8 PDSCH | yes | yes, block per cell | |
| MCS, NDI, RV of transport block 2 | yes | - | yes, cells with two codewords | |
| HARQ process number | yes | input | input, block per cell | |
| Downlink assignment index | yes | input | yes | |
| TPC command, second TPC command | yes | yes | first | |
| PUCCH resource indicator | yes | input, two cells | yes | |
| PDSCH-to-HARQ feedback timing | yes | yes | yes | `dciWidthDlHarq` |
| One-shot request, enhanced Type 3 codebook indicator | yes | yes | yes | `dciWidthDlHarq` |
| PDSCH group index, new feedback indicator, number of requested groups | yes | - | - | |
| HARQ-ACK retransmission indicator | yes | yes | yes | |
| Antenna ports | yes | yes | yes, type 1a and 2 | `dciWidthAntennaPorts` |
| Transmission configuration indication | yes | input | yes, list entries | |
| TCI selection | yes | yes | - | |
| SRS request, SRS offset indicator | yes | yes | yes, list entries | |
| CBG transmission information, flushing out information | yes | - | - | |
| DMRS sequence initialization, priority indicator | yes | yes | yes | |
| ChannelAccess-CPext | yes | yes | yes | `dciWidthCommon` |
| Minimum applicable scheduling offset, SCell dormancy indication | yes | - | yes | |
| PDCCH monitoring adaptation, measurement gap cancellation | yes | yes | yes | |
| PUCCH cell indicator | yes | yes | yes | |
| Co-scheduled UE information, TPC and closed loop indicator for SRS | yes | - | - | |
| Padding: one against several PDSCH | yes | - | - | |
| Padding: largest entry of the cell combinations | - | - | yes | `dciWidthCells` |

## Rules around the formats

| Rule in the clause | Function |
|---|---|
| Format on the primary cell and on an SCell that schedules it: equal size. Formats 1_1 and 1_2 in several search spaces: equal size | `[a, b] = dciEqualSize38212(a, b)`, before `dciSizeAlign38212` and once more after it |
| CS-RNTI: every field padded to its C-RNTI width | `dciCsRnti38212(csFields, cFields)` |
| Bandwidth part that counts for a deactivated or dormant SCell | `dciScellBwp38212` gives the RRC parameter with its BWP-Id |
| Parameters of the secondary PUCCH group | `dciSecondaryPucch38212(cfg, secondary)` |
| Number of resource block groups `nRBG` (TS 38.214) | `dciRbgCount38214` |
| Bandwidth part indicator points to another bandwidth part (TS 38.213 clause 12) | `dciBwpSwitch38212`, used by the decoder |
| Fields reused as SCell dormancy bitmap (1_1, 1_3) | `dciDormancy38212`, used by the decoder |
| "Cell not scheduled" values of the frequency assignment (0_3, 1_3) | `dciNoAllocation38212`, used by the decoder |
| Hopping offset, RIV, resource block groups, interlaces and RB sets in the frequency field | `dciFrequency38212`, used by the decoder |

## Decoder

`dciDecode38212` turns received bits into field values and into their meaning. It needs the same configuration as the
transmitter side, because the bits alone do not tell where a field starts.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/dci-decoder-dark.svg">
  <img alt="The bits are cut into fields. Some values change the layout or the meaning, then tables give the result." src="../images/dci-decoder-light.svg">
</picture>

```matlab
addpath src
c = struct('resourceAllocation','type1', 'nRB',106, 'nBWP_RRC',1, 'txConfig','codebook', 'nSRS',2, ...
    'nrofSRS_Ports',2, 'maxRank',2, 'codebookSubset','fullyAndPartialAndNonCoherent', 'reportTriggerSize',2);
bits = packFields38212(dciFormat0_1(c), struct('frequencyDomainResourceAssignment',106*3+11, ...
    'precodingInformationAndNumberOfLayers',7, 'antennaPorts',2, 'modulationAndCodingScheme',19));
[v, m] = dciDecode38212('0_1', c, bits);
v.modulationAndCodingScheme                  % 19
m.frequencyDomainResourceAssignment          % start 11, length 4 resource blocks
m.precodingInformationAndNumberOfLayers      % layers 2, tpmi 1
m.antennaPorts                               % cdmGroups 2, ports [2 3], frontLoad 1
```

* The first output has the numbers, the second the meaning. Values that index a list of your RRC configuration
  (time domain allocation, CSI request, ...) stay numbers, as does the MCS index, whose table is in TS 38.214.
* The text `'reserved'` marks a value that the tables reserve.
* In 0_3 and 1_3 each scheduled cell has its own entries `name_1`, `name_2`, ... `info.cells` lists these cells.
* The fourth argument holds what the DCI does not contain: RNTI, which time domain entries schedule several PUSCH,
  configurations of the other bandwidth parts, number of SCells and more. See `help dciDecode38212`.

Another bandwidth part: the DCI has the size for the active one, and is read for the indicated one.

```matlab
small = c;  small.nRB = 24;                  % active: 9 bits for the frequency assignment, indicated: 13
bits = packFields38212(dciFormat0_1(small), struct('bandwidthPartIndicator',1, 'frequencyDomainResourceAssignment',221));
[v, m, info] = dciDecode38212('0_1', small, bits, struct('bwpCfg',{{[], c}}));
m.frequencyDomainResourceAssignment          % start 9, length 3 in the 106 blocks of the new part
```

## How unclear places are read

The clause is not fully clear, or silent, in these places:

* SRI with the SRS resource set indicator present: N_SRS belongs to the set that the DCI indicates. The width must not
  depend on that, so the larger set counts.
* PTRS-DMRS association: the clause lists widths for each value of the SRS resource set indicator. Where they differ
  the larger one is used. The layer conditions look only at `maxRank` and `maxMIMO_Layers`, as in the clause.
* "SRS resource indicator is present" (open-loop power control): it has at least one bit.
* 1_1, enhanced dynamic codebook, one serving cell, joint feedback, no `nfi-TotalDAI-Included`: no entry applies, so
  the downlink assignment index has 0 bits ("0 bits otherwise").
* 1_3 PRB bundling: the field has 1 bit if at least one cell uses dynamic bundling.
* 0_3 and 1_3: without a configured type the fields default to type 1a.
* 0_3 and 1_3, bandwidth part indicator: cells without a bandwidth part of that number keep their own. The caller expresses
  this in the configuration for the indicated part.
* 1_3 with a dormancy bitmap: the cells that have an allocation are still decoded as scheduled.

## Tables

`tools/extract_dci_tables.py` reads them from the Word file of the specification (not part of this repository, download it
from 3GPP):

```bash
python3 tools/extract_dci_tables.py specs/38212-k00/38212-k00.docx data
```

| File | Content |
|---|---|
| `data/dci_precoding.csv` | 35 tables, 7.3.1.1.2-2 to -5V: number of layers and TPMI for each value |
| `data/dci_antenna_ports.csv` | 86 tables, 7.3.1.1.2-6 to -23D and -38 to -69, 7.3.1.2.2-1 to -4A and -7 to -10A: CDM groups, front-load symbols, n_SCID and ports for each value |
| `data/dci_sri.csv` | 18 tables, 7.3.1.1.2-28 to -32B: number of layers and SRS resources for each value |
| `data/dci_meanings.csv` | The other 45 tables: text for each value, read with `dciMeaning38212` |

The script stops unless the values of each table cover 0 to 2^w-1 without a gap. For the SRI tables it builds all
combinations by rule and compares each of the 958 printed values with them.

The contents were read twice in independent ways: from the PDF of V19.2.0 and from the Word file of V20.0.0. All entries of
the first three files are the same. In the fourth, six texts differ, because V20.0.0 renamed `addl-RACH-Config-Adaptation` to
`rach-Config-Adapt`.

Eight printed value ranges contradict the rows around them, in V19.2.0 and in V20.0.0. The script corrects them in its
`ERRATA` list:

| Table | Printed | Used | Reason |
|---|---|---|---|
| 7.3.1.1.2-5I, column 1 | 698-1023 reserved | 668-1023 | The row before is 667 |
| 7.3.1.1.2-5J, column 2 | 303-511 | 304-511 | 303 has an entry |
| 7.3.1.1.2-5L, column 2 | 119-127 | 120-127 | 119 has an entry |
| 7.3.1.1.2-5L, column 4 | 704-1024 | 704-1023 | 10 bits |
| 7.3.1.1.2-5S, column 2 | 944-1023 | 947-1023 | 944 to 946 have entries |
| 7.3.1.1.2-18A | 3-15 | 5-15 | 3 and 4 have entries |
| 7.3.1.1.2-23A | 12-31 | 2-31 | The row before is 1 |
| 7.3.1.1.2-30B, N_SRS = 7 | 63-127 | 63 | 63 combinations need 6 bits |

Two more cells (5M value 165, 5P column 3 value 426) are printed without "TPMI=".

## Tests

```bash
matlab -batch "runtests({'test/tDciScheduling.m','test/tDciDecode.m'})"
```

`tDciScheduling` (19 tests) checks the transmitter side:

* field lists and widths worked out by hand from the clause: for each format a basic one and one with most optional fields,
  plus boundary values and a pack/unpack round trip with random values,
* every precoding and antenna port width against the size of the extracted table that the clause names, with no table
  left out,
* formats 0_1 and 1_1 through `nrDCIEncode` and `nrDCIDecode` of 5G Toolbox.

`tDciDecode` (16 tests) checks the receiver side and the rules around the formats:

* every RIV for seven sizes against the formula of TS 38.214, and hand-made cases for each kind of frequency assignment,
* the choice of the uplink antenna port table for every DMRS configuration and rank: the row found has as many ports as
  the rank,
* hand-made cases for two SRS resource sets, several PUSCH, CG-DFI, disabled transport block, dormancy bitmap, cells that
  are not scheduled, and the change of the bandwidth part,
* 200 random bit patterns for each format: decoding ends without an error and packing the values gives the same bits.

5G Toolbox was not used to check field widths and meanings, so there the hand calculation is the only reference. No
comparison with a real network or test equipment was made.

## Limitations

* The decoder does not check whether an RRC configuration is allowed, and it does not choose the RNTI or search space.
* MCS index, time domain allocation, TPC steps, beta offsets and similar values belong to TS 38.213 and TS 38.214 or to RRC
  lists. The decoder returns their index.
