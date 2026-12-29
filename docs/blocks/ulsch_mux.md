# UL-SCH data and control multiplexing

TS 38.212 V20.0.0 clause 6.2.7. In the uplink, a terminal may have to send control information (UCI) in the same
slot as data. This block merges up to four coded bit streams into the one codeword that is sent on PUSCH:

* UL-SCH: the data, from the LDPC rate matcher
* HARQ-ACK: acknowledgements for downlink data
* CSI part 1 and CSI part 2: channel state reports

On a configured grant PUSCH there can also be CG-UCI or UTO-UCI, and on any PUSCH with data UEIRI (the terminal's
announcement of a beam report). At most one of them is present, alone or coded together with HARQ-ACK. It travels in
the HARQ-ACK stream, and all rules for CG-UCI on this page hold for all three.

| File | Content |
|---|---|
| `src/ulschMuxConfig38212.m` | Computes one row of numbers per OFDM symbol. This is the part that software runs |
| `src/ulschPlace38212.m` | The placement rules of the clause, written from its text with sets of resource elements. Both files around it use this |
| `src/ulschMultiplex38212.m` | Reference model: places the bits |
| `src/ulschCodewords38212.m` | The same configuration for a PUSCH with two codewords |
| `test/ulschLiteral.m` | Second, separately written version of the clause: its loops, one bit at a time. Only for tests |
| `hdl/ulsch_mux_hdl.m` | Design that places the bits serially, Verilog in `rtl/ulsch_mux_hdl/` |

The configuration ports can also be computed in hardware, with [`ulsch_mux_setup_hdl`](ulsch_mux_setup.md). On PUCCH, use [`pucch_setup_hdl`](pucch_setup.md).

## How it works

A resource element (RE) is one subcarrier in one OFDM symbol. It carries `nlqm` = layers x modulation
order bits. The codeword is written symbol by symbol and, inside a symbol, by rising subcarrier. The
question for every RE is: which of the four streams owns it?

The rules of clause 6.2.7, in order:

1. **Reserve.** If HARQ-ACK has 0, 1 or 2 information bits, REs are reserved for it, starting in the first
   symbol after the first DM-RS. The number is computed as if there were 2 bits.
2. **HARQ-ACK with more than 2 bits** takes its own REs, starting at the same symbol. The other streams go
   around them. CG-UCI and UTO-UCI (step 2A of the clause) follow the same rule, with any number of bits,
   and then no REs are reserved.
3. **CSI part 1** starts in the first symbol without DM-RS and avoids the reserved REs. **CSI part 2**
   follows and may use the reserved REs.
4. **UL-SCH** fills all remaining REs, reserved ones included.
5. **HARQ-ACK with 1 or 2 bits** overwrites ("punctures") reserved REs. The data or CSI part 2 bits
   that were there are lost, and the receiver has to live with that. The reason: a terminal that missed a
   downlink grant sends no HARQ-ACK, and the position of all other bits must not depend on that.

Symbols with DM-RS never carry UCI. In each symbol, a type that still needs `r` REs out of `A` available
ones either takes all of them (`r >= A`) or takes `r` REs spread `d = floor(A/r)` apart.

This means that one symbol is fully described by a spacing `d` and a count `m` per type. The
division is done in `ulschMuxConfig38212`; the hardware needs only a down-counter per type. A counter
moves only on REs that are still available to its type, which is what "the j-th element of the remaining
set" means in the specification.

With frequency hopping, each type is split into two parts and the rules run once per hop.

### When the first hop is too small

The loops of the clause stop when all bits of a hop are placed, not when the hop ends. If the first hop has
too few REs after its DM-RS (for example 8 symbols, DM-RS in the fourth), its bits **run over** into the
symbols of the second hop. The second hop is then placed around them, starting again at its own first symbol.

One stream is then placed twice in the same symbol, and its bits are no longer in rising order there. The
configuration function handles this in software:

* It cuts such a symbol into several rows of `T`. Each row is a run of REs with one owner. To the core they
  look like short symbols.
* It returns `order`, the order in which the core must receive the groups of `nlqm` coded bits.

With at most 2 HARQ-ACK bits, step 5 of the text lets the second hop overwrite HARQ-ACK bits that ran over from
the first. The overwritten groups are missing in `order`.

`src/ulschMultiplex38212.m` does all of this itself. Only the feeding of the hardware needs `order`.

### Punctured elements in hardware

For a punctured RE the core first reads and throws away `nlqm` bits of the overwritten stream, then sends
the HARQ-ACK bits. This costs `nlqm` extra cycles per punctured RE and keeps the stream handshakes
independent of each other.

## Block diagram

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/ulsch-mux-dark.svg">
  <img alt="Counters find the owner of each resource element, and the next bits of that stream go to the output." src="../images/ulsch-mux-light.svg">
</picture>

## Inputs of `[T, order] = ulschMuxConfig38212(p, G)`

