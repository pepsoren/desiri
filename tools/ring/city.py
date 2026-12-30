"""How the Ring is drawn: the ground, the houses and what stands about, on the very walls and floors one touches. Below 2.4 m nothing drawn stands out more than a few centimetres."""
from draw import *
# ---- floors ----------------------------------------------------------------------------------------------------------------------
FLOOR = dict(road=('road', 'road'), pave=('paving', 'walk'), plaza=('paving', 'slab'), slab=('concrete', 'slab'), steps=('concrete', 'slab'), basin=('wet', 'dark'), yard=('paving', 'walk2'), track=('gravel', 'ballast'), platform=('floortile', 'tile'), bridge=('road', 'road'), roof=('roofing', 'roofing'), gallery=('concrete', 'deck'), rubble=('concrete', 'deck'), room=('indoor', 'deck'), iron=('metal', 'rust2'), rail=('concrete', 'stone'), train=('metal', 'iron'), thing=None, tile=('concrete', 'deck'))
def floors():
    street = [(f, c[0]) for f, c in P.faces if c and c[0][2]['mat'] in ('road', 'pave')]; edge = shapely.unary_union([f for f, c in P.faces if c and any(o.get('tag', '').startswith('house') and v == 'roof' for _, o in c[0][4] for v in (o['mat'],))])
    near = edge.buffer(1.9, join_style='mitre'); kerb = near.buffer(.16, join_style='mitre').difference(near)
    for f, col in P.faces:                                                          # the ground goes on under what stands on it
        if col and col[0][2]['side'] == 'thing': g, op = P.floor[next(k for k, q in enumerate(P.faces) if q[0] is f)]; T = tri2(f); k = FLOOR.get(op['mat'], FLOOR['pave']); p = T.reshape(-1, 2); len(p) and bag.add(k[0], np.c_[p[:, 0], g(p), p[:, 1]], np.tile(UP, (len(p), 1)), C[k[1]], np.arange(len(p)).reshape(-1, 3))
    for f, col in P.faces:
        for c in col:
            if c[2]['side'] == 'tower': continue                                      # drawn as what it is, and hollow
            for g, up in ((c[1], 1), (c[0], -1)):
                if g is None: continue
                k = FLOOR.get(c[2]['mat'] if up > 0 else c[3]['mat'])
                if up < 0 and c[3]['mat'] in ('platform', 'train', 'track', 'none', 'thing'): k = ('concrete', 'deck')
                if k is None and up < 0 and c[3]['side'] != 'thing': k = ('concrete', 'deck')
                if k is None: continue
                parts = [(f, *k)]
                if up > 0 and c[2]['mat'] == 'road': parts = [(f.difference(near).difference(kerb), 'road', 'road'), (f.intersection(near), 'paving', 'walk'), (f.intersection(kerb), 'concrete', 'kerb')]
                for q, mat, cc in parts:
                    T = tri2(q)
                    if not len(T): continue
                    p = T.reshape(-1, 2); h = g(p); V = np.c_[p[:, 0], h, p[:, 1]]; F = np.arange(len(V)).reshape(-1, 3); n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]) * up; n *= np.sign(n[:, 1:2]) * up; n /= np.linalg.norm(n, axis=1, keepdims=True).clip(1e-9); bag.add(mat, V, np.repeat(n, 3, 0), C[cc], F)
                    if up > 0: hem(q, g, mat, C[cc])
    steps(); tracks(); lines(); water()
def steps():
    """real steps on the slopes one walks: their edges a hand high, the slope through the middle of them"""
    for a, ha, b, hb, w in STAIRS:
        a, b = V3(*a), V3(*b); L = np.hypot(*(b - a)); d = (b - a) / L; m = V3(-d[1], d[0]); n = int(round(abs(ha - hb) / .17)); r = rng('steps', *a)
        for i in range(n):
            u = L * (i + .5) / n; h = ha + (hb - ha) * (i + .5) / n; q = a + d * u; cbox('concrete', T3(q, h - .085 + .0), (w / 2 - .02, .085, L / n / 2 - .004), np.stack([T3(m, 0), UP, np.cross(T3(m, 0), UP)], 1), tint(C['slab'], r, .06), .012)
