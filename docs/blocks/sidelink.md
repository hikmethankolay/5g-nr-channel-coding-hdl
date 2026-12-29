# Sidelink: SCI formats, coding and multiplexing

TS 38.212 V20.0.0 clause 8. Sidelink is direct communication between two devices, without the base station.

* **PSCCH** carries the *first-stage* SCI (sidelink control information): where the data is and how it is coded.
* **PSSCH** carries the *second-stage* SCI (HARQ process, source, destination) together with the data (SL-SCH).
* **PSBCH** carries the sidelink broadcast channel (SL-BCH).

Almost all of the coding reuses blocks of other channels. New here are the message formats, and the
multiplexer and demultiplexer that combine the second-stage SCI with the data and separate them again.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/sidelink-dark.svg">
  <img alt="Stage 1 of the control information has its own channel. Stage 2 travels together with the data." src="../images/sidelink-light.svg">
</picture>

The lengths of the second stage can also be computed in hardware, with [`sci2_setup_hdl`](sci2_setup.md).

## Coverage

| Clause | Content | Function or core | Status |
|---|---|---|---|
| 8.1 | Sidelink broadcast channel | existing cores, settings below | covered |
| 8.2 | Sidelink shared channel | existing cores, settings below | covered |
| 8.2.1 | Data and control multiplexing | `slschMultiplex38212`, `slsch_mux_hdl` | covered |
| 8.2.1 | Receive side: demultiplexing | `slschDemultiplex38212`, `slsch_demux_hdl` | covered, not defined by the specification |
| 8.3.1, 8.4.1 | Tables with the meaning of field values | `sciInterpret38212` | covered |
| 8.3.1.1 | SCI format 1-A | `sciFormat1A` | covered |
| 8.3.1.2 | SCI format 1-B | `sciFormat1B` | covered |
| 8.3.2 to 8.3.4 | First-stage CRC, coding, rate matching | `sciEncode38212(a, E, 1)`, existing cores | covered |
| 8.4.1.1 | SCI format 2-A | `sciFormat2A` | covered |
| 8.4.1.2 | SCI format 2-B | `sciFormat2B` | covered |
| 8.4.1.3 | SCI format 2-C | `sciFormat2C` | covered |
| 8.4.1.4 | SCI format 2-D | `sciFormat2D` | covered |
| 8.4.2 to 8.4.4 | Second-stage CRC, coding, rate matching | `sciEncode38212(a, E, 2)`, `sci2CodedSymbols38212`, existing cores | covered |
| 8.4.5 | Multiplexing to PSSCH, refers to 8.2.1 | same as 8.2.1 | covered |
| TS 38.211 8.3.1.1 | PSSCH scrambling | `sciNid38211`, `psschScramblingSequence38211` | model only |
| TS 38.211 8.3.1.5, 8.4.1.1.2, 8.4.1.2.2 | Which resource elements the second-stage SCI can use | `psschResourceMap38211` | model only |
| TS 38.214 6.2.3.1, 8.2.3 | PT-RS density | `ptrsDensity38214` | model only |
| 8.4.5 | Multiplexing onto PSSCH | same as 8.2.1 | covered |

`sciInterpret38212(format, values, cfg)` translates received values with the tables of the clause: priority,
second-stage format, beta offset index, antenna ports, cast types, CAPC, the two IDs in the COT sharing additional
ID, and the embedded format. Values that a table reserves for the given configuration are returned as `"reserved"`.
Fields whose meaning is in another specification, such as the resource assignments, are not translated.

## SCI formats

Each function takes a configuration struct and returns `fields`, a list of names and widths in the order
of the clause. `packFields38212` turns field values into bits and `unpackFields38212` does the reverse.
In hardware, `field_packer_hdl` serializes the same list.

Configuration names are the RRC parameter names of TS 38.331 with `-` written as `_`, for example
`sl_NumSubchannel`. **A missing field means "not configured".** The header of each function lists its
parameters. Where the clause counts the entries of a list, pass the list itself; only its length is used.

