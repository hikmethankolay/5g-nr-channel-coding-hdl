"""Content of all diagrams. Each entry: file name -> (title, one sentence for screen readers, drawing)"""
from engine import Canvas, flow, width

D = {}


def add(slug, title, desc, cv):
    D[slug] = (title, desc, cv)


# ---------------------------------------------------------------- overview and background

add('which-code', 'Which code protects which information',
    'User data uses LDPC codes, control messages of 12 bits or more and broadcast use polar codes, and very short control messages use small block codes.',
    flow('''data 0 0 io | User data | files, video, voice
ctl 0 1 io | Control messages | 12 bits or more
bc 0 2 io | Broadcast | cell information
short 0 3 io | Short messages | 1 to 11 bits
ldpc 1 0 focus | LDPC code | up to 8448 bits per block
polar 1 1.5 focus | Polar code | up to 1024 coded bits
small 1 3 step | Small block code | up to 32 coded bits
c1 2 0 step | Data channels | PDSCH, PUSCH, PSSCH
c2 2 1 step | Control channels | PDCCH, PUCCH, PSCCH
c3 2 2 step | Broadcast channel | PBCH
c4 2 3 step | Uplink control | PUCCH, PUSCH''', '''data > ldpc
ldpc > c1
ctl > polar
bc > polar
polar > c2
polar > c3
short > small
small > c4''', legend=False))

add('data-chain', 'The data path from bits to bits',
    'The transmitter segments, encodes and rate matches the data. After the radio channel the receiver undoes each step in reverse order.',
    flow('''seg 0 0 step | Segmentation | cb_segment_hdl
enc 1 0 focus | LDPC encoder | ldpc_encoder_hdl
rm 2 0 step | Rate matching | ldpc_ratematch_hdl
ch 3 0.5 ext | Radio channel | adds noise
rr 2 1.3 step | Rate recovery | ldpc_raterecover_hdl
dec 1 1.3 focus | LDPC decoder | ldpc_decoder_hdl
des 0 1.3 step | Desegmentation | cb_desegment_hdl''', '''seg > enc
enc > rm
rm > ch
ch > rr
rr > dec
dec > des''', '''Transmitter | seg enc rm
Receiver | rr dec des''', legend=False))

add('control-chain', 'The path of a control message',
    'Software chooses the fields of a message. Cores then turn them into bits, add a checksum, encode them and fit them to the radio resources.',
    flow('''f 0 0 ext | Choose the fields | dciFormat0_1 ...
w 1 0 ext | Cut into words | packerWords38212
p 2 0 step | Fields to bits | field_packer_hdl
c 2 1 step | Checksum | dci_crc_hdl
e 1 1 focus | Polar encoder | polar_encoder_hdl
r 0 1 step | Rate matching | polar_ratematch_hdl''', '''f > w
w > p
p > c
c > e
e > r'''))


def cells(cv, x, y, vals, fill=None, s=32, size=14):
    for i, v in enumerate(vals):
        f, st = (fill[i] if fill else ('{paper}', '{muted}'))
        cv.rect(x + i * (s + 4), y, s, s, f, st, 4)
        cv.text(x + i * (s + 4) + s / 2, y + s / 2 + 5, str(v), size, mono=True)


OK, PAR, BAD = ('{paper}', '{muted}'), ('{linktint}', '{link}'), ('{tint}', '{accent}')
cv = Canvas(760, 300)
for k, (t, u, v, f) in enumerate([('Data', '4 bits', '1011', [OK] * 4), ('Sent', 'data and 3 extra bits', '1011010', [OK] * 4 + [PAR] * 3),
                                  ('Received', 'noise changed one bit', '0011010', [BAD] + [OK] * 3 + [PAR] * 3), ('Decoded', 'the error is found and repaired', '1011', [OK] * 4)]):
    y = 28 + k * 64
    cv.text(40, y + 14, t, 14, weight=600, anchor='start')
    cv.text(40, y + 31, u, 11, '{soft}', True, anchor='start')
    cells(cv, 320, y, v, f)
    if k < 3:
        cv.path(f'M336 {y + 36} V{y + 58}', arrow='arrow')
cv.text(320 + 4 * 36 + 8, 28 + 192 + 21, 'the extra bits are removed again', 11, '{soft}', True, anchor='start')
cv.text(600, 28 + 128 + 21, 'the wrong bit is red', 11, '{soft}', True, anchor='start')
add('why-coding', 'Why extra bits help', 'Four data bits are sent with three extra bits. One received bit is wrong, and the extra bits show which one, so the decoder repairs it.', cv)

cv = Canvas(760, 268)
H = ['1101100', '1011010', '0111001']
for j in range(7):
    cv.text(200 + j * 48, 40, f'bit {j}', 11, '{soft}', True)
cv.text(168, 66, 'received', 11, '{soft}', True, anchor='end')
for j, v in enumerate('0011010'):
    cv.rect(184 + j * 48, 48, 32, 28, *(BAD if j == 0 else OK), 4)
    cv.text(200 + j * 48, 67, v, 14, mono=True)