def tracks():
    """tram rails in the street over the terrace, train rails and sleepers in the metro: set into the ground, nothing to trip on"""
    for f, d0, d1 in ((RN, 24, RN.cum[-1] - 2), (RS, 24, RS.cum[-1] - 2)):
        for s in (-.72, .72): ribbon('metal', f, d0, d1, s, .075, C['rail'], .026); ribbon('metal', f, d0, d1, s + .08 * np.sign(s) * -1, .05, C['black'], .022)
    x0, x1 = -58, -41
    for y in (17.2,):
        for x in np.arange(x0 + .4, x1, .8): cbox('wood', (x, METRO + .004, y), (.12, .012, 1.25), None, tint(C['wood2'], rng('sleep', x)), .004)
    for x in np.arange(x0 + .4, x1, .8): cbox('wood', (x, METRO + .004, 13.4), (.12, .012, .35), None, tint(C['wood2'], rng('sleep', x, 1)), .004)
def lines():
    """what is left of the paint on the road"""
    r = rng('lines')
    for a in np.arange(100, 262, 4.):
        if r.random() < .25: continue
        g = sector(26.9 + 0, 27.06, a, a + 1.9, 3) if not 143 < a < 217 else sector(26.9, 27.06, a, a + 1.9, 3)
        g = g.buffer(0); T = tri2(g); p = T.reshape(-1, 2); bag.add('road', np.c_[p[:, 0], np.full(len(p), MID + .011), p[:, 1]], np.tile(UP, (len(p), 1)), C['line'] * r.uniform(.55, .9), np.arange(len(p)).reshape(-1, 3), False)
    for x0, y0 in ((-27.2, -5.4),):                                              # a crossing before the lane
        for i in range(7): cbox('road', (-32.2 + .0, MID + .004, y0 + i * .95 + .2), (1.5, .008, .24), None, C['line'] * r.uniform(.5, .85), .003)
def water():
    """what stands in the basin: ankle deep, so it hides nothing"""
    g = BASIN.difference(U(ISLE, BRIDGE)).intersection(HALF); T = tri2(grid(g, 3.)); p = T.reshape(-1, 2); bag.add('water', np.c_[p[:, 0], np.full(len(p), LOW + .10), p[:, 1]], np.tile(UP, (len(p), 1)), C['teal'], np.arange(len(p)).reshape(-1, 3), False)
# ---- houses ----------------------------------------------------------------------------------------------------------------------
STYLES = ['tall', 'plain', 'arched', 'wide']
def style(i):
    r = rng('style', i); return dict(paint='plaster' + 'ABC'[int(r.integers(3))], v=r.uniform(.40, .52), kind=STYLES[int(r.integers(4))], w=r.uniform(2.7, 3.4), trim=tint(C['stone'], r, .12), sill=r.random() < .8, band=r.random() < .7, cornice=r.uniform(.22, .4), wood=C['wood'] if r.random() < .5 else C['iron'], seed=i)
def opening(kind, x, y, w, h):
    if kind == 'arched': return arch2(w, h, 8, x, y)
    return G.box(x - w / 2, y, x + w / 2, y + h)
