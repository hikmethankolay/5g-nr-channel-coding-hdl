# Transport block CRC, code block segmentation and desegmentation

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clauses 5.2.2, 5.5, 6.2.1 to 6.2.3, 7.2.1 to 7.2.3 |
| Models | `src/selectBaseGraph38212.m`, `src/segmentConfig38212.m`, `src/segment38212.m`, `src/concatenate38212.m`, `src/cbgConfig38212.m` |
| HDL designs | `hdl/cb_segment_hdl.m` (transmit), `hdl/cb_desegment_hdl.m` (receive), both use `hdl/crcStep.m`. For retransmissions `hdl/cbg_select_hdl.m` (transmit), `hdl/cbg_merge_hdl.m` (receive), both use `hdl/cbgNext.m` |
| Verilog | `rtl/cb_segment_hdl/`, `rtl/cb_desegment_hdl/`, `rtl/cbg_select_hdl/`, `rtl/cbg_merge_hdl/` |
| Tests | `test/tModelsCrcSegPbch.m`, `test/tCbSegmentHdl.m`, `test/tCbgHdl.m` |

The configuration ports can also be computed in hardware, with [`sch_setup_hdl`](sch_setup.md).

## What it does

A transport block is the unit of data that the MAC layer hands over. It can be much longer than the
largest LDPC code block (8448 bits for base graph 1, 3840 for base graph 2). Transmit side:

1. Append a CRC to the whole transport block: CRC24A if A > 3824, otherwise CRC16.
2. If the result does not fit into one code block, cut it into C equal pieces and append a CRC24B to
   each. A single code block gets no CRC24B.
3. Pad every code block with filler bits up to K = 22 Zc or 10 Zc, the input length of the LDPC encoder.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/segmentation-dark.svg">
  <img alt="The transport block is cut into code blocks before the encoder and joined again after the decoder." src="../images/segmentation-light.svg">
</picture>

One code block (the TB CRC is only in the last one, the CB CRC only when C > 1):

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/code-block-dark.svg">
  <img alt="The last code block holds transport block bits, the transport block checksum, its own checksum and fillers. K' counts all but the fillers." src="../images/code-block-light.svg">
</picture>

## Configuration: computed in software

`segmentConfig38212(A, bgn)` does the divisions and the lifting size search, so the hardware has none.

| Field | Meaning | Port |
|---|---|---|
| `C` | number of code blocks | `c` |
| `K` | bits per code block with fillers | `k` |
| `Kp` | K', bits per code block without fillers | `kp` |
| `tb24` | true: CRC24A, false: CRC16 | `tb24` |
| `Zc` | lifting size | `zc` of the LDPC cores |

The base graph comes from `selectBaseGraph38212(A, R)`, where R is the code rate given by the MCS index.
Clause 5.2.2 only makes sense when the bits divide evenly into C blocks. Transport block sizes from
TS 38.214 do (checked for the 480 distinct
sizes in the test); for other sizes `segmentConfig38212` stops with an error. The cores do not check
their configuration ports.

## Ports

Both cores:

| Name | Width | Dir | Meaning |
|---|---|---|---|
| `clk`, `reset`, `clk_enable` | 1 | in | Clock, synchronous reset (active high), stall when 0 |
| `start` | 1 | in | While `idle` is 1: sample the configuration, begin a transport block |
| `c` | 8 | in | C |
| `k`, `kp` | 16 | in | K and K' |
| `tb24` | 1 | in | Transport block CRC type |
| `in_bit`, `in_valid` | 1 | in | Input bit, taken when `in_ready` is 1 |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Input bits are accepted |
| `out_bit`, `out_valid` | 1 | out | Output bit |
| `out_last` | 1 | out | Segmenter: last bit of each **code block**. Desegmenter: last bit of the **transport block** |
| `ce_out` | 1 | out | Copy of `clk_enable`, added by HDL Coder |

`cb_segment_hdl` takes the A transport block bits and sends C K bits, fillers as 0. `in_ready` is 0
while it inserts CRC and filler bits.