| Field | Meaning |
|---|---|
| `p.mUlsch` | REs available for data in each PUSCH symbol (DM-RS and PT-RS excluded), one entry per symbol |
| `p.dmrs` | Logical, true for symbols with DM-RS |
| `p.nlqm` | Layers x modulation order of this codeword |
| `p.nHop1` | Number of symbols in the first hop, 0 without frequency hopping |
| `p.oAck` | Number of HARQ-ACK information bits |
| `p.gAckRvd` | Coded bits reserved for HARQ-ACK (clause 6.3.2.4.2.1 with O_ACK = 2). `nrULSCHInfo` returns it as `GACKRvd` |
| `p.ulsch` | True if UL-SCH is present |
| `p.cg` | Optional. True if CG-UCI, UTO-UCI or UEIRI is present, alone or together with HARQ-ACK |
| `G` | Coded bits of `[HARQ-ACK and/or CG-UCI, CSI part 1, CSI part 2]`, multiples of `nlqm` |

[uci_pusch.md](uci_pusch.md) computes `oAck`, `gAckRvd`, `cg` and `G`.

`order` is a cell with one list per column of `G`. It is 1, 2, 3, ... unless the first hop runs over. The
stream to send to the core is `x = reshape(bits, nlqm, []); x = x(:, order{k}); x = x(:)`.

`T` has one row per `start`. Leave out rows with `m` = 0. Each row is `[m, dRvd, mRvd, dAck, mAck, dCsi1, mCsi1, dCsi2, mCsi2]`, in the order of the
hardware ports. The core does not check these numbers.

## Ports

`clk`, `reset` (synchronous, active high), `clk_enable` (0 stalls the core) and `ce_out` are added by
HDL Coder. The configuration ports are taken when `start` and `idle` are both 1.

| Port | Width | Dir | Meaning |
|---|---|---|---|
| `start` | 1 | in | Begin one row of `T` (one OFDM symbol, or a piece of one, see above) |
| `nlqm` | 8 | in | Bits per RE, 1 to 32 |
| `ulsch_en` | 1 | in | 1 if the PUSCH carries UL-SCH |
| `m` | 16 | in | REs in this symbol, at least 1. **Skip symbols with 0 REs** |
| `rvd_d`, `rvd_m` | 16, 16 | in | Reserved REs: spacing, count |
| `ack_d`, `ack_m` | 16, 16 | in | HARQ-ACK. Counted over the reserved REs if `rvd_m` is not 0 |
| `csi1_d`, `csi1_m` | 16, 16 | in | CSI part 1 |
| `csi2_d`, `csi2_m` | 16, 16 | in | CSI part 2 |
| `ulsch_bit` | 1 | in | UL-SCH stream |
| `ack_sym`, `csi1_sym`, `csi2_sym` | 2 each | in | UCI streams: 0/1 = bit, 2 = placeholder x, 3 = placeholder y (see [small_block_codes.md](small_block_codes.md)) |
| `ulsch_valid`, `ack_valid`, `csi1_valid`, `csi2_valid` | 1 each | in | The stream has a value |
| `idle` | 1 | out | Ready for `start` |
| `ulsch_ready`, `ack_ready`, `csi1_ready`, `csi2_ready` | 1 each | out | The core takes this stream's value in this cycle if valid is 1. At most one is 1 |
| `out_sym` | 2 | out | Codeword value, same coding as the UCI streams |
| `out_valid` | 1 | out | `out_sym` is valid |
| `out_last` | 1 | out | Last value of the OFDM symbol |

The streams continue from one symbol to the next. Do not restart them at `start`.

## Timing

Measured in simulation with all streams always valid. The next `start` is accepted in the cycle of
`out_last`.

| Quantity | Cycles |
|---|---|
| `start` to first output | 2, plus `nlqm` if the first RE is punctured |
| `start` to `out_last` (= cycles per symbol) | `1 + m*nlqm + nlqm*P` |

`P` is the number of punctured REs that held UL-SCH or CSI part 2 bits. Example: 24 REs, `nlqm` = 6,
8 punctured REs: 193 cycles.

Vivado results are in [FPGA results](../fpga.md). Second estimate, for a different device, from the open-source flow (Yosys and nextpnr, Lattice ECP5-85, speed grade 8, core
only without I/O): 647 logic cells (TRELLIS_COMB), 232 flip-flops, no block RAM, 134 MHz. Other devices and tools give other numbers.

The output is one bit per cycle. A full 100 MHz carrier produces far more bits than that per slot, so this
core fits small and medium allocations.

## Usage

A small PUSCH: 6 symbols, 12 REs each, DM-RS in the third symbol, QPSK with one layer, one HARQ-ACK bit.