def window(f, g, S, r, x, y, w, h, deep=.26):
    """a hole in the wall, its sides, and what is left in it"""
    o = across(f, x, w); p = np.array(G.polygon.orient(g).exterior.coords); trim = S['trim']
    for a, b in zip(p, p[1:]):
        if np.hypot(*(b - a)) < 1e-4: continue
        V = np.array([o.p(*a, 0), o.p(*b, 0), o.p(*b, -deep), o.p(*a, -deep)]); d = b - a; n = -d[1] * -1 * o.R[:, 0] * -1 + -d[0] * -1 * UP; m = V3(*(np.array(g.centroid.coords[0]) - (a + b) / 2)); n = o.R[:, 0] * m[0] + UP * m[1]; t = V[1] - V[0]; n = n - t * (n @ t) / (t @ t); bag.add('concrete', V, np.tile(unit(n), (4, 1)), trim * .8, np.array([[0, 1, 2], [0, 2, 3]]), False)
    k = r.random(); dark = C['black'] * r.uniform(.8, 1.6)
    if k < .34:                                                                   # nothing behind it any more
        o.flat('void', g, -deep + .001, C['black'])
        if r.random() < .5: o.box('wood', x, y + h * r.uniform(.3, .8), -deep + .06, w, .07, .05, S['wood'], .01, )
    elif k < .74:                                                                 # glass, some of it out
        o.flat('glass', g, -deep, tint(C['glass'], r, .2)); nx = 2 if w < 1.5 else 3
        for i in range(1, nx): o.box('wood', x - w / 2 + w * i / nx, y + h * .5, -deep + .03, .06, h, .05, S['wood'], .01)
        for v in (.36, .72): o.box('wood', x, y + h * v, -deep + .03, w, .05, .05, S['wood'], .01)
        for i in range(nx):
            for v0, v1 in ((0, .36), (.36, .72), (.72, 1)):
                if r.random() < .3: a = G.box(x - w / 2 + w * i / nx + .04, y + h * v0 + .03, x - w / 2 + w * (i + 1) / nx - .04, y + h * v1 - .03).intersection(g); c = np.array(a.centroid.coords[0]) if not a.is_empty else None; c is not None and o.flat('void', a.intersection(G.Polygon([(c[0] + np.cos(q) * r.uniform(.16, .6), c[1] + np.sin(q) * r.uniform(.2, .7)) for q in np.linspace(0, 6.28, 9)[:-1]]).buffer(0)), -deep + .008, C['black'])
    elif k < .9:                                                                  # boarded up
        o.flat('void', g, -deep + .001, C['black']); n = int(h / .24)
        for i in range(n):
            if r.random() < .82: o.box('wood', x + r.normal() * .02, y + (i + .5) * h / n, -.07, w * r.uniform(.86, .98), h / n * .84, .035, tint(C['wood'], r, .18), .008)
    else:                                                                         # a cloth hung in it
        o.flat('void', g, -deep + .001, C['black']); q = G.box(x - w / 2, y + h * r.uniform(.1, .4), x + w * r.uniform(-.1, .5), y + h).intersection(g); o.flat('cloth', q, -deep + .05, tint(C['cloth'], r, .2))
def facades():
    H = {b['i']: b for b in BUILD}; F = fronts(); rows_of = {}
    for f in F:
        if f.side == 'facade' and f.tag.startswith('house') and not f.inner: rows_of.setdefault(f.tag, []).append(f.g.bounds[1] if f.g.area > 8 else 99)
    for f in F:
        if f.g.centroid.is_empty or f.at(f.g.centroid.x)[0] > .02: continue
        if f.side == 'facade' and f.tag.startswith('house'): other(f) if below(f) else other(f, 'room') if roofed(f) and not f.inner else (interior if f.inner else house)(f, H[int(f.tag[5:])], F)
        else: other(f)
    roofs(H)
def floor_at(f, u): return P.height(*f.at(u, .35), under=f.g.bounds[1] + 6.5) if False else max([h for h in [P.height(*f.at(u, .35), under=f.g.intersection(G.LineString([(u, -20), (u, 40)])).bounds[1] + .6)] if h is not None] or [f.g.bounds[1]])
def openings(f, b):
    """where the windows of a front are: (outline, x, y, height, on a balcony). Nothing here is left to chance twice, so a lamp can ask too"""
    S = style(b['i']); a, lo, c, hi = f.g.bounds; L = c - a; wall = f.g; us = np.linspace(a + .06, c - .06, 7)
    ft = [floor_at(f, u) for u in us]; foot, low = max(ft), min(ft); hang = lo > foot + 1.2                     # a piece over an opening has no ground floor
    base = foot + 3.9; n = max(1, int(round(L / S['w']))); bay = L / n; holes = []; ww = {'tall': 1.05, 'plain': 1.15, 'arched': 1.15, 'wide': 1.7}[S['kind']]; wh = {'tall': 1.95, 'plain': 1.5, 'arched': 1.85, 'wide': 1.45}[S['kind']]; ww = min(ww, bay - .7)
    balc = [] if isinstance(f, Bent) else [(q['u'], q['y']) for q in BALCONIES if abs((q['f'].o - f.o) @ f.n) < .05 and q['f'].n @ f.n > .99]
    if ww > .5:
        for k in range(-3, 6):
            y0 = base + 3. * k
            for i in range(n):
                x = a + bay * (i + .5); y, h = y0 + .85, wh
                near = [q for q in balc if abs(q[0] - x) < bay * .55 and abs(q[1] - y0) < .4]
                if near: x, y, h = near[0][0], near[0][1] + .02, 2.2
                fx = np.interp(x, us, ft)
                if y < fx + 2.55 and not near or y + h > hi - .45: continue
                g = opening(S['kind'], x, y, ww, h)
                if not wall.contains(g.buffer(.22)): continue
                holes.append((g, x, y, h, bool(near)))
    return holes, ft, foot, hang, base
