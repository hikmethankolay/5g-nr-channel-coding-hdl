# Setup core for the second-stage SCI

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clause 8.4.4, resource elements of TS 38.211 clauses 8.3.1.5, 8.4.1.1.2 and 8.4.1.2.2 |
| Models | `src/sci2CodedSymbols38212.m`, `src/psschResourceMap38211.m` |
| HDL design | `hdl/sci2_setup_hdl.m`, uses `hdl/serialDiv.m` |
| Verilog | `rtl/sci2_setup_hdl/` |
| Test | `test/tSci2SetupHdl.m`, driver `test/runSetup.m` |

## What it does

It computes how many coded symbols Q' and bits G^SCI2 the second-stage SCI gets on PSSCH, and how many bits are left for the
SL-SCH. These are the ports of `slsch_mux_hdl` and `slsch_demux_hdl`. [sidelink.md](sidelink.md) explains the formula.

The SCI is always sent with QPSK (TS 38.211 clause 8.3.1.2), so G^SCI2 = 2 Q'.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/sci2-setup-dark.svg">
  <img alt="The smaller of demand and limit is rounded up to a full resource block of the data channel. The data gets the rest." src="../images/sci2-setup-light.svg">
</picture>

## Input ports

`start` with `idle` = 1 samples all of them.

| Name | Width | Meaning |
|---|---|---|
| `o_sci2` | 8 | Payload bits without CRC, at least 1 |
| `beta8` | 8 | beta_offset x 8. All values of TS 38.213 table 9.3-2 are multiples of 1/8, for example 2.25 becomes 18 |
| `r2048` | 16 | Code rate x 2048, 1 to 2048. This is **twice** the value in the MCS tables |
| `alpha100` | 8 | `sl-Scaling` x 100: 50, 65, 80, 100. The core takes 1 to 100 |
| `n_prb` | 16 | Resource blocks of PSSCH, 1 to 275 |
| `n_sh` | 8 | `sl-LengthSymbols` - 2, or `sl-NumRefSymbolLength` - 2: 5 to 12 |
| `psfch_period`, `psfch_ind` | 8, 1 | `sl-PSFCH-Period` (0, 1, 2, 4) and the field "PSFCH overhead indication" |
| `n_prs` | 8 | `numSym-SL-PRS-2ndStageSCI` for SCI format 2-D, otherwise 0 |
| `ld` | 8 | PSSCH symbols of this slot including the duplicated first one, 6 to 13. 0 = `n_sh` + 1 minus the PSFCH symbols. Set it when the slot differs from that |
| `n_dmrs` | 8 | PSSCH DM-RS symbols, 2 to 4 |
| `t_pscch` | 8 | PSCCH symbols, 2 or 3 |
| `n_pscch`, `pscch_first` | 16, 16 | Resource blocks of PSCCH (`sl-FreqResourcePSCCH`), and the position of the lowest one inside PSSCH, normally 0 |
| `ptrs_l`, `ptrs_k` | 8, 8 | One PT-RS every `ptrs_l` symbols (1, 2, 4) and `ptrs_k` blocks (2, 4). `ptrs_l` = 0: no PT-RS |
| `n_id` | 16 | N_ID of the first-stage SCI (`sciNid38211`), used only with PT-RS |
| `two_layers` | 1 | 0: one layer, 1: two layers. Also the number of PT-RS ports |
| `qm` | 8 | Bits per symbol of the SL-SCH: 2, 4, 6, 8 |
| `g_pssch` | 21 | Layers x `qm` x resource elements, where the elements are all those of PSSCH that carry second-stage SCI or SL-SCH |

`g_pssch` counts the elements of the SCI as if they carried data. The real codeword is shorter when `qm` is above 2.

## Output ports

| Name | Width | Meaning |
|---|---|---|
| `idle` | 1 | Ready for `start` |
| `done` | 1 | One cycle: the results are ready. They stay until the next `start` |
| `err` | 1 | Valid with `done`: not possible or not supported, ignore the results |
| `q_sci2` | 16 | Q'_SCI2 |
| `g_sci2` | 16 | G^SCI2, port `g_sci2` of the multiplexer and `e` of the polar rate matching |
| `g_slsch` | 21 | G^SL-SCH = `g_pssch` - layers x `qm` x Q', port `g_slsch` of the multiplexer and `g` of [`sch_setup_hdl`](sch_setup.md) |

