# 5G NR channel coding in MATLAB and Verilog

The multiplexing and channel coding specification of 5G, 3GPP **TS 38.212** (version 20.0.0, Release 20), as readable
MATLAB models, HDL designs written in MATLAB, and the Verilog that HDL Coder generates from them. It covers data (LDPC),
control and broadcast (polar and small block codes), sidelink and the wake-up signal, for the transmitter and the receiver.

* **Checked models.** Compared with the MathWorks 5G Toolbox where it has the function, otherwise with values worked out
  from the specification.
* **Checked Verilog.** Every core is compared with its MATLAB design in every clock cycle.
* **Tables by script.** The coding tables are read from the 3GPP document by script.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/which-code-dark.svg">
  <img alt="User data uses LDPC codes, control messages of 12 bits or more and broadcast use polar codes, and very short control messages use small block codes." src="docs/images/which-code-light.svg">
</picture>

## Hardware cores

Each core has a MATLAB design in `hdl/` and generated Verilog in `rtl/`. "Receiver" means that the specification does not
define the block, so the algorithm is a choice of this project.

### Data channels: LDPC

| Core | Does | Clause | Docs |
|---|---|---|---|
| `crc_hdl` | CRC generator and checker, 6 polynomials | 5.1 | [page](docs/blocks/crc.md) |
| `cb_segment_hdl` | Cuts a transport block into code blocks, adds CRCs | 5.2.2, 6.2.1 | [page](docs/blocks/segmentation.md) |
| `ldpc_encoder_hdl` | **LDPC encoder**, all 102 codes | 5.3.2 | [page](docs/blocks/ldpc_encoder.md) |
| `ldpc_ratematch_hdl` | LDPC rate matching | 5.4.2 | [page](docs/blocks/ldpc_ratematch.md) |
| `ldpc_raterecover_hdl` | Rate recovery with HARQ combining, one code block | receiver | [page](docs/blocks/ldpc_raterecover.md) |
| `harq_buffer_hdl` | Soft buffer for many code blocks and HARQ processes | receiver | [page](docs/blocks/harq_buffer.md) |
| `ldpc_decoder_hdl` | **LDPC decoder**, layered min-sum | receiver | [page](docs/blocks/ldpc_decoder.md) |
| `cb_desegment_hdl` | Joins code blocks, checks CRCs | receiver | [page](docs/blocks/segmentation.md) |
| `cbg_select_hdl`, `cbg_merge_hdl` | Retransmission of single code block groups | 5.4.2.1, receiver | [page](docs/blocks/segmentation.md) |

### Control and broadcast: polar and small block codes

| Core | Does | Clause | Docs |
|---|---|---|---|
| `polar_encoder_hdl` | Polar encoder | 5.3.1 | [page](docs/blocks/polar_encoder.md) |
| `polar_ratematch_hdl` | Polar rate matching | 5.4.1 | [page](docs/blocks/polar_ratematch.md) |
| `polar_raterecover_hdl` | Polar rate recovery | receiver | [page](docs/blocks/polar_raterecover.md) |
| `polar_decoder_hdl` | CRC-aided list decoder, list size 4 | receiver | [page](docs/blocks/polar_decoder.md) |
| `small_block_encoder_hdl`, `small_block_decoder_hdl` | Codes for 1 to 11 bits | 5.3.3, 5.4.3 | [page](docs/blocks/small_block_codes.md) |
| `field_packer_hdl` | Message fields to bits, for every DCI, UCI and SCI format | 6.3, 7.3, 8.3 | [page](docs/blocks/field_packer.md) |
| `dci_crc_hdl` | DCI CRC with RNTI scrambling | 7.3.2 | [page](docs/blocks/dci_crc.md) |
| `pbch_payload_hdl`, `pbch_payload_rx_hdl` | PBCH payload, transmitter and receiver | 7.1.1 to 7.1.3 | [page](docs/blocks/pbch_payload.md) |

### Uplink control and data together

| Core | Does | Clause | Docs |
|---|---|---|---|
| `uci_segment_hdl`, `uci_concat_hdl` | Segmentation, CRC and joining of uplink control | 5.2.1, 5.5 | [page](docs/blocks/uci_segmentation.md) |
| `uci_desegment_hdl` | Joins received blocks, checks the CRC | receiver | [page](docs/blocks/uci_receive.md) |
| `ulsch_mux_hdl` | Multiplexes data and control, PUSCH and PUCCH | 6.2.7, 6.3.1.6 | [page](docs/blocks/ulsch_mux.md) |
| `ulsch_demux_hdl` | Separates them again | receiver | [page](docs/blocks/ulsch_demux.md) |

### Setup: configuration ports from scheduling values