for i, r in enumerate(H):
    y = 104 + i * 44
    cv.text(40, y + 19, 'Rule ' + 'ABC'[i], 14, weight=600, anchor='start')
    for j, v in enumerate(r):
        if v == '1':
            cv.rect(184 + j * 48, y, 32, 28, *(BAD if j == 0 else PAR), 4)
            cv.text(200 + j * 48, y + 19, '0011010'[j], 14, mono=True)
        else:
            cv.rect(196 + j * 48, y + 13, 8, 2, '{rule}', rx=0)
    ones = sum(a == '1' and b == '1' for a, b in zip(r, '0011010'))
    cv.text(540, y + 19, f'{ones} {"one" if ones == 1 else "ones"}: ' + ('holds' if ones % 2 == 0 else 'broken'), 14, '{ink}' if ones % 2 == 0 else '{accent}', weight=600, anchor='start')
cv.text(40, 252, 'Rules A and B are broken and C holds. Only bit 0 is in A and B but not in C, so bit 0 is wrong.', 12, '{soft}', anchor='start')
add('ldpc-rules', 'How an LDPC decoder finds an error', 'Three parity rules over seven bits. Rules A and B are broken, rule C holds, and only bit 0 fits this pattern.', cv)

cv = Canvas(760, 252)
cv.text(40, 36, 'Base graph entry', 14, weight=600, anchor='start')
cells(cv, 72, 100, ['1'], [BAD], 44, 18)
cv.text(40, 196, 'shift 1', 11, '{soft}', True, anchor='start')
cv.path('M150 122 H240', arrow='arrow')
cv.text(195, 110, 'Zc = 4', 11, '{soft}', True)
cv.text(260, 36, '4 x 4 identity matrix, rotated by 1', 14, weight=600, anchor='start')
for i in range(4):
    for j in range(4):
        one = j == (i + 1) % 4
        cv.rect(280 + j * 36, 60 + i * 36, 32, 32, *(BAD if one else ('{paper}', '{rule}')), 4)
        cv.text(296 + j * 36, 81 + i * 36, '1' if one else '0', 14, '{ink}' if one else '{soft}', True)
cv.text(540, 96, 'One small number', 13, anchor='start')
cv.text(540, 116, 'describes Zc rules.', 13, anchor='start')
cv.text(540, 146, 'In hardware this is', 13, anchor='start')
cv.text(540, 166, 'a rotation of Zc bits.', 13, anchor='start')
cv.text(40, 232, 'Example with a tiny lifting size. 5G uses 51 sizes from 2 to 384.', 12, '{soft}', anchor='start')
add('lifting', 'Lifting: one entry becomes a rotated matrix', 'A base graph entry with shift 1 and lifting size 4 stands for a 4 by 4 identity matrix rotated by one position.', cv)

cv = Canvas(840, 220)
X, U = 60, 720 / 66
cv.rect(X, 84, 20 * U, 36, '{paper}', '{muted}', 0)
cv.rect(X + 20 * U, 84, 46 * U, 36, '{linktint}', '{link}', 0)
cv.text(X + 10 * U, 107, 'data bits', 13)
cv.text(X + 43 * U, 107, 'parity bits', 13)
for rv, p in ((0, 0), (1, 17), (2, 33), (3, 56)):
    x = X + p * U
    cv.path(f'M{x:g} 52 V80', '{accent}' if rv == 0 else '{muted}', arrow='arrow-accent' if rv == 0 else 'arrow')
    cv.text(x, 42, f'rv {rv}', 13, '{accent}' if rv == 0 else '{ink}', weight=600)
    cv.text(x, 140, f'{p} Zc' if p else '0', 11, '{soft}', True)
cv.text(X + 66 * U, 140, '66 Zc', 11, '{soft}', True)
cv.path(f'M{X + 66 * U} 160 V172 H{X} V160', dash='5,4', arrow='arrow')
cv.text(X + 33 * U, 196, 'at the end, reading continues at the start', 12, '{soft}')
add('rate-matching-buffer', 'Rate matching reads from a ring', 'The coded bits of base graph 1 form a ring of 66 Zc positions. The redundancy version chooses one of four starting positions.', cv)

cv = Canvas(760, 236)
cv.text(40, 40, 'Position', 13, weight=600, anchor='start')
cv.text(40, 100, 'Reliability rank', 13, weight=600, anchor='start')
cv.text(40, 164, 'Use', 13, weight=600, anchor='start')
rank = {p: i + 1 for i, p in enumerate([0, 1, 2, 4, 3, 5, 6, 7])}
for j in range(8):
    x = 200 + j * 64
    good = rank[j] > 4
    cv.text(x + 24, 40, str(j), 14, mono=True)
    cv.rect(x, 116 - rank[j] * 7, 48, rank[j] * 7, *(PAR if good else ('{paper2}', '{muted}')), 2)
    cv.text(x + 24, 134, str(rank[j]), 11, '{soft}', True)
    cv.rect(x, 146, 48, 28, *(PAR if good else ('{paper2}', '{muted}')), 4)
    cv.text(x + 24, 165, 'data' if good else '0', 12)
cv.text(40, 212, 'Code length 8 with 4 data bits. The order comes from the reliability table of TS 38.212.', 12, '{soft}', anchor='start')
add('polar-positions', 'Polar codes put data on the reliable positions', 'Eight positions ranked by reliability. The four best, 3, 5, 6 and 7, carry data, the others are fixed to zero.', cv)

cv = Canvas(760, 372)
for x, t in ((160, 'Base station'), (600, 'Phone')):
    cv.rect(x - 72, 24, 144, 36, '{paper}', '{ink}')
    cv.text(x, 47, t, 14, weight=600)
    cv.path(f'M{x} 60 V348', '{rule}', 1, '4,4')