```matlab
addpath src
p = struct('mUlsch', [12 12 0 12 12 12], 'dmrs', (1:6) == 3, 'nlqm', 2, 'nHop1', 0, ...
           'oAck', 1, 'gAckRvd', 8, 'ulsch', true);
G = [6 10 0];                                      % HARQ-ACK, CSI part 1, CSI part 2 coded bits
T = ulschMuxConfig38212(p, G)
%   12     1     0     1     0     2     5     1     0     CSI part 1 on 5 REs, every second one
%   12     1     0     1     0     1     0     1     0
%    0     1     0     1     0     1     0     1     0     DM-RS symbol, not sent to the core
%   12     3     4     1     3     1     0     1     0     4 reserved REs, 3 of them used by HARQ-ACK
%   12     1     0     1     0     1     0     1     0
%   12     1     0     1     0     1     0     1     0
gUlsch = randi([0 1], 2*60 - 10, 1);               % all REs except those of CSI part 1
g = ulschMultiplex38212(p, gUlsch, [1 -2 1 -2 1 -2].', ones(10,1), []);
reshape(g(49:72), 2, [])                           % fourth symbol: "1 -2" on REs 1, 4 and 7
```

UL-SCH is not reduced by a punctured HARQ-ACK: its length still counts the REs that get overwritten.

Rebuild and test:

```matlab
addpath tools test
b = false;  w = uint16(0);  s = fi(0,0,2,0);
buildCore('ulsch_mux_hdl', [{b,uint8(0),b}, repmat({w},1,9), {b,b,s,b,s,b,s,b}])
runtests({'tModelsUci','tUlschMuxHdl'})
```

## Verification

The random cases (`test/ulschCase.m`) vary the allocation size, 6 to 14 symbols, mapping type A and B,
1 to 8 layers (two codewords above 4), all modulations, transform precoding, DM-RS positions, data in DM-RS
symbols, PT-RS, intra-slot frequency hopping, beta offsets and scaling. UCI sizes cover 0, 1, 2 and more
than 2 HARQ-ACK bits, with and without each CSI part, with and without UL-SCH.

| Check | Result |
|---|---|
| Model equals `nrULSCHMultiplex`, 2000 random cases, up to 52 resource blocks | 1942 equal, 44 with run-over (41 of them differ), 14 do not fit |
| Model equals `test/ulschLiteral.m` on the same cases | all 1986 that fit; the other 14 do not fit there either |
| With CG-UCI, alone and with HARQ-ACK: model equals `test/ulschLiteral.m` | 599 of 599 (one more did not fit), 18 with run-over |
| HDL (MEX) equals model, all rows back to back, random gaps on all streams | 125 of 125 PUSCH codewords, 11 of them with run-over |
| HDL (MEX) equals model, 3300 REs per symbol, 14 symbols | equal |
| Two codewords: configuration and HDL (MEX) equal `nrULSCHMultiplex` for both | 12 PUSCH, UCI on the first codeword in 5 |
| Verilog against MATLAB trace (Verilator), all UCI combinations, with run-over | `RTL_PASS`, 229524 cycles |

The HDL tests also check that every stream is consumed completely.

## Two codewords

With more than 4 layers a PUSCH carries two codewords. All UCI goes on the one with the higher MCS index, or on the
first if both are equal. The other one carries only data and passes through the core with all UCI counts at 0.

```matlab
[~, ~, n] = ulschCodewords38212(p, [], imcs);            % n = codeword with the UCI; imcs = [I_MCS1 I_MCS2]
% compute G and p.gAckRvd for codeword n (see uci_pusch.md), set p.nlqm = [nlqm1 nlqm2]
[T, order, n] = ulschCodewords38212(p, G, imcs);         % T{1}, T{2}: rows for each codeword
```

## Where the text and other implementations differ

The hop split and the run-over were written from the text of clause 6.2.7 alone, and then compared with
`nrULSCHMultiplex` of 5G Toolbox. Everything is equal except when the first hop runs over; the table above has
the numbers. The model follows the text there. If you connect to other equipment, avoid these allocations.

In step 2A the published text prints `m_count(1)` in two conditions where the same line of step 2 has
`m_count(i)`. The model treats this as a misprint and uses `(i)`.

## Limitations

* CG-UCI, UTO-UCI and UEIRI could only be checked against `test/ulschLiteral.m`, because 5G Toolbox has no input for
  them. The two versions are separate code but rest on the same reading of the text.
* The core handles one codeword at a time. For two codewords use two cores, or one after the other.
* `ulschMuxConfig38212` stops with `ulschMux:overflow` if the UCI does not fit into the PUSCH, even with the
  run-over. The loops of the clause do not end in that case.
* Two cases stop with an error because the clause gives no rule for them. Both need a PUSCH without UL-SCH and
  with frequency hopping:
  * CSI part 1 alone (`ulschMux:split`). The clause has splits "if only HARQ-ACK and CSI part 1 are present", for all
    three types, and "if only CSI part 1 and CSI part 2 are present", but none for this. It does not occur in a valid
    PUSCH: clause 6.3.2.1.1 adds HARQ-ACK bits to CSI part 1 without CSI part 2.
  * CG-UCI, UTO-UCI or UEIRI (`ulschMux:cg`). The only split is "if CG-UCI is present for transmission on the PUSCH with UL-SCH and
    without HARQ-ACK".