The multiplexer also needs `two_layers`, the same value as here, and `qm_sci2` = 2. `clk`, `reset`, `clk_enable` and `ce_out` are
as in the other cores.

`err` is 1 in these cases:

* A port is outside the range given above, or the PSCCH blocks do not fit into PSSCH.
* The number of DM-RS symbols is not defined for this length.
* G^SCI2 is above 4096, or PSSCH has too few free elements.
* No symbol or resource element counts for the limit with alpha.
* `g_pssch` is not a multiple of layers x `qm`, or nothing is left for the SL-SCH.

## Timing

`done` came 97 to 441 cycles after `start` in 5000 random configurations, 171 in the median. The search for the last resource block takes one
cycle for each block it visits, so the time grows with Q'. PT-RS adds one division, about 26 cycles.

## How it works

One serial divider and one multiplier compute both arguments of the minimum with integers, so both roundings are exact. Then the
core walks over the resource blocks from the first symbol that carries DM-RS, blocks first, then symbols. It adds the free
elements of each block (12, 6 with DM-RS, 0 with PSCCH, 11 or 10 with PT-RS) until the sum reaches the minimum. The sum is Q',
gamma is already in it.

## Example

Run in the project root. 20 blocks and 13 symbols have 2280 free elements, sent with 16QAM on two layers:

```matlab
addpath src build test
cfg = {uint8(35), uint8(18), uint16(800), uint8(100), uint16(20), uint8(12), uint8(0), false, uint8(0), uint8(0), uint8(2), ...
    uint8(3), uint16(10), uint16(0), uint8(0), uint8(0), uint16(0), true, uint8(4), fi(2*4*2280,0,21,0)};
clear sci2_setup_hdl_mex
[res, ~, cyc] = runSetup(@sci2_setup_hdl_mex, cfg, 6, []);
fprintf('done after %d cycles, err %d, Q'' %d, G_SCI2 %d, G_SL-SCH %d\n', cyc, res(3:6));
p = struct('oSci2',35, 'betaOffset',18/8, 'Qm',2, 'R1024',400, 'sl_Scaling',1, 'nPrb',20, 'nSh',12, ...
    'nDmrs',2, 'sl_TimeResourcePSCCH',3, 'sl_FreqResourcePSCCH',10);
[Q, G] = sci2CodedSymbols38212(p);  fprintf('model: %d %d\n', Q, G);
```

Output:

```text
done after 122 cycles, err 0, Q' 180, G_SCI2 360, G_SL-SCH 16800
model: 180 360
```

Rebuild the MEX file and the Verilog with

```text
matlab -batch "addpath tools; b=false; u8=uint8(0); u16=uint16(0); buildCore('sci2_setup_hdl',[{b,u8,u8,u16,u8,u16,u8,u8,b},repmat({u8},1,4),{u16,u16,u8,u8,u16,b,u8,fi(0,0,21,0)}])"
```

## Verification

| Check | Reference | Result |
|---|---|---|
| 1536 configurations: every PSSCH length, 2 to 4 DM-RS symbols, 2 and 3 PSCCH symbols, every PT-RS density, short and long SCI | models | pass, 549 valid, `err` correct for the others |
| 5000 random configurations, back to back | models | pass, 3185 valid, `err` correct for the others |
| 28 configurations that must be rejected | rules above | pass |
| Verilog (Verilator), 300 random configurations | MATLAB trace, all outputs in every cycle | pass, 38339 cycles |
| Routed netlist (`tools/gateCheck.sh`) | same trace | pass, 38339 cycles |
| Outputs drive `slsch_mux_hdl` and `slsch_demux_hdl` (MEX), one and two layers, with PT-RS | `slschMultiplex38212`, transmitted bits, size of PSSCH | pass |

Placed and routed for `xczu7ev-ffvc1156-2-e` with a 5 ns clock: 629 LUTs, 469 registers, 2 DSPs, no block RAM, 395 MHz.

## Limitations

* The PSCCH blocks must be contiguous. Interlaced PSCCH (field `pscchPrb` of the model with gaps) is not supported.
* `g_pssch` is an input. The core does not count all resource elements of PSSCH.
* The PT-RS density is an input, `ptrsDensity38214` computes it.
* The Verilog and the routed netlist have been simulated. The core has not run on an FPGA.
