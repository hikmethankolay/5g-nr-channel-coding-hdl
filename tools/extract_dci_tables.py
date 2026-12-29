"""Extract the value tables of the DCI formats, TS 38.212 clauses 7.3.1.1 and 7.3.1.2, from the .docx file.
Usage: python3 extract_dci_tables.py 38212-k00.docx outdir

dci_precoding.csv    : table, column, layers, value, tpmi       7.3.1.1.2-2 to -5V. reserved: tpmi = -1, layers = 0 if
                       not stated. column = position in the printed table. "Second precoding" tables (2C, 2D, 2E, 4B,
                       4C, 5V) restart value at 0 for every number of layers.
dci_antenna_ports.csv: table, codewords, value, cdm_groups, front_load, nscid, ports
                       reserved: cdm_groups = 0, ports empty. -1 = the table has no such column.
dci_sri.csv          : table, nsrs, layers, value, sris         7.3.1.1.2-28 to -32B. reserved: sris empty
                       "Second SRI" tables (29A, 30A, 31A) restart value at 0 for every number of layers
dci_meanings.csv     : table, group, value, meaning             all other tables. group = position of the value column in
                       the printed table, further columns are joined by ' | '
Every list must cover 0..2^w-1 without gap or overlap (meanings: 0..n-1)."""
import csv
import re
import sys
from collections import defaultdict
from itertools import combinations
from spec_docx import tables

docx, out = sys.argv[1:3]
T = defaultdict(list)                                    # table number: rows
TITLE = {}
for caption, rows in tables(docx):
    m = re.match(r"Table (7\.3\.1\.[12]\.\d-\d+[A-Z]?(?:-1)?)\b", caption)
    if m:
        T[m[1]] += rows
        TITLE[m[1]] = caption

DOTS = ("…", "...")
IDX = re.compile(r"\d+([-~]\d+)?")


def power2(n):
    return n > 1 and n & (n - 1) == 0


def rng(s):                                              # '9-15', '16~127' or '3'
    a = [int(x) for x in re.split("[-~]", s)]
    return list(range(a[0], a[-1] + 1))


def columns(name):
    """The side by side lists of a table: [[(value text, [cells]), ...], ...]"""
    rows = T[name]
    head = next(k for k, r in enumerate(rows) if re.match("Value|Bit field|Entry", r[0]))
    starts = [k for k, c in enumerate(rows[head]) if re.match(r"Value(?! of to be)|Bit field|Entry", c)]
    lists = [[] for _ in starts]
    for r in rows[head + 1:]:
        for g, (a, b) in enumerate(zip(starts, starts[1:] + [len(rows[head])])):
            if len(r) >= b and (IDX.fullmatch(r[a]) or r[a] in DOTS):
                key = (name, g + 1)
                v = ERRATA[key][1] if key in ERRATA and ERRATA[key][0] == r[a] else r[a]
                used[key] = used.get(key, 0) + (v != r[a])
                lists[g].append((v, r[a + 1:b]))
    return lists


# (table, list): (printed, correct). The printed ranges contradict the rows around them
ERRATA = {("7.3.1.1.2-5I", 1): ("698-1023", "668-1023"),  # 667 is followed by '698-1023 reserved'
          ("7.3.1.1.2-5J", 2): ("303-511", "304-511"),    # 303 is also '2 layers: TPMI=271'
          ("7.3.1.1.2-5L", 2): ("119-127", "120-127"),    # 119 is also '2 layers: TPMI=103'
          ("7.3.1.1.2-5L", 4): ("704-1024", "704-1023"),
          ("7.3.1.1.2-5S", 2): ("944-1023", "947-1023"),  # 944..946 have entries
          ("7.3.1.1.2-18A", 1): ("3-15", "5-15"),         # 3 and 4 have entries
          ("7.3.1.1.2-23A", 1): ("12-31", "2-31"),         # 1 is followed by '12-31 Reserved'
          ("7.3.1.1.2-30B", 3): ("63-127", "63")}         # 63 combinations need 6 bits, clause 7.3.1.1.2 says the same
used = {}


