"""Extract Table 6.3.1.6-1 (PUCCH DMRS and UCI symbols) of TS 38.212 (.docx) into data/pucch_symbols.csv.
Usage: python3 extract_pucch_table.py 38212-k00.docx outdir
pucch_symbols.csv: one line per row of the table: duration, then for symbols 0..13
0 = DMRS, 1..3 = UCI symbol set, -1 = symbol does not exist"""
import re, sys
from spec_docx import select, tables

docx, out = sys.argv[1:3]
rows = []
for part in select(tables(docx), "6.3.1.6-1"):
    for r in part:                                # duration, DMRS symbols, number of sets, set 1..3
        if not r[0].isdigit():
            continue
        sets = [list(map(int, re.findall(r"\d+", c))) for c in [r[1]] + r[3:] if re.search(r"\d", c)]
        assert len(sets) == int(r[2]) + 1, r
        assert sorted(sum(sets, [])) == list(range(int(r[0]))), ("not a partition of the symbols", r)
        rows.append([int(r[0])] + [next((i for i, s in enumerate(sets) if l in s), -1) for l in range(14)])
assert len(rows) == 17 and [r[0] for r in rows] == sorted(r[0] for r in rows) and rows[-1][0] == 14, rows
with open(f"{out}/pucch_symbols.csv", "w") as f:
    f.writelines(",".join(map(str, r)) + "\n" for r in rows)
print(len(rows), "rows, every symbol in exactly one set")