`cb_desegment_hdl` takes C K decoded bits and sends the A transport block bits. Its `in_ready` stays 1
from the cycle after `start` until the last bit, so the LDPC decoder, which cannot wait, may drive it
directly. Additional outputs:

| Name | Width | Meaning |
|---|---|---|
| `cb_done` | 1 | One-cycle pulse per code block, only when C > 1 |
| `cb_err` | 1 | Valid with `cb_done`: 1 means that this CRC24B failed |
| `tb_done` | 1 | One-cycle pulse per transport block |
| `tb_err` | 1 | Valid with `tb_done`: 1 means that the transport block CRC failed |

The data bits leave before the CRC result is known. The user of the data must wait for `tb_done`.

## Timing

Measured on the cycle-accurate MEX, without input gaps:

* An accepted input bit appears on `out_bit` one cycle later.
* `start` to the next `idle`: `C*K + 1` cycles for both cores. For A = 300 on base graph 1 (C = 1,
  K = 330) that is 331 cycles, for A = 8456 (C = 2, K = 4576) 9153 cycles.
* The next `start` is accepted in the first `idle` cycle.

## Connecting the segmenter to the LDPC encoder

The encoder works on one code block at a time and does not take input while it is busy. The segmenter is
stalled through `clk_enable` whenever it shows a bit that the encoder has not taken. The same valid
bit serves as the encoder's `start`, because the encoder ignores `start` when it is not idle.

```verilog
wire seg_ce = enc_ready | ~v;            // advance when the shown bit is taken, or none is shown
cb_segment_hdl seg (.clk(clk), .reset(reset), .clk_enable(seg_ce),
    .start(start), .c(c), .k(k), .kp(kp), .tb24(tb24), .in_bit(a), .in_valid(a_valid),
    .ce_out(), .idle(idle), .in_ready(in_ready), .out_bit(b), .out_valid(v), .out_last());
ldpc_encoder_hdl enc (.clk(clk), .reset(reset), .clk_enable(1'b1),
    .start(v), .bg2(bg2), .zc(zc), .in_bit(b), .in_valid(v),
    .ce_out(), .idle(), .in_ready(enc_ready), .out_bit(d), .out_valid(d_valid), .out_last(d_last));
```

Inputs of the segmenter (`start`, `a`) only count in cycles with `seg_ce = 1`: a transport block bit is
taken when `seg_ce & in_ready & a_valid`. `testChainRtl` simulates this wiring.

## Code block concatenation (clause 5.5)

After rate matching, the bits of all code blocks are placed one after the other. The model is one line,
`g = vertcat(f{:})`. In a serial stream where code blocks are processed in order, this is what
already happens on the wire, so it needs no hardware.

## Code block group retransmission

A long transport block may have more than 100 code blocks. When one is wrong, it is wasteful to send all
of them again. With code block groups (CBG) the blocks are divided into up to 2, 4, 6 or 8 groups, and the DCI
field CBGTI has one bit per group: 1 means that this group is sent. Clause 5.4.2.1 then sets the output
length E_r of all other blocks to 0.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/cbg-dark.svg">
  <img alt="The selector passes only the signalled groups. The merger combines the new blocks with the bits decoded before." src="../images/cbg-light.svg">
</picture>

* `cbg_select_hdl` drops the blocks of groups that are not signalled. The segmenter still has to run over the whole
  transport block, because the transport block CRC covers all of it.
* `cbg_merge_hdl` takes signalled blocks from the decoder and the others from a memory with the earlier result.
  Its output is the complete set of code blocks, so `cb_desegment_hdl` checks every CRC as usual. The memory
  is not part of the core. Write the output back to it for the next retransmission.
* For a first transmission without CBGTI leave both cores out, or set all bits of `cbgti` to 1.

`[sched, ports] = cbgConfig38212(C, N, cbgti)` computes the port values, with N the configured maximum number of
groups and `cbgti` the value of the N-bit field. `sched` goes into `ldpcRateMatchLengths`.

