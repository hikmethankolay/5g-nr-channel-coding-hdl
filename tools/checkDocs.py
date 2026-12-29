"""Checks the documentation: links, anchors, named files, diagrams, and that every core is in the README. Run from the project folder."""
import glob
import os
import re
import sys

PAGES = [f for f in glob.glob('**/*.md', recursive=True) if not f.startswith(('build', 'specs'))] + glob.glob('.github/*.md')
problems, linked = [], {'README.md'}


def plain(f):
    return re.sub(r'```.*?```', '', open(f, encoding='utf-8').read(), flags=re.S)


def anchors(f):
    return {re.sub(r'[^\w\- ]', '', h.lower()).strip().replace(' ', '-') for h in re.findall(r'^#+ (.+)$', plain(f), re.M)}


for f in PAGES:
    text = plain(f)
    for link in re.findall(r'\]\(([^)\s]+)\)', text) + re.findall(r'(?:src|srcset)="([^"]+)"', text):
        if link.startswith('http'):
            continue
        name, _, anchor = link.partition('#')
        target = os.path.normpath(os.path.join(os.path.dirname(f), name)) if name else f
        linked.add(target)
        if not os.path.exists(target) or (anchor and anchor not in anchors(target)):
            problems.append(f'{f}: broken link {link}')
    for name in set(re.findall(r'`((?:src|hdl|test|tools|data)/[\w./]+\.\w+)`', text)):
        if not os.path.exists(name) and name != 'data/dci_meanings.csv':     # not published, see docs/getting-started.md
            problems.append(f'{f}: no such file {name}')
problems += [f'{p}: no page links to it' for p in glob.glob('docs/**/*.md', recursive=True) if p not in linked]
problems += [f'{p}: diagram not used' for p in glob.glob('docs/images/*') if os.path.normpath(p) not in linked]
readme = open('README.md', encoding='utf-8').read()
for path in glob.glob('hdl/*_hdl.m'):
    core = os.path.basename(path)[:-2]
    if core not in readme:
        problems.append(f'README.md: core {core} is missing')
    if not os.path.exists(f'rtl/{core}/{core}.v'):
        problems.append(f'rtl: no Verilog for {core}')
print('\n'.join(problems) or f'{len(PAGES)} pages checked, no problem')
sys.exit(bool(problems))
