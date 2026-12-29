"""Draws the diagrams of the documentation as SVG, one light and one dark file each. Standard library only.

flow() places nodes on a grid and routes the arrows itself: right angles only, no shared lines, no line behind a box.
Canvas is for free drawings (timing, bit layouts). A label that does not fit raises an error instead of overlapping.
"""
import heapq
from html import escape

LIGHT = dict(paper='#f5f5f5', paper2='#e4e6ea', ink='#2d3142', muted='#4f5d75', soft='#5a6580', rule='#bfc0c0',
             accent='#bf4520', tint='#f1e7e4', link='#2e5aa8', linktint='#e5eaf3')
DARK = dict(paper='#2d3142', paper2='#40465d', ink='#f5f5f5', muted='#bfc0c0', soft='#b3bccc', rule='#6b7186',
            accent='#f08a59', tint='#413a44', link='#8fb4ea', linktint='#363e55')
SANS = "Geist, 'Segoe UI', Helvetica, Arial, sans-serif"
MONO = "'Geist Mono', ui-monospace, 'SF Mono', Menlo, Consolas, monospace"
G = 8                                                   # routing grid


def width(s, size, mono=False):
    return len(s) * size * (0.62 if mono else 0.58)


class Canvas:
    """Collects SVG elements with color names in braces, so that both themes come from one drawing"""
    def __init__(self, w, h):
        self.w, self.h, self.out = w, h, []

    def rect(self, x, y, w, h, fill='{paper}', stroke='none', rx=6, dash=''):
        d = f' stroke-dasharray="{dash}"' if dash else ''
        self.out.append(f'<rect x="{x:g}" y="{y:g}" width="{w:g}" height="{h:g}" rx="{rx}" fill="{fill}" stroke="{stroke}"{d}/>')

    def text(self, x, y, s, size=14, fill='{ink}', mono=False, weight=400, anchor='middle'):
        self.out.append(f'<text x="{x:g}" y="{y:g}" fill="{fill}" font-size="{size}" font-weight="{weight}" '
                        f'font-family="{MONO if mono else SANS}" text-anchor="{anchor}">{escape(s)}</text>')

    def path(self, d, stroke='{muted}', w=1.4, dash='', arrow=''):
        d2 = f' stroke-dasharray="{dash}"' if dash else ''
        m = f' marker-end="url(#{arrow})"' if arrow else ''
        self.out.append(f'<path d="{d}" fill="none" stroke="{stroke}" stroke-width="{w}"{d2}{m}/>')

    def svg(self, slug, title, desc, theme):
        c = LIGHT if theme == 'light' else DARK
        i = f'{slug}-{theme}'
        marks = ''.join(f'<marker id="{n}" markerWidth="8" markerHeight="6" refX="7" refY="3" orient="auto">'
                        f'<polygon points="0 0, 8 3, 0 6" fill="{c[k]}"/></marker>'
                        for n, k in (('arrow', 'muted'), ('arrow-accent', 'accent')))
        body = '\n'.join(self.out)
        for k, v in c.items():
            body = body.replace('{%s}' % k, v)
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w:g}" height="{self.h:g}" viewBox="0 0 {self.w:g} {self.h:g}" role="img" '
                f'aria-labelledby="{i}-title {i}-desc">\n<title id="{i}-title">{escape(title)}</title>\n'
                f'<desc id="{i}-desc">{escape(desc)}</desc>\n<defs>{marks}</defs>\n'
                f'<rect width="{self.w:g}" height="{self.h:g}" rx="8" fill="{c["paper"]}"/>\n{body}\n</svg>\n')


STYLE = {'step': ('{paper}', '{ink}', ''), 'store': ('{paper2}', '{muted}', ''), 'io': ('{linktint}', '{link}', ''),
         'focus': ('{tint}', '{accent}', ''), 'ext': ('{paper}', '{muted}', '5,4')}
LEGEND = {'step': 'processing step', 'store': 'memory or table', 'io': 'input or output', 'focus': 'the main part',
          'ext': 'outside this block'}


