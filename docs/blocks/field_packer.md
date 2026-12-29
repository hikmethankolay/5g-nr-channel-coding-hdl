# Field packer

Turns the fields of a control message (DCI, UCI or SCI) into the bit sequence `a_0, a_1, ...`. One small core serves every
message format, because the formats differ only in which fields exist and how wide they are.

| | |
|---|---|
| Clauses | 6.3, 7.3, 8.3, 8.4: field order, most significant bit first |
| MATLAB models | `src/packFields38212.m`, `src/unpackFields38212.m`, `src/packerWords38212.m` |
| Hardware design | `hdl/field_packer_hdl.m` |
| Verilog | `rtl/field_packer_hdl/` |
| Tests | `test/tFieldPackerHdl.m` |

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../images/field-packer-dark.svg">
  <img alt="A field of width 3 with value 5 and a field of width 4 with value 9 become the bits 1011001. A field of width 0 adds nothing." src="../images/field-packer-light.svg">
</picture>

## Ports

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `value` | in | 32 | field value, right aligned; bits above `width` must be 0 |
| `width` | in | 8 | number of bits, 0 to 32. Not checked |
| `last` | in | 1 | marks the last word of the message; that word must have `width` above 0 |
| `in_valid` | in | 1 | the three inputs above are valid |
| `in_ready` | out | 1 | the word is taken in a cycle with `in_valid` and `in_ready` both 1 |
| `out_bit`, `out_valid` | out | 1 | message bits, one per cycle |
| `out_last` | out | 1 | last bit of the message |

`clk`, `reset`, `clk_enable` and `ce_out` are as in every core, see [Architecture](../architecture.md).

The first bit of a word appears one cycle after the word is taken. The next word is taken together with the last bit of the
current one, so the output has no gaps. A word of width 0 costs one cycle.

## Example

```matlab
addpath src build
fields = dciFormat0_0(struct('nRB',106));
values = struct('modulationAndCodingScheme',9);
bits = packFields38212(fields, values);                   % model: complete message
[value, width, last] = packerWords38212(fields, values);  % the same message as input words of the core
values = unpackFields38212(fields, bits);                 % receiver: back to values
```

`packerWords38212` drops absent fields, cuts fields above 32 bits into several words and marks the last word.

## Verification

| Check | Result |
|---|---|
| Values, widths, order, range and name errors | pass |
| Hardware design against the model, 200 random messages with random gaps | pass |
| Hardware design with DCI 0_0, 1_0, 0_1, 1_1, 1_3, SCI 1-A and a 50 bit field, random values | pass |
| Verilog in Verilator against the MATLAB trace, every cycle | pass |

## Limitations

* The core does not know the formats. Software gives the words, normally from the `dciFormat`, `sciFormat` and `uci` functions.
* MATLAB `double` values are exact up to 53 bits, so a single field must not be wider than that.