def bare(f, left, r):
    """where the plaster has come down: round every break, and here and there of itself. The brick lies in the same plane, cut out of the plaster, so nothing flickers"""
    from ruin import rough_
    a, lo, c, hi = left.bounds; out = []
    for b in BITES + HOLES:
        if abs((b['f'].at(b['u'][0]) - f.at(a)) @ f.n) > 6 or b['f'].tag != f.tag: continue
        us = np.linspace(a + .05, c - .05, max(8, int((c - a) / .4))); p0, p1 = b['f'].at(b['u'][0]), b['f'].at(b['u'][1]); d = np.array([f.at(u) for u in us]); i0, i1 = np.hypot(*(d - p0).T), np.hypot(*(d - p1).T)
        if min(i0.min(), i1.min()) > .8: continue
        x0, x1 = (us[i0.argmin()], us[i1.argmin()]) if i0.min() < .8 and i1.min() < .8 else (us[i0.argmin()] if i0.min() < .8 else us[i1.argmin()] - (b['u'][1] - b['u'][0]), us[i0.argmin()] + (b['u'][1] - b['u'][0]) if i0.min() < .8 else us[i1.argmin()])
        out.append(rough_(x0 - r.uniform(.5, 1.3), x1 + r.uniform(.5, 1.3), b['y'] - r.uniform(.5, 1.6), min(b['top'], 40) + r.uniform(.4, 1.0), r, .75, .5))
    return shapely.unary_union(out) if out else G.Polygon()
def house(f, b, F):
    S = style(b['i']); a, lo, c, hi = f.g.bounds; L = c - a; r = rng('front', *f.at((a + c) / 2), lo); wall = f.g; col = np.ones(3) * S['v'] * (1 + r.normal() * .03)
    us = np.linspace(a + .06, c - .06, 7); line = [f.g.intersection(G.LineString([(u, -20), (u, 40)])) for u in us]
    if L < .5 or hi - lo < 1.5: skin(f, S['paint'], wall, 0, col); return
    holes, ft, foot, hang, base = openings(f, b); n = max(1, int(round(L / S['w'])))
    if not hang: ground_floor(f, S, r, a, c, us, ft, holes)
    cut = shapely.unary_union([g[0] for g in holes]) if holes else None; left = wall.difference(cut) if cut is not None else wall
    brick = bare(f, left, rng('bare', *f.at((a + c) / 2), lo)).intersection(left); skin(f, S['paint'], left.difference(brick), 0, col); brick.is_empty or skin(f, 'brick', brick.buffer(.03).intersection(left), -.006, tint(C['brick'] * .72, r, .06))      # it lies a little under the plaster and goes on behind its edge
    if not hang: __import__('green').wall(f, left, foot, r)
    for g, x, y, h, bal in holes:
        if len(g.exterior.coords) and not bal is None: window(f, g, S, r, x, y, g.bounds[2] - g.bounds[0], h, .26 if y > foot + 2.4 else .07)
        if y > foot + 2.4 and not bal:
            w = g.bounds[2] - g.bounds[0]; o = across(f, x, w)
            if S['sill'] and r.random() < .9: o.box('concrete', x, y - .05, .05, w + .26, .1, .2, tint(S['trim'], r), .02)
            if S['kind'] != 'arched': o.box('concrete', x, y + h + .1, .02, w + .3, .2, .1, tint(S['trim'], r), .02)
            else: [o.box('concrete', x + np.cos(t) * (w / 2 + .09), y + h - w / 2 + np.sin(t) * (w / 2 + .09), .02, .19, .16, .1, tint(S['trim'], r), .015) if False else cbox('concrete', o.p(x + np.cos(t) * (w / 2 + .09), y + h - w / 2 + np.sin(t) * (w / 2 + .09), .02), (.09, .11, .05), o.R @ np.array([[np.cos(t), -np.sin(t), 0], [np.sin(t), np.cos(t), 0], [0, 0, 1]]), tint(S['trim'], r), .015) for t in np.linspace(.12, np.pi - .12, 7)]
    top = lambda x: (lambda q: q.bounds[3] if not q.is_empty else None)(wall.intersection(G.LineString([(x, -20), (x, 40)])))
    if S['band'] and base < hi - 2 and base > lo + .5: strips(f, wall, base - .28, .2, .07, S['trim'], r, foot + 2.4)
    for x0, x1, h in tops(wall):                                                   # what crowns it, where the wall still goes all the way up
        if h > b['h'] - .05 and x1 - x0 > .4: crown(f, x0, x1, h, S, r, __import__('ruin').stands())
        elif x1 - x0 > .3: jagged(f, x0, x1, h, S, r)
    if L > 3 and not hang and r.random() < .7: x = a + .25 if r.random() < .5 else c - .25; h1 = top(x); y0 = np.interp(x, us, ft) + 2.4; h1 and h1 > y0 + 2 and on_at(f, x).bar('metal', (x, y0, .08), (x, h1 - .3, .08), .06, tint(C['iron'], r))
