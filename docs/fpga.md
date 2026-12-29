# FPGA results

## Size and clock rate

Vivado 2026.1, **placed and routed** out of context for a Zynq UltraScale+ `xczu7ev-ffvc1156-2-e`, clock constraint
5 ns (200 MHz). Every core in the table meets it, for setup and hold.

<!-- fpga table -->
| Core | LUTs | Registers | Block RAM (36 kbit) | DSP | Clock after routing |
|---|---|---|---|---|---|
| `crc_hdl` | 64 | 49 | 0 | 0 | 744 MHz |
| `cb_segment_hdl` | 269 | 119 | 0 | 0 | 289 MHz |
| `cb_desegment_hdl` | 241 | 121 | 0 | 0 | 306 MHz |
| `ldpc_encoder_hdl` | 8269 | 4218 | 7.5 | 0 | 247 MHz |
| `ldpc_decoder_hdl` | 69109 | 55753 | 82.5 | 0 | 205 MHz |
| `ldpc_ratematch_hdl` | 388 | 376 | 1 | 0 | 383 MHz |
| `ldpc_raterecover_hdl` | 512 | 460 | 8 | 0 | 321 MHz |
| `pbch_payload_hdl` | 204 | 142 | 0 | 0 | 336 MHz |
| `polar_encoder_hdl` | 892 | 628 | 1 | 0 | 311 MHz |
| `polar_ratematch_hdl` | 517 | 222 | 0 | 0 | 387 MHz |
| `polar_raterecover_hdl` | 568 | 287 | 0.5 | 0 | 345 MHz |
| `polar_decoder_hdl` | 3654 | 942 | 3 | 0 | 272 MHz |
| `small_block_encoder_hdl` | 126 | 100 | 0 | 0 | 559 MHz |
| `small_block_decoder_hdl` | 1219 | 1430 | 0 | 0 | 320 MHz |
| `ulsch_mux_hdl` | 313 | 232 | 0 | 0 | 322 MHz |
| `field_packer_hdl` | 115 | 41 | 0 | 0 | 478 MHz |
| `slsch_mux_hdl` | 75 | 60 | 0 | 0 | 611 MHz |
| `wus_encoder_hdl` | 177 | 107 | 0 | 0 | 396 MHz |
| `slsch_demux_hdl` | 111 | 114 | 0 | 0 | 460 MHz |
| `wus_decoder_hdl` | 1398 | 1563 | 0 | 0 | 309 MHz |
| `dci_crc_hdl` | 38 | 53 | 0 | 0 | 949 MHz |
| `uci_segment_hdl` | 160 | 50 | 0 | 0 | 350 MHz |
| `uci_desegment_hdl` | 114 | 53 | 0 | 0 | 372 MHz |
| `pbch_payload_rx_hdl` | 207 | 144 | 0 | 0 | 329 MHz |
| `cbg_select_hdl` | 80 | 68 | 0 | 0 | 578 MHz |
| `cbg_merge_hdl` | 90 | 100 | 0 | 0 | 418 MHz |
| `harq_buffer_hdl` | 413 | 92 | 48 | 0 | 203 MHz |
| `uci_concat_hdl` | 83 | 43 | 0 | 0 | 420 MHz |
| `ulsch_demux_hdl` | 300 | 244 | 0 | 0 | 448 MHz |
| `sch_setup_hdl` | 976 | 764 | 0 | 1 | 345 MHz |
| `sci2_setup_hdl` | 629 | 469 | 0 | 2 | 395 MHz |
| `polar_decoder_setup_hdl` | 703 | 284 | 1.5 | 0 | 278 MHz |
| `pucch_setup_hdl` | 818 | 531 | 0 | 0 | 226 MHz |
| `uci_pusch_setup_hdl` | 1810 | 1228 | 0 | 1 | 251 MHz |
| `ulsch_mux_setup_hdl` | 1424 | 1022 | 0 | 0 | 223 MHz |
<!-- end fpga table -->

How to read the table:

* *Out of context* means one core alone, without pins. Paths from outside into the core are not timed. In a full design with other
  logic the clock can be lower.
* The tool stops optimizing when the 200 MHz are reached, so the clock column is not the limit of the design.
* The values of very small cores are only arithmetic: the clock network of the device limits the real clock to less.
* Synthesis alone, without routing, is too optimistic. For example, it estimated 328 MHz for the LDPC encoder.

**Why this device?** It is a mid-size part, common on evaluation boards such as the ZCU106. The Verilog contains
nothing special to it.

The LDPC decoder is by far the largest core, because it processes 384 rows at once. It uses about 30 %
of the LUTs of this device and does not fit into small devices.

## Data rate

The cores move one bit or soft value per cycle, so the rate follows from the cycle counts on the block
pages. Calculated for the largest block of base graph 1 (8448 information bits) at 200 MHz:

| Core | Cycles per block | Information bit rate |
|---|---|---|
| LDPC encoder | 34156 | 49 Mbit/s |
| LDPC decoder, 10 iterations | 48398 | 35 Mbit/s |
| LDPC decoder, 5 iterations | 41098 | 41 Mbit/s |

In both cores most of the time goes into the serial input and output. The first step to a faster
version would be wider input and output words, not a faster computation.

## Place and route a core yourself

From the project folder, after the tests of the core have run:

```bash
VIVADO=/path/to/Vivado/bin tools/gateCheck.sh ldpc_encoder_hdl
```

The script places and routes the core and then replays the test vectors of the core on the routed netlist in the Vivado
simulator. The lines start with `ROUTED`, and the last one must be `GATE_PASS`. Another device and clock period can follow the core
name: `tools/gateCheck.sh ldpc_encoder_hdl xczu7ev-ffvc1156-2-e 5`. Small cores take one to two minutes, the LDPC decoder much
longer. Reports are in `build/<core>/impl/`.

The free Vivado simulator stops at 50000 instances, and the LDPC decoder has about 176000. For this core use Verilator:

```bash
SIM=verilator VIVADO=/path/to/Vivado/bin tools/gateCheck.sh ldpc_decoder_hdl
```

This replaces the Xilinx models that Verilator cannot read by the ones in `tools/gate_models.v`. They use about 4 GB for the decoder and cover only the memory modes
that the decoder needs. Any other mode ends with `GATE_FAIL`. `REUSE=1` in front of the command skips place and route and only
simulates again.

For a quick estimate without placement:

```bash
vivado -mode batch -source tools/synth.tcl -tclargs ldpc_encoder_hdl xczu7ev-ffvc1156-2-e 5
```

The Verilog contains no vendor primitives, so other tools should accept it as well.

## Using several cores together

* Every submodule carries the name of its core, so all folders of `rtl/` can be in one project.
* All cores run on one clock with a synchronous reset.
* The cores have no `out_ready`. When the next core can be busy, stop the sending core with its
  `clk_enable`. The [segmentation page](blocks/segmentation.md#connecting-the-segmenter-to-the-ldpc-encoder)
  shows the wiring for the LDPC encoder.
* The rate recovery needs its receiver to be waiting: start `ldpc_decoder_hdl` before the first output.
