# DCI formats and size alignment

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clauses 7.3.1, 7.3.1.0, 7.3.1.0.1, 7.3.1.1.1, 7.3.1.2.1, 7.3.1.3, 7.3.1.4, 7.3.1.5 |
| Models | `src/dciFormat0_0.m`, `1_0`, `2_0` to `2_9`, `3_0` to `3_2`, `4_0` to `4_2`, `src/dciSizeAlign38212.m`, `src/dciPad38212.m` |
| Helpers | `src/dciFallback38212.m` (formats 0_0 and 1_0 for all bandwidth part sizes), `src/dciMeaning38212.m` (meaning of values), `src/dciConfig38212.m` (default values), `src/dciBlocks38212.m` (group formats) |
| Hardware | `hdl/field_packer_hdl.m` turns any field list into bits, no core per format |
| Test | `test/tDciFormats.m` |

## What it does

Downlink control information (DCI) is a short message on the PDCCH, for example "receive 48 resource
blocks in this slot with this modulation". Every DCI format is a list of fields. The width of many fields
depends on how the cell and the phone are configured.

Each format function takes a configuration struct and returns the **field list**, an n-by-2 cell array
`{name, width}` in the order of the clause. An absent field has width 0. Values are added later:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/dci-formats-dark.svg">
  <img alt="A format function gives the field list. After size alignment, software or the field packer core turns it into bits." src="../images/dci-formats-light.svg">
</picture>

* The functions compute widths, not values. Set `identifierForDciFormats` to 0 for format 0_0 and 1 for
  format 1_0. For a PDCCH order set `frequencyDomainResourceAssignment` to all ones.
* Configuration fields are named after the RRC parameters, with `_` for `-`. A missing one means "not
  configured". A required one that is missing, or a misspelled name, gives the error `dci:config`.
* `help dciFormat1_0` lists the configuration of format 1_0. The same works for the other formats.

## Coverage

| Clause | Function | Covered | Input taken from elsewhere |
|---|---|---|---|
| 7.3.1.1.1 | `dciFormat0_0` | C-RNTI (CS-, MCS-C-RNTI) and TC-RNTI, interlaces, shared spectrum, FR2-2, UL/SUL indicator, second hop offset (`dciHoppingOffset38212`) | |
| 7.3.1.2.1 | `dciFormat1_0` | C-/CS-/MCS-C-, P-, SI-, RA-, MsgB-, TC-RNTI and PDCCH order, all optional fields | |
| 7.3.1.3.1 | `dciFormat2_0` | all four indicator types, widths and positions by TS 38.213 clause 11.1.1 | |
| 7.3.1.3.2 | `dciFormat2_1` | all, with positions | |
| 7.3.1.3.3 | `dciFormat2_2` | both RNTIs | |
| 7.3.1.3.4 | `dciFormat2_3` | typeA and typeB, SRS request by `fieldTypeFormat2-3` (TS 38.213 clause 11.4) | |
| 7.3.1.3.5 | `dciFormat2_4` | all, with positions | |
| 7.3.1.3.6 | `dciFormat2_5` | all, widths and positions by TS 38.213 clause 14 | |
| 7.3.1.3.7 | `dciFormat2_6` | all | |
| 7.3.1.3.8 | `dciFormat2_7` | all | |
| 7.3.1.3.9 | `dciFormat2_8` | all | |
| 7.3.1.3.10 | `dciFormat2_9` | both RNTIs | |
| 7.3.1.4.1 | `dciFormat3_0` | all, with SCI 1-A widths of clause 8.3.1.1 | |
| 7.3.1.4.2 | `dciFormat3_1` | all | two widths from TS 36.212 clause 5.3.3.1.9A |
| 7.3.1.4.3 | `dciFormat3_2` | all, with SCI 1-B widths of clause 8.3.1.2 | |
| 7.3.1.5.1, .2 | `dciFormat4_0`, `dciFormat4_1` | all | |
| 7.3.1.5.3 | `dciFormat4_2` | all, including two HARQ-ACK codebooks and two DM-RS mapping types | |
| 7.3.1.0 | `dciSizeAlign38212` | steps 0 to 4D and the list of unexpected configurations | |
| 7.3.1.0.1 | `dciSizeAlign38212` | all, with the mutual padding of 3_0, 3_1, 3_2 | |
| 7.3.1 | `dciPad38212` | padding to at least 12 bits | |

