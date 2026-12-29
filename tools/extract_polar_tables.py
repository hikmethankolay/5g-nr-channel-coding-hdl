"""Extract the polar code tables of TS 38.212 from the specification (.docx) into data/polar_*.csv.
Usage: python3 extract_polar_tables.py 38212-k00.docx outdir
  polar_sequence.csv    Table 5.3.1.2-1, Q_0..Q_1023, one index per line, least reliable first
  polar_interleaver.csv Table 5.3.1.1-1, PI_IL^max(0..163)
  polar_subblock.csv    Table 5.4.1.1-1, P(0..31)"""
import sys
from spec_docx import select, tables

docx, out = sys.argv[1:3]
found = tables(docx)


def extract(number, n, name):
    """The table holds side-by-side (index, value) pairs."""
    rows = [r for part in select(found, number) for r in part if r[0].isdigit()]
    pairs = [(int(i), int(v)) for r in rows for i, v in zip(r[::2], r[1::2]) if i]
    tab = dict(pairs)
    assert len(pairs) == n and sorted(tab) == list(range(n)), (name, "indices", len(pairs))
    assert sorted(tab.values()) == list(range(n)), (name, "not a permutation")
    with open(f"{out}/{name}.csv", "w") as f:
        f.writelines(f"{tab[i]}\n" for i in range(n))
    print(name, n, "entries, permutation ok")
    return tab

extract("5.3.1.1-1", 164, "polar_interleaver")
extract("5.4.1.1-1", 32, "polar_subblock")
q = extract("5.3.1.2-1", 1024, "polar_sequence")

# A valid polar sequence respects the partial order: i is never more reliable than j when the
# set bits of i are a subset of the set bits of j. This catches swapped or misread entries.
rel = {v: i for i, v in q.items()}
bad = [(i, i | 1 << b) for i in range(1024) for b in range(10) if not i >> b & 1 and rel[i] > rel[i | 1 << b]]
assert not bad, ("polar_sequence", "partial order", bad)