for y, a, t, acc in ((100, 1, 'attempt 1, rv 0', 0), (184, 0, 'not received (NACK)', 0), (228, 1, 'attempt 2, rv 2: other bits', 0), (328, 0, 'received (ACK)', 1)):
    x0, x1 = (164, 594) if a else (596, 166)
    cv.path(f'M{x0} {y} H{x1}', '{accent}' if acc else '{muted}', dash='' if a else '5,4', arrow='arrow-accent' if acc else 'arrow')
    cv.text(380, y - 9, t, 12, '{accent}' if acc else '{soft}', True)
for y, t, u, f in ((116, 'CRC wrong', 'keep the soft values', OK), (244, 'Add both attempts', 'decode again: CRC correct', BAD)):
    cv.rect(500, y, 200, 48, *f)
    cv.text(600, y + 20, t, 13, weight=600)
    cv.text(600, y + 37, u, 11, '{soft}', True)
add('harq', 'HARQ: the receiver adds up all attempts', 'The first attempt fails and is kept. The second attempt brings other bits of the same code word. Together they can be decoded.', cv)

own = '''333333333333
343434343434
RRRRRRRRRRRR
222222222244
444444444444
411111411111
111111111111
111111111111
111111111111
111111111111
111111111111
111111111111
111111111111
111111111111'''.split()
cv = Canvas(760, 372)
C = {'1': ('{paper}', '{muted}'), '2': ('{accent}', '{accent}'), '3': ('{link}', '{link}'), '4': ('{linktint}', '{link}'), 'R': ('{paper2}', '{muted}')}
for l, col in enumerate(own):
    cv.text(100 + l * 40 + 16, 32, str(l), 11, '{soft}', True)
    for k, o in enumerate(col):
        cv.rect(100 + l * 40, 40 + (11 - k) * 22, 32, 18, *C[o], 2)
cv.text(40, 176, 'carrier', 11, '{soft}', True, anchor='start')
cv.text(100 + 280, 324, 'OFDM symbol (time goes to the right)', 11, '{soft}', True)
lx = 40
for k, t in (('R', 'reference signal'), ('2', 'HARQ-ACK'), ('3', 'CSI part 1'), ('4', 'CSI part 2'), ('1', 'user data')):
    cv.rect(lx, 342, 16, 12, *C[k], 2)
    cv.text(lx + 22, 352, t, 12, '{soft}', anchor='start')
    lx += width(t, 12) + 52
add('pusch-grid', 'Data and control information in one PUSCH', 'One resource block over 14 symbols. HARQ-ACK sits right after the reference signal, CSI fills the first free places, and user data takes the rest.', cv)

cv = Canvas(760, 236)
for x, w, t, u, v, f in ((40, 200, 'Field 1', 'width 3, value 5', '101', PAR), (272, 200, 'Field 2', 'width 0, absent', '', ('{paper2}', '{muted}')),
                         (504, 216, 'Field 3', 'width 4, value 9', '1001', BAD)):
    cv.rect(x, 24, w, 56, *f)
    cv.text(x + w / 2, 48, t, 14, weight=600)
    cv.text(x + w / 2, 67, u, 11, '{soft}', True)
cells(cv, 256, 132, '1011001', [PAR] * 3 + [BAD] * 4)
cv.path('M140 80 V140 A8 8 0 0 0 148 148 H250', arrow='arrow')
cv.path('M612 80 V140 A8 8 0 0 1 604 148 H512', arrow='arrow')
cv.text(380, 200, 'The most significant bit of each field comes first. Absent fields add nothing.', 12, '{soft}')
add('field-packer', 'Fields become one bit sequence', 'A field of width 3 with value 5 and a field of width 4 with value 9 become the bits 1011001. A field of width 0 adds nothing.', cv)

add('dci-address', 'How a phone knows that a DCI is for it',
    'The base station mixes the number of the phone into the checksum. Only the phone with the same number finds a correct checksum.',
    flow('''bs 0 0.5 step | Base station | CRC mixed with number 17
ch 1 0.5 ext | Control channel | everybody can listen
a 2 0 focus | Phone 17 | removes 17: CRC correct
b 2 1 step | Phone 42 | removes 42: CRC wrong
ua 3 0 io | Uses the message
ub 3 1 io | Ignores it''', '''bs > ch
ch > a
ch > b
a > ua
b > ub''', legend=False))

# ---------------------------------------------------------------- guides

add('where-to-start', 'Where to start', 'Verilog users copy a folder of rtl, model users need only MATLAB, and developers build and test the cores.',
    flow('''q 0 1 focus | What do you want? | choose one path
v 1 0 step | Use a core in an FPGA | no MATLAB needed
m 1 1 step | Understand the coding | MATLAB only
d 1 2 step | Change or add a block | all tools
v2 2 0 io | Step 6 | copy a folder of rtl/
m2 2 1 io | Step 3 | run a model
d2 2 2 io | Steps 4 and 5 | build, then test''', '''q > v
q > m
q > d
v > v2
m > m2
d > d2''', legend=False))

