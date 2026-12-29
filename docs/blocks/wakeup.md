# Wake-up information

TS 38.212 V20.0.0 clause 7.4. A low-power receiver in the device listens for a short wake-up signal while the main radio
sleeps. The signal carries 1 to 5 bits. They are sent in one or two ways:

* **First bit block**, on-off keying (OOK): the bits are encoded, repeated and line coded.
* **Second bit block**, sequence modulation: the same bits are repeated and select one of L1 overlaid sequences.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/wakeup-tx-dark.svg">
  <img alt="The same bits are sent twice: as on-off pulses for simple receivers and as a sequence number." src="../images/wakeup-tx-light.svg">
</picture>

## Coverage

| Clause | Content | Function or core | Status |
|---|---|---|---|
| 7.4 | Number of information bits K, idle and inactive state | `wusInfoBits38212` | covered |
| 7.4 | K in the connected state | the parameter `lpwus-NumOfBits` itself | input |
| 7.4 | Codepoint in idle and inactive state (TS 38.213 clause 10.4C) | `wusCodepoint38213` | covered |
| 7.4 | Codepoint in the connected state (TS 38.213 clause 10.4D) | configured by `lpwus-Codepoint` | input |
| 7.4.1 | Channel coding | `wusEncode38212`, `wus_encoder_hdl` | covered |
| 7.4.2.1 | Rate matching for OOK | same | covered |
| 7.4.2.2 | Rate matching for sequence modulation | same | covered |
| 7.4.3 | Line coding | same | covered |
| 7.4.1 to 7.4.3 | Receive side of both bit blocks | `wusDecode38212`, `wus_decoder_hdl` | covered, not defined by the specification |

Both states of the device use the same processing. They differ only in the RRC parameters that give
N_OS, M_LP and L1, so the functions take the values and not the parameter names:

| Value | Parameter |
|---|---|
| N_PO, N_subgroup | `lpwus-PO-NumPerLO`, `lp-SubgroupsNumPerPO` |
| N_OS | `lpwus-ActualDuration` in `LowPowerConfig` |
| M_LP | `lpwus-MvalueAndSeqConfigFR1` or `lpwus-MvalueAndSeqConfigFR2` in `LowPowerConfig` |
| L1 | `lpwus-OverlaidSeqNum`, `lpwus-OverlaidSeqNum-SCS-60kHz` or `lpwus-OverlaidSeqNum-SCS-120kHz` |

`wusCodepoint38213(iPO, iSubgroup, nPO, nSubgroup)` gives the bits that wake one subgroup of a paging occasion, or
all of them with `iSubgroup = nSubgroup`.

## How it works

1. **Channel coding.** The small block code of clause 5.3.3 with Qm = 1: `c0` for K = 1, `c0 c1 (c0 xor c1)` for K = 2, and
   32 bits for K = 3 to 5. See [small_block_codes.md](small_block_codes.md).
2. **Rate matching.** The codeword is repeated, or cut, to `E_WUS = N_OS * M_LP / 2` bits.
3. **Line coding.** Every bit f becomes the pair `(1-f, f)`. Each pair has exactly one ON half, so the receiver
   compares two energies and needs no absolute threshold.
4. **Sequence modulation.** Zeros are put in front of the information bits until their number is a multiple of
   log2(L1). They are repeated to `E_WUS * log2(L1)` bits. Channel coding is not applied here.

The clause gives K = max(log2(N_PO), 1) without rounding for one subgroup. `wusInfoBits38212` therefore raises an
error when N_PO is not a power of two. It also raises an error for K > 5.

## Core `wus_encoder_hdl`

| Name | Width | Direction | Meaning |
|---|---|---|---|
| `start` | 1 | in | With `idle` = 1, samples `k`, `e` and `seq_bits` |
| `k` | 8 | in | Number of information bits, 1 to 5 |
| `e` | 16 | in | E_WUS, at least 1 |
| `seq_bits` | 8 | in | log2(L1), 0 to 5. 0: no second bit block |
| `in_bit`, `in_valid` | 1 | in | c_0 first, taken when `in_ready` = 1 |
| `idle`, `in_ready` | 1 | out | Ready for `start`, ready for input |
| `out_bit` | 1 | out | First all OOK bits, then all sequence modulation bits |
| `out_seq` | 1 | out | 0: OOK block, 1: sequence modulation block |
| `out_valid`, `out_last` | 1 | out | Output valid, last bit of each of the two blocks |

**Timing.** Counting the `start` cycle as 1 and without input gaps:

```
first output = K + 3
last output  = K + 2 + E_WUS * (2 + seq_bits)
```

