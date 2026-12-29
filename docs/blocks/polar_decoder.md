# Polar decoder (`polar_decoder_hdl`)

Decodes the polar codes that TS 38.212 V20.0.0 clause 5.3.1 uses for DCI, BCH and UCI. The specification
defines only the encoder. The decoding algorithm here, CRC-aided successive cancellation list
decoding with list size 4, is this project's choice.

| File | Content |
|---|---|
| `src/polarDecode38212.m` | Integer reference model, bit-exact with the hardware |
| `src/polarDecodeConfig38212.m` | Computes the per-bit side information the hardware loads |
| `hdl/polar_decoder_hdl.m` | HDL design, built into `rtl/polar_decoder_hdl/` |
| `test/tModelsPolarDecoder.m` | Model against blocks encoded by 5G Toolbox |
| `test/tPolarDecoderHdl.m` | HDL design against the model, Verilog against the HDL design |
| `test/blerPolar.m` | Block error rate against `nrPolarDecode` |

The configuration ports can also be computed in hardware, with [`polar_decoder_setup_hdl`](polar_decoder_setup.md).

## Place in the chain

The input is after rate recovery (the inverse of clause 5.4.1), which this block does not do.
The output is the block with its CRC still attached.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/polar-decoder-dark.svg">
  <img alt="Four candidate paths are extended bit by bit. After the last bit, the first path with a correct checksum is the result." src="../images/polar-decoder-light.svg">
</picture>

## Ports

`clk`, `reset` (synchronous), `clk_enable` and `ce_out` are added by HDL Coder.

| Name | Width | Direction | Meaning |
|---|---|---|---|
| `start` | 1 | in | With `idle` = 1, samples `n`, `k`, `crc_sel`, `rnti` |
| `n` | 8 | in | log2 of the code length, 5 to 10 |
| `k` | 16 | in | Bits to decode including CRC |
| `crc_sel` | 2 | in | 0: CRC6, 1: CRC11 (UCI), 2: CRC24C (BCH), 3: CRC24C with 24 leading ones and RNTI (DCI) |
| `rnti` | 16 | in | RNTI that masks the last 16 CRC bits. Used only when `crc_sel` = 3 |
| `in_llr` | 6, signed | in | LLR of d_0, d_1, ... Positive means bit 0 |
| `in_kind` | 2 | in | Role of u_i, same index as the LLR: 0 frozen, 1 information, 2 parity check |
| `in_pos` | 10 | in | For information bits, the index of the output bit that u_i carries |
| `in_valid` | 1 | in | Input entry is valid. Taken when `in_ready` = 1. Gaps are allowed |
| `idle` | 1 | out | Ready for `start` |
| `in_ready` | 1 | out | Input is being loaded |
| `out_bit` | 1 | out | c_0 ... c_{K-1}, on consecutive cycles |
| `out_valid` | 1 | out | `out_bit` is valid |
| `out_last` | 1 | out | Marks c_{K-1} |
| `crc_ok` | 1 | out | CRC result, constant while `out_valid` = 1 |

`n`, `in_kind` and `in_pos` come from `polarDecodeConfig38212(K, E, nMax)`. They depend only on K, E
and the link direction, so software can compute them once per configuration. The downlink
deinterleaving of clause 5.3.1.1 is folded into `in_pos`, so the hardware has no interleaver table.

## Algorithm

**What a polar decoder does.** The encoder places the K message bits on the reliable positions of a
vector u of length N, sets the others (*frozen* bits) to 0, and sends d = u G. The decoder finds
u_0, u_1, ... one after another, because each decision uses the earlier ones.

**f and g.** G is built from one small step: a pair (a, b) goes out as (a xor b, b). The decoder
undoes the step with two operations on LLRs:

* `f = sign(a) sign(b) min(|a|, |b|)` estimates the first bit (min-sum approximation).
* `g = b + a` or `b - a` estimates the second bit once the first one is known to be 0 or 1.

Applied log2(N) times, they turn N channel LLRs into the LLR of a single u_i. After a decision, the
decided bits are re-encoded (*partial sums*), because later g operations need them.

**List decoding.** A wrong early decision cannot be repaired later. The decoder therefore follows
4 candidate paths. At each information bit, every path is tried with 0 and with 1. That gives 8
candidates, and the best 4 stay. Each path has a metric: when a decision disagrees with the sign of
its LLR, |LLR| is added. Smaller is better. The smallest metric is subtracted after every
bit so that the numbers stay small.

**Role of the CRC.** After the last bit, the path with the smallest metric is read out and its CRC
is checked. If it fails, the next best path is tried. If all 4 fail, the best path is output with
`crc_ok` = 0.