add('design-flow', 'From the specification to Verilog',
    'Tables are read from the 3GPP document. Models and hardware designs use them, and each result is compared with an independent one.',
    flow('''doc 0 0 io | 3GPP document | .docx
csv 1 0 store | Tables | data/*.csv
rom 1 1 store | Table functions | hdl/*Rom.m
mod 2 0 step | Reference models | src/
des 2 1 focus | HDL designs | hdl/
tb 3 0 ext | 5G Toolbox | independent
mex 3 1 step | Compiled design | build/*_mex
v 3 2 step | Verilog | rtl/''', '''doc > csv
csv > mod
csv > rom
rom > des
des > mex
des > v
tb ~> mod : compare
mod ~> mex : compare
mex ~> v : each cycle'''))

add('evidence', 'The chain of evidence', 'Five comparisons connect the specification with the routed FPGA netlist.',
    flow('''spec 0 0 io | 3GPP document
mod 1 0 step | Reference model | src/
hdl 2 0 focus | HDL design | MEX file
rtl 3 0 step | Verilog | Verilator
tb 1 1 ext | 5G Toolbox | independent
gate 3 1 step | Routed netlist | Vivado''', '''spec > mod : 1 tables
tb ~> mod : 2 same result
mod ~> hdl : 3 same result
hdl ~> rtl : 4 each cycle
hdl ~> gate : 5 each cycle'''))

add('dev-steps', 'Seven steps from a clause to a checked core', 'Tables, model, model test, HDL design, build, design test and Verilog test, in this order.',
    flow('''a 0 0 step | 1 Tables | data/
b 1 0 step | 2 Model | src/
c 2 0 step | 3 Model test | test/tModels*.m
d 3 0 focus | 4 HDL design | hdl/
e 3 1 step | 5 Build | buildCore
f 2 1 step | 6 Design test | test/t*Hdl.m
g 1 1 step | 7 Verilog test | rtlCheck
h 0 1 io | Documentation | docs/blocks/''', '''a > b
b > c
c > d
d > e
e > f
f > g
g > h
f ~> d : fix''', legend=False))

cv = Canvas(880, 388)
rows = [('clk', None), ('start', [0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]), ('config', 'cfg'), ('idle', [1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1]),
        ('in_ready', [0, 0, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0]), ('in_valid', [0, 0, 1, 1, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0]),
        ('out_valid', [0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0]), ('out_last', [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0])]
X, T = 130, 50
cv.rect(X + 1 * T, 20, T, 316, '{tint}', rx=0)
for r, (n, v) in enumerate(rows):
    lo, hi = 52 + r * 40, 30 + r * 40
    cv.text(40, lo - 5, n, 13, mono=True, weight=600, anchor='start')
    if v is None:
        d = f'M{X} {lo}' + ''.join(f' H{X + t * T} V{hi} H{X + t * T + T / 2} V{lo}' for t in range(14)) + f' H{X + 14 * T}'
        cv.path(d, '{muted}', 1.4)
    elif v == 'cfg':
        cv.path(f'M{X} {(lo + hi) / 2} H{X + T}  M{X + 2 * T} {(lo + hi) / 2} H{X + 14 * T}', '{rule}', 1.4)
        cv.rect(X + T, hi, T, lo - hi, '{paper}', '{accent}', 4)
        cv.text(X + 1.5 * T, lo - 6, 'values', 11, mono=True)
    else:
        lev = lambda b: hi if b else lo
        d = f'M{X} {lev(v[0])}'
        for t in range(14):
            d += f' V{lev(v[t])} H{X + (t + 1) * T}'
        cv.path(d, '{accent}' if n == 'start' else '{ink}', 1.8)
cv.text(X + 1.5 * T, 356, '1', 12, '{accent}', weight=600)
cv.text(X + 4.5 * T, 356, '2', 12, weight=600)
cv.text(X + 7.5 * T, 356, '3', 12, weight=600)
cv.text(X + 11 * T, 356, '4', 12, weight=600)
for x, t in ((1.5, 'start'), (4.5, 'input, gaps allowed'), (7.5, 'work'), (11, 'output')):
    cv.text(X + x * T, 374, t, 11, '{soft}')
add('interface-timing', 'One block through a core', 'Start is accepted while idle is high. Input values are taken while in_valid and in_ready are high. Later the output follows, and out_last marks its end.', cv)

# ---------------------------------------------------------------- block pages

add('crc', 'CRC core', 'Every input bit is combined with the top bit of a register, which holds the checksum at the end.',
    flow('''i 0 0 io | in_bit
x 1 0 step | XOR
r 2 0 focus | Register | 24 bits, left aligned
p 2 1 store | Polynomial table | 6 polynomials
m 3 0 step | Output select
o 4 0 io | out_bit
e 3 1 io | out_err''', '''i > x
x > r
r > x : feedback
p > r
r > m : parity
r > e : not zero
i > m : data
m > o'''))

add('dci-crc', 'DCI checksum core', 'The payload passes through while the checksum is computed. The RNTI is mixed into its last 16 bits.',
    flow('''f 0 0 ext | Fields to bits | field_packer_hdl
c 1 1 focus | CRC24C register | starts at 0x32E241
x 2 1 step | XOR
r 2 2 io | rnti | 16 bits
m 3 0 step | Output select
p 4 0 ext | Polar encoder | polar_encoder_hdl''', '''f > m : payload
f > c
c > x
r > x
x > m : checksum
m > p'''))

