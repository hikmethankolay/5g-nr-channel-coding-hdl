# DCI CRC attachment with RNTI scrambling

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clause 7.3.2 |
| Model | `src/dciCrc38212.m` |
| HDL design | `hdl/dci_crc_hdl.m` (uses `hdl/crcStep.m`) |
| Verilog | `rtl/dci_crc_hdl/dci_crc_hdl.v` |
| Test | `test/tDciCrcHdl.m` |

## What it does

It appends a CRC24C to the DCI payload. Two things differ from an ordinary CRC:

* 24 ones are put in front of the payload for the calculation. They are not sent. Without them, extra
  zeros at the start of a message would not change the CRC.
* The last 16 of the 24 parity bits are xored with the RNTI, a 16-bit identity. A phone removes its own RNTI
  and checks the CRC. It only matches if the message was for that RNTI.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/dci-crc-dark.svg">
  <img alt="The payload passes through while the checksum is computed. The RNTI is mixed into its last 16 bits." src="../images/dci-crc-light.svg">
</picture>

## Ports

| Name | Width | Dir | Meaning |
|---|---|---|---|
| `clk`, `reset`, `clk_enable` | 1 | in | Clock, synchronous reset (active high), stall when 0 |
| `start` | 1 | in | While `idle` is 1: sample `rnti` |
| `rnti` | 16 | in | RNTI value |
| `in_bit`, `in_valid` | 1 | in | Payload bit, taken when `in_ready` is 1 |
| `in_last` | 1 | in | Marks the last payload bit |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Input bits are accepted, stays 1 until the last bit |
| `out_bit`, `out_valid` | 1 | out | Payload, then 24 parity bits |
| `out_last` | 1 | out | Last parity bit |
| `ce_out` | 1 | out | Copy of `clk_enable`, added by HDL Coder |

## Timing

Measured without input gaps: an input bit appears on the output one cycle later. `start` to the next `idle`
takes `A + 25` cycles for A payload bits (A = 39: 64 cycles).

## Connecting the neighbours

* Input: `field_packer_hdl` outputs `out_bit`, `out_valid`, `out_last` connect to `in_bit`, `in_valid`,
  `in_last`. Pulse `start` before the first field.
* Output: `polar_encoder_hdl` with `k = A + 24`, `nmax10 = 0`. It takes no input until it is started and while it
  is busy. Stall the CRC core and the packer with `clk_enable = enc_in_ready | ~out_valid`, and connect
  `out_valid` to both `start` and `in_valid` of the encoder. [segmentation.md](segmentation.md) shows the
  same wiring in Verilog.

## Receive side

No separate core is needed. `polar_decoder_hdl` does the reverse of this block when `crc_sel` = 3:

1. Give it the RNTI to look for at `rnti`, and `k = A + 24`.
2. It starts the CRC with 24 ones, removes the RNTI from the last 16 parity bits and compares.
3. `crc_ok` = 1 with the last output bit: the message is for this RNTI. `crc_ok` = 0: it was for somebody
   else, had another size, or was damaged. A phone tries again with its next RNTI or size.
4. The first A output bits are the payload. The other 24 are parity bits, still scrambled with the RNTI.
   Drop them, then split the payload with `unpackFields38212`.

`testReceive` in `test/tDciCrcHdl.m` shows all steps, from the codeword to the field values. The ports are
described in [polar_decoder.md](polar_decoder.md).

## Example

Run in the project root:

```matlab
addpath src build test
f = dciFormat1_0(struct('nRB', 48));                          % 39 bits
a = packFields38212(f, struct('identifierForDciFormats',1, 'modulationAndCodingScheme',9));
rnti = 17921;  E = 216;                                       % aggregation level 2
c = dciCrc38212(a, rnti);
cw = rateMatchPolar38212(polarEncode38212(c, E, 9), numel(c), E, false);
disp(isequal(cw, nrDCIEncode(a, rnti, E)))                    % 5G Toolbox, whole chain

clear dci_crc_hdl_mex
last = (1:numel(a)).' == numel(a);
Y = runBlocks(@dci_crc_hdl_mex, {uint16(rnti)}, {[a last]}, 5);
disp(isequal(Y(Y(:,4) == 1, 3), c))
```

Output:

```text
   1
   1
```

Rebuild the MEX file and the Verilog with

```text
matlab -batch "addpath tools; buildCore('dci_crc_hdl', {false,uint16(0),false,false,false})"
```

## Verification

| Check | Reference | Result |
|---|---|---|
| Model, every payload size 12 to 140, random RNTI | `nrCRCEncode` with the mask argument | pass |
| Model, polar encoder and rate matcher, the same sizes, aggregation levels 1, 2, 4, 8, 16 where the message fits | `nrDCIEncode` | pass |
| HDL design, sizes 12 to 140 back to back, random input gaps, RNTI 0, 65535, 1, 32768 and random | model | pass |
| Field packer, CRC core and polar encoder connected (MEX), 5 random format 1_0 messages | models | pass |
| Receive side: 6 format 1_0 messages from `nrDCIEncode` with noise through `polar_decoder_hdl` (MEX) | field values equal, `crc_ok` = 1. With one wrong RNTI bit `crc_ok` = 0 | pass |
| Verilog (Verilator), 5 messages of 12 to 140 bits | MATLAB trace, all outputs in every cycle | pass, 418 cycles |

## Limitations

* The payload must have at least 12 bits. `dciPad38212` adds the padding of clause 7.3.1.
* The chain with the neighbouring cores was simulated with the MEX files, not in Verilog.
* The Verilog has been simulated. It has not run on an FPGA.