# ---- precoding -------------------------------------------------------------------------------------------------------
def precoding(name):
    rows = []
    for c, cells in enumerate(columns(name), 1):
        res = []                                         # [layers, value, tpmi]
        for k, (idx, (x,)) in enumerate(cells):
            if idx in DOTS:                              # interpolate between the rows above and below
                assert x in DOTS, (name, c, k)
                l0, v0, t0 = res[-1]
                n = int(cells[k + 1][0]) - v0
                res += [[l0, v0 + i, t0 + i] for i in range(1, n)]
                want = [l0, v0 + n, t0 + n]
                continue
            layer = re.match(r"(\d) layer", x)
            tpmi = re.search(r"(?:TPMI\s*=\s*|: )(\d+)$", x)  # 'TPMI=' is missing in 5M value 165 and 5P value 426
            assert tpmi or "eserved" in x, (name, c, idx, x)
            new = [[int(layer[1]) if layer else 0, v, int(tpmi[1]) if tpmi else -1] for v in rng(idx)]
            assert k == 0 or cells[k - 1][0] not in DOTS or new == [want], (name, c, idx, x)
            res += new
        blocks = [res]
        if name[10:] in {"2C", "2D", "2E", "4B", "4C", "5V"}:  # one list 0..2^w-1 per number of layers
            first = [k for k, r in enumerate(res) if r[1] == 0]
            blocks = [res[a:b] for a, b in zip(first, first[1:] + [len(res)])]
            for b in blocks:
                for r in b:
                    r[0] = r[0] or b[0][0]               # 'reserved' without a layer count
                assert len({r[0] for r in b}) == 1, (name, c)
        assert len({len(b) for b in blocks}) == 1, (name, c)
        for b in blocks:
            assert [r[1] for r in b] == list(range(len(b))) and power2(len(b)), (name, c, len(b), b[-3:])
            tpmis = [(r[0], r[2]) for r in b if r[2] >= 0]
            assert len(set(tpmis)) == len(tpmis), (name, c, "TPMI listed twice")
            rows += [[name, c, *r] for r in b]
    return rows


# ---- antenna ports ---------------------------------------------------------------------------------------------------
def antenna(name):
    two = "maxLength=2" in TITLE[name].replace(" ", "")
    rank = re.search(r"rank ?= ?(\d)", TITLE[name])
    rows = []
    for g, cells in enumerate(columns(name), 1):
        res = []
        for idx, t in cells:
            if t[0].lower().startswith("reserve"):
                row = [0, 0 if two else -1, -1, ""]
            else:
                p, _, scid = t[1].replace(" ", "").partition(",nSCID=")
                p = [x for a in p.split(",") for x in rng(a)]
                assert len(set(p)) == len(p) and p == sorted(p), (name, idx, t)
                assert not rank or len(p) == int(rank[1]), (name, idx, t)
                row = [int(t[0]), int(t[2]) if two else -1, int(scid) if scid else -1, " ".join(map(str, p))]
                assert 1 <= row[0] <= 3 and row[1] in (-1, 1, 2), (name, idx, t)
            res += [(v, row) for v in rng(idx)]
        assert [v for v, _ in res] == list(range(len(res))) and power2(len(res)), (name, g, [v for v, _ in res])
        rows += [[name, g, v, *r] for v, r in res]
    return rows


# ---- SRI -------------------------------------------------------------------------------------------------------------
# table: (largest number of layers, N_SRS of the columns, True = list per number of layers)
SRI = {"28": (1, (2, 3, 4), 0), "28A": (1, (5, 6, 7, 8), 0), "29": (2, (2, 3, 4), 0), "29A": (2, (2, 3, 4), 1),
       "29B": (2, (5, 6, 7, 8), 0), "30": (3, (2, 3, 4), 0), "30A": (3, (2, 3, 4), 1), "30B": (3, (5, 6, 7, 8), 0),
       "31": (4, (2, 3, 4), 0), "31A": (4, (2, 3, 4), 1), "31B": (4, (5, 6, 7, 8), 0), "31C": (5, (5, 6, 7, 8), 0),
       "31D": (6, (5, 6, 7, 8), 0), "31E": (7, (5, 6, 7, 8), 0), "31F": (8, (5, 6, 7, 8), 0), "32": (1, (2,), 0),
       "32A": (1, (3,), 0), "32B": (1, (4,), 0)}


def combos(n, k):
    return [",".join(map(str, c)) for c in combinations(range(n), k)]