add('dci-formats', 'From a configuration to DCI bits', 'A format function gives the field list. After size alignment, software or the field packer core turns it into bits.',
    flow('''c 0 0 io | Configuration | struct
f 1 0 focus | Format function | dciFormatX_Y
a 2 0 step | Align the size | dciSizeAlign38212
v 0 1 io | Field values
p 3 0 step | Bits in MATLAB | packFields38212
h 3 1 step | Bits in hardware | field_packer_hdl
r 4 0 step | Add checksum | dciCrc38212
rh 4 1 step | Add checksum | dci_crc_hdl''', '''c > f
f > a : field list
a > p
a > h
v > p
v > h
p > r
h > rh'''))

add('dci-decoder', 'How the DCI decoder reads a message', 'The bits are cut into fields. Some values change the layout or the meaning, then tables give the result.',
    flow('''b 0 0 io | Bits
u 1 0 step | Cut into fields | layout from cfg
l 2 0 focus | Other layout? | CG-DFI, cells ...
s 3 0 step | Special values | not scheduled ...
p 3 1 step | Other bandwidth part | pad or cut fields
t 2 1 store | Tables | data/dci_*.csv
m 1 1 io | Meaning | struct''', '''b > u
u > l
l > u : yes
l > s : no
s > p
p > t
t > m'''))

add('harq-buffer', 'HARQ buffer core', 'New soft values are added to the stored ones of the same code block and go to the memory and to the decoder.',
    flow('''l 0 0 io | Soft bits
r 1 0 ext | Rate recovery | keep = 0
a 2 0 focus | Add and limit | -31 to 31
d 3 0 ext | LDPC decoder | ldpc_decoder_hdl
b 1 1 io | base | counts up
m 2 1 store | Soft memory | 2^18 values''', '''l > r
r > a
a > d
a > m : sum
m > a : old
b > m : address'''))

add('ldpc-decoder', 'LDPC decoder core', 'For each layer the old message is subtracted, the smallest values are found, and the improved values are written back.',
    flow('''in 0 1 io | llr
l 1 1 store | Value memory L | 68 columns
rom 1 0 store | Table | column, shift
rot 2 1 step | Rotator | 384 values
sub 3 1 step | Q = L - R
min 4 1 focus | Find minimum | min1, min2, sign
upd 4 2 step | Update | R = 3/4 min, L = Q + R
r 3 0 store | Message memory R | 316 entries
out 0 2 io | out_bit''', '''in > l
rom > rot : shift
l > rot
rot > sub
r > sub
sub > min
min > upd
sub > upd : Q
upd > l : new L
upd > r : new R
l > out'''))

add('ldpc-encoder', 'LDPC encoder core', 'Columns of data bits are rotated and added up row by row. The sums are the parity bits and go back into the memory.',
    flow('''in 0 1 io | in_bit
col 1 1 step | Column register | 384 bits
ram 2 1 store | Column memory | 68 columns
rom 1 0 store | Table | column, shift V
mod 2 0 step | V mod Zc | 4 stages
rot 3 0.5 focus | Rotator | 3 stages
acc 4 0.5 step | XOR sum | 384 bits
sel 3 2 step | Bit select
out 4 2 io | out_bit''', '''in > col
col > ram
rom > ram : column
rom > mod
mod > rot : amount
ram > rot
rot > acc
acc > ram : end of row
ram > sel
sel > out'''))

add('ldpc-ratematch', 'LDPC rate matching core', 'Bits are stored without the fillers. A ring of pointers then reads them in the interleaved order.',
    flow('''in 0 0 io | in_bit
f 1 0 step | Filler position? | fs <= t < fe
x 1 1 ext | Dropped
ram 2 0 store | Bit memory | 32768 bits
o 3 0 io | out_bit
c 3 1 io | first, step, nn
p 2 1 focus | Ring of pointers | one per bit of a symbol''', '''in > f
f > x : yes
f > ram : no
ram > o
c > p
p > ram : address'''))

add('ldpc-raterecover', 'LDPC rate recovery core', 'Each received value is added to the stored one. At the output, fillers become +31 and bits that were never sent become 0.',
    flow('''in 0 0 io | llr
a 1 0 focus | Add and limit | -31 to 31
ram 2 0 store | Soft memory | 8 banks
p 2 1 step | Ring of pointers | address
fw 1 1 step | Newest value | pending write first
m 3 0 step | Position? | filler, unused, normal
o 4 0 io | out_llr | +31, 0 or value''', '''in > a
a > ram
p > ram
ram > fw
fw > a : old value
ram > m
m > o'''))

add('pbch-tx', 'PBCH payload core', 'Message and timing bits are read in the order of the table, scrambled and protected with a checksum.',
    flow('''m 0 0 io | Message | 24 bits
t 0 1 io | Timing | sfn, hrf, ext
p 1 0 store | Payload register | 32 bits
x 2 0 focus | XOR
g 1 1 step | Gold sequence | seed ncellid
c 3 1 step | CRC24C
o 3 0 io | out_bit | 32 + 24 bits''', '''m > p
t > p
p > x : table order
g > x
x > o
x > c
c > o'''))

add('pbch-rx', 'PBCH receive core', 'The checksum is checked, the bits are descrambled and put back in their order.',
    flow('''i 0 0 io | Decoded bits | 56 bits
c 1 1 step | CRC24C check
ok 2 1 io | crc_ok
r 1 0 store | Register | 32 bits
x 2 0 focus | XOR
g 3 1 step | Gold sequence | seed ncellid
o 3 0 step | Table backwards
m 4 0 io | Message | 24 bits
s 4 1 io | sfn, hrf, ext''', '''i > r
i > c
c > ok
r > x
g > x
x > o
o > m
o > s'''))

