# Verification

## The chain of evidence

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/evidence-dark.svg">
  <img alt="Five comparisons connect the specification with the routed FPGA netlist." src="images/evidence-light.svg">
</picture>

Each arrow answers one question:

1. **Are the tables right?** They are read from the Word file of the specification by script. The script checks the structure, for
   example the number of entries and the identity part of the base graphs. The comparison with the
   toolbox then covers every entry that affects the output.
2. **Is the model right?** It is compared with 5G Toolbox, which was written by other people, with
   the equations of the specification, or, where neither exists, with values worked out by hand from the text.
3. **Is the HDL design right?** It must give the same result as the model, for all sizes or a wide
   random selection, with random gaps at the input and blocks directly after each other.
4. **Is the Verilog right?** `tools/rtlCheck.m` records all inputs and outputs of the HDL design in
   every cycle, replays the inputs on the Verilog in Verilator, and compares every output in every cycle.

5. **Does it survive the FPGA tools?** `tools/gateCheck.sh` places and routes the core and replays the same vectors on the
   resulting netlist.

## Run it

```bash
matlab -batch "addpath tools; testAll"
```

Use this command and not `runtests('test')`, which finds no tests here and still reports success.

## Results: complete chains

`test/tLinkHdl.m` connects the hardware models with a noisy channel in between. The data chain is
segmentation, LDPC encoder, rate matching, rate recovery, LDPC decoder and desegmentation. The control
chain is polar encoder, rate matching, rate recovery and polar decoder.

| Case | Result |
|---|---|
| 4 transport blocks of 24 to 8456 bits, both base graphs, 1 and 2 code blocks, Qm 2, 4, 6, with noise | recovered without error, CRC flags clear |
| 5 control messages of 20 to 500 bits (DCI, BCH and UCI formats), with noise | recovered without error, CRC correct |
| Data on a very noisy channel | transport block CRC reports the error |

More chains, also with noise, are in other test files:

| Test file | Chain | Result |
|---|---|---|
| `tPuschChain.m` | uplink data, HARQ-ACK and both CSI parts through every core of the PUSCH, from bits to bits; 8 transmissions, with and without hopping | all bits correct, all CRCs good |
| `tPuschChain.m` | the same on a very noisy channel | every CRC reports the error |
| `tPuschChain.m`, `tUciPucch.m` | uplink control on PUCCH | all bits correct |
| `tSidelinkChain.m` | sidelink control, broadcast and data | all bits correct |

## Results: connected Verilog

`test/tChainRtl.m` wires the generated Verilog of encoder, rate matching, rate recovery and decoder output to input
(`test/chain_tb.sv`) and adds noise in the middle. The decoder must return exactly the bits that went into the encoder.
A bit that arrives while the next core is not ready counts as an error.

| Chain | Blocks | Result |
|---|---|---|
| LDPC, both base graphs, Zc 2 to 384, Qm 1 to 10, rv 0 and 3 | 8 | pass, no lost bits |
| Polar, DCI, BCH and UCI settings, K 20 to 1000, E 60 to 8192 | 9 | pass, no lost bits |

## Results: Verilog and routed netlist against MATLAB, cycle by cycle

All outputs are compared in every cycle. The routed netlist is simulated without delays; the timing is proven by the static timing
analysis in [FPGA results](fpga.md).