def sri(name):
    """The rule behind the tables: all combinations in lexicographic order, few layers first. Every printed row
    must agree with it. returns rows, number of printed values"""
    layers, sets, second = SRI[name]
    table, rows, count = "7.3.1.1.2-" + name, [], 0
    lists = columns(table)
    assert len(lists) == len(sets), name
    for n, cells in zip(sets, lists):
        by_layer = [combos(n, k) for k in range(1, min(layers, n) + 1)]
        blocks = by_layer if second else [sum(by_layer, [])]
        size = 1 << (max(map(len, blocks)) - 1).bit_length()
        for k, b in enumerate(blocks, 1):
            for v in range(size):
                s = b[v] if v < len(b) else ""
                rows.append([table, n, k if second else s.count(",") + 1 if s else 0, v, s.replace(",", " ")])
        k = -1 if second else 0
        for idx, (x,) in cells:
            if idx in DOTS:
                continue
            k += second and rng(idx)[0] == 0
            for v in rng(idx):
                want = blocks[k][v] if v < len(blocks[k]) else ""
                if x.startswith("s"):                    # s_(0,B), s_(1,B), ...: row B of the list for that many layers
                    f = x.replace(" ", "").split(",")
                    B = int(f[0][2:])
                    assert [q[1:] for q in f] == [f"{i}{B}" for i in range(len(f))], (name, n, idx, x)
                    x = by_layer[len(f) - 1][B]
                assert (want == "") if "eserved" in x else want == x, (name, n, idx, x, want)
                count += 1
        assert max(rng(cells[-1][0])) == size - 1 and k == (len(blocks) - 1), (name, n)
    return rows, count


def check_combinations(name, k):
    """Tables 29B-1 to 31D-1: the lists that s_(i,B) points to"""
    rows = [r for r in T["7.3.1.1.2-" + name]]
    for col, head in enumerate(rows[0][1:], 1):
        n = int(re.search(r"= ?(\d)$", head)[1])
        assert [r[col].replace(" ", "") for r in rows[1:] if r[col]] == combos(n, k), (name, n)


# ---- meanings --------------------------------------------------------------------------------------------------------
def meaning(name):
    rows = []
    for g, cells in enumerate(columns(name), 1):
        binary = all(v in ("00", "01", "10", "11") for v, _ in cells)
        full = []
        for k, (v, t) in enumerate(cells):
            text = " | ".join(" ".join(x.split()) for x in t if x)
            if v in DOTS:                                # 'The k-th entry in X' between the 3rd and the last one
                if k + 1 == len(cells) or not IDX.fullmatch(cells[k + 1][0]):
                    break                                # open end: the pattern goes on, see dciMeaning38212.m
                full += [(i, re.sub(r"\d+(st|nd|rd|th)", f"{i + 1}th", full[-1][1], count=1))
                         for i in range(full[-1][0] + 1, int(cells[k + 1][0]))]
            else:
                full += [(i, text) for i in ([int(v, 2)] if binary else rng(v))]
        if not full:
            continue
        assert [v for v, _ in full] == list(range(len(full))) and len(full) > 1, (name, g, full)
        rows += [[name, g, v, text] for v, text in full]
    assert rows, name
    return rows


pre, ant, srs, mean, printed = [], [], [], [], 0
for name in T:
    if re.fullmatch(r"7\.3\.1\.1\.2-[2-5][A-V]?", name):
        pre += precoding(name)
    elif "Antenna port" in TITLE[name]:
        ant += antenna(name)
    elif name[10:] in SRI and name.startswith("7.3.1.1.2"):
        r, n = sri(name[10:])
        srs += r
        printed += n
    elif not name.endswith("-1") or name.count("-") == 1:
        mean += meaning(name)
for name, k in (("29B-1", 2), ("30B-1", 3), ("31B-1", 4), ("31C-1", 5), ("31D-1", 6)):
    check_combinations(name, k)
assert all(used[k] == 1 for k in ERRATA), "a misprint is no longer in the document: remove it from ERRATA"


def write(file, head, rows, note=""):
    with open(f"{out}/{file}", "w", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(head.split(","))
        w.writerows(rows)
    print(file, len({r[0] for r in rows}), "tables", len(rows), "rows" + note)


write("dci_precoding.csv", "table,column,layers,value,tpmi", pre)
write("dci_antenna_ports.csv", "table,codewords,value,cdm_groups,front_load,nscid,ports", ant)
write("dci_sri.csv", "table,nsrs,layers,value,sris", srs, f", {printed} of them printed")
write("dci_meanings.csv", "table,group,value,meaning", mean)
