# Setup core: configuration of the UL-SCH multiplexer

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clause 6.2.7 |
| Models | `src/ulschMuxConfig38212.m`, `src/ulschPlace38212.m` |
| HDL design | `hdl/ulsch_mux_setup_hdl.m`, uses `hdl/serialDiv.m` |
| Verilog | `rtl/ulsch_mux_setup_hdl/` |
| Test | `test/tUciPuschSetupHdl.m` |

## What it does

[ulsch_mux_hdl and ulsch_demux_hdl](ulsch_mux.md) need one row of numbers for each OFDM symbol: the resource elements (RE) of the
symbol, and a spacing `d` and a count `m` for the reserved elements, HARQ-ACK, CSI part 1 and CSI part 2. This core computes the rows for
one PUSCH and hands them out one after the other. Symbols without RE are left out.

The lengths come from [uci_pusch_setup_hdl](uci_pusch_setup.md). Both cores have the same write port for the RE per symbol, so
one set of wires can write both.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/ulsch-mux-setup-dark.svg">
  <img alt="The core splits the lengths over the hops and decides for every symbol how many elements each type gets and how far apart they are." src="../images/ulsch-mux-setup-light.svg">
</picture>

## Ports

`clk`, `reset` (synchronous, active high), `clk_enable` (0 stalls the core) and `ce_out` are added by HDL Coder.

| Input | Width | Meaning |
|---|---|---|
| `start` | 1 | While `idle` is 1: sample all inputs below |
| `m_we`, `m_addr`, `m_data` | 1, 8, 12 | Write the RE for data (without DM-RS and PT-RS) of symbol `m_addr` = 0 to 13. Only while `idle` is 1. The last write may come together with `start` |
| `n_sym` | 8 | Symbols of the PUSCH, 1 to 14 |
| `dmrs` | 16 | Bit l is 1 if symbol l has DM-RS |
| `n_hop1` | 8 | Symbols in the first hop, 0 without frequency hopping |
| `ulsch` | 1 | 1 if UL-SCH data is present |
| `o_ack` | 16 | HARQ-ACK payload bits |
| `cg` | 1 | 1 if CG-UCI, UTO-UCI or UEIRI is present, alone or together with HARQ-ACK |
| `q_rvd`, `q_ack`, `q_csi1`, `q_csi2` | 16 each | RE of each type. These are Q' values, not coded bits. Connect `q_ack \| q_cg` of the first core to `q_ack` |
| `next` | 1 | Go to the next row |

| Output | Width | Meaning |
|---|---|---|
| `idle` | 1 | Ready for `start` |
| `done` | 1 | High for one cycle, together with the first row or with `err` |
| `err`, `cause` | 1, 8 | 1 if there are no rows, see below. Stable until the next `start` |
| `out_valid`, `out_last` | 1 | A row is present, and it is the last one. The row stays until `next` is 1 |
| `m` | 16 | RE of the symbol |
| `rvd_d`, `rvd_m`, `ack_d`, `ack_m`, `csi1_d`, `csi1_m`, `csi2_d`, `csi2_m` | 16 each | Spacing and count of each type |

| `cause` | Meaning |
|---|---|
| 1 | `n_sym` or `n_hop1` out of range, or no RE at all |
| 2 | A hop without DM-RS |
| 3 | CG-UCI with hopping and without UL-SCH |
| 4 | Hopping without UL-SCH: the clause has no split for these lengths |
| 5 | The UCI does not fit into the PUSCH |
| 6 | Overrun of the first hop, see below |

The rows are computed completely before the first one appears. After an error there are none.

## Connecting the multiplexer

```verilog
reg taken;                                      // 1 in the cycle after the row was accepted
wire mux_start = out_valid & ~taken;            // start of ulsch_mux_hdl or ulsch_demux_hdl
always @(posedge clk) taken <= ~reset & mux_start & mux_idle;
// next of this core = taken; m, *_d and *_m go to the ports with the same names
```

`nlqm` of the multiplexer comes from the first setup core, `ulsch_en` is `ulsch`.

## Timing

Measured with 5000 random configurations: at most 501 cycles from `start` to the first row. The next row follows two cycles after `next`.

## How it works

A pass over the symbols finds the DM-RS and adds up the RE of each hop. Then the lengths are split into two hops with the rules of the
clause. A second pass goes through the symbols. In each symbol it handles the reserved elements, HARQ-ACK, CSI part 1 and CSI part 2, for
the first and then the second hop: a type that needs `r` of `A` free elements takes all of them, or `r` with the spacing
`floor(A/r)`. Only numbers of elements are needed for this, not their positions. The division runs in a serial divider, at most once for
each type and hop. The rows are kept in a small memory.