<!-- rtl table -->
| Core | Verilog: cycles compared | Routed netlist: cycles compared | Mismatches |
|---|---|---|---|
| `crc_hdl` | 52865 | 52865 | 0 |
| `cb_segment_hdl` | 77842 | 77842 | 0 |
| `cb_desegment_hdl` | 155962 | 155962 | 0 |
| `ldpc_encoder_hdl` | 447783 | 447783 | 0 |
| `ldpc_decoder_hdl` | 176250 | 176250 | 0 |
| `ldpc_ratematch_hdl` | 206162 | 206162 | 0 |
| `ldpc_raterecover_hdl` | 305000 | 305000 | 0 |
| `pbch_payload_hdl` | 138030 | 138030 | 0 |
| `polar_encoder_hdl` | 77565 | 68633 | 0 |
| `polar_ratematch_hdl` | 24054 | 22856 | 0 |
| `polar_raterecover_hdl` | 66954 | 31151 | 0 |
| `polar_decoder_hdl` | 246067 | 246067 | 0 |
| `small_block_encoder_hdl` | 9445 | 9445 | 0 |
| `small_block_decoder_hdl` | 93409 | 93409 | 0 |
| `ulsch_mux_hdl` | 239358 | 229524 | 0 |
| `field_packer_hdl` | 120802 | 120802 | 0 |
| `slsch_mux_hdl` | 50489 | 50489 | 0 |
| `wus_encoder_hdl` | 20776 | 20776 | 0 |
| `slsch_demux_hdl` | 59626 | 59626 | 0 |
| `wus_decoder_hdl` | 190428 | 190428 | 0 |
| `dci_crc_hdl` | 418 | 418 | 0 |
| `uci_segment_hdl` | 7176 | 7176 | 0 |
| `uci_desegment_hdl` | 14357 | 7182 | 0 |
| `pbch_payload_rx_hdl` | 140808 | 140808 | 0 |
| `cbg_select_hdl` | 6582 | 6582 | 0 |
| `cbg_merge_hdl` | 7487 | 7487 | 0 |
| `harq_buffer_hdl` | 42154 | 42154 | 0 |
| `uci_concat_hdl` | 68055 | 68055 | 0 |
| `ulsch_demux_hdl` | 212645 | 9220 | 0 |
| `sch_setup_hdl` | 37802 | 37802 | 0 |
| `sci2_setup_hdl` | 38339 | 38339 | 0 |
| `polar_decoder_setup_hdl` | 33186 | 33186 | 0 |
| `pucch_setup_hdl` | 9642 | 9642 | 0 |
| `uci_pusch_setup_hdl` | 130076 | 130076 | 0 |
| `ulsch_mux_setup_hdl` | 99603 | 99603 | 0 |
<!-- end rtl table -->

The comparison of each model with 5G Toolbox is in the *Verification* section of its block page.

## How strong is the evidence?

| Part | Reference | Strength |
|---|---|---|
| CRC, segmentation, LDPC, polar and small block codes, rate matching, PBCH | 5G Toolbox, written by other people | strong |
| Coding tables | read by script, structure checked, used in the comparison above | strong |
| UL-SCH and UCI multiplexing and lengths | 5G Toolbox, and a second literal transcription of the clause | strong, except for CG-UCI, UTO-UCI and UEIRI |
| Setup cores | the models in `src/`, over corner cases and thousands of random configurations | as strong as the model in the rows above |
| Field lists of DCI, CSI and SCI messages | values worked out by hand from the same text | **weaker**: a misreading could be in the function and in the expected value |
| Rules from TS 38.211, 38.213 and 38.214 | hand-worked values, 5G Toolbox for a few | **weaker** |
| Wake-up signal | hand-worked values, 5G Toolbox for the small block code inside | **weaker** for the second bit block |

## What is not verified

* No core has run on a physical FPGA.
* The netlist simulation has no delays.
* Only encoder, rate matching, rate recovery and decoder are connected as Verilog, and the polar decoder also with its setup
  core. The other chains, and the other setup cores with their data cores, use the compiled MATLAB designs.
* Error rates were measured with a few hundred to a few thousand blocks per point. Very low error rates,
  and a possible error floor, were not measured.
* The specification contains no test vectors. 5G Toolbox is the only external reference.
* Special cases where this project follows the text and the toolbox does something else, or where the text gives no
  rule, are listed on the pages of the [UL-SCH multiplexer](blocks/ulsch_mux.md#limitations) and of
  [UCI on PUSCH](blocks/uci_pusch.md#limitations).
* The wake-up receiver always returns a message, also for pure noise. The 3GPP documents define no detection threshold.
* Invalid configuration values are tested only for the setup cores. The data cores do not check them.