Not covered, or left to the caller:

* The meaning of values whose tables are in other documents, for example the MCS tables of TS 38.214. The
  tables of clause 7.3.1 are in `dciMeaning38212`, see below.
* For a punctured CORESET 0 the caller passes the punctured size.
* Positions in the group formats are counted from 0: `positionInDCI` for 2_0, 2_1, 2_4 and 2_5, `blockStart` for 2_3,
  2_6 and 2_9. Check in TS 38.331 whether the RRC parameter counts from 0 or 1.

Rules from other documents that have a function, checked against V20.0.0 of these documents:

| Function | Rule |
|---|---|
| `dciRbgCount38214(nRB, startRB, config)` | number of resource block groups for type 0 allocation, TS 38.214 clauses 5.1.2.2.1 and 6.1.2.2.1. Gives `nRBG` |
| `dciHoppingOffset38212(nRB, fdra, width, offsetLists)` | offset of the second hop from the MSBs of the frequency assignment of format 0_0, with Table 8.3-1 of TS 38.213 when no list is configured |
| `dciPlace38212(fields, start)` | puts fields at configured positions |

In format 0_0 the 5 MCS bits can also carry a repetition count for the PUSCH (TS 38.214 clause 6.1.2.1). The width does not
change, and splitting the value is left to the caller. The configuration fields use the V20.0.0 parameter names; earlier
versions of the standard used other names for some of them.

## Choosing the bandwidth part sizes

The width of the frequency assignment depends on a number of resource blocks, and clause 7.3.1.0 says which one
applies: the initial bandwidth part or CORESET 0 for the common search space, the active bandwidth part for a
UE-specific one. `dciFallback38212(bwp, ul, dl)` applies these rules and returns the fallback formats with the
names that `dciSizeAlign38212` expects. Remove the ones that are not monitored:

```matlab
addpath src
bwp = struct('initialUL',51, 'activeUL',273, 'initialDL',24, 'activeDL',106, 'coreset0',48);
d = dciFallback38212(bwp);
disp(structfun(@(f) sum([f{:,2}]), d).')             % css1_0 css0_0 uss1_0 uss0_0 ini1_0 ini0_0
d = dciSizeAlign38212(d);
disp(structfun(@(f) sum([f{:,2}]), d).')             % the ini versions are gone, they were not needed
m = dciMeaning38212('1.1.1-4', 1)                    % ChannelAccess-CPext = 1 in format 0_0
```

```text
    39    31    41    36    39    31
    39    39    41    41
m =
    'Type2A-ULChannelAccess defined in clause 4.2.1.2.1 in TS 37.213 [14] | 3'
```

## Meaning of field values

`dciMeaning38212(table, value)` returns the text of a table of clause 7.3.1, as in the last line of the example. The text comes from
`data/dci_meanings.csv`, which a script reads from the specification. A value outside the table gives `reserved`.

## Formats 0_1, 0_2, 0_3, 1_1, 1_2, 1_3

The large scheduling formats are described in [dci_formats_scheduling.md](dci_formats_scheduling.md).

## Size alignment

A phone does not know which DCI is on the PDCCH. It tries to decode every size it is configured for, so
the standard limits the number of different sizes per cell: 4 in total, 3 with C-RNTI. Clause 7.3.1.0
makes sizes equal by adding zeros, and in some cases by cutting bits from format 0_0.

`[d, info] = dciSizeAlign38212(d, otherSizes)` takes a struct with one field list per monitored format:

| Name in `d` | Format |
|---|---|
| `css0_0`, `css1_0` | fallback formats in the common search space |
| `uss0_0`, `uss1_0` | fallback formats in a UE-specific search space, active bandwidth parts |
| `ini0_0`, `ini1_0` | the same, built for the initial UL bandwidth part and CORESET 0. Used by step 4A |
| `f0_1`, `f1_1`, `f0_2`, `f1_2` | scheduling formats |
| `f0_3`, `f1_3` | multi-cell formats, only on the cell that counts their size |
| `f3_0`, `f3_1`, `f3_2` | sidelink formats |
| `css0_0_sul`, `uss0_0_sul`, `ini0_0_sul`, `f0_1_sul`, `f0_2_sul` | the same formats for the supplementary uplink |

`otherSizes` is a vector with the sizes of other monitored formats, for example 2_x.