def flow(nodes, edges, zones='', legend=None, rowgap=48):
    """nodes: 'id col row kind | name | line below | ...' per line.  edges: 'a > b : label', 'a ~> b' dashed, 'a => b' accent
    zones: 'title | id id id' per line, a frame around these nodes"""
    N, E, Z = {}, [], []
    for ln in filter(str.strip, nodes.splitlines()):
        head, *txt = [p.strip() for p in ln.split('|')]
        i, col, row, kind = head.split()
        N[i] = dict(c=int(col), r=float(row), k=kind, t=txt)
    for ln in filter(str.strip, edges.splitlines()):
        ab, _, lab = ln.partition(' : ')
        a, op, b = ab.split()
        E.append(dict(a=a, b=b, op=op, l=lab.strip()))
    for ln in filter(str.strip, zones.splitlines()):
        t, ids = ln.split('|')
        Z.append((t.strip(), ids.split()))
    up = lambda v, m: int(-(-v // m) * m)
    cols = max(n['c'] for n in N.values()) + 1
    cw = [112] * cols
    for n in N.values():
        w = max([width(n['t'][0], 14)] + [width(s, 11, True) for s in n['t'][1:]]) + 28
        cw[n['c']] = max(cw[n['c']], up(w, 16))
    lines = max(len(n['t']) for n in N.values())
    H = up(28 + 18 * lines, 16)
    gap = [64] * cols
    for e in E:
        a, b = N[e['a']], N[e['b']]
        if e['l'] and a['r'] == b['r'] and abs(a['c'] - b['c']) == 1:
            c = min(a['c'], b['c'])
            gap[c] = max(gap[c], up(width(e['l'], 11, True) + 40, 16))
    top, left = (56 if Z else 32), 40
    x = [left]
    for c in range(cols):
        x.append(x[-1] + cw[c] + gap[c])
    for n in N.values():
        n.update(x=x[n['c']], y=top + int(n['r'] * (H + rowgap)) // G * G, w=cw[n['c']], h=H)
    W = max(n['x'] + n['w'] for n in N.values()) + left
    B = max(n['y'] + n['h'] for n in N.values()) + (40 if Z else 32)
    kinds = [k for k in STYLE if any(n['k'] == k for n in N.values())]
    legend = len(kinds) > 1 if legend is None else legend
    lw = sum(width(LEGEND[k], 11) + 44 for k in kinds) + 40
    W = max(W, up(lw, 16)) if legend else W
    # leave room for arrows that go around the outside
    best = route(N, E, W, B)
    cv = Canvas(W, B + (40 if legend else 0))
    zr = []
    for t, ids in Z:
        zx, zy = min(N[i]['x'] for i in ids) - 20, min(N[i]['y'] for i in ids) - 32
        zw, zh = max(N[i]['x'] + N[i]['w'] for i in ids) + 20 - zx, max(N[i]['y'] + H for i in ids) + 20 - zy
        cv.rect(zx, zy, zw, zh, 'none', '{rule}', 8, '3,4')
        cv.text(zx + 12, zy + 18, t.upper(), 11, '{soft}', True, 500, 'start')
        zr.append((zx + 8, zy + 4, width(t, 11, True) + 16, 20))
    labels(cv, N, best, zr, W, B)
    for n in N.values():
        f, s, dash = STYLE[n['k']]
        cv.rect(n['x'], n['y'], n['w'], n['h'], f, s, 6, dash)
        y = n['y'] + H / 2 - 9 * (len(n['t']) - 1) + 5
        cv.text(n['x'] + n['w'] / 2, y, n['t'][0], 14, weight=600)
        for j, s2 in enumerate(n['t'][1:]):
            cv.text(n['x'] + n['w'] / 2, y + 18 * (j + 1), s2, 11, '{soft}', True)
    if legend:
        cv.path(f'M{left} {B + 4} H{W - left}', '{rule}', 1)
        lx = left
        for k in kinds:
            f, s, dash = STYLE[k]
            cv.rect(lx, B + 14, 16, 12, f, s, 2, '3,2' if dash else '')
            cv.text(lx + 22, B + 24, LEGEND[k], 11, '{soft}', anchor='start')
            lx += width(LEGEND[k], 11) + 44
    return cv


def route(N, E, W, B):
    gx, gy = W // G, B // G
    solid = {}
    for i, n in N.items():
        for a in range(n['x'] // G - 1, (n['x'] + n['w']) // G + 2):
            for b in range(n['y'] // G - 1, (n['y'] + n['h']) // G + 2):
                solid.setdefault((a, b), set()).add(i)
    used = {}                                           # (cell, axis) -> edge
    ports = set()

    def sides(n):
        x0, x1, y0, y1 = n['x'] // G, (n['x'] + n['w']) // G, n['y'] // G, (n['y'] + n['h']) // G
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        for y in range(y0 + 2, y1 - 1):
            yield (x1, y), (1, 0), abs(y - my)
            yield (x0, y), (-1, 0), abs(y - my)
        for x in range(x0 + 2, x1 - 1):
            yield (x, y1), (0, 1), abs(x - mx)
            yield (x, y0), (0, -1), abs(x - mx)

    order = sorted(E, key=lambda e: (abs(N[e['a']]['c'] - N[e['b']]['c']) + abs(N[e['a']]['r'] - N[e['b']]['r'])))
    for e in order:
        a, b = N[e['a']], N[e['b']]
        free = lambda p: all((p[0] + dx, p[1] + dy) not in ports for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)))
        goal = {(p, (-d[0], -d[1])): c for p, d, c in sides(b) if free(p)}
        q, cost, prev, k = [], {}, {}, 0
        for p, d, c in sides(a):
            if free(p):
                cost[(p, d)] = c * 0.8
                heapq.heappush(q, (c * 0.8, k, p, d)); k += 1
        end = None
        final = {}
        while q:
            c, _, p, d = heapq.heappop(q)
            if (p, d) == 'goal':
                break
            if c > cost.get((p, d), 1e9):
                continue
            if (p, d) in final:
                end = (p, d); break
            for d2 in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if d2 == (-d[0], -d[1]):
                    continue
                r = (p[0] + d2[0], p[1] + d2[1])
                if not (1 <= r[0] < gx and 1 <= r[1] < gy):
                    continue
                turn = d2 != d
                own = solid.get(p, set())
                if turn and own:                         # leave and enter boxes straight
                    continue
                blk = solid.get(r, set())
                if blk - {e['a'], e['b']}:
                    continue
                if blk and not turn:
                    if e['a'] in blk and not (own and e['a'] in own):
                        continue                         # do not touch the source again
                elif blk and turn:
                    continue
                ax = 0 if d2[0] else 1
                side = ((0, 1), (0, -1)) if ax == 0 else ((1, 0), (-1, 0))
                if any(((r[0] + s[0], r[1] + s[1]), ax) in used for s in ((0, 0),) + side):
                    continue
                crossing = (r, 1 - ax) in used
                if turn and (p, 0) in used or turn and (p, 1) in used:
                    continue
                nc = c + 1 + 7 * turn + 14 * crossing
                if e['b'] in blk:
                    n = b
                    inside = n['x'] // G < r[0] < (n['x'] + n['w']) // G and n['y'] // G < r[1] < (n['y'] + n['h']) // G
                    if inside:
                        continue
                    if (r, d2) in goal:
                        nc += goal[(r, d2)] * 0.8
                        if nc < cost.get((r, d2), 1e9):
                            final[(r, d2)] = 1
                    elif n['x'] // G <= r[0] <= (n['x'] + n['w']) // G and n['y'] // G <= r[1] <= (n['y'] + n['h']) // G:
                        continue
                if nc < cost.get((r, d2), 1e9):
                    cost[(r, d2)] = nc
                    prev[(r, d2)] = (p, d)
                    heapq.heappush(q, (nc, k, r, d2)); k += 1
        if end is None:
            raise ValueError(f"no way for the arrow {e['a']} > {e['b']}")
        cells = [end]
        while cells[-1] in prev:
            cells.append(prev[cells[-1]])
        cells.reverse()
        ports.add(cells[0][0]); ports.add(cells[-1][0])
        e['hops'] = []
        for (p, _), (r, d) in zip(cells, cells[1:]):
            ax = 0 if d[0] else 1
            if (r, 1 - ax) in used:
                e['hops'].append(r)
            used[(r, ax)] = 1; used.setdefault((p, ax), 1)
        pts = [cells[0][0]]
        for (p, d), (r, d2) in zip(cells, cells[1:]):
            if d != d2 and p != pts[-1]:
                pts.append(p)
        pts.append(cells[-1][0])
        e['p'] = pts
    return E


def labels(cv, N, E, taken, W, B):
    segs = []
    for e in E:
        for p, q in zip(e['p'], e['p'][1:]):
            segs.append((min(p[0], q[0]) * G, min(p[1], q[1]) * G, abs(p[0] - q[0]) * G, abs(p[1] - q[1]) * G))
    boxes = [(n['x'], n['y'], n['w'], n['h']) for n in N.values()]
    hit = lambda a, b, m: a[0] < b[0] + b[2] + m and b[0] < a[0] + a[2] + m and a[1] < b[1] + b[3] + m and b[1] < a[1] + a[3] + m
    for e in E:
        col, mk = ('{accent}', 'arrow-accent') if e['op'] == '=>' else ('{muted}', 'arrow')
        P = [(x * G, y * G) for x, y in e['p']]
        hops = {(x * G, y * G) for x, y in e['hops']}
        d = f'M{P[0][0]} {P[0][1]}'
        for i in range(1, len(P)):
            (x0, y0), (x1, y1) = P[i - 1], P[i]
            sx, sy = (x1 > x0) - (x1 < x0), (y1 > y0) - (y1 < y0)
            on = sorted((h for h in hops if (h[0] - x0) * sy == 0 and (h[1] - y0) * sx == 0 and h not in ((x0, y0), (x1, y1))
                         and min(x0, x1) <= h[0] <= max(x0, x1) and min(y0, y1) <= h[1] <= max(y0, y1)),
                        key=lambda h: abs(h[0] - x0) + abs(h[1] - y0))
            for h in on:
                d += f' L{h[0] - 5 * sx} {h[1] - 5 * sy} A5 5 0 0 1 {h[0] + 5 * sx} {h[1] + 5 * sy}'
            if i < len(P) - 1:
                x2, y2 = P[i + 1]
                tx, ty = (x2 > x1) - (x2 < x1), (y2 > y1) - (y2 < y1)
                sweep = 1 if sx * ty - sy * tx > 0 else 0
                d += f' L{x1 - 8 * sx} {y1 - 8 * sy} A8 8 0 0 {sweep} {x1 + 8 * tx} {y1 + 8 * ty}'
            else:
                d += f' L{x1} {y1}'
        cv.path(d, col, 1.6 if e['op'] == '=>' else 1.4, '5,4' if e['op'] == '~>' else '', mk)
    for e in E:
        if not e['l']:
            continue
        w, h = width(e['l'], 11, True) + 8, 16
        P = [(x * G, y * G) for x, y in e['p']]
        cand = []
        for (x0, y0), (x1, y1) in zip(P, P[1:]):
            L = abs(x1 - x0) + abs(y1 - y0)
            for f in (0.5, 0.4, 0.6, 0.3, 0.7, 0.2, 0.8):
                mx, my = x0 + (x1 - x0) * f, y0 + (y1 - y0) * f
                if y0 == y1:
                    cand += [(-L + 200 * abs(f - .5), mx - w / 2, y0 - 6 - h), (-L + 5 + 200 * abs(f - .5), mx - w / 2, y0 + 6)]
                else:
                    cand += [(-L + 200 * abs(f - .5), mx + 7, my - h / 2), (-L + 5 + 200 * abs(f - .5), mx - 7 - w, my - h / 2)]
        for _, x, y in sorted(cand):
            r = (x, y, w, h)
            if x > 4 and y > 4 and x + w < W - 4 and y + h < B and not any(hit(r, b, 3) for b in boxes) \
                    and not any(hit(r, s, 4) for s in segs) and not any(hit(r, t, 3) for t in taken):
                taken.append(r)
                cv.text(x + w / 2, y + 12, e['l'], 11, '{accent}' if e['op'] == '=>' else '{soft}', True)
                break
        else:
            raise ValueError(f"no room for the label '{e['l']}' of {e['a']} > {e['b']}")