## Overrun of the first hop

If the first hop has too few RE behind its DM-RS, its UCI runs over into the second hop (see [ulsch_mux.md](ulsch_mux.md#when-the-first-hop-is-too-small)).
If a type of both hops lands in the same symbol, that symbol needs several rows and the coded bits need another order. The core
does not do this. It reports `cause` = 6, and `ulschMuxConfig38212` has to compute the rows in software.

How often this happens depends almost only on the DM-RS position. Random allocations from `test/ulschCase.m`, with hopping:

| First hop | PUSCH | Overrun |
|---|---|---|
| Has symbols behind its first DM-RS | 1988 | 4 |
| Ends with its first DM-RS | 136 | 109 |

The second row of the table is a first hop of 4 symbols with the DM-RS in the last one: a PUSCH of 8 or 9 symbols, mapping type A, first DM-RS in
symbol 3. A system that uses this combination needs the software path. Without hopping there is no overrun.

If a PUSCH has no UCI at all, set `b_ack` of the first core to 0. Then nothing is reserved, and this error cannot occur.

## Example

Run in the project root, after the example of [uci_pusch_setup.md](uci_pusch_setup.md#example).

```matlab
for l = 0:13
    ulsch_mux_setup_hdl_mex(l == 13, true, u8(l), fi(m(l+1),0,12,0), x{5:8}, o(1), false, qRvd, bitor(qAck,qCg), qCsi1, qCsi2, false);
end
last = false;  n = 0;
while ~last
    r = cell(1,15);  n = n + 1;                          % next = 1: take every row at once
    [r{:}] = ulsch_mux_setup_hdl_mex(x{:}, o(1), false, qRvd, bitor(qAck,qCg), qCsi1, qCsi2, true);
    if r{2}, fprintf('err %d, %d cycles\n', r{3}, n); end
    if r{5}, fprintf('%5d', r{7:15});  fprintf('\n'); end
    last = r{6} || r{3};
end
```

Output, one row per symbol:

```text
err 0, 419 cycles
  120    1    0    1    0    8   15    9   11
  120    1    0    1    0    1    0    1    0
  120    1    0   24    5    1    0    1    0
  120    1    0    1    0    1    0    1    0
  120    1    0    1    0    1    0    1    0
  120    1    0    1    0    1    0    1    0
  120    1    0    1    0    8   15    9   11
  120    1    0    1    0    1    0    1    0
  120    1    0    1    0    1    0    1    0
  120    1    0    1    0    1    0    1    0
  120    1    0   24    5    1    0    1    0
  120    1    0    1    0    1    0    1    0
```

Rebuild with

```text
matlab -batch "addpath tools; b = false; u8 = uint8(0); u16 = uint16(0); buildCore('ulsch_mux_setup_hdl', {b,b,u8,fi(0,0,12,0),u8,u16,u8,b,u16,b,u16,u16,u16,u16,b})"
```

## Verification

| Check | Reference | Result |
|---|---|---|
| Random configurations, some with wrong lengths, back to back | model | 3740 equal row by row, 976 rejected, each with an accepted cause |
| Parameters out of range | expected cause | pass |
| Both setup cores in front of `ulsch_mux_hdl` and `ulsch_demux_hdl` (MEX): 100 PUSCH, 25 each with and without hopping, with and without UL-SCH | codeword of `ulschMultiplex38212`, then the four streams that went in | equal |
| Verilog (Verilator), configurations of the same kind | MATLAB trace, all outputs in every cycle | pass, 99603 cycles |
| Routed netlist (Vivado simulator) | the same kind of trace | pass, 99603 cycles |

Placed and routed for `xczu7ev-ffvc1156-2-e` at 200 MHz: 1424 LUTs, 1022 registers, no DSP, no block RAM, 223 MHz.

## Limitations

* No overrun of the first hop, see above. A cause 6 can hide a cause 5.
* The core also reports an error if half of `q_rvd` is more than all RE behind the first DM-RS and no UCI is sent. The model accepts that. The first
  setup core never gives such a value.
* The chain with the multiplexer was simulated with the MEX files, not in Verilog.
* With two codewords, use the core for the codeword with the UCI. The rows of the other one are `m`, 1, 0, 1, 0, 1, 0, 1, 0. The core gives them for
  `o_ack` = 0, `cg` = 0 and all `q_*` = 0.
* The Verilog has been simulated. It has not run on an FPGA.