These cores do the calculations that otherwise a processor does with the functions in `src/`, see
[Architecture](docs/architecture.md#what-software-does-and-what-hardware-does).

| Core | Does | Clause | Docs |
|---|---|---|---|
| `sch_setup_hdl` | Segmentation, code block groups, LDPC rate matching | 5.2.2, 5.4.2, 6.2, 7.2 | [page](docs/blocks/sch_setup.md) |
| `polar_decoder_setup_hdl` | Bit roles for the polar list decoder | 5.3.1, 5.4.1 | [page](docs/blocks/polar_decoder_setup.md) |
| `uci_pusch_setup_hdl` | Lengths of control information on PUSCH | 6.3.2.4 | [page](docs/blocks/uci_pusch_setup.md) |
| `ulsch_mux_setup_hdl` | Rows of the uplink multiplexer on PUSCH | 6.2.7 | [page](docs/blocks/ulsch_mux_setup.md) |
| `pucch_setup_hdl` | Lengths and multiplexer rows on PUCCH | 6.3.1.4, 6.3.1.6 | [page](docs/blocks/pucch_setup.md) |
| `sci2_setup_hdl` | Second-stage SCI on the sidelink | 8.4.4 | [page](docs/blocks/sci2_setup.md) |

### Sidelink and wake-up signal

| Core | Does | Clause | Docs |
|---|---|---|---|
| `slsch_mux_hdl`, `slsch_demux_hdl` | Multiplexes sidelink control and data, and separates them | 8.2.1, 8.4.5 | [page](docs/blocks/sidelink.md) |
| `wus_encoder_hdl`, `wus_decoder_hdl` | Wake-up information, transmitter and receiver | 7.4 | [page](docs/blocks/wakeup.md) |

## Message formats (MATLAB models)

Which fields a control message has, and how wide they are, depends on dozens of network parameters. In a product software
decides this, so these parts are MATLAB functions. `field_packer_hdl` turns their result into bits.

| Messages | Clause | Docs |
|---|---|---|
| Downlink control, DCI formats 0_0, 1_0, 2_0 to 2_9, 3_0 to 3_2, 4_0 to 4_2, size alignment | 7.3.1 | [page](docs/blocks/dci_formats.md) |
| Downlink control, DCI formats 0_1 to 0_3 and 1_1 to 1_3 | 7.3.1 | [page](docs/blocks/dci_formats_scheduling.md) |
| Uplink control on PUCCH: HARQ-ACK, SR, CSI reports | 6.3.1 | [page](docs/blocks/uci_pucch.md) |
| Uplink control on PUSCH: also CG-UCI, UTO-UCI, UEIRI | 6.3.2 | [page](docs/blocks/uci_pusch.md) |
| Sidelink control, SCI formats 1-A, 1-B, 2-A to 2-D | 8.3, 8.4 | [page](docs/blocks/sidelink.md) |

## Quick start

**Only MATLAB** (no build, about a minute). In the project folder:

```matlab
addpath src
c = randi([0 1], 22*64, 1);                          % 1408 data bits
d = encode38212(c, 1);                               % LDPC encoder, base graph 1
y = 1 - 2*d + 0.8*randn(size(d));                    % noisy channel
llr = max(min(round(4*y),31),-31);                   % 6-bit soft values
[bits, ok] = decode38212(llr, 1, 10);                % LDPC decoder, up to 10 iterations
isequal(bits, c)                                     % 1: all errors corrected
```

**Only Verilog.** Copy a folder such as `rtl/ldpc_encoder_hdl/` into your FPGA project. The
[encoder page](docs/blocks/ldpc_encoder.md#usage-example) has an instantiation template.

**Everything** (needs MATLAB Coder, HDL Coder, 5G Toolbox and Verilator 5.046):

```bash
matlab -batch "addpath tools; buildAll"              # MEX and Verilog of every core
matlab -batch "addpath tools; testAll"               # all tests
```

New here? The [getting started guide](docs/getting-started.md) explains each step and its expected output.

## Where the blocks fit

The data path. The control path has the same shape with the polar cores.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/data-chain-dark.svg">
  <img alt="The transmitter segments, encodes and rate matches the data. After the radio channel the receiver undoes each step in reverse order." src="docs/images/data-chain-light.svg">
</picture>

All cores share one simple streaming interface: configure with `start`, stream values in with
`valid`/`ready`, receive a stream with `valid`/`last`. See [Architecture](docs/architecture.md).

## Documentation

| Read this | If you want to |
|---|---|
| [Getting started](docs/getting-started.md) | install, build, test and use the project step by step |
| [Background](docs/background.md) | understand 5G channel coding, LDPC and polar codes from zero |
| [Architecture](docs/architecture.md) | know the interface, the design flow and the folders |
| [Verification](docs/verification.md) | see what is proven, how, and what is not |
| [FPGA results](docs/fpga.md) | know size and clock rate, or place and route a core |
| [Development guide](docs/development.md) | change a block or add one |
| [Troubleshooting](docs/troubleshooting.md) | fix a problem |
| [Contributing](CONTRIBUTING.md) | send a change |

## Limitations

* The cores move one bit or one soft value per clock cycle. They are built for clarity and correctness,
  not for the peak data rate of a base station.
* The data cores do not check their configuration ports. The setup cores do, and so do the helpers in `src/`.
* `ulsch_mux_setup_hdl` rejects one case of frequency hopping, where control information of the first hop needs more room than
  this hop has. Use `ulschMuxConfig38212` there, see its [page](docs/blocks/ulsch_mux_setup.md#overrun-of-the-first-hop).
* Modulation, scrambling and mapping to radio resources belong to TS 38.211 and are not cores. A few rules of TS 38.211,
  38.213 and 38.214 that TS 38.212 needs are MATLAB functions. Their names end in the number of the document.
* 5G Toolbox has no functions for the DCI, CSI and sidelink field lists. They were checked only against values worked out by hand from
  the specification, see [Verification](docs/verification.md#what-is-not-verified).
* The cores were placed and routed for one FPGA and simulated as netlists, but never run on a physical FPGA.
* Tested only with MATLAB R2026b and Verilator 5.046 on Linux.

## License

[MIT](LICENSE.md).

This is an independent implementation. It is not certified by or connected to 3GPP, ETSI or MathWorks.
The 3GPP specifications are copyrighted and not included. 5G technology, including LDPC and polar coding,
is covered by patents. Using this code does not give you a licence to them.

The files in `rtl/` were generated with MathWorks HDL Coder. Some MathWorks licences, for example
academic ones, limit how generated code may be used. If you regenerate them, check the terms of your
own licence.