These inputs are not RRC names:

| Input | Used by | Meaning |
|---|---|---|
| `nRBset` | 1-A, 2-C | Number of RB sets in the resource pool, needed for `"interlaceRB"` |
| `mu` | 2-A, 2-C | Subcarrier spacing configuration of TS 38.211 table 4.2-1 |
| `cotSharingFlag` | 2-A, 2-D | Value of the COT sharing flag sent in SCI format 1-A |
| `providingRequestingIndicator` | 2-C | Value of that field, because it decides which fields follow |
| `embeddedSciFormat` | 2-D | Value of that field, for the same reason |

Three points where the returned list differs in form, but not in bits, from the clause:

* 2-C, *Resource combinations*: one field of 2 x (...) bits in the clause, returned as an MSB half and an LSB
  half. It can have 64 bits, and MATLAB doubles hold only 53.
* 2-C, *Padding bits*: returned as `padding1` (up to 32 bits) and `padding2`, the 32-bit limit of `field_packer_hdl`.
* 2-D, *Embedded SCI format payload*: returned as the fields of format 2-A or 2-B, followed by `padding`.

Example sizes, worked out by hand from the clause and checked by the tests:

| Format | Configuration | Bits |
|---|---|---|
| 1-A | 10 sub-channels, 2 reservations, 1 DMRS pattern, 2 reserved bits | 26 |
| 1-A | 10 sub-channels, 3 reservations, 4 periods, 3 DMRS patterns, 2 extra MCS tables, PSFCH period 4, 4 reserved bits, conflict indication on | 42 |
| 1-B | 12-bit source ID, 2 reservations, 5 SL PRS resources, 2 reserved bits | 51 |
| 2-A | no COT sharing / COT sharing with mu = 1 | 35 / 68 |
| 2-B | always | 48 |
| 2-C | 10 sub-channels, mu = 0 | 101 |
| 2-C | 27 sub-channels, 5 RB sets, 16 periods, mu = 3 | 140 |
| 2-D | 12 SL PRS IDs, no SL PRS request | 54 |

## Settings of the existing cores

### SCI (8.3.2 to 8.3.4 and 8.4.2 to 8.4.4)

The coding is that of DCI without RNTI scrambling. K = payload + 24, at most 164.

| Core | First stage | Second stage |
|---|---|---|
| `crc_hdl` | `poly` = 6 | `poly` = 6 |
| `polar_encoder_hdl` | `nmax10` = 0 | `nmax10` = 0 |
| `polar_ratematch_hdl`, `polar_raterecover_hdl` | `nmax10` = 0, `ibil` = 0 | `nmax10` = 0, **`ibil` = 1** |
| `polar_decoder_hdl` | `crc_sel` = 3, `rnti` = 0 | `crc_sel` = 3, `rnti` = 0 |

### SL-BCH (8.1)

As BCH, but without payload interleaving and scrambling, so `pbch_payload_hdl` is not used.
`crc_hdl` has `poly` = 2, `polar_decoder_hdl` has `crc_sel` = 2, and the polar cores have `nmax10` = 0 and `ibil` = 0.
E = 1386 when `cyclicPrefix` is configured, otherwise 1782.

### SL-SCH (8.2)

As UL-SCH: transport block CRC, `selectBaseGraph38212`, `cb_segment_hdl`, `ldpc_encoder_hdl` and
`ldpc_ratematch_hdl`. Two differences: rate matching never limits the buffer (I_LBRM = 0, so `Nref` = `Inf` in
the models), and `slsch_mux_hdl` takes the place of `ulsch_mux_hdl`.

## Number of second-stage SCI symbols (8.4.4)

`[Q, G] = sci2CodedSymbols38212(p)` computes

```
Q' = min( ceil((O + 24) * beta / (Qm * R)),  ceil(alpha * sum of M_sc(l)) ) + gamma,    G = Q' * Qm
```