| Step | What happens |
|---|---|
| 0 | common search space: 0_0 is padded or cut to the size of 1_0 |
| 1 | UE-specific: 0_0 and 1_0 are padded to the larger one |
| 2 | 0_1 and 1_1 get one zero if their size equals that of 0_0/1_0 |
| 2A, 2B | 0_2, 1_2, 0_3, 1_3 are added |
| 3 | at most 4 sizes and at most 3 with C-RNTI: finished |
| 4A | the bit of step 2 is removed, the UE-specific fallback formats take their `ini` versions |
| 4B, 4C, 4D | if still too many: 0_2 = 1_2, then 0_1 = 1_1, then 0_3 = 1_3 |

`info.step4` names the last step applied. `info.errors` lists violated conditions that the phone "is not
expected to handle". `info.check` lists format pairs with equal size that are only allowed if their PDCCH
candidates never use the same resources; the function cannot see the candidates.

Cutting narrows the frequency domain assignment. The value given to `packFields38212` must fit the new
width, otherwise it reports an error.

How the clause was read where it leaves room:

* Every format in `d` counts as monitored with C-RNTI.
* In step 2, the fallback formats are taken to be in "another" UE-specific search space than 0_1 and 1_1.
* Step 4A is applied to the supplementary uplink too.
* "Shared spectrum channel access" without a frequency range (LSBs of SFN with RA-RNTI) means frequency range
  1 with shared spectrum, or frequency range 2-2 with `ChannelAccessMode2_r17`.

## Example

Run in the project root:

```matlab
addpath src
d.css1_0 = dciFormat1_0(struct('nRB', 48));                       % CORESET 0 with 48 resource blocks
d.css0_0 = dciFormat0_0(struct('nRB', 51));                       % initial UL bandwidth part
d.uss1_0 = dciFormat1_0(struct('nRB', 106));                      % active bandwidth parts
d.uss0_0 = dciFormat0_0(struct('nRB', 106));
[d, info] = dciSizeAlign38212(d);
disp(structfun(@(f) sum([f{:,2}]), d).')
disp(info.nSizes)
v = struct('identifierForDciFormats',1, 'frequencyDomainResourceAssignment',500, ...
           'modulationAndCodingScheme',9, 'harqProcessNumber',3);
bits = packFields38212(d.css1_0, v);                              % fields not in v are 0
fprintf('%d', bits); fprintf('\n');
```

Output:

```text
    39    39    41    41
     2
100111110100000000100100000110000000000
```

## In hardware

Feed the list row by row to `field_packer_hdl`: value, width, and `last` on the last field. Skip rows with
width 0, or send them (one cycle each), but the last one must have a width above 0. The output can go straight into
`dci_crc_hdl`, see [dci_crc.md](dci_crc.md). The widths change only when the configuration changes, so
software can prepare them.

## Verification

`test/tDciFormats.m`: 16 tests, all pass.

| Check | Reference |
|---|---|
| Widths in order for formats 0_0 (12 configurations), 1_0 (26), 2_x (23), 3_x (7), 4_2 (3) | lists worked out by hand from the clause text |
| Pack and unpack with random values, for each of these | round trip |
| Format 1_0 has the same size for all 7 RNTI cases, equal to 4_0 and 4_1 | consistency of the standard itself |
| Antenna port widths for all 8 tables | number of code points in the tables |
| `dciFallback38212`: sizes with and without CORESET 0, with supplementary uplink | sizes worked out by hand |
| `dciRbgCount38214`, `dciHoppingOffset38212`: all rows of the tables | TS 38.214 Table 5.1.2.2.1-1, TS 38.213 Table 8.3-1 |
| `dciMeaning38212`: number of rows of the 12 tables of formats 0_0 and 1_0, content of 2 rows | clause text |
| Alignment: padding, cutting, indicator position, each of steps 0 to 4D, both limits, sidelink | sizes worked out by hand |

5G Toolbox has no function that builds these field lists, so there is no independent implementation in the
comparison. The functions and the expected lists come from the same reading of the clause, so a
misunderstood sentence would be in both.

## Limitations

* Transmit side field layout only. `unpackFields38212` reads the fields back once the format is known.
* Field widths above 32 bits do not fit `field_packer_hdl`. Padding can be that wide in a sparse format 2_x:
  send it as several rows.