def tops(g):
    """the upper edges of a wall: (from, to, height)"""
    q = G.polygon.orient(g); p = np.array(q.exterior.coords); return [(min(a[0], b[0]), max(a[0], b[0]), a[1]) for a, b in zip(p, p[1:]) if b[0] < a[0] - 1e-3 and abs(a[1] - b[1]) < .02]
def strips(f, wall, y, h, d, col, r, above):
    q = wall.intersection(G.box(-999, y, 999, y + h))
    for g in shapely.get_parts(q):
        if g.geom_type != 'Polygon' or g.area < .05: continue
        x0, _, x1, _ = g.bounds; x = x0
        while x < x1 - .1:
            w = min(r.uniform(1.6, 3.2), x1 - x)
            if r.random() < .86 and y > above: across(f, x + w / 2, w).box('concrete', x + w / 2, y + h / 2, 0, w - .015, h, d * 2, tint(col, r), .02)
            x += w
def crown(f, x0, x1, h, S, r, held=()):
    x, c = x0, S['cornice']
    while x < x1 - .05:
        w = min(r.uniform(1.2, 2.6), x1 - x); o = across(f, x + w / 2, w)
        if r.random() < .8: o.box('concrete', x + w / 2, h - .16, 0, w - .012, .26, c * 2, tint(S['trim'], r), .03)
        if r.random() < .62 and not any(q['f'].tag == f.tag and np.hypot(*(q['mid'] - f.at(x + w / 2))) < q['w'] / 2 + w / 2 for q in held): o.box(S['paint'], x + w / 2, h + .22, -.12, w - .01, .5 if r.random() < .7 else .3, .24, np.ones(3) * S['v'], .02)
        x += w
def jagged(f, x0, x1, h, S, r):
    """the edge of a break: brick, a few stones high here and there, and iron out of it"""
    x = x0
    while x < x1 - .1:
        w = min(r.uniform(.35, .8), x1 - x); k = r.random(); o = across(f, x + w / 2, w)
        if k < .75: q = r.uniform(.12, .55); o.box('brick', x + w / 2, h + q / 2 - .03, -.14, w, q, .28, tint(C['brick'], r), .02, rough=.02)
        if r.random() < .22: u = x + w / 2; tube('metal', [o.p(u, h - .2, -.1), o.p(u + r.normal() * .1, h + r.uniform(.3, .6), -.05), o.p(u + r.normal() * .3, h + r.uniform(.5, .9), .12)], .014, C['rust'], 4)
        x += w
