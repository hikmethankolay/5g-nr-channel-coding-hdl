# Setup core for the LDPC data chain

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clauses 5.2.2, 5.4.2.1, 6.2.1 to 6.2.5 and 7.2.1 to 7.2.5, code block groups of TS 38.214 |
| Models | `src/selectBaseGraph38212.m`, `segmentConfig38212.m`, `cbgConfig38212.m`, `ldpcRateMatchLengths.m`, `ldpcRateMatchConfig.m`, last line of `ldpcNref38212.m` |
| HDL design | `hdl/sch_setup_hdl.m`, uses `hdl/serialDiv.m` and `hdl/cbgNext.m` |
| Verilog | `rtl/sch_setup_hdl/` |
| Test | `test/tSchSetupHdl.m`, driver `test/runSetup.m` |

## What it does

It takes the parameters of one transport block and computes every configuration port of the LDPC chain, for UL-SCH, DL-SCH and
SL-SCH. No processor is needed to work them out.

1. Base graph, number of code blocks C, K, K' and lifting size Zc.
2. Code block groups, and how many code blocks the CBGTI field schedules.
3. Limited buffer size, N_ref = floor(3 TBS_LBRM / (2 C)).
4. Output length, starting position and the other rate matching ports of each scheduled code block.

Values that are equal for all code blocks stay on output ports. The rate matching ports come as a stream with one row for each
scheduled code block.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/sch-setup-dark.svg">
  <img alt="From size, rate and coded bits the core finds the base graph, the code blocks, the lifting size and the rate matching ports of each block." src="../images/sch-setup-light.svg">
</picture>

## Input ports

`start` with `idle` = 1 samples all of them.

| Name | Width | Meaning |
|---|---|---|
| `a` | 21 | A, transport block bits without CRC, at least 1 |
| `r2048` | 16 | Code rate x 2048, 1 to 2048. This is **twice** the value in the MCS tables of TS 38.214, because some values end in .5 (682.5 becomes 1365) |
| `g` | 21 | G, coded bits for the transport block, a multiple of `nl*qm`. On PUSCH the bits that are left after UCI |
| `nl` | 8 | Layers of the transport block, 1 to 4 |
| `qm` | 8 | Bits per symbol: 1, 2, 4, 6, 8, 10 |
| `rv` | 2 | Redundancy version |
| `tbs_lbrm` | 21 | TBS_LBRM, field `TBS_LBRM` of the second output of `ldpcNref38212`. 0 = the buffer is not limited |
| `cbg_n` | 8 | `maxCodeBlockGroupsPerTransportBlock`: 2, 4, 6, 8. 0 = no code block groups |
| `cbgti` | 8 | CBGTI field, a number of `cbg_n` bits. Its most significant bit is group 0 |
| `use_k0`, `k0` | 1, 16 | 1: start at position `k0` instead of the one that `rv` gives, for TBoMS (`ldpcTbomsStart38212`). Otherwise 0 |
| `next` | 1 | Takes the row that is shown |

## Output ports

| Name | Width | Connect to |
|---|---|---|
| `idle`, `done`, `err` | 1 | Handshake, see below |
| `bg2`, `zc` | 1, 16 | `ldpc_encoder_hdl`, `ldpc_decoder_hdl` |
| `c`, `k`, `kp`, `tb24` | 8, 16, 16, 1 | `cb_segment_hdl`, `cb_desegment_hdl` |
| `c`, `k1`, `k2`, `m1`, `cbg_ti` | 8 each | `cbg_select_hdl`, `cbg_merge_hdl` (this one also needs `k`). Without code block groups the values let every block pass |
| `c_sched` | 8 | Number of scheduled code blocks |
| `out_valid`, `out_last` | 1 | A row is shown, it is the last one |
| `row_block` | 8 | Index of the code block, from 0 |
| `row_n`, `row_fs`, `row_fe`, `row_nn`, `row_first`, `row_step` | 16 each | `n` to `step` of `ldpc_ratematch_hdl`, `ldpc_raterecover_hdl` |
| `row_qm`, `row_e` | 8, 32 | `qm` and `e` of the same cores |

`clk`, `reset`, `clk_enable` and `ce_out` are as in the other cores.

## Timing

* `done` is 1 for one cycle, 170 to 301 cycles after `start` for valid configurations. If `err` is 0 the outputs are valid and
  stay until the next `start`.
* If `err` is 1, there are no rows. Ignore the other outputs. Errors can come earlier.
* The first row comes one cycle after `done`, later if the first code blocks are not scheduled. Each block that is not scheduled takes one cycle.
* A row stays until `next` is 1. With `next` always 1 there is one row per cycle.
* `idle` comes back when the last row is taken. **All rows must be taken** before the next `start`.

