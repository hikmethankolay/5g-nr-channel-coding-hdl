# PBCH payload, transmit and receive

| | |
|---|---|
| Specification | TS 38.212 V20.0.0 clauses 7.1.1 (payload), 7.1.2 (scrambling), 7.1.3 (CRC); TS 38.211 clause 5.2.1 (sequence) |
| Models | `src/pbchPayload38212.m` (transmit), `src/pbchPayloadDecode38212.m` (receive), `src/goldSequence38211.m` |
| HDL designs | `hdl/pbch_payload_hdl.m` (transmit), `hdl/pbch_payload_rx_hdl.m` (receive). Both use `crcStep.m`, `goldStep.m`, `pbchSource.m`, `pbchSkip.m` |
| Verilog | `rtl/pbch_payload_hdl/`, `rtl/pbch_payload_rx_hdl/` |
| Tests | `test/tModelsCrcSegPbch.m`, `test/tPbchPayloadHdl.m` |

## What it does

The physical broadcast channel (PBCH) carries the first message a phone reads in a cell. The higher
layers deliver 24 bits, which hold the master information block (MIB). This block adds 8 timing bits,
reorders the 32 bits, scrambles most of them, and appends a CRC24C. The resulting 56 bits are the input
of the polar encoder.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/pbch-tx-dark.svg">
  <img alt="Message and timing bits are read in the order of the table, scrambled and protected with a checksum." src="../images/pbch-tx-light.svg">
</picture>

The receive core does the reverse with the 56 bits from the polar decoder:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/pbch-rx-dark.svg">
  <img alt="The checksum is checked, the bits are descrambled and put back in their order." src="../images/pbch-rx-light.svg">
</picture>

## The three `ext` bits

`ext` holds the payload bits A+5, A+6, A+7 (A = 24). Their meaning depends on Lmax, the number of
candidate SS/PBCH blocks in a half frame. `nssb` says how many of them, counted from the last one, are
SS/PBCH block index bits. Those stay unscrambled.

| Lmax | A+5 (`ext` MSB) | A+6 | A+7 (`ext` LSB) | `nssb` |
|---|---|---|---|---|
| 4, 8 | MSB of k_SSB | reserved | PDCCH repetition bit for Type0-PDCCH | 0 |
| 10 | MSB of k_SSB | reserved | MSB of the block index | 1 |
| 20 | MSB of k_SSB | 5th bit of the block index | 4th bit of the block index | 2 |
| 64 | 6th bit of the block index | 5th bit | 4th bit | 3 |

The model takes `ext` as a 3-element vector and `Lmax` directly. The core takes `ext` as a 3-bit number.

## Ports of the transmit core

| Name | Width | Dir | Meaning |
|---|---|---|---|
| `clk`, `reset`, `clk_enable` | 1 | in | Clock, synchronous reset (active high), stall when 0 |
| `start` | 1 | in | While `idle` is 1: sample all configuration ports |
| `sfn` | 16 | in | System frame number, only the 4 LSBs are used (the 6 MSBs are in the message) |
| `hrf` | 1 | in | Half frame bit |
| `ext` | 8 | in | Value 0 to 7, see above |
| `nssb` | 8 | in | Value 0 to 3, see above |
| `ncellid` | 16 | in | Physical cell identity, 0 to 1007 |
| `in_bit`, `in_valid` | 1 | in | 24 message bits, first bit first, taken when `in_ready` is 1 |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Input bits are accepted |
| `out_bit`, `out_valid` | 1 | out | 56 bits on consecutive cycles |
| `out_last` | 1 | out | Last of the 56 bits |
| `ce_out` | 1 | out | Copy of `clk_enable`, added by HDL Coder |

## Ports of the receive core

| Name | Width | Dir | Meaning |
|---|---|---|---|
| `clk`, `reset`, `clk_enable` | 1 | in | Clock, synchronous reset (active high), stall when 0 |
| `start` | 1 | in | While `idle` is 1: sample `nssb` and `ncellid` |
| `nssb` | 8 | in | Value 0 to 3, as in the transmit core |
| `ncellid` | 16 | in | Physical cell identity, known from the synchronization signals |
| `in_bit`, `in_valid` | 1 | in | 56 decoded bits, taken when `in_ready` is 1. Gaps are allowed |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Stays 1 from the cycle after `start` until the last input bit |
| `out_bit`, `out_valid` | 1 | out | 24 message bits on consecutive cycles |
| `out_last` | 1 | out | Last of the 24 bits |
| `sfn` | 16 | out | Complete system frame number, 0 to 1023 |
| `hrf` | 1 | out | Half frame bit |
| `ext` | 8 | out | Value 0 to 7, see above |
| `crc_ok` | 1 | out | 1: the CRC matches |
| `ce_out` | 1 | out | Copy of `clk_enable`, added by HDL Coder |

`sfn`, `hrf`, `ext` and `crc_ok` are valid with `out_valid` and keep their value until the next `start`. When
`crc_ok` is 0, discard everything. The 6 MSBs of the SFN are bits 1 to 6 of the message (bit 0 is
the first one), the place that the interleaving rule of clause 7.1.1 gives them.

`pbchPayloadDecode38212(b, Lmax, ncellid)` returns the same values in a struct, and also the two numbers that
`ext` holds: `ssbIndexMsb` (block index without its 3 LSBs) and `kssbMsb` (MSB of k_SSB). The 3 LSBs of the
block index are not in the payload. A receiver finds them from the PBCH reference signal (TS 38.211).

## Timing

Transmit core:

With v = 0..3 from the 3rd and 2nd LSB of the SFN and M = 29 - `nssb`, measured on the cycle-accurate
MEX without input gaps:

* `start` to the next `idle`: `1681 + v*M` cycles, so 1681 to 1768. Measured: 1681 for v = 0 and 1759
  for v = 3, `nssb` = 3.
* Last input bit to first output bit: `1602 + v*M` cycles.

Receive core: `start` to the next `idle` takes
`1713 + v*M` cycles, and the first message bit comes `1634 + v*M` cycles after the last input bit
(measured for v = 0: 1713 and 1634).

Most of this is the run-up of the scrambling sequence. The payload changes only with the SFN, the half
frame bit and the block index bits, so at most 8 different ones are needed per half frame (5 ms). The
core therefore spends time instead of logic.

## How it works

**Interleaving.** Table 7.1.1-1 says where each payload bit goes. The core stores the inverse of the
table: for each output position, which payload bit to read.

**Scrambling.** The Gold sequence is the xor of two 31-bit shift registers. The standard discards its first
1600 bits. Four consecutive 20 ms periods use four consecutive parts of M bits, selected by v. The core
clocks the registers `1600 + v*M` times, and then once per scrambled bit.

**Bits that stay clear.** The receiver needs the 2nd and 3rd LSB of the SFN to know v, and it needs the
half frame bit and the block index bits because they differ between repetitions. These are not
scrambled, and the sequence does not advance on them.

**CRC.** Computed over the 32 scrambled bits, see [crc.md](crc.md).

**Receiving.** The two SFN bits that select v are at positions 6 and 24 and are never scrambled, so the
receiver reads v before it descrambles. The receive core then does the same run-up, descrambles the 32 bits in
place, and reads them back in message order. The deinterleaver is only wiring.

## Example

Run in the project root:

```matlab
addpath src build test
mib = randi([0 1], 24, 1);  sfn = 301;  hrf = 1;  ncellid = 321;
mib(2:7) = bitget(sfn, 10:-1:5);                     % 6 MSBs of the SFN are part of the message
kssb = 18;  ext = [bitget(kssb,5) 0 0];              % Lmax = 8
b = pbchPayload38212(mib, sfn, hrf, ext, 8, ncellid);

cw = nrRateMatchPolar(nrPolarEncode(b, 864), 56, 864);   % 5G Toolbox continues from here
disp(isequal(cw, nrBCH(mib, sfn, hrf, 8, kssb, ncellid)))

clear pbch_payload_hdl_mex
cfg = {uint16(sfn), hrf == 1, uint8(ext*[4;2;1]), uint8(0), uint16(ncellid)};
Y = runBlocks(@pbch_payload_hdl_mex, cfg, {mib}, 5);
disp(isequal(Y(Y(:,4) == 1, 3), b))

p = pbchPayloadDecode38212(b, 8, ncellid);           % receive side
fprintf('crc %d, SFN %d, half frame %d, MSB of k_SSB %d\n', p.crcOk, p.sfn, p.hrf, p.kssbMsb);
clear pbch_payload_rx_hdl_mex
Y = runBlocks(@pbch_payload_rx_hdl_mex, {uint8(0), uint16(ncellid)}, {b}, 9);
o = Y(Y(:,4) == 1, :);
disp(isequal(o(:,3), mib))
fprintf('SFN %d, half frame %d, ext %d, crc_ok %d\n', o(end,6:9));
```

Output:

```text
   1
   1
crc 1, SFN 301, half frame 1, MSB of k_SSB 1
   1
SFN 301, half frame 1, ext 4, crc_ok 1
```

The first 6 SFN bits are taken from the message. A random message holds a random SFN there, so the example puts
the real ones in.

Rebuild the MEX files and the Verilog with

```text
matlab -batch "addpath tools; buildCore('pbch_payload_hdl', {false,uint16(0),false,uint8(0),uint8(0),uint16(0),false,false}); buildCore('pbch_payload_rx_hdl', {false,uint8(0),uint16(0),false,false})"
```

## Verification

| Check | Reference | Result |
|---|---|---|
| Model, Lmax 4, 8, 64, 200 random cases each | `nrBCH`, compared after polar coding and rate matching. With E = 864 > N = 512 that step is one to one, so equal codewords mean equal 56 bits | pass |
| Model, all 5 Lmax, all 256 values of the 8 timing bits, random message and cell | `test/pbchReference.m`: clauses 7.1.1 to 7.1.3 written out step by step from the text, sharing no code with the model, with `nrPRBS` and `nrCRCEncode` | pass |
| Receive model on the same 1280 cases, and with one wrong bit | transmitted values, CRC must fail | pass |
| Receive model, 60 codewords of `nrBCH` decoded with `nrPolarDecode` | `nrBCHDecode` | pass |
| HDL design, all 16 values of the SFN LSBs with all 5 Lmax, 5 rounds, back to back, random input gaps | model | pass |
| Verilog (Verilator), the same 80 combinations, 1 round | MATLAB trace, all outputs in every cycle | pass, 138030 cycles |
| Receive HDL design, the same 16 x 5 combinations, 5 rounds, every third block with one wrong bit | receive model, all outputs | pass |
| Receive Verilog (Verilator), 80 blocks | MATLAB trace, all outputs in every cycle | pass, 140808 cycles |

## Limitations

* `nrBCH` supports only Lmax 4, 8 and 64, and sets the bits A+6 and A+7 to 0 for Lmax 4 and 8. The other cases
  are checked only against `pbchReference`, which was written from the same clause by the same author.
* One payload at a time.
* The transmit Verilog has been simulated and synthesized, see [FPGA results](../fpga.md). The receive
  Verilog has been simulated. Neither has run on an FPGA.