**DCI.** Clause 7.3.2 computes the CRC with 24 ones in front of the payload. The CRC register
therefore starts at `0x32E241`, its value after 24 ones. The RNTI is removed from the last 16 bits for
the check only. The output bits are the ones that were sent, still masked.

**Parity check bits.** Uplink blocks with K = 18 to 25 contain 3 parity check bits (clause 5.3.1.2).
Each path keeps the 5-bit register y_0..y_4 of the specification and uses y_0 as the
known value of such a bit, so a wrong path collects a penalty there.

### Hardware structure

* **Copying paths.** When a path is replaced, its LLRs and partial sums are not copied. Each path has
  a small table of pointers saying which path's memory holds its data for each stage, and only the
  table is copied. This is safe because all 4 paths rewrite the same stage at the same time.
* **Decisions.** For each u_i, one 12-bit word stores the bit and the parent of the 4 paths. The
  result is found by following the parents from u_{N-1} back to u_0.
* **Memory banks.** Both operands of f and g are read in the same cycle, because the two halves of
  each stage are in separate RAM banks.

### Word lengths

| Value | Width | Range |
|---|---|---|
| Input LLR | 6 | -32 to 31 |
| Internal LLR | 8 | saturates at +-127 |
| Path metric | 10 | saturates at 1023, plus one "path not in use" bit |

A trial with 7-bit internal LLRs raised the BLER of the K = 56, E = 864 code from 0.37 to 0.50. A trial
with 12-bit metrics showed no gain over 10 bits (1000 blocks per case).

### Input scaling

The result depends on how real LLRs are mapped to 6 bits. The tests scale the mean magnitude of the
received LLRs to 8 and clip. Use 0 for punctured bits and +31 for shortened bits. A fixed scale is
worse at low SNR: rounding the true LLRs without scaling raised the BLER of the same code from 0.37 to 0.53.

## Timing

Cycle counts from `start` (cycle 1), with no input gaps. `P` is the number of CRC attempts: 1 to 4,
or 5 when all paths fail, because the best path is then read again.

```
T_first = 1.5*n*N + 15*N - 2*n - 3 + P*(N + K + 8)      cycle of the first output bit
T_last  = T_first + K - 1
```

The formula agrees with these measurements on the MEX:

| K | E | N | P | first bit | last bit |
|---|---|---|---|---|---|
| 18 | 25 | 32 | 1 | 765 | 782 |
| 31 | 64 | 64 | 1 | 1624 | 1654 |
| 40 | 108 | 128 | 5 | 4127 | 4166 |
| 64 | 216 | 256 | 5 | 8533 | 8596 |
| 140 | 432 | 512 | 5 | 17871 | 18010 |
| 500 | 1000 | 1024 | 1 | 32229 | 32728 |
| 864 | 1000 | 1024 | 1 | 32593 | 33456 |
| 864 | 1000 | 1024 | 5 | 40177 | 41040 |

One block is processed at a time. `idle` returns while the last output bits are still leaving, so the
next `start` can overlap them.

## Example

Run from the project root, after building the core as shown below. It decodes one DCI block with the
model and with the core.

```matlab
addpath src build
K = 64;  E = 216;  rnti = 4660;                        % 40 bit DCI + CRC24C, 216 coded bits
c = crc38212(randi([0 1], K-24, 1), '24C', true);
c(K-15:K) = xor(c(K-15:K), bitget(rnti, 16:-1:1).');   % RNTI mask, clause 7.3.2
r = nrRateMatchPolar(nrPolarEncode(c, E), K, E);
y = 1 - 2*double(r) + 0.9*randn(E, 1);                 % BPSK plus noise
[n, kind, pos] = polarDecodeConfig38212(K, E, 9);      % 9: downlink
l = nrRateRecoverPolar(y, K, 2^n);
q = max(min(round(8*l/mean(abs(y))), 31), -31);        % 6 bit input, mean magnitude 8
[b, ok] = polarDecode38212(q, K, E, 3, rnti);
fprintf('model: crc_ok %d, bit errors %d\n', ok, sum(b ~= c));

clear polar_decoder_hdl_mex
cfg = {uint8(n), uint16(K), fi(3,0,2,0), uint16(rnti)};
step = @(start, q, kind, pos, valid) polar_decoder_hdl_mex(start, cfg{:}, ...
    fi(q,1,6,0), fi(kind,0,2,0), fi(pos,0,10,0), valid);
step(true, 0, 0, 0, false);
for i = 1:2^n, step(false, q(i), kind(i), pos(i), true); end
h = [];  last = false;
while ~last
    [~, ~, bit, valid, last, okh] = step(false, 0, 0, 0, false);
    if valid, h(end+1,1) = bit; end %#ok<SAGROW>
end
fprintf('core : crc_ok %d, bit errors %d\n', okh, sum(h ~= c));
```