In the transmitter, start `ldpc_ratematch_hdl` with a row and give `next` in the cycle in which that core has `idle` = 1.

`err` is 1 in these cases:

* A port is outside the range given above.
* A cannot be split into C equal code blocks. Every size of TS 38.214 can.
* C is above 255, the limit of the `c` ports. The largest transport block of TS 38.214 has 152 code blocks.
* G is not a multiple of `nl*qm`, or a scheduled code block would get no bits.
* CBGTI schedules no code block, or N_ref is 0, or `k0` is outside the circular buffer.

## How it works

One serial divider (`serialDiv`) and one multiplier do all the arithmetic one after the other. The lifting sizes are not stored:
in rising order they are 2 to 16 in steps of 1, 18 to 32 in steps of 2, 36 to 64 in steps of 4 and so on, up to 384 in steps of 32.
The core walks through them until K_b Zc reaches K'.

The code blocks have only two different lengths E_r. The core computes both, and each row selects one.

## Example

Run in the project root:

```matlab
addpath src build test
u21 = @(x) fi(x,0,21,0);   A = 5*3816-24;   G = 39996;
%      a       r2048        g       nl        qm        rv           tbs_lbrm    cbg_n     cbgti     use_k0 k0
cfg = {u21(A), uint16(500), u21(G), uint8(2), uint8(2), fi(2,0,2,0), u21(32000), uint8(4), uint8(10), false, uint16(0)};
clear sch_setup_hdl_mex
[res, rows, cyc] = runSetup(@sch_setup_hdl_mex, cfg, 25, 1);
fprintf('done after %d cycles, err %d\n', cyc, res(3));
fprintf('bg2 %d  zc %d  k %d  kp %d  c %d  tb24 %d  k1 %d  k2 %d  m1 %d  cbg_ti %d  c_sched %d\n', res(4:14));
fprintf([repmat('%7d',1,9) '\n'], rows{1}(:,3:11).');
```

Output, with the columns block, n, fs, fe, nn, first, step, qm, e:

```text
done after 297 cycles, err 0
bg2 1  zc 384  k 3840  kp 3840  c 5  tb24 1  k1 2  k2 1  m1 1  cbg_ti 160  c_sched 3
      0  19200   3072   3072   9600   4608   6666      2  13332
      1  19200   3072   3072   9600   4608   6666      2  13332
      3  19200   3072   3072   9600   4608   6666      2  13332
```

Rebuild the MEX file and the Verilog with

```text
matlab -batch "addpath tools; b=false; u8=uint8(0); u16=uint16(0); u21=fi(0,0,21,0); buildCore('sch_setup_hdl',{b,u21,u16,u21,u8,u8,fi(0,0,2,0),u21,u8,u8,b,u16,b})"
```

## Verification

| Check | Reference | Result |
|---|---|---|
| 1077 configurations with one code block at and just above the capacity of each lifting size, and at the limits of the base graph and segmentation rules. Uses 50 of the 51 sizes, Zc = 2 is too small for any transport block | models | pass, 1049 valid, `err` correct for the others |
| 4000 random configurations, 1 to 255 code blocks, with and without groups, limited buffer and `k0`, back to back, random `next` | models | pass, 3212 valid, `err` correct for the others |
| 17 configurations that must be rejected | rules above | pass |
| Verilog (Verilator), 150 random configurations | MATLAB trace, all outputs in every cycle | pass, 37802 cycles |
| Routed netlist (`tools/gateCheck.sh`) | same trace | pass, 37802 cycles |
| Chain segmentation, `cbg_select`, encoder, rate matching, noise, rate recovery, decoder, `cbg_merge`, desegmentation (MEX), all ports from this core: 1 code block, 3 code blocks, 3 of 5 code blocks with limited buffer and rv 2 | coded bits of the models, transmitted payload, CRC | pass |

Placed and routed for `xczu7ev-ffvc1156-2-e` with a 5 ns clock: 976 LUTs, 764 registers, 1 DSP, no block RAM, 345 MHz.

## Limitations

* TBS_LBRM is an input. The core does not compute it from the number of resource blocks, layers and MCS table.
* The transport block size and G are inputs too.
* For TBoMS, the starting position of each slot is an input. Run the core once for each slot.
* In the chain test the cores ran one after the other with the MEX files, not at the same time and not in Verilog.
* The Verilog has been simulated. It has not run on an FPGA.