def ground_floor(f, S, r, a, c, us, ft, holes):
    """doors, shutters and boards at street level, all but level with the wall"""
    L = c - a; flat = max(ft) - min(ft) < .12; y = max(ft); taken = [t['p'] for t in THINGS]
    if L < 1.6 or not flat: return
    n = max(1, int(L / 3.1)); bay = L / n
    for i in range(n):
        x = a + bay * (i + .5); k = r.random(); w, h = (1.15, 2.25) if k < .3 else (min(2.3, bay - .5), 2.45) if k < .62 else (min(1.5, bay - .6), 1.35); lift_ = 0 if k < .62 else 1.0
        if k > .88 or w < .8 or any(G.Point(f.at(x, .5)).distance(q) < 1.2 for q in taken): continue
        o = across(f, x, w); g = G.box(x - w / 2, y + lift_ + .001, x + w / 2, y + lift_ + h)
        if not f.g.buffer(.01).contains(g): continue
        if k < .3:                                                                # a door
            o.box('wood', x, y + h / 2, 0, w, h, .03, tint(C['wood2'] if r.random() < .6 else C['teal'], r, .2), .008); [o.box('wood', x + s * w * .23, y + h * v, .012, w * .34, h * u, .02, tint(C['wood2'], r, .1), .008) for s in (-1, 1) for v, u in ((.26, .34), (.7, .44))]; [o.box('concrete', x + s * (w / 2 + .09), y + h / 2, 0, .18, h, .08, S['trim'], .015) for s in (-1, 1)]; o.box('concrete', x, y + h + .11, 0, w + .4, .22, .1, S['trim'], .02)
        elif k < .62:                                                             # a shop's shutter
            m = int(h / .13); cc = tint(C['iron'] if r.random() < .5 else C['rust2'], r, .15); [o.box('metal', x, y + (j + .5) * h / m, 0, w, h / m - .012, .05, cc * (1 + .05 * (j % 2)), .012) for j in range(m)]; [o.box('concrete', x + s * (w / 2 + .1), y + h / 2, 0, .2, h, .08, S['trim'], .015) for s in (-1, 1)]; o.box('wood', x, y + h + .3, .0, w + .4, .5, .09, tint(C['teal'] if r.random() < .4 else C['red'], r, .15), .015)
        else:                                                                     # a boarded window
            o.flat('void', G.box(x - w / 2, y + 1, x + w / 2, y + 1 + h), .004, C['black']); [o.box('wood', x, y + 1 + (j + .5) * h / 6, .012, w * r.uniform(.96, 1.08), h / 6 * .86, .04, tint(C['wood'], r, .18), .008) for j in range(6)]
def interior(f, b, F):
    """the back wall of a room that has lost its front"""
    a, lo, c, hi = f.g.bounds; r = rng('room', *f.at((a + c) / 2), lo); 
    if isinstance(f, Bent): skin(f, 'wallpaper', f.g, 0, tint(C['cream'], r, .12)); return
    o = On(f.o, 0, f.t, f.n)
    foot = lo; x = a; rows = np.arange(foot, hi, 3.0)
    for y in rows:
        x = a; y1 = min(y + 3.0, hi)
        while x < c - .05:
            w = r.uniform(2.4, 4.2); w = c - x if c - x - w < 1.2 else w; g = f.g.intersection(G.box(x, y, x + w, y1)); k = [C['cream'], C['tile2'] * 1.3, C['paper'], C['red'] * 1.4, C['stone'], C['glass2']][int(r.integers(6))]; g.is_empty or o.flat('wallpaper', g, 0, tint(k, r, .12))
            if w > 2 and y1 - y > 2.6 and r.random() < .5: d = G.box(x + w * .35, y, x + w * .35 + .85, y + 2.05); f.g.contains(d) and (o.flat('void', d, .006, C['black']), [o.box('wood', q, y + 1.02, .01, .09, 2.05, .05, C['wood'], .01) for q in (d.bounds[0], d.bounds[2])], o.box('wood', x + w * .35 + .42, y + 2.1, .01, 1.0, .1, .05, C['wood'], .01))
            elif w > 2 and r.random() < .5: o.box('wood', x + w * .5, y + 1.5, .02, .6, .45, .04, tint(C['wood'], r), .01); o.box('paper', x + w * .5, y + 1.5, .035, .48, .33, .03, tint(C['paper'], r), .005)
            x += w
        g = f.g.intersection(G.box(a, y - .3, c, y)); g.is_empty or o.flat('concrete', g, .012, C['deck'])
    for x0, x1, h in tops(f.g): jagged(f, x0, x1, h, dict(v=.45), r) if h < b['h'] - .1 and not roofed(f) else None
