# Background: channel coding in 5G for newcomers

This page explains the ideas behind the blocks, without assuming you have studied coding theory.
Each block page has the details.

## Why coding is needed

A radio channel changes some of the transmitted bits. Channel coding adds extra bits that are computed
from the data. The receiver uses these relations to find and correct errors.

* **K**: number of information bits. **N** or **E**: number of coded or transmitted bits.
* **Code rate** R = K/E. R = 1/3 means that two of three transmitted bits are redundancy. A low rate
  survives more noise but carries less data.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/why-coding-dark.svg">
  <img alt="Four data bits are sent with three extra bits. One received bit is wrong, and the extra bits show which one, so the decoder repairs it." src="images/why-coding-light.svg">
</picture>

## What TS 38.212 defines

TS 38.212 is the 5G NR specification "Multiplexing and channel coding". It describes how a transmitter
turns data and control information into coded bits. Modulation comes later and is in TS 38.211. The
specification describes the transmitter only. Every receiver block here is a design of this project.

| Information | Channel | Code |
|---|---|---|
| User data, paging | PDSCH, PUSCH | LDPC |
| Broadcast information | PBCH | Polar |
| Downlink control (DCI) | PDCCH | Polar |
| Uplink control (UCI), 12 bits or more | PUCCH, PUSCH | Polar |
| Uplink control, 1 to 11 bits | PUCCH, PUSCH | Small block codes |
| Sidelink data / control / broadcast | PSSCH / PSCCH and PSSCH / PSBCH | LDPC / polar / polar |
| Wake-up information | wake-up signal | Small block codes |

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/which-code-dark.svg">
  <img alt="User data uses LDPC codes, control messages of 12 bits or more and broadcast use polar codes, and very short control messages use small block codes." src="images/which-code-light.svg">
</picture>

## The data path

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/data-chain-dark.svg">
  <img alt="The transmitter segments, encodes and rate matches the data. After the radio channel the receiver undoes each step in reverse order." src="images/data-chain-light.svg">
</picture>

1. **CRC.** A checksum lets the receiver *detect* that a block is wrong and ask for a retransmission.
2. **Segmentation.** The LDPC code has a largest block (8448 bits). Longer data is cut into *code
   blocks* of equal size, each with its own CRC.
3. **LDPC encoder.** Adds parity bits. Always produces the full low-rate code word.
4. **Rate matching.** Picks as many bits as the radio resources can hold.
5. **Rate recovery** puts the received values back in their positions, and adds up values of the same
   bit from several transmissions (HARQ).
6. **LDPC decoder.** Corrects the errors.

## Soft values

A receiver knows more than "0" or "1": it also knows how clear the received signal was. Decoders use
this as a signed number, the *log-likelihood ratio* (LLR). In this project positive means 0, negative
means 1, and the size is the confidence. All hardware blocks use 6-bit integers from -31 to 31.

A failed attempt is not thrown away. The receiver keeps its soft values and adds those of the next attempt (*HARQ*):

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/harq-dark.svg">
  <img alt="The first attempt fails and is kept. The second attempt brings other bits of the same code word. Together they can be decoded." src="images/harq-light.svg">
</picture>

## LDPC codes

LDPC means *low-density parity check*. The code is a large table H of rules. Each rule says that a few
particular bits must contain an even number of ones. "Low density" means that each rule uses only a few
bits. That is what makes decoding practical.

A small example with 7 bits and 3 rules:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/ldpc-rules-dark.svg">
  <img alt="Three parity rules over seven bits. Rules A and B are broken, rule C holds, and only bit 0 fits this pattern." src="images/ldpc-rules-light.svg">
</picture>

*Encoding*: bits 0 to 3 are data. Choose bits 4, 5 and 6 so that the rules hold.
*Decoding*: if bit 0 is received wrong, rules A and B fail and C holds. Only bit 0 fits this pattern.

**Base graphs and lifting.** The 5G matrix for the largest block has 17664 rules. Instead of listing
them, the specification gives two small tables, the *base graphs*:

| | Rows × columns | Entries | Used for |
|---|---|---|---|
| Base graph 1 | 46 × 68 | 316 | large blocks, high rates |
| Base graph 2 | 42 × 52 | 197 | small blocks, low rates |