G is the E of the rate matching. The symbol count is reduced for PSFCH and SL PRS inside the function, as the
clause describes. An error is raised for G > 4096. `betaOffset` is a result of `sciInterpret38212`
(TS 38.213 table 9.3-2). `R1024` is the code rate of the MCS table (TS 38.214) times 1024 and is an input.

`gamma` fills the last resource block that the SCI touches. For this, `psschResourceMap38211` finds the free
resource elements of every block:

1. The SCI starts in the first PSSCH symbol that carries DM-RS and goes over the resource blocks first, then the symbols.
2. In a DM-RS symbol, every second subcarrier is DM-RS, so a block has 6 free elements instead of 12.
3. PSCCH and its DM-RS take whole blocks, also in a DM-RS symbol.
4. PT-RS, if used, takes one element per layer in every K-th block and every L-th symbol. PSCCH and DM-RS go first.

| Field of `p` | Meaning |
|---|---|
| `nPrb` | Resource blocks of PSSCH |
| `nDmrs` | DM-RS symbols, 2 to 4, from the `dmrsPattern` field and `sl-PSSCH-DMRS-TimePatternList` |
| `sl_TimeResourcePSCCH`, `sl_FreqResourcePSCCH` | PSCCH symbols (2 or 3) and resource blocks |
| `pscchPrb` | Optional: 0-based positions of the PSCCH blocks inside PSSCH. Default: the lowest ones. Needed for `"interlaceRB"` with more than one sub-channel |
| `lD` | PSSCH symbols of this slot, including the duplicated first one, 6 to 13. Default `nSh + 1` minus the PSFCH symbols. **Set it when the slot differs from what the SCI indicates**, for example PSFCH overhead is indicated but this slot has no PSFCH, or when the transmission starts at the second starting symbol |
| `ptrs` | Optional, frequency range 2 only: struct with `L`, `K`, `nId`, `nLayers`, `resourceElementOffset` (0 to 3) |

`[L, K] = ptrsDensity38214(iMcs, nPrb, table2, timeDensity, frequencyDensity)` gives the PT-RS density from the
configured thresholds. Empty results mean that no PT-RS is sent; leave `ptrs` out then.

## Multiplexer core `slsch_mux_hdl`

The second-stage SCI bits come first, then the data. With two layers, the SCI is sent on both layers: the
multiplexer writes each group of Qm SCI bits, followed by Qm placeholders `x`. The modulator (TS 38.211)
replaces the placeholders by a copy of the first layer.

| Name | Width | Direction | Meaning |
|---|---|---|---|
| `start` | 1 | in | With `idle` = 1, samples the four ports below |
| `two_layers` | 1 | in | 0: one layer, 1: two layers |
| `qm_sci2` | 8 | in | Modulation order of the second-stage SCI |
| `g_sci2` | 16 | in | Number of coded SCI bits, a multiple of `qm_sci2`, 0 allowed |
| `g_slsch` | 21 | in | Number of coded SL-SCH bits, at least 1 |
| `sci2_bit`, `sci2_valid` | 1 | in | Coded SCI bits, taken when `sci2_ready` = 1 |
| `slsch_bit`, `slsch_valid` | 1 | in | Coded data bits, taken when `slsch_ready` = 1 |
| `idle` | 1 | out | Ready for `start` |
| `sci2_ready`, `slsch_ready` | 1 | out | Which input is being read |
| `out_sym` | 2 | out | 0 or 1: bit, 2: placeholder `x` |
| `out_valid`, `out_last` | 1 | out | Output valid, last value of the codeword |

**Timing.** Counting the `start` cycle as 1 and without input gaps, the first output is in cycle 3 and the last in cycle
2 + G, where G includes the placeholders. Measured: 20 SCI bits and 100 data bits take 122 cycles with
one layer and 142 with two.

**Size.** See [FPGA results](../fpga.md).

## Demultiplexer core `slsch_demux_hdl`