WALLS = dict(quay=('quay', 'stone2'), tile=('walltile', 'tile'), edge=('concrete', 'deck'), train=('metal', 'steel'), column=('walltile', 'tile2'), rail=('concrete', 'stone'), screen=('metal', 'rust2'), gate=('quay', 'stone'), works=('brick', 'brick'), tower=('metal', 'rust2'), portico=('stucco', 'cream'), room=('walltile', 'tile'), floor=('concrete', 'deck'), balcony=('concrete', 'stone'), facade=('quay', 'stone2'), inner=('brick', 'brick2'))
def below(f):
    """the walls of the station: whatever they belong to, they are tiled"""
    a, lo, c, hi = f.g.bounds; return hi < ROOF + .06 and lo < .3 and HALL.buffer(.1).contains(G.Point(f.at((a + c) / 2, .06)))
def roofed(f):
    """a wall one stands before under a ceiling: a passage or a room, not a front"""
    a, lo, c, hi = f.g.bounds; q = f.at((a + c) / 2, .25)
    return any(k[0] is not None and max(lo + 1, hi - .35) < float(k[0](q[None])[0]) <= hi + .3 for i in P._t.query(G.Point(q), predicate='intersects') for k in P.faces[i][1]) if q[0] < 0 and P.height(*q) is not None else False
def other(f, side=None):
    if f.side in ('thing', 'tower'): return      # drawn as what they are
    k = WALLS['column' if min(np.hypot(*(f.at((f.g.bounds[0] + f.g.bounds[2]) / 2) - V3(*q))) for q in COLS) < .7 else 'tile'] if below(f) and f.side in ('facade', 'column', 'tile') else WALLS.get(side or f.side, ('concrete', 'stone')); a, lo, c, hi = f.g.bounds; r = rng(f.side, *f.at((a + c) / 2), lo); col = C[k[1]]
    if f.side == 'train': k = ('paint', 'teal'); col = C['teal'] * 1.2
    if side == 'room': col = col * .74                                               # under an open arch in full sun white tiles blind one
    skin(f, k[0], f.g, 0, tint(col, r, .04, .01))
    if k[0] == 'walltile' and k[1] == 'tile' and below(f) and hi - lo > 2:                                            # the dark band all round the station
        for y in (METRO + 3.05, METRO + 3.35): g = f.g.intersection(G.box(a, y, c, y + (.22 if y < METRO + 3.2 else .06))); g.is_empty or skin(f, 'walltile', g, .006, C['tile2'])
    if f.side == 'edge' and f.mat == 'platform' and c - a > 1: skin(f, 'concrete', f.g.intersection(G.box(a, hi - .16, c, hi)), .01, C['white'])
def roofs(H):
    for b in H.values():
        r = rng('roof', b['i']); g = b['p'].buffer(-1.6).difference(shapely.unary_union([q['p'].buffer(.8) for q in BITES])).intersection(G.box(-99, -99, -.8, 99))
        if g.is_empty: continue
        for _ in range(4):
            x0, y0, x1, y1 = g.bounds; q = V3(r.uniform(x0, x1), r.uniform(y0, y1))
            if not g.contains(G.Point(q)): continue
            h = P.height(*q)
            if h is None or abs(h - b['h']) > .05: continue
            w = r.uniform(.5, .9); t = r.uniform(1.2, 2.2); cbox('brick', (q[0], h + t / 2, q[1]), (w, t / 2, .32), axes(r.uniform(0, 180)), tint(C['brick'], r), .03, solid=True); [lathe('concrete', (q[0] + s, h + t, q[1]), [(.13, 0), (.11, .5), (.0, .5)], C['rust2'], n=7) for s in (-.0,)]
