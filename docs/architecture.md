# Architecture

## Two descriptions of every block

| | Reference model (`src/`) | HDL design (`hdl/`) |
|---|---|---|
| Written for | reading next to the specification | HDL Coder |
| One call | processes one whole block | is one clock cycle |
| State | none | registers in `persistent` variables |
| Checked against | 5G Toolbox, equations and hand-worked values of the specification | the reference model |

Only the HDL designs are converted to Verilog. The models exist so that "correct" is defined by code
that is short enough to review.

## Interface shared by all cores

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/interface-timing-dark.svg">
  <img alt="Start is accepted while idle is high. Input values are taken while in_valid and in_ready are high. Later the output follows, and out_last marks its end." src="images/interface-timing-light.svg">
</picture>

* A block starts in a cycle where `idle` and `start` are both 1. Configuration ports are sampled then.
* An input value is taken in every cycle where `in_valid` and `in_ready` are both 1.
* Outputs have no "ready". To wait for a slow consumer, drive `clk_enable` low. This freezes the core.
* `reset` is synchronous and active high. Hold it for at least one clock edge.

Some cores add ports. The table on the block page is always the reference.

## What software does and what hardware does

Most cores work with ready-made numbers on their configuration ports, for example the lifting size or the starting position
in the buffer. These numbers follow from the scheduling and need divisions and table searches. There are two ways to get them,
and both give the same values:

* **Setup cores**, which end in `_setup_hdl`. They compute the ports in hardware from plain scheduling values.
* **Functions in `src/`**, for example `segmentConfig38212`. Use them when a processor sits next to the FPGA.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/setup-cores-dark.svg">
  <img alt="The scheduler gives a few plain numbers to a setup core. It computes the ports of the data cores, for all code blocks one after the other." src="images/setup-cores-light.svg">
</picture>

| Setup core | Computes the ports of |
|---|---|
| `sch_setup_hdl` | Segmentation, code block groups, LDPC coding and LDPC rate matching |
| `polar_decoder_setup_hdl` | Polar list decoder: the role of every bit position |
| `uci_pusch_setup_hdl` | Lengths of control information on PUSCH |
| `ulsch_mux_setup_hdl` | Uplink multiplexer and demultiplexer on PUSCH |
| `pucch_setup_hdl` | Lengths on PUCCH, and the multiplexer there |
| `sci2_setup_hdl` | Second-stage SCI and the sidelink multiplexer |

A setup core samples its inputs with `start` while `idle` is high. `done` is high for one cycle when the result is there, and
the outputs stay until the next start. If `err` is 1, the configuration is not possible or not supported. Some cores then
show *rows*, one configuration per code block or symbol. `out_valid` marks a row, and `next` takes it:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/setup-timing-dark.svg">
  <img alt="After start the core computes. Done marks the result. Cores with rows then show one row at a time, and next takes it." src="images/setup-timing-light.svg">
</picture>

Control messages follow the same split. Software decides which fields a message has and what they contain, for example with
`dciFormat0_1`. `packerWords38212` cuts them into words, and `field_packer_hdl` serializes them. From there on everything is
bit processing in cores:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/control-chain-dark.svg">
  <img alt="Software chooses the fields of a message. Cores then turn them into bits, add a checksum, encode them and fit them to the radio resources." src="images/control-chain-light.svg">
</picture>

## From MATLAB to Verilog

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/design-flow-dark.svg">
  <img alt="Tables are read from the 3GPP document. Models and hardware designs use them, and each result is compared with an independent one." src="images/design-flow-light.svg">
</picture>

The *MEX* file is the HDL design compiled to machine code. It behaves exactly like the MATLAB function
and is fast enough to simulate many blocks cycle by cycle.

## Names

| Ending | Meaning |
|---|---|
| `38212` | Model of a clause of TS 38.212 |
| `38211`, `38213`, `38214` | Short rule of another specification that TS 38.212 refers to |
| `_hdl` | Hardware design, same name as the Verilog module |

## Repository layout

| Folder | Content | Edit by hand? |
|---|---|---|
| `src/` | Reference models and configuration helpers | yes |
| `hdl/` | HDL designs | yes, except the generated table functions |
| `rtl/` | Generated Verilog, one folder per core | **no**, run `buildAll` |
| `test/` | Tests (`t*.m`), drivers (`run*.m`), error rate scripts | yes |
| `tools/` | Table extraction, build, RTL check, synthesis script | yes |
| `data/` | Tables extracted from the specification | **no**, run the extraction scripts |
| `docs/` | Documentation | yes |
| `specs/` | Your copy of the 3GPP documents, not in version control. Only needed to extract tables again | **no** |
| `build/` | MEX files and intermediate results, not in version control | **no** |
