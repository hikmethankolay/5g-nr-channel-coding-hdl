# HARQ soft buffer for whole transport blocks (`harq_buffer_hdl`)

[Rate recovery](ldpc_raterecover.md) keeps the soft values of one code block. A receiver has to remember many: every code
block of every transport block (HARQ process) that failed and waits for a retransmission. This block is that memory. It
stands between `ldpc_raterecover_hdl` and `ldpc_decoder_hdl`, stores each code block at an address that you choose, and
adds a retransmission to what is stored there.

TS 38.212 defines only the transmitter. Word length, saturation and memory layout are choices of this project.

| File | Content |
|---|---|
| `hdl/harq_buffer_hdl.m` | HDL design |
| `src/harqCombine38212.m` | Reference model, bit-exact with the hardware |
| `rtl/harq_buffer_hdl/` | Generated Verilog |
| `test/tHarqBufferHdl.m` | Tests |

## How it works

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/harq-buffer-dark.svg">
  <img alt="New soft values are added to the stored ones of the same code block and go to the memory and to the decoder." src="../images/harq-buffer-light.svg">
</picture>

1. Rate recovery puts the values of one transmission in codeword order d_0 .. d_{N-1}. Run it with `keep = 0`, so that it
   holds nothing from earlier blocks.
2. `keep = 0` here means a new code block: the values are stored as they are and passed on.
3. `keep = 1` means a retransmission: every value is added to the stored one, limited to [-31, 31], stored and passed on.

Filler positions arrive as +31 each time and stay +31. Positions that were never sent arrive as 0 and change nothing.

**Memory plan.** `base` is the first address of the code block, `n` its length. Any plan works as long as two live blocks
do not overlap. For equal blocks: `base = (process*C_max + r) * N_max`, with r the code block number.
The word length of `base` in the build command sets the depth. With `fi(0,0,18,0)` it is 2^18 = 262144 values, which is
10 code blocks of the largest size (N = 25344) or 1.5 Mbit. If the transmitter uses limited buffer rate matching, only the
first Ncb values can be non-zero apart from fillers, but the block still stores all N.

**Difference to `keep = 1` in rate recovery.** Rate recovery saturates after each addition. Here a transmission is
added up first and then combined. The two can differ when values saturate.

## Ports

`clk`, `reset` (synchronous, active high), `clk_enable` and `ce_out` are added by HDL Coder.

| Port | Width | Dir | Meaning |
|---|---|---|---|
| `start` | 1 | in | Starts a code block when `idle` is 1 and samples `keep`, `base`, `n` |
| `keep` | 1 | in | 0: store. 1: add to the stored block |
| `base` | 18 (set at build time) | in | First address of the code block |
| `n` | 16 | in | Number of values, at least 3 |
| `llr` | 6, signed | in | `out_llr` of `ldpc_raterecover_hdl` |
| `in_valid` | 1 | in | `out_valid` of `ldpc_raterecover_hdl` |
| `idle` | 1 | out | Ready for `start` |
| `out_llr` | 6, signed | out | Combined values, same order |
| `out_valid` | 1 | out | `out_llr` is valid |
| `out_last` | 1 | out | Marks the last value |

There is no `in_ready`: the block takes one value per cycle whenever it has been started. Start it no later than the
first output of rate recovery. The decoder must be waiting for input when the first output appears.

## Timing

`start` in cycle 0, no input gaps, measured with n = 1000 by the example below:

| Event | Cycle | n = 1000 |
|---|---|---|
| First input | 1 | 1 |
| First output (2 cycles after its input) | 3 | 3 |
| Last input | n | 1000 |
| `idle` again | n + 1 | 1001 |
| `out_last` | n + 2 | 1002 |

## Usage example

From the project root in MATLAB, after building:

```matlab
addpath src hdl build test tools
buildCore('harq_buffer_hdl', {false,false,fi(0,0,18,0),uint16(0),fi(0,1,6,0),false})     % once

clear harq_buffer_hdl_mex                                    % reset state
n = 1000;  base = fi(5000,0,18,0);  z = fi(0,1,6,0);
x = randi([-31 31], n, 2);                                   % two transmissions of one code block
for k = 1:2
    y = [];  T = [];
    for t = 0:n+3                                            % one call = one clock cycle
        v = t >= 1 && t <= n;  in = z;
        if v, in(:) = x(t,k); end
        [idle, o, ov, ol] = harq_buffer_hdl_mex(t == 0, k == 2, base, uint16(n), in, v);
        if ov, y(end+1,1) = double(o); end
        T(t+1,:) = [idle ov ol];
    end
end
isequal(y, harqCombine38212(x(:,1), x(:,2)))                 % 1
[find(T(:,2),1) find(T(2:end,1),1)+1 find(T(:,3))] - 1       % 3 1001 1002: first output, idle, out_last
```

`testTransportBlocks` in the test file shows the chain with rate recovery, two HARQ processes and several code blocks.

## Verification

Run `runtests('test/tHarqBufferHdl.m')`. Results with MATLAB R2026b:

| Test | Compared with | Coverage | Result |
|---|---|---|---|
| `testRandomTraffic` | `harqCombine38212` | 150 transmissions into 6 regions of 3 to 2000 values, two regions side by side and one at the end of the memory, random input gaps | Pass |
| `testRtl` | MATLAB trace, Verilator | 60 transmissions, 42154 cycles, every output in every cycle | Pass |
| `testTransportBlocks` | Transmitted bits and reference models | `ldpc_raterecover_hdl` and this block clocked together. Two HARQ processes with 3 and 2 code blocks, interleaved: no block decodes after rv 0, all five decode after rv 2 | Pass |

## Limitations

* One value per cycle and one code block at a time.
* The addresses are not checked: overlapping regions or a region past the end of the memory (the address wraps) give wrong
  data without a warning. Freeing a region after a successful decoding is the job of the controller.
* No synthesis was run for this block, so there are no numbers for size and clock rate yet.