Measured: cycles 6 and 117 for K = 3, E_WUS = 28, `seq_bits` = 2. The output has no gaps. `idle` returns in the cycle of
the last output.

**Size.** See [FPGA results](../fpga.md).

## Receiver

The specification does not define a receiver. This one is ours: `src/wusDecode38212.m` is the bit-exact model of
`hdl/wus_decoder_hdl.m`.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/wakeup-rx-dark.svg">
  <img alt="Pulse pairs are compared and decoded. The sequence bits are added up and decided separately." src="../images/wakeup-rx-light.svg">
</picture>

* **Input.** Soft values with the usual sign: positive means bit 0. For OOK, bit 0 is OFF, so "minus the received
  energy" is a valid soft value. A constant offset is harmless, because each pair is subtracted. Scale the values so
  that they use the range -32 to 31 without much clipping.
* **OOK block.** The second value of a pair minus the first is the soft value of the coded bit f. The small
  block decoder then tries all 2^K messages.
* **Sequence block.** This block is only repeated, not encoded. Its repetitions are added, and the sign gives each bit.
* Both blocks carry the same bits, but they are decoded separately. The user of the core chooses or compares.
  There is no CRC in this message, so the receiver cannot tell whether a result is correct.

### Core `wus_decoder_hdl`

| Name | Width | Direction | Meaning |
|---|---|---|---|
| `start` | 1 | in | With `idle` = 1, samples `k`, `e` and `seq_bits` |
| `k`, `e`, `seq_bits` | 8, 16, 8 | in | Same values as for `wus_encoder_hdl` |
| `in_llr` | 6, signed | in | 2 E_WUS OOK values, then E_WUS * `seq_bits` sequence values |
| `in_valid` | 1 | in | Input valid, taken when `in_ready` = 1 |
| `idle`, `in_ready` | 1 | out | Ready for `start`, ready for input |
| `out_bit` | 1 | out | K bits from the OOK block, then K bits from the sequence block if `seq_bits` > 0 |
| `out_seq` | 1 | out | Which block `out_bit` comes from |
| `out_valid`, `out_last` | 1 | out | Output valid, last bit of each block |

**Timing**, counting the `start` cycle as 1 and without input gaps:

```
first OOK result      = 2*E_WUS + 2^K + 12
first sequence result = max(E_WUS*(2 + seq_bits) + 4, first OOK result + K)
```

Measured first results: cycles 76 and 116 for K = 3, E_WUS = 28, `seq_bits` = 2, and cycles 268 and 452 for K = 5, E_WUS = 112,
`seq_bits` = 2.

**Size.** See [FPGA results](../fpga.md).

### Error rate

`test/wusBler.m`, 5000 messages per point, L1 = 4 sequences. An error is a message with at least one wrong bit.

* OOK column: energy detection. ON has amplitude 1, OFF has 0, and complex Gaussian noise of variance 1/SNR is added.
* Sequence column: +-1 per bit in real Gaussian noise of variance 1/SNR. This stands in for a sequence detector,
  because the waveform (TS 38.211 clause 7.4.4) is not modelled here. **Do not compare the two columns with each other**: the
  signal models and the number of transmitted bits differ.

| K | E_WUS | SNR (dB) | OOK block | Sequence block |
|---|---|---|---|---|
| 1 | 28 | -9 | 0.3354 | 0.0334 |
| 1 | 28 | -6 | 0.2040 | 0.0044 |
| 1 | 28 | -3 | 0.0550 | 0.0000 |
| 1 | 28 | 0 | 0.0030 | 0.0000 |
| 1 | 28 | 3 | 0.0000 | 0.0000 |
| 3 | 28 | -9 | 0.7754 | 0.2524 |
| 3 | 28 | -6 | 0.6706 | 0.0840 |
| 3 | 28 | -3 | 0.4230 | 0.0134 |
| 3 | 28 | 0 | 0.1082 | 0.0004 |
| 3 | 28 | 3 | 0.0012 | 0.0000 |
| 5 | 28 | -9 | 0.9314 | 0.5278 |
| 5 | 28 | -6 | 0.8604 | 0.2716 |
| 5 | 28 | -3 | 0.6728 | 0.0768 |
| 5 | 28 | 0 | 0.2584 | 0.0064 |
| 5 | 28 | 3 | 0.0084 | 0.0000 |
| 5 | 112 | -9 | 0.8428 | 0.0798 |
| 5 | 112 | -6 | 0.6312 | 0.0060 |
| 5 | 112 | -3 | 0.1620 | 0.0000 |
| 5 | 112 | 0 | 0.0010 | 0.0000 |
| 5 | 112 | 3 | 0.0000 | 0.0000 |