add('polar-decoder', 'Polar list decoder core', 'Four candidate paths are extended bit by bit. After the last bit, the first path with a correct checksum is the result.',
    flow('''l 0 0 io | in_llr | N values
k 0 1 io | in_kind, in_pos
ch 1 0 store | Value memories | channel and internal
pe 2 0 step | f/g units | one per path
dec 3 0 focus | Decide a bit | 8 candidates, keep 4
ps 2 1 store | Partial sums
tb 3 1 store | Decisions | parent, bit
tr 3 2 step | Trace back | best path first
crc 2 2 step | CRC check
out 1 2 io | out_bit, crc_ok''', '''l > ch
ch > pe
pe > dec
dec > ps
ps > pe
k > dec
dec > tb
tb > tr
tr > crc
crc > tr : next path
crc > out : pass'''))

add('polar-encoder', 'Polar encoder core', 'Setup marks which positions carry data. The bits are placed there and ten XOR stages compute the code word.',
    flow('''cfg 0 0 io | k, e, nmax10
s 1 0 step | Setup | code length, mode
q 1 1 store | Reliability table | 1024 entries
t 2 0 store | Type memory | frozen, data, parity
u 3 0 step | Build u | with parity register
x 3 1 focus | 10 XOR stages
o 3 2 io | out_bit
i 0 2 io | in_bit
b 1 2 store | Bit memory | interleaved''', '''cfg > s
s > t : pass 1
q > t : pass 2
t > u
i > b
b > u
u > x
x > o'''))

add('polar-ratematch', 'Polar rate matching core', 'The coded bits are stored and read again in the order of two interleavers.',
    flow('''i 0 0 io | in_bit
r 1 0 store | Bit memory | 1024 bits
o 2 0 io | out_bit
s 3 1 io | k, e | code length, mode
a 2 1 focus | Position in the triangle | plus offset, modulo N
j 1 1 step | Sub-block order | J(n)''', '''i > r
r > o
s > a
a > j
j > r : address'''))

add('polar-raterecover', 'Polar rate recovery core', 'Received values are added at the position of their coded bit. Bits that were not sent start with 0 or +31.',
    flow('''i 0 0 io | in_soft
a 1 0 focus | Add and limit
r 2 0 store | Soft memory | 1024 values
o 3 0 io | out_soft
n 1 1 step | First fill | 0 or +31
x 2 1 step | Address of the bit | same as rate matching''', '''i > a
a > r : new
r > a : old
r > o
n > r
x > r'''))

add('segmentation', 'Where segmentation sits', 'The transport block is cut into code blocks before the encoder and joined again after the decoder.',
    flow('''tb 0 0 io | Transport block | A bits
s 1 0 focus | Segmentation | cb_segment_hdl
e 2 0 ext | LDPC encoder | C blocks of K bits
ch 3 0.5 ext | Channel | with rate matching
d 2 1 ext | LDPC decoder | C blocks of K bits
r 1 1 focus | Desegmentation | cb_desegment_hdl
t2 0 1 io | Transport block | cb_err, tb_err''', '''tb > s
s > e
e > ch
ch > d
d > r
r > t2'''))

cv = Canvas(800, 200)
for x, w, t, f in ((40, 380, 'transport block bits', OK), (420, 120, 'TB CRC', PAR), (540, 110, 'CB CRC', PAR), (650, 110, 'fillers', ('{paper2}', '{muted}'))):
    cv.rect(x, 36, w, 44, *f, 0)
    cv.text(x + w / 2, 63, t, 13)
for x1, y, t in ((650, 112, "K' bits"), (760, 152, 'K bits, the encoder input')):
    cv.path(f'M40 {y - 6} V{y + 6} M40 {y} H{x1} M{x1} {y - 6} V{y + 6}')
    tw = width(t, 12, True) + 12
    cv.rect((40 + x1) / 2 - tw / 2, y - 9, tw, 18)
    cv.text((40 + x1) / 2, y + 4, t, 12, '{ink}', True)
cv.text(40, 188, 'Last code block. The CB CRC exists only if there is more than one code block.', 12, '{soft}', anchor='start')
add('code-block', 'What is inside a code block', "The last code block holds transport block bits, the transport block checksum, its own checksum and fillers. K' counts all but the fillers.", cv)

add('cbg', 'Sending only the damaged groups again', 'The selector passes only the signalled groups. The merger combines the new blocks with the bits decoded before.',
    flow('''s 0 0 ext | Segmentation | all blocks
sel 1 0 focus | Select groups | cbg_select_hdl
e 2 0 ext | LDPC encoder
d 2 1 ext | LDPC decoder
m 1 1 focus | Merge groups | cbg_merge_hdl
ds 0 1 ext | Desegmentation | all blocks
mem 1 2 store | Bits decoded before''', '''s > sel
sel > e
e ~> d : channel
d > m
m > ds
mem > m : old
m > mem : new'''))

add('sidelink', 'Sidelink control and data', 'Stage 1 of the control information has its own channel. Stage 2 travels together with the data.',
    flow('''f 0 0 io | SCI fields
p 1 0 step | Fields to bits | field_packer_hdl
c 2 0 step | CRC24C | starts with 24 ones
e 3 0 step | Polar coding | encoder, rate matching
cc 4 0 io | PSCCH | stage 1
m 3 1 focus | Multiplexer | slsch_mux_hdl
d 2 1 ext | Data bits | LDPC chain
sc 4 1 io | PSSCH | stage 2 and data''', '''f > p
p > c
c > e
e > cc : stage 1
e > m : stage 2
d > m
m > sc'''))

