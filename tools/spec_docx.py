"""Reads the tables of a 3GPP specification in .docx form (standard library only).
tables(path) -> list of (caption, rows); rows are lists of cell texts, a horizontally merged cell counts once.
The caption is the last paragraph before the table that starts with "Table". A following table without its own
caption keeps the previous one (tables split over several parts)."""
import re
import zipfile
import xml.etree.ElementTree as ET

W = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"
M = "{http://schemas.openxmlformats.org/officeDocument/2006/math}"


def text(node):
    out = []
    for n in node.iter():
        if n.tag in (W + "t", M + "t"):
            out.append(n.text or "")
        elif n.tag in (W + "tab", W + "br"):
            out.append(" ")
        elif n.tag == W + "p":
            out.append("\n")
    return re.sub(r"[ \u00a0]+", " ", "".join(out)).strip()


def tables(path):
    body = ET.fromstring(zipfile.ZipFile(path).read("word/document.xml")).find(W + "body")
    found, caption = [], ""
    for node in body.iter():
        if node.tag == W + "p":
            t = text(node)
            if t.startswith("Table "):
                caption = t
        elif node.tag == W + "tbl":
            rows = [[text(c) for c in r.findall(W + "tc")] for r in node.findall(W + "tr")]
            found.append((caption, rows))
    return found


def select(found, number):
    """All tables whose caption is 'Table <number>:' """
    hit = [r for c, r in found if re.match(rf"Table {re.escape(number)}\s*[:\s]", c)]
    assert hit, f"table {number} not found"
    return hit