For K = 1 the OOK block is plain repetition, and the textbook formula for non-coherent orthogonal signalling with
28-fold combining applies. It gives 0.329, 0.199, 0.059 and 0.003 at -9, -6, -3 and 0 dB, in agreement with the
simulation. The sequence block is compared with its exact error formula in `testSequenceReceiver`.

## Examples

Models:

```matlab
addpath src
K = wusInfoBits38212(2, 3);                            % N_PO = 2, 3 subgroups: 3 bits
c = [1;0;1];
[g0, f1] = wusEncode38212(c, 28, 4);                   % E_WUS = 14*4/2 = 28, 4 overlaid sequences
y = round(8*(1 - 2*g0) + 3*randn(56, 1));              % soft values of the OOK bits
disp([K numel(g0) numel(f1)])
disp(wusDecode38212(max(min(y, 31), -31), K).')
```

Output:

```
     3    56    56

     1     0     1
```

Core against model. Build it once with
`buildCore('wus_encoder_hdl', {false,uint8(0),uint16(0),uint8(0),false,false})`. The last line prints `1`.

```matlab
addpath src build test
c = [1;0;1];
[Y, ~] = runBlocks(@wus_encoder_hdl_mex, {uint8(3), uint16(28), uint8(2)}, {c}, 6);
bits = Y(Y(:,5) == 1, 3:4);                            % out_bit, out_seq
[g0, f1] = wusEncode38212(c, 28, 4);
isequal(bits(bits(:,2) == 0, 1), g0) && isequal(bits(bits(:,2) == 1, 1), f1)
```

Receiver core. Build it once with
`buildCore('wus_decoder_hdl', {false,uint8(0),uint16(0),uint8(0),fi(0,1,6,0),false})`.

```matlab
addpath src build test
K = 3;  c = [1;0;1];
[g0, f1] = wusEncode38212(c, 28, 4);
y = round(8*(1 - 2*[g0; f1]) + 6*randn(112, 1));
y = max(min(y, 31), -32);
Y = runSoft(@wus_decoder_hdl_mex, {uint8(K), uint16(28), uint8(2)}, {y}, 6, 5, 1);
disp(Y(Y(:,5) == 1, 3:4).')                            % row 1: bits, row 2: 0 = OOK, 1 = sequence
```

Output:

```
     1     0     1     1     0     1
     0     0     0     1     1     1
```

## Verification

`runtests({'tModelsWakeup', 'tSidelinkWakeupHdl'})`

| Test | What is compared | Result |
|---|---|---|
| `testInfoBits` | K against hand-worked values, both error cases | pass |
| `testCodepoint` | Codepoints of two paging occasions with three subgroups, one subgroup, both error cases | pass |
| `testHandWorked` | Both bit blocks against bits worked out by hand, with and without padding | pass |
| `testAgainstToolbox` | OOK block against `nrUCIEncode` with pi/2-BPSK, K = 1 to 5, E = 32, 56, 84, 224 | pass |
| `testReceiver` | All messages of 1 to 5 bits decoded from noisy soft values, one trial each | pass |
| `testSequenceReceiver` | Error rate of 4000 messages in noise against the exact formula, within 4 standard deviations; all 5-bit messages without noise | pass |
| `testWakeup` | Core against model: 150 blocks, K = 1 to 5, `seq_bits` = 0 to 5, E from 1 to at most 200, random input gaps; then the Verilog against the core in every cycle | pass, 20776 cycles |
| `testWakeupReceiver` | Receive core against model: K = 1 to 5, `seq_bits` = 0 to 5, clean, noisy, random and full-scale soft values, random input gaps; then the Verilog against the core in every cycle | pass, 190428 cycles |

## Limitations

* The second bit block is checked against hand-worked bits only. 5G Toolbox (R2026b) has no wake-up signal functions.
* **Presence of the signal is not decided here.** The core always returns K bits, also for pure noise, so the user must
  add a presence decision before waking the main radio. The specifications give no rule for it. TS 38.211 clause 7.4.4
  defines the waveform, and TS 38.213 clauses 10.4C and 10.4D only say what a device does after it "determines" or
  "detects" a codepoint. They give no threshold and no false alarm or miss rate. A threshold would be a design
  choice that depends on the radio, so none is built in. Two facts help to choose one: every line coded
  pair has exactly one ON half, so the ON energy does not depend on the message, and the network can give the
  power relative to the SS/PBCH block in idle and inactive state.
* A device can ignore codepoints that are not its own (`wusCodepoint38213`). This lowers false wake-ups, but does
  not replace a presence decision.
* The error rates are for the simple channel models above, not for a real radio channel.
* The OOK block is always sent. When only sequence modulation is used, ignore the outputs with `out_seq` = 0.