The grouping rule is in TS 38.214 V20.0.0 clauses 5.1.7.1 and 6.1.5.1: M = min(N, C) groups, the first mod(C, M) of them
with ceil(C/M) blocks and the others with floor(C/M), and group 0 at the MSB of CBGTI. `cbgScheduled38214` contains it.
The cores take the group sizes as inputs.

Ports of both cores, in addition to `clk`, `reset`, `clk_enable`, `ce_out`:

| Name | Width | Dir | Meaning |
|---|---|---|---|
| `start` | 1 | in | While `idle` is 1: sample the configuration |
| `c` | 8 | in | C, all code blocks of the transport block |
| `k` | 16 | in | K, only `cbg_merge_hdl` |
| `k1`, `k2`, `m1` | 8 | in | The first `m1` groups have `k1` blocks, the others `k2` |
| `cbgti` | 8 | in | CBGTI, left aligned: group 0 in bit 7 |
| `idle` | 1 | out | Ready for `start` |
| `out_bit`, `out_valid`, `out_last` | 1 | out | Output bits, `out_last` with the last bit of each code block |

| Core | Name | Dir | Meaning |
|---|---|---|---|
| `cbg_select_hdl` | `in_bit`, `in_valid`, `in_last` | in | Connect to the outputs of `cb_segment_hdl` |
| `cbg_select_hdl` | `in_ready` | out | 1 from the cycle after `start` until the last bit |
| `cbg_merge_hdl` | `new_bit`, `new_valid` | in | Bits of the LDPC decoder, taken when `new_ready` is 1 |
| `cbg_merge_hdl` | `old_bit`, `old_valid` | in | Bits of the blocks that are not sent, taken when `old_ready` is 1 |
| `cbg_merge_hdl` | `new_ready`, `old_ready` | out | Which of the two inputs is read now |

Both cores pass one bit per cycle and delay it by one cycle. Without gaps, `start` to the next `idle` takes
one cycle more than the number of bits of all C blocks (C = 3, K = 10: 31 cycles for the selector).

`cbg_select_hdl` can be started together with `cb_segment_hdl`. Stall both with `clk_enable = enc_ready | ~v`,
where `v` is `out_valid` of the selector. While `cbg_merge_hdl` reads the memory it does not take decoder bits, so
stall the decoder with `clk_enable = new_ready | ~dec_valid`.

## How it works

The segmenter has two CRC registers, one for the transport block and one for the current code block, and
a counter `n` of the bits sent in the current code block. The state (data, TB CRC, CB CRC, filler)
decides where the next bit comes from. It changes when `n` reaches the boundaries shown in the drawing
above. The transport block CRC bits are also covered by the last code block CRC.

The desegmenter compares the same counter with the same boundaries to decide whether a bit is data, CRC
or filler. A CRC is correct when the register is zero after its parity bits were fed in (see
[crc.md](crc.md)). Filler positions are ignored, whatever the decoder returns there.

## Example

Run in the project root:

```matlab
addpath src build test
A = 8456;  R = 0.6;                                  % transport block size and code rate
bgn = selectBaseGraph38212(A, R);
a = randi([0 1], A, 1);
[c, s] = segment38212(a, bgn);                       % c: K-by-C, fillers -1
fprintf('BG%d C=%d Zc=%d K=%d K''=%d\n', bgn, s.C, s.Zc, s.K, s.Kp);

cfg = {uint8(s.C), uint16(s.K), uint16(s.Kp), s.tb24};
clear cb_segment_hdl_mex cb_desegment_hdl_mex
Y = runBlocks(@cb_segment_hdl_mex, cfg, {a}, 5);     % transmit side
b = Y(Y(:,4) == 1, 3);
disp(isequal(b, max(c(:),0)))
Y = runBlocks(@cb_desegment_hdl_mex, cfg, {b}, 9);   % receive side
disp(isequal(Y(Y(:,4) == 1, 3), a))
fprintf('code block errors: %d %d, transport block error: %d\n', Y(Y(:,6)==1,7), Y(Y(:,8)==1,9));

[sched, p] = cbgConfig38212(s.C, 2, 1);              % 2 groups, CBGTI = 01: only the second is sent
clear cbg_select_hdl_mex
last = repmat((1:s.K).' == s.K, s.C, 1);
Y = runBlocks(@cbg_select_hdl_mex, p, {[b last]}, 5);
disp(isequal(Y(Y(:,4) == 1, 3), max(c(:,2),0)))
disp(ldpcRateMatchLengths(9600, 1, 2, sched).')      % E_r for G = 9600, one layer, QPSK
```