Output with `rng(1)` set before the script:

```
model: crc_ok 1, bit errors 0
core : crc_ok 1, bit errors 0
```

To build and test:

```matlab
addpath tools src test
buildCore('polar_decoder_hdl', {false, uint8(0), uint16(0), fi(0,0,2,0), uint16(0), ...
    fi(0,1,6,0), fi(0,0,2,0), fi(0,0,10,0), false});
runtests({'tModelsPolarDecoder', 'tPolarDecoderHdl'})
```

## Verification

| Test | What is compared | Result |
|---|---|---|
| `testNoiseFree` | Model on 5G Toolbox encoded blocks: 25 (K, CRC) pairs with K = 18 to 1013, up to 10 values of E each, all N from 32 to 1024 | pass |
| `testCorrectsErrors` | Model on 100 blocks, each with channel errors | pass, all corrected |
| `testReportsFailure` | 20 noise blocks and 20 blocks with a wrong RNTI give `crc_ok` = 0. Bad input length raises an error | pass |
| `testAgainstModel` | MEX against model: 29 (K, E, CRC) sets, each clean, at moderate noise and at heavy noise, back to back with random input gaps | 87 of 87 blocks identical |
| `testRtl` | Verilog against MEX with Verilator, every output in every cycle, 28 blocks back to back | pass, 246067 cycles |

### Block error rate

`test/blerPolar.m`, 2000 blocks per point, BPSK in Gaussian noise. All decoders see the same noise.
The toolbox decoder gets unquantized LLRs.

| K | E | Code | Es/N0 (dB) | This decoder, L = 4 | `nrPolarDecode`, L = 4 | `nrPolarDecode`, L = 8 |
|---|---|---|---|---|---|---|
| 64 | 108 | DCI | 1.0 | 0.5330 | 0.5285 | 0.4405 |
| 64 | 108 | DCI | 2.0 | 0.1905 | 0.1790 | 0.1170 |
| 64 | 108 | DCI | 3.0 | 0.0345 | 0.0300 | 0.0110 |
| 64 | 216 | DCI | -3.0 | 0.5775 | 0.5785 | 0.4780 |
| 64 | 216 | DCI | -2.0 | 0.1960 | 0.1925 | 0.1180 |
| 64 | 216 | DCI | -1.0 | 0.0350 | 0.0345 | 0.0130 |
| 56 | 864 | BCH | -9.5 | 0.3435 | 0.3335 | 0.2390 |
| 56 | 864 | BCH | -8.5 | 0.0945 | 0.0935 | 0.0515 |
| 20 | 100 | UCI, CRC6 | -4.0 | 0.1375 | 0.2595 | 0.1775 |
| 20 | 100 | UCI, CRC6 | -2.0 | 0.0085 | 0.0225 | 0.0130 |
| 111 | 432 | UCI, CRC11 | -3.0 | 0.3880 | 0.3785 | 0.2865 |
| 111 | 432 | UCI, CRC11 | -2.0 | 0.0680 | 0.0665 | 0.0360 |
| 500 | 1000 | UCI, CRC11 | 1.0 | 0.3285 | 0.3180 | 0.2065 |
| 500 | 1000 | UCI, CRC11 | 1.5 | 0.0625 | 0.0565 | 0.0225 |

* Outside K = 20, this decoder is within 0.012 of the toolbox at L = 4, with a BLER ratio of at most 1.15.
  With 2000 blocks, a BLER of 0.03 has a standard error of about 0.004.
* For K = 20, with parity check bits, this decoder has about half the BLER of the toolbox
  at L = 4. The reason was not investigated.
* With CRC6, a wrong block can pass the check. At K = 20 and -4 dB, 0.9 % of all blocks were wrong with
  `crc_ok` = 1. With CRC24C this did not happen in the 16000 blocks simulated.

Size and clock rate from Vivado synthesis are in [FPGA results](../fpga.md).

## Limitations

* Low throughput: one f or g operation per path and cycle, one block at a time.
* No rate recovery and no LLR scaling inside the block.
* The core does not check its configuration. `n`, `k`, `in_kind` and `in_pos` must match each other.
* `out_*` has no back-pressure. Use `clk_enable` to stall the whole core.
