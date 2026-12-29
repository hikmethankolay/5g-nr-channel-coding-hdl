"""Writes all diagrams to docs/images/. Run from the project folder: python3 docs/diagrams/generate.py"""
import sys
from pathlib import Path
here = Path(__file__).resolve().parent
sys.path.insert(0, str(here))
from content import D

out = here.parent / 'images'
out.mkdir(exist_ok=True)
for slug, (title, desc, cv) in D.items():
    for theme in ('light', 'dark'):
        (out / f'{slug}-{theme}.svg').write_text(cv.svg(slug, title, desc, theme), encoding='utf-8')
print(f'{len(D)} diagrams, {2 * len(D)} files in docs/images')