add('small-block-encoder', 'Small block encoder core', 'Every coded bit is the XOR of the message bits that one table row selects.',
    flow('''b 0 0 io | in_bit
c 1 0 store | Message register | 11 bits
x 2 0 focus | AND, then XOR
s 3 0 io | out_sym
p 1 1 step | Position counters
r 2 1 store | Table | 32 x 11 bits''', '''b > c
c > x
x > s
p > r
r > x'''))

add('small-block-decoder', 'Small block decoder core', 'All possible messages are compared with the received values. The one with the largest sum wins.',
    flow('''l 0 0 io | in_llr
a 1 0 store | Accumulators | 32 values
n 2 0 step | Change signs | by code bit
t 3 0 step | Adder tree | 5 stages
m 3 1 focus | Keep the largest
o 3 2 io | out_bit
k 0 1 step | Count messages | 0 to 2^K - 1
g 1 1 step | Code word | of this message''', '''l > a
a > n
n > t
t > m
m > o
k > g
g > n'''))

add('uci-pucch', 'Uplink control on PUCCH', 'Reports and acknowledgements become one or two bit sequences. Each is coded on its own, and both are multiplexed.',
    flow('''a 0 0 io | HARQ-ACK, SR
r 0 1 io | CSI reports
b 1 0.5 step | Bit sequences | one or two
c1 2 0 step | Sequence 1 | CRC, code, rate match
c2 2 1 step | Sequence 2 | CRC, code, rate match
m 3 0.5 focus | Multiplexer | ulsch_mux_hdl
g 4 0.5 io | PUCCH bits''', '''a > b
r > b
b > c1
b > c2
c1 > m
c2 > m
m > g'''))

add('uci-receive', 'Receiving uplink control', 'After demultiplexing, long messages take the polar path and short ones the small block path.',
    flow('''s 0 0 io | Soft values
d 1 0 step | Demultiplex | ulsch_demux_hdl
p 2 0 step | Remove padding | uci_concat_hdl
r 3 0 step | Rate recovery | polar_raterecover_hdl
l 3 1 step | List decoder | polar_decoder_hdl
j 2 1 focus | Join blocks, check | uci_desegment_hdl
b 1 1 step | Short messages | small_block_decoder_hdl
f 1 2 io | Field values''', '''s > d
d > p : 12 bits or more
p > r
r > l
l > j
j > f
d > b : 1 to 11
b > f'''))

add('uci-segmentation', 'Uplink control segmentation core', 'A zero is put in front if the length is odd. Then each block gets its checksum.',
    flow('''i 0 0 io | in_bit
z 0 1 step | Zero in front | odd length
m 1 0 step | Select
c 1 1 focus | CRC6 or CRC11
o 2 0 io | out_bit
p 3 0 ext | Polar encoder''', '''i > m
z > m
m > c
c > m
m > o
o > p'''))

add('ulsch-demux', 'Uplink demultiplexer core', 'Counters find the owner of each resource element, and the soft value goes to that stream.',
    flow('''i 0 0 io | in_soft
t 0 1 io | Layout | one row per symbol
r 1 0 step | Output register
c 1 1 focus | Four counters | who owns this place?
u 2 0 io | User data | to rate recovery
k 2 1 io | HARQ-ACK
s 2 2 io | CSI part 1 and 2''', '''i > r
t > c
c > r
r > u
r > k
r > s'''))

add('ulsch-mux', 'Uplink multiplexer core', 'Counters find the owner of each resource element, and the next bits of that stream go to the output.',
    flow('''u 0 0 io | User data
k 0 1 io | HARQ-ACK
s 0 2 io | CSI part 1 and 2
t 2 1 io | Layout | one row per symbol
m 1 0 step | Select a stream
c 1 1 focus | Four counters | who owns this place?
o 2 0 io | out_sym''', '''u > m
k > m
s > m
t > c
c > m
m > o'''))

add('wakeup-tx', 'Wake-up encoder core', 'The same bits are sent twice: as on-off pulses for simple receivers and as a sequence number.',
    flow('''c 0 0.5 io | Information | K bits
e 1 0 step | Small block code
r 2 0 step | Repeat | to E_WUS bits
l 3 0 focus | Line code | 0 is 10, 1 is 01
g 4 0 io | On-off pulses | out_seq = 0
p 1 1 step | Zeros in front
r1 2 1 step | Repeat
f 4 1 io | Sequence bits | out_seq = 1''', '''c > e
c > p
e > r
r > l
l > g
p > r1
r1 > f'''))

add('wakeup-rx', 'Wake-up decoder core', 'Pulse pairs are compared and decoded. The sequence bits are added up and decided separately.',
    flow('''y0 0 0 io | Pulse values
d 1 0 step | Difference of pairs
s 2 0 focus | Small block decoder
c0 3 0 io | K bits | out_seq = 0
y1 0 1 io | Sequence values
a 1 1 step | Add repetitions
h 2 1 step | Sign | drop the zeros
c1 3 1 io | K bits | out_seq = 1''', '''y0 > d
d > s
s > c0
y1 > a
a > h
h > c1'''))