Splits the received soft values into the SCI and the data. The outputs can drive the inputs of
`polar_raterecover_hdl` and `ldpc_raterecover_hdl` directly, if those cores are already waiting for input.

With two layers, every SCI value arrives twice. The core adds both copies and clips the sum to 6 bits, so the
second layer improves the SCI reception.

**What the descrambler must do.** On the second layer, use the scrambling bits of the first layer for the SCI
positions, because the transmitter repeats bits that are already scrambled (TS 38.211 clause 8.3.1.1). The
placeholders do not consume scrambling bits, and the sequence starts again at the first data bit.
`psschScramblingSequence38211` returns the scrambling bit of every position with these rules applied:

```matlab
s = psschScramblingSequence38211(nId, gSci2, gSlsch, nLayers);   % nId = sciNid38211(first-stage SCI bits)
x(h) = x(h-2);   tx = mod(x + s, 2);                             % h: positions of the placeholders
y = llr .* (1 - 2*s);                                            % receiver, input of the demultiplexer
```

| Name | Width | Direction | Meaning |
|---|---|---|---|
| `start` | 1 | in | With `idle` = 1, samples the four ports below |
| `two_layers`, `qm_sci2`, `g_sci2`, `g_slsch` | 1, 8, 16, 21 | in | Same values as for `slsch_mux_hdl`, `qm_sci2` at most 8 |
| `in_llr` | 6, signed | in | Soft value, positive means bit 0 |
| `in_valid` | 1 | in | Input valid, taken when `in_ready` = 1 |
| `idle`, `in_ready` | 1 | out | Ready for `start`, ready for input |
| `out_llr` | 6, signed | out | Soft value of the SCI or of the data |
| `sci2_valid`, `sci2_last` | 1 | out | `out_llr` belongs to the SCI, last value of the SCI |
| `slsch_valid`, `slsch_last` | 1 | out | `out_llr` belongs to the data, last value of the data |

**Timing.** One value per cycle. The last output is in cycle 2 + G, counting the `start` cycle as 1. Measured: 122 cycles for
20 SCI and 100 data values with one layer, 142 with two.

**Size.** See [FPGA results](../fpga.md).

## Examples

SCI format 1-A from fields to coded bits and back:

```matlab
addpath src
cfg = struct('sl_NumSubchannel',10, 'sl_MaxNumPerReserve',3, ...
    'sl_PSSCH_DMRS_TimePatternList',2:4, 'sl_NumReservedBits',2);
fields = sciFormat1A(cfg);
a = packFields38212(fields, struct('priority',2, 'modulationAndCodingScheme',9));
g = sciEncode38212(a, 216, 1);                         % 1: first stage, on PSCCH

y = 8*(1 - 2*g) + 4*randn(216, 1);                     % receiver
K = numel(a) + 24;
N = polarConstruct38212(K, 216, 9);
d = rateRecoverPolar38212(max(min(round(y), 31), -31), K, N, false);
[c, ok] = polarDecode38212(d, K, 216, 3, 0);           % 3: DCI style CRC, RNTI 0
v = unpackFields38212(fields, c(1:end-24));
fprintf('%d bits, crc_ok %d, priority %d, MCS %d\n', numel(a), ok, v.priority, v.modulationAndCodingScheme);
```

Output:

```
35 bits, crc_ok 1, priority 2, MCS 9
```

The multiplexer core with two layers. Build it once with
`buildCore('slsch_mux_hdl', {false,false,uint8(0),uint16(0),fi(0,0,21,0),false,false,false,false})`.

```matlab
addpath src build
s = [1;0;0;1];  u = [1;1;0];                           % coded SCI bits, coded SL-SCH bits
clear slsch_mux_hdl_mex
cfg = {true, uint8(2), uint16(4), fi(3,0,21,0)};       % two layers, QPSK
is = 1;  iu = 1;  last = false;  start = true;  g = [];
while ~last
    vs = is <= 4;  vu = iu <= 3;
    [~, rs, ru, o, v, last] = slsch_mux_hdl_mex(start, cfg{:}, s(min(is,4)) == 1, vs, u(min(iu,3)) == 1, vu);
    start = false;  is = is + (vs && rs);  iu = iu + (vu && ru);
    if v, g(end+1) = double(o); end %#ok<SAGROW>
end
disp(g)                                                % 2 is the placeholder
```

