# Setup core: lengths of UCI on PUSCH

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clauses 6.3.2.4 and 5.2.1, reserved elements of 6.2.7 |
| Model | `src/uciPuschLengths38212.m` |
| HDL design | `hdl/uci_pusch_setup_hdl.m`, uses `hdl/serialDiv.m` |
| Verilog | `rtl/uci_pusch_setup_hdl/` |
| Test | `test/tUciPuschSetupHdl.m` |

## What it does

Control information (UCI) that travels in a PUSCH takes some of its resource elements (RE). This core computes how many, from the
payload sizes and the description of the PUSCH. It gives for HARQ-ACK, CG-UCI, CSI part 1 and CSI part 2:

* Q', the coded symbols per layer,
* E_UCI, the coded bits,
* the number of code blocks and E_r, the coded bits of one block.

It also gives the elements reserved for up to 2 HARQ-ACK bits and the coded bits that remain for UL-SCH. Without this core, a
processor runs `uciPuschLengths38212`. [ulsch_mux_setup_hdl](ulsch_mux_setup.md) takes the results.

All cases of the clause are covered: with and without UL-SCH, `numberOfSlotsTBoMS`, repetition type B, CG-UCI alone or coded
together with HARQ-ACK. UTO-UCI and UEIRI use the CG-UCI ports.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/uci-pusch-setup-dark.svg">
  <img alt="The resource elements are added up, limits and demand of each information type are computed, and the smaller value wins." src="../images/uci-pusch-setup-light.svg">
</picture>

## Ports

`clk`, `reset` (synchronous, active high), `clk_enable` (0 stalls the core) and `ce_out` are added by HDL Coder.

The RE per symbol are written first, through a small write port. The other inputs are sampled with `start` while `idle` is 1.

| Input | Width | Meaning |
|---|---|---|
| `start` | 1 | Begin |
| `m_we`, `m_addr`, `m_data` | 1, 8, 12 | Write the RE for data (without DM-RS and PT-RS) of symbol `m_addr` = 0 to 13. Only while `idle` is 1. The last write may come together with `start`. Values stay until they are overwritten |
| `n_sym` | 8 | Symbols of the PUSCH, 1 to 14 |
| `dmrs` | 16 | Bit l is 1 if symbol l has DM-RS |
| `n_hop1` | 8 | Symbols in the first hop, 0 without frequency hopping |
| `ulsch` | 1 | 1 if UL-SCH data is present |
| `layers`, `qm` | 8, 8 | Layers (1 to 4) and modulation order (1, 2, 4, 6, 8) of the codeword with the UCI |
| `alpha20` | 8 | 20 x `scaling`: 10, 13, 16 or 20 |
| `sum_kr` | 24 | With UL-SCH: sum of the code block sizes K_r |
| `r2048` | 16 | Without UL-SCH: 2048 x code rate, twice the value in the MCS table |
| `n_slots` | 8 | `numberOfSlotsTBoMS`: 1, 2, 4 or 8 |
| `m_nom` | 16 | Repetition type B with UL-SCH: UCI elements of the whole nominal repetition. Otherwise 0 |
| `o_ack`, `o_cg`, `o_csi1`, `o_csi2` | 16 each | Payload bits, 0 to 1706 |
| `b_ack`, `b_cg`, `b_csi1`, `b_csi2` | 16 each | 40 x beta offset |

| Output | Width | Meaning |
|---|---|---|
| `idle` | 1 | Ready for `start` |
| `done` | 1 | High for one cycle. The outputs below are valid and stay until the next `start` |
| `err`, `cause` | 1, 8 | 1 if there is no result, see below |
| `nlqm` | 8 | `layers` x `qm`, for the multiplexer |
| `q_ack`, `q_cg`, `q_csi1`, `q_csi2` | 16 each | Q'. 0 means that the type is not sent |
| `q_rvd`, `g_rvd` | 16, 32 | RE and coded bits reserved for HARQ-ACK |
| `e_ack`, `e_cg`, `e_csi1`, `e_csi2` | 32 each | E_UCI |
| `c_*`, `er_*` | 8, 32 | Code blocks and E_r, for the same four types |
| `g_ulsch` | 32 | Coded bits for UL-SCH in this slot, G of clause 6.2.5 |
| `csi2_fits` | 1 | 0 if a part of CSI part 2 has to be omitted (TS 38.214 clause 5.2.3) |

HARQ-ACK that is coded together with CG-UCI is in the `ack` outputs, and the `cg` outputs are 0. So `q_ack | q_cg` is always the
length of the HARQ-ACK stream of the multiplexer.

| `cause` | Meaning |
|---|---|
| 1 | Parameter out of range |
| 2 | A hop without DM-RS |
| 3 | CG-UCI without UL-SCH, the clause has no formula for it |

### Why these scales are exact