Output:

```text
BG1 C=2 Zc=208 K=4576 K'=4264
   1
   1
code block errors: 0 0, transport block error: 0
   1
           0        9600
```

Rebuild the MEX files and the Verilog with

```text
matlab -batch "addpath tools; x = {false,uint8(0),uint16(0),uint16(0),false,false,false}; buildCore('cb_segment_hdl',x); buildCore('cb_desegment_hdl',x)"
matlab -batch "addpath tools; u = uint8(0); buildCore('cbg_select_hdl', {false,u,u,u,u,u,false,false,false}); buildCore('cbg_merge_hdl', {false,u,uint16(0),u,u,u,u,false,false,false,false})"
```

## Verification

| Check | Reference | Result |
|---|---|---|
| Base graph, C, Zc, K, fillers, CRC length for 1520 (size, rate) pairs from `nrTBS` | `nrDLSCHInfo` | pass |
| Base graph limits A = 292/293, 3824/3825, R = 0.67, 0.25 | clause 7.2.2 | pass |
| Code block contents, 146 (size, base graph) cases | `nrCRCEncode`, `nrCodeBlockSegmentLDPC` | pass |
| `cb_segment_hdl`, 64 transport blocks back to back, A = 1 to 1277992, C up to 152, random input gaps | `segment38212` | pass |
| `cb_desegment_hdl`, the same blocks twice: clean, and with one wrong bit and random fillers | transport block, expected CRC flags | pass |
| `cb_segment_hdl` Verilog (Verilator), 18 transport blocks | MATLAB trace, all outputs in every cycle | pass, 77842 cycles |
| `cb_desegment_hdl` Verilog (Verilator), 36 transport blocks | MATLAB trace, all outputs in every cycle | pass, 155962 cycles |
| Segmenter driving `ldpc_encoder_hdl`, 6 transport blocks (MEX) | `encode38212` | pass |
| Segmenter driving `ldpc_encoder_hdl` in Verilog, wiring above, A = 8456 | `encode38212` | pass, 27456 bits |
| `cbgConfig38212`, 5 cases | groups worked out by hand from the rule in TS 38.214 | pass |
| `cbg_select_hdl` and `cbg_merge_hdl`, 200 transport blocks each, C up to 255, random groups and gaps | list of scheduled blocks, original bits | pass |
| The same two cores in Verilog (Verilator), 40 transport blocks | MATLAB trace, all outputs in every cycle | pass, 6582 and 7487 cycles |
| Retransmission: segmenter, selector, LDPC encoder, LDPC decoder, merger, desegmenter (MEX), C = 5, two wrong blocks in the memory, no channel noise | transport block, all CRCs correct | pass |

## Limitations

* One bit per cycle, one transport block at a time, at most 255 code blocks.
* The connection from `ldpc_decoder_hdl` to `cb_desegment_hdl` was tested with the MEX models
  (`test/tLinkHdl.m`), not as connected Verilog.
* The memory for earlier decoded bits is outside the cores.
* The two CBG cores have not been tested as connected Verilog, and no clock rate is given for them here.
* The Verilog of the segmenter and the desegmenter has been simulated and synthesized, see [FPGA results](../fpga.md). It has not run on an FPGA.