add('setup-cores', 'Setup cores compute the configuration', 'The scheduler gives a few plain numbers to a setup core. It computes the ports of the data cores, for all code blocks one after the other.',
    flow('''s 0 0 io | Scheduling values | A, G, rate, rv ...
u 1 0 focus | Setup core | sch_setup_hdl
k 0 1 ext | Software instead | functions in src/
c 2 0 step | Once per transmission | bg2, zc, k, c
r 2 1 step | One row per block | n, fs, first, step, e
d 3 0 step | Segmentation, LDPC
m 3 1 step | Rate matching''', '''s > u
u > c
u > r
k ~> r : same values
c > d
r > m'''))

cv = Canvas(760, 252)
for j, (n, on) in enumerate([('start', (1, 2)), ('done', (6, 7)), ('out_valid', (6, 11)), ('next', None), ('out_last', (10, 11))]):
    lo, hi = 52 + j * 36, 32 + j * 36
    cv.text(40, lo - 4, n, 13, mono=True, weight=600, anchor='start')
    on = [on] if on else [(7, 8), (8, 9), (9, 10), (10, 11)]
    d = f'M130 {lo}'
    if n == 'next':
        on = [(7, 8), (9, 11)]
    for a, b in on:
        d += f' H{130 + a * 44} V{hi} H{130 + b * 44} V{lo}'
    cv.path(d + f' H{130 + 13 * 44}', '{accent}' if n == 'start' else '{ink}', 1.8)
for x, t in ((1.5, 'values taken'), (4, 'computing'), (9, 'rows')):
    cv.text(130 + x * 44, 228, t, 11, '{soft}')
add('setup-timing', 'One configuration through a setup core', 'After start the core computes. Done marks the result. Cores with rows then show one row at a time, and next takes it.', cv)

add('sch-setup', 'LDPC setup core', 'From size, rate and coded bits the core finds the base graph, the code blocks, the lifting size and the rate matching ports of each block.',
    flow('''i 0 0 io | Scheduling values | A, G, rate, rv ...
b 1 0 step | Cut into blocks | base graph, C, K'
z 2 0 focus | Find the lifting size | Kb x Zc >= K'
r 2 1 step | Rate matching values | E, start, step
p 3 0 io | Ports for all blocks | bg2, zc, k, c
q 3 1 io | One row per block | n, first, step, e''', '''i > b
b > z
z > p
z > r
r > q'''))

add('polar-decoder-setup', 'Polar decoder setup core', 'The core marks the positions lost by rate matching, takes the most reliable remaining ones for data, and shows one role per position.',
    flow('''i 0 0 io | K, E, direction
a 1 0 step | Mark lost positions | from rate matching
b 2 0 focus | Take the best positions | most reliable first
t 2 1 store | Reliability table | 1024 entries
m 3 0 store | Role memory | one per position
d 4 0 ext | List decoder | polar_decoder_hdl
r 4 1 ext | Rate recovery | asks for each row''', '''i > a
a > b
t > b
b > m
m > d
r > m : next'''))

add('uci-pusch-setup', 'Setup core for control information on PUSCH', 'The resource elements are added up, limits and demand of each information type are computed, and the smaller value wins.',
    flow('''m 0 0 io | Elements per symbol
u 0 1 io | Payload sizes | beta, rate ...
s 1 0 step | Add them up | by symbol
n 1 1 step | Demand | of each type
l 2 0 focus | The smaller one | limit or demand
q 3 0 io | Q' | elements per type
e 3 1 io | Coded bits | E and G''', '''m > s
s > l : limit
u > n
n > l
l > q
l > e'''))

add('ulsch-mux-setup', 'Setup core for the uplink multiplexer', 'The core splits the lengths over the hops and decides for every symbol how many elements each type gets and how far apart they are.',
    flow('''q 0 0 io | Q' of each type
m 0 1 io | Elements per symbol
h 1 0 step | Split into hops
s 2 0 focus | Share each symbol | count and spacing
r 3 0 store | Row memory | one row per symbol
x 4 0 ext | Multiplexer | ulsch_mux_hdl''', '''q > h
m > h
h > s
s > r
r > x'''))

add('pucch-setup', 'PUCCH setup core', 'The size of the PUCCH gives the coded bits, the code rate gives the share of the first sequence, and a table gives the order of the symbols.',
    flow('''f 0 0 io | Format, symbols | blocks, spreading
r 0 1 io | A1, code rate
t 1 0 step | All coded bits | E_tot
s 2 0 focus | Split | first sequence, rest
g 2 1 store | Symbol sets | clause 6.3.1.6
e 3 0 io | E1 and E2
m 3 1 io | One row per symbol | for ulsch_mux_hdl''', '''f > t
t > s
r > s
s > e
s > m
g > m'''))

add('sci2-setup', 'Setup core for the second-stage SCI', 'The smaller of demand and limit is rounded up to a full resource block of the data channel. The data gets the rest.',
    flow('''i 0 0 io | Payload, beta, rate
a 0 1 io | Resources, alpha
d 1 0 step | Demand
l 1 1 step | Limit | share alpha
w 2 0 focus | Fill whole blocks | up to the smaller one
q 3 0 io | Length of SCI | g_sci2
g 3 1 io | Length of data | g_slsch''', '''i > d
a > l
d > w
l > w
w > q
w > g'''))