Every entry is replaced by a Zc × Zc identity matrix rotated by a given shift. Zc is the *lifting size*,
one of 51 values from 2 to 384. This is ideal for hardware, because Zc rules can be processed at once
and the only "wiring" needed is a rotation.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/lifting-dark.svg">
  <img alt="A base graph entry with shift 1 and lifting size 4 stands for a 4 by 4 identity matrix rotated by one position." src="images/lifting-light.svg">
</picture>

**Filler bits.** The encoder input must have exactly 22·Zc or 10·Zc bits. Missing bits are filled with
known zeros, which are never transmitted. The specification writes them as `<NULL>`. The models use -1.

**Punctured bits.** The first 2·Zc data bits are never transmitted. This improves the code, and the
decoder reconstructs them from the rules.

## Polar codes

Polar codes use a transform that turns N equal channels into some very good and some very bad ones. Data
goes on the good ones, and the bad ones are *frozen* to 0. The specification contains one list of 1024
positions sorted by quality. The decoder works out the bits one after the other. A *list* decoder keeps
several candidates alive and uses the CRC at the end to choose the right one.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/polar-positions-dark.svg">
  <img alt="Eight positions ranked by reliability. The four best, 3, 5, 6 and 7, carry data, the others are fixed to zero." src="images/polar-positions-light.svg">
</picture>

## Small block codes

For 1 to 11 bits, a CRC and a long code would cost more than the information itself. One bit is
repeated, two bits become three (the third is their XOR), and 3 to 11 bits use a table of 11 basis
sequences of length 32. The receiver compares the received values with all possible code words.

## Control messages

Data needs instructions: which frequencies, which modulation, which attempt. These travel in short messages.

* **DCI**, downlink control information, goes from the base station to the phone. Each *format* is a list of fields for one
  purpose, for example 0_0 "send data in the uplink" or 1_1 "receive data in the downlink".
* **UCI**, uplink control information, goes back: "received" or "not received" (HARQ-ACK), "I have data to send" (SR), and
  reports on the channel quality (CSI).
* **SCI**, sidelink control information, goes from device to device.

The width of a field often depends on the network configuration. The receiver knows the same configuration, so it can work out the
same list and cut the bits at the right places. That is why both sides must use identical rules, and why a wrong
width in one field makes the rest of the message unreadable.

A phone does not know in advance whether a DCI is meant for it. The base station therefore mixes the number of the phone, the
*RNTI*, into the CRC. For every other phone the CRC fails, and it ignores the message.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/dci-address-dark.svg">
  <img alt="The base station mixes the number of the phone into the checksum. Only the phone with the same number finds a correct checksum." src="images/dci-address-light.svg">
</picture>

## Data and control in one transmission

If a phone has data and control information to send at the same time, both share the PUSCH. The *multiplexer* decides which
position carries what, so that important bits are near the reference symbols, where the channel is known best. The receiver
needs the opposite block, the *demultiplexer*. Sidelink does the same with its second-stage SCI.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/pusch-grid-dark.svg">
  <img alt="One resource block over 14 symbols. HARQ-ACK sits right after the reference signal, CSI fills the first free places, and user data takes the rest." src="images/pusch-grid-light.svg">
</picture>

## Wake-up signal

Listening all the time empties a battery. A wake-up signal is a very simple on/off signal that a tiny extra receiver can
detect while the main radio sleeps. It says which group of devices must wake up.

## Glossary

| Term | Meaning |
|---|---|
| CB, TB | Code block, transport block |
| CBG, CBGTI | Code block group, and the field saying which groups are transmitted |
| CSI | Channel state information, a report on the channel quality |
| DCI, UCI, SCI | Downlink, uplink and sidelink control information |
| HARQ | Retransmission scheme in which the receiver combines all attempts |
| LBRM | Limited buffer rate matching, for receivers with less memory |
| LLR | Log-likelihood ratio, the soft value of a bit |
| PDCCH, PDSCH | Downlink channels for control and for data |
| PUCCH, PUSCH | Uplink channels for control and for data |
| PSCCH, PSSCH | Sidelink channels for control and for data |
| Qm | Bits per modulation symbol (2 = QPSK … 10 = 1024QAM) |
| RNTI | Number that identifies a phone or a purpose on the control channel |
| rv | Redundancy version, the start position in the code word for a (re)transmission |
| BLER | Block error rate |
| Zc | Lifting size |
