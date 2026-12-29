# UL-SCH data and control demultiplexing

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clause 6.2.7 (PUSCH) and 6.3.1.6 (PUCCH), receive side |
| Models | `src/ulschDemultiplex38212.m`, `src/pucchDemultiplex38212.m` |
| Configuration | `src/ulschMuxConfig38212.m`, `src/pucchMuxConfig38212.m`, the same as for the transmitter |
| HDL design | `hdl/ulsch_demux_hdl.m` |
| Verilog | `rtl/ulsch_demux_hdl/ulsch_demux_hdl.v` |
| Test | `test/tUlschDemuxHdl.m` |

The configuration ports can also be computed in hardware, with [`ulsch_mux_setup_hdl`](ulsch_mux_setup.md). On PUCCH, use [`pucch_setup_hdl`](pucch_setup.md).

## What it does

[The multiplexer](ulsch_mux.md) places data (UL-SCH), HARQ-ACK, CSI part 1 and CSI part 2 into one codeword. This block
is its inverse in the base station. It takes the soft values of the codeword and sends each one to the stream it belongs to.

A soft value is a 6-bit signed number. The sign is the bit (positive = 0), the magnitude is how sure the receiver is. 0 means "unknown".

The rules for the owner of each resource element are explained in [ulsch_mux.md](ulsch_mux.md#how-it-works).
One case is special. With 1 or 2 HARQ-ACK bits, HARQ-ACK **overwrites** some data or CSI part 2 bits. Those bits were
never sent. The demultiplexer gives the received value to HARQ-ACK and puts a 0 in the place of the lost bit. The decoder then treats
that bit as unknown, and all following bits keep their position.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/ulsch-demux-dark.svg">
  <img alt="Counters find the owner of each resource element, and the soft value goes to that stream." src="../images/ulsch-demux-light.svg">
</picture>

## Ports

`clk`, `reset` (synchronous, active high), `clk_enable` (0 stalls the core) and `ce_out` are added by HDL Coder.

| Port | Width | Dir | Meaning |
|---|---|---|---|
| `start` | 1 | in | With `idle` = 1: take the configuration, one row of `T` |
| `nlqm` | 8 | in | Soft values per resource element, 1 to 32 |
| `ulsch_en` | 1 | in | 1 if the PUSCH carries UL-SCH |
| `m` | 16 | in | Resource elements in this row, at least 1 |
| `rvd_d`, `rvd_m`, `ack_d`, `ack_m`, `csi1_d`, `csi1_m`, `csi2_d`, `csi2_m` | 16 each | in | Spacing and count per type, see [ulsch_mux.md](ulsch_mux.md#ports) |
| `in_soft` | 6, signed | in | Received soft value |
| `in_valid` | 1 | in | `in_soft` is valid |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | `in_soft` is taken in this cycle if `in_valid` is 1 |
| `out_soft` | 6, signed | out | Value for UL-SCH, CSI part 1 or CSI part 2; 0 where the bit was overwritten |
| `ulsch_valid`, `csi1_valid`, `csi2_valid` | 1 each | out | `out_soft` belongs to this stream. At most one is 1 |
| `ack_soft` | 6, signed | out | Value for HARQ-ACK (or CG-UCI) |
| `ack_valid` | 1 | out | `ack_soft` is valid. In overwritten elements this happens together with `ulsch_valid` or `csi2_valid` |
| `out_last` | 1 | out | The last value of the row was taken one cycle before |

Nothing is marked valid for an element that belongs to no stream (possible without UL-SCH).

## Timing

* A value appears on its output one cycle after it was taken.
* One row takes `1 + m*nlqm` cycles without input gaps, one of them for `start`. The next `start` is accepted in the cycle of `out_last`.
* Overwritten elements cost no extra cycle, because HARQ-ACK has its own output.

The outputs have no ready signal. If a receiver is busy, hold `clk_enable` at 0.

Estimate for the core alone with Yosys and nextpnr (Lattice ECP5-85, speed grade 8, no I/O): 639 logic cells, 244 flip-flops, no block RAM,
163 MHz after routing. Other devices give other numbers.

## Example

The small PUSCH of [ulsch_mux.md](ulsch_mux.md#usage), received without noise. Run in the project root:

```matlab
addpath src
p = struct('mUlsch', [12 12 0 12 12 12], 'dmrs', (1:6) == 3, 'nlqm', 2, 'nHop1', 0, ...
           'oAck', 1, 'gAckRvd', 8, 'ulsch', true);
G = [6 10 0];
data = randi([0 1], 110, 1);
g = ulschMultiplex38212(p, data, [1 1 1 1 1 1].', ones(10,1), []);
r = 20*(1 - 2*g);                                  % soft values: +20 for bit 0, -20 for bit 1
[u, a, c1, c2] = ulschDemultiplex38212(p, G, r);
a.'                                                % HARQ-ACK
find(u == 0).'                                     % data bits lost to HARQ-ACK
isequal(u(u ~= 0) < 0, data(u ~= 0) == 1)
```

Output:

```text
ans =
   -20   -20   -20   -20   -20   -20
ans =
    39    40    45    46    51    52
ans =
  logical
   1
```

### Frequency hopping with a small first hop

If the first hop is too small for its UCI, the streams enter the multiplexer in a changed order, given by `order` of
`ulschMuxConfig38212`. They leave this core in the same changed order. Software puts them back:

```matlab
[T, order] = ulschMuxConfig38212(p, G);
x = zeros(p.nlqm, G(1)/p.nlqm);                    % HARQ-ACK. A group that is not in order was not sent: stays 0
x(:, order{1}) = reshape(fromCore, p.nlqm, []);
```

In all other cases `order` is 1, 2, 3, ... and nothing has to be done. The model returns the final order in every case.

### PUCCH

Two UCI sequences on PUCCH format 3 or 4 use the same core: `nlqm` = Qm, `ulsch_en` = 0, one `start` per row of
`pucchMuxConfig38212(G1, p)`. The first sequence comes out with `csi1_valid`, the second with `csi2_valid`.
In format 2 the sequences follow each other, so a counter is enough. The model for all formats is
`[g1, g2] = pucchDemultiplex38212(g, G1, p)`.

Rebuild the MEX file and the Verilog, then test:

```matlab
addpath tools test
b = false;  w = uint16(0);
buildCore('ulsch_demux_hdl', [{b,uint8(0),b}, repmat({w},1,9), {fi(0,1,6,0),b}])
runtests('tUlschDemuxHdl')
```

## Verification

| Check | Reference | Result |
|---|---|---|
| One symbol with punctured elements | placement written by hand | pass |
| Model, 457 random PUSCH codewords, with and without UL-SCH, frequency hopping, CG-UCI, 160 with bits lost to puncturing | every label sent through `ulschMultiplex38212` comes back, lost ones as 0 | pass |
| Model with random soft values, 386 codewords | `nrULSCHDemultiplex` of 5G Toolbox | equal |
| `ulsch_demux_hdl` MEX, the same 457 codewords, 10 of them with run-over of the first hop, random input gaps | model | pass |
| `ulsch_demux_hdl` MEX, 573 PUCCH blocks, all 17 rows of Table 6.3.1.6-1 | `pucchDemultiplex38212` | pass |
| Verilog (Verilator), PUSCH and PUCCH | MATLAB trace, all outputs in every cycle | pass, 203425 and 9220 cycles |

The comparison with 5G Toolbox leaves out CG-UCI and the run-over of the first hop, where the toolbox places the bits
differently from the text (see [ulsch_mux.md](ulsch_mux.md#where-the-text-and-other-implementations-differ)).
The test takes about nine minutes.

## Limitations

* One codeword, one soft value per cycle.
* The core does not check the configuration.
* CG-UCI has no counterpart in 5G Toolbox. It is checked against the multiplexer model only.