All beta offsets of TS 38.213 Tables 9.3-1 and 9.3-2 are multiples of 1/40 (0.05 to 126, for example 12.625 = 505/40). `scaling` is
0.5, 0.65, 0.8 or 1, a multiple of 1/20. The code rates of the MCS tables are multiples of 0.5/1024.

## Timing

Measured with 5000 random configurations: 322 cycles from `start` to `done` on average, 594 at most. A rejected configuration takes 3 cycles
or more. There is one case that can take longer, about one more cycle per reserved RE: the reserved elements of the first
hop run over into a symbol that both hops fill partly.

## How it works

1. One pass over the symbols adds up the RE: all, those for UCI, and those behind the first DM-RS.
2. One multiplier and one serial divider compute the limits (`alpha20`) and then the demand of each type,
   `ceil((O + L) * beta * RE * slots / sum K_r)`. Without UL-SCH the divisor is `R * Qm`.
3. With up to 2 HARQ-ACK bits, the limit of CSI part 1 needs the number of different reserved elements. A second pass over the
   symbols counts them. If both hops reserve elements in the same symbol, the core steps through both patterns and
   counts the common ones.
4. Multiplications by `nlqm` give the coded bits.

## Example

Run in the project root. 10 resource blocks, two hops of 7 symbols, 4 HARQ-ACK bits, 20 and 30 CSI bits.

```matlab
addpath src build
clear uci_pusch_setup_hdl_mex ulsch_mux_setup_hdl_mex
m = 120*ones(1,14);  m([3 12]) = 0;  mask = uint16(2^2 + 2^11);        % 10 resource blocks, DM-RS in symbols 2 and 11
u8 = @uint8;  u16 = @uint16;  o = u16([4 0 20 30]);  b = u16(40*[5 0 2 1.125]);
for l = 0:13                                             % write the symbols, start with the last one
    x = {l == 13, true, u8(l), fi(m(l+1),0,12,0), u8(14), mask, u8(7), true};
    uci_pusch_setup_hdl_mex(x{:}, u8(1), u8(2), u8(20), fi(3072,0,24,0), u16(0), u8(1), u16(0), ...
        o(1), o(2), o(3), o(4), b(1), b(2), b(3), b(4));
end
x(1:2) = {false, false};  y = cell(1,25);  y{2} = false;  n = 0;
while ~y{2}
    [y{:}] = uci_pusch_setup_hdl_mex(x{:}, u8(1), u8(2), u8(20), fi(3072,0,24,0), u16(0), u8(1), u16(0), ...
        o(1), o(2), o(3), o(4), b(1), b(2), b(3), b(4));  n = n + 1;
end
[qAck, qCg, qCsi1, qCsi2, qRvd] = y{6:10};
fprintf('err %d, %d cycles, Q'' %d %d %d, E %d %d %d, G of UL-SCH %d\n', y{3}, n, qAck, qCsi1, qCsi2, y{[11 13 14]}, y{24});
```

Output:

```text
err 0, 325 cycles, Q' 10 30 22, E 20 60 44, G of UL-SCH 2756
```

The [page of the second core](ulsch_mux_setup.md#example) continues this example. Rebuild with

```text
matlab -batch "addpath tools; b = false; u8 = uint8(0); u16 = uint16(0); buildCore('uci_pusch_setup_hdl', [{b,b,u8,fi(0,0,12,0),u8,u16,u8,b,u8,u8,u8,fi(0,0,24,0),u16,u8}, repmat({u16},1,9)])"
```

## Verification

| Check | Reference | Result |
|---|---|---|
| 5000 random configurations, all modes, back to back | model | 4751 equal, 249 rejected for the expected cause |
| 546 configurations with every beta offset, payload sizes around all limits | model | equal |
| Parameters out of range | expected cause | pass |
| Coded bits for UL-SCH, random allocations without hopping | `nrULSCHInfo` | equal |
| Both setup cores in front of `ulsch_mux_hdl` and `ulsch_demux_hdl` (MEX) | `ulschMultiplex38212` | see [ulsch_mux_setup.md](ulsch_mux_setup.md#verification) |
| Verilog (Verilator), 400 configurations | MATLAB trace, all outputs in every cycle | pass, 130076 cycles |
| Routed netlist (Vivado simulator) | the same kind of trace | pass, 130076 cycles |

Placed and routed for `xczu7ev-ffvc1156-2-e` at 200 MHz: 1810 LUTs, 1228 registers, 1 DSP, no block RAM, 251 MHz.

## Limitations

* The core does not know which beta offset belongs to a payload size. `betaOffset38213` shows the rule.
* It does not shorten CSI part 2. If `csi2_fits` is 0, choose a smaller part 2 (`csiPart2Omit38214`) and start again.
* A PUSCH with different priority indexes needs the reordering of `uciPuschSequences38212` first.
* The Verilog has been simulated. It has not run on an FPGA.
