"""Extract Tables 5.3.2-2/-3 (LDPC base graphs) from TS 38.212 (.docx) into data/bg{1,2}.csv.
Usage: python3 extract_tables.py 38212-k00.docx outdir      CSV columns: row, col, V(iLS=0..7)"""
import sys
from spec_docx import select, tables

docx, out = sys.argv[1:3]
found = tables(docx)


def parse(number, nrows, ncols, nedges, name):
    halves = ([], [])                             # the table runs down all left halves, then all right halves
    for part in select(found, number):
        for r in part:
            if len(r) != 20 or not any(c.isdigit() for c in (r[2], r[12])):
                continue                          # header
            if [r[k] for k in range(2, 10)] == [str(k) for k in range(8)] and not r[1]:
                continue                          # set index header
            for h in (0, 1):
                e = r[10 * h + 1:10 * h + 10]     # without the row label
                if any(e):
                    halves[h].append([int(c) for c in e])
    row, prev, res = 0, -1, []
    for e in halves[0] + halves[1]:               # columns ascend within a row
        if e[0] <= prev:
            row += 1
        prev = e[0]
        res.append([row] + e)
    kb = ncols - nrows
    assert row == nrows - 1 and len(res) == nedges, (name, row, len(res))
    for i in range(4, nrows):                     # extension part is an identity
        assert [e for e in res if e[0] == i][-1][1:] == [kb + i] + [0] * 8, (name, i)
    with open(f"{out}/{name}.csv", "w") as f:
        f.writelines(",".join(map(str, e)) + "\n" for e in res)
    print(name, len(res), "edges")


parse("5.3.2-2", 46, 68, 316, "bg1")
parse("5.3.2-3", 42, 52, 197, "bg2")