Output:

```
     1     0     2     2     0     1     2     2     1     1     0
```

## Verification

`runtests({'tModelsSidelink', 'tSidelinkWakeupHdl', 'tSidelinkChain'})`

| Test | What is compared | Result |
|---|---|---|
| `testFormat1A`, `1B`, `2A2B2D`, `2C` | Field widths against hand-worked lists, including the smallest and largest sub-channel counts; pack and unpack with random values. Field names and order are checked for 1-A, 1-B and 2-A | pass |
| `testSciCoding` | Stage 1 against `nrDCIEncode` with RNTI 0, stage 2 against `nrPolarEncode` and `nrRateMatchPolar`; payloads of 12 to 140 bits, E up to 4096; decoded again with noise | pass |
| `testFieldsToCodedBitsAndBack` | All six formats: fields, bits, coding, decoding, fields | pass |
| `testCodedSymbols` | Hand-worked values for both branches of the minimum, PSFCH, SL PRS, alpha, gamma, and the 4096 limit | pass |
| `testResourceMap` | Free elements against a hand-worked example with DM-RS, PSCCH and PT-RS | pass |
| `testResourceMapAgainstToolbox` | DM-RS and PT-RS positions against `nrPDSCHDMRSIndices` and `nrPDSCHPTRSIndices` with the same DM-RS symbols, RB counts from 5 to 60 | pass |
| `testPtrsDensity` | Every row of both density tables, missing and equal thresholds | pass |
| `testScrambling` | Scrambling sequence against the literal loop of the clause, one and two layers | pass |
| `testBroadcast` | SL-BCH chain against 5G Toolbox for both values of E, decoded again with noise | pass |
| `testMultiplex` | Model against hand-worked bits and the loops of clause 8.2.1 | pass |
| `testDemultiplex` | Model against hand-worked values, including clipping | pass |
| `testInterpretation` | Every row of the value tables, with and without the conditions that reserve values | pass |
| `testMultiplexer` | Core against model: 120 blocks with random input gaps, then the Verilog against the core in every cycle | pass, 50489 cycles |
| `testDemultiplexer` | Core against model: 120 blocks of random full-range values with input gaps, then the Verilog against the core in every cycle | pass, 59626 cycles |

`tSidelinkChain` connects the existing cores with noise in between. Every transmit result is also
compared with the models.

| Test | Chain | Result |
|---|---|---|
| `testFirstStageSci` | Formats 1-A and 1-B, E = 216 and 720: field packer, CRC, polar encoder, rate matching, noise, rate recovery, polar decoder, CRC check, fields | pass, all field values equal |
| `testBroadcast` | SL-BCH for E = 1386 and 1782 | pass |
| `testSharedChannel` | Four transport blocks of 24 to 8456 bits with one and two layers, each with a second-stage SCI (2-A, 2-B, 2-C, 2-D): segmentation, LDPC encoder, rate matching, multiplexer, scrambling (model), noise, descrambling (model), demultiplexer, rate recovery, LDPC decoder, desegmentation | pass, SCI values and data equal, all CRCs good |
| `testBadChannelIsDetected` | SCI format 2-B in heavy noise | pass, CRC reports the error |

5G Toolbox (R2026b) has no SCI functions, so the format tests rely on a reading of the clause and not on an
independent implementation.

## Limitations

* The cores handle one bit or soft value per cycle and one block at a time.
* Scrambling and the replacement of the placeholders belong to TS 38.211. They exist as MATLAB models only, not
  as cores. Modulation and the mapping itself are not part of this project.
* The DM-RS positions of table 8.4.1.1.2-1 were typed from the specification. The toolbox comparison takes them as
  an input and does not check them.
