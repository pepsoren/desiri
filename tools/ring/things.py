"""What stands in the streets of the Ring. Each is drawn into the very box one touches (KIND in layout.py), filling it: what looks like cover is cover, and nothing else is."""
from city import *
def frame_of(t):
    a = np.radians(t['deg']); d = V3(np.cos(a), np.sin(a)); m = V3(-d[1], d[0]); c = V3(*t['at']); l, w, h = t['size']
    side = [P.height(*(c + m * s * (w / 2 + .45)), under=ground(c) + 1.4) for s in (1, -1)]; g = ground(c)
    if side[0] is None or side[1] is not None and abs(side[0] - g) > abs(side[1] - g) + .3: m = -m                       # its front looks away from the wall
    o = On(c, g, d, m); e = [ground(c + d * s * l * .45) for s in (1, -1)]; o.R = o.R.copy(); o.R[1, 0] = (e[0] - e[1]) / (l * .9); return o, l, w, h
def wheel(o, x, y, z, r_, w=.18, flat=False): c = o.p(x, y, z); lathe('rubber', c, [(0, -w / 2), (r_, -w / 2), (r_, w / 2), (0, w / 2)], C['black'] * 1.6, frame(o.R[:, 2]) @ axes(0, 90), 12); lathe('metal', c, [(0, -w / 2 - .01), (r_ * .55, -w / 2 - .01), (r_ * .55, w / 2 + .01), (0, w / 2 + .01)], C['rust'], frame(o.R[:, 2]) @ axes(0, 90), 10)
def shell(o, l, h, w, y0, mat, col, r, panels, open_=.0):
    """a body made of upright plates"""
def car(o, l, w, h, r):
    """on its roof, burnt out: its flat underside is what one hides behind"""
    c = tint(C['rust2'] * .85, r, .12); o.box('metal', 0, .52, 0, l * .60, .5, w - .12, c * .7, .12); o.box('metal', 0, .92, 0, l - .02, .48, w - .02, c, .07); o.box('metal', 0, h - .06, 0, l * .92, .10, w * .74, C['iron2'], .02)
    for x in np.linspace(-l * .3, l * .3, 4): o.box('metal', x, h - .015, 0, .10, .05, w * .9, C['iron'], .01)
    o.box('metal', .1, h + .0, .12, l * .7, .07, .10, C['rust2'], .02); o.box('metal', 0, .16, 0, l * .52, .30, w * .8, c * .55, .06)
    for sx in (-1, 1):
        for sz in (-1, 1): wheel(o, sx * l * .31, h - .22, sz * (w / 2 - .13), .27, .2)
        o.box('metal', sx * (l / 2 - .05), .84, 0, .1, .16, w * .9, C['iron'], .03); o.box('glow' if False else 'metal', sx * (l / 2 - .015), .95, w * .3, .04, .12, .3, C['steel'], .02)
def van(o, l, w, h, r):
    c = tint(C['cream'], r, .06) * .8; y0 = .34
    o.box('paint', -.45, (h + y0) / 2 + .02, 0, l - .95, h - y0 - .03, w - .03, c, .09); o.box('paint', l / 2 - .52, 1.32, 0, 1.02, 1.95, w - .03, c, .09); o.box('void', l / 2 - .015, 1.66, 0, .03, .66, w - .34, C['black'], .01); o.box('paint', l / 2 - .01, 1.66, 0, .04, .70, .07, c, .01); o.box('metal', 0, .30, 0, l - .2, .22, w - .3, C['iron2'], .03)
    for s in (-1, 1):
        o.box('void', l / 2 - .66, 1.70, s * (w / 2 - .012), .60, .60, .03, C['black'], .01); o.box('metal', -.5, 1.12, s * (w / 2 - .012), l - 1.2, .07, .03, C['red'], .01); o.box('metal', -.4, 1.35, s * (w / 2 - .012), .03, 1.6, .025, C['iron2'], .005)
        for x in (l * .31, -l * .30): wheel(o, x, .30, s * (w / 2 - .14), .30, .22); o.box('metal', x, .60, s * (w / 2 - .02), .82, .10, .05, C['iron2'], .02)
        o.box('metal', l / 2 - .03, .82, s * w * .33, .05, .18, .3, C['steel'], .02)
    o.box('metal', l / 2 - .04, .5, 0, .10, .20, w - .06, C['iron'], .03); [o.box('metal', x, h - .0, 0, .06, .06, w - .3, C['iron'], .01) for x in np.linspace(-l * .42, l * .2, 5)]
def coach(o, l, w, h, r, tram=False):
    """a bus or a tram: windows all round, most of them out"""
    c = C['teal'] * 1.15 if tram else tint(C['red'], r, .05); lo, y0, y1 = .28, 1.12, 2.12; e = .05
    o.box('metal', 0, .30, 0, l - .3, .34, w - .25, C['iron2'], .04); o.box('paint', 0, (lo + y0) / 2 + .1, 0, l, y0 - lo - .1, w, c, .08); o.box('paint', 0, (y1 + h) / 2, 0, l, h - y1, w, C['cream'] * .85 if tram else c * .9, .12); o.box('void', 0, (y0 + y1) / 2, 0, l - .16, y1 - y0 + .1, w - .16, C['black'], .01)
    n = int(l / 1.15)
    for i in range(n + 1):
        x = -l / 2 + .06 + (l - .12) * i / n
        for s in (-1, 1): o.box('paint', x, (y0 + y1) / 2, s * (w / 2 - .04), .11, y1 - y0 + .06, .07, c, .015)
        if i < n:
            for s in (-1, 1):
                if r.random() < .55: q = r.random() < .5; o.box('glass', x + (l - .12) / n / 2, (y0 + y1) / 2 + (.0 if q else .22), s * (w / 2 - .06), (l - .12) / n - .12, (y1 - y0) if q else .5, .02, C['glass'], .004)
    for s in (-1, 1):
        o.box('paint', s * (l / 2 - .035), (y0 + y1) / 2, 0, .07, y1 - y0 + .04, .10, c, .01); o.box('metal', s * (l / 2 - .02), .72, w * .32, .06, .2, .26, C['steel'], .03); o.box('metal', s * (l / 2 - .02), .72, -w * .32, .06, .2, .26, C['steel'], .03); o.box('metal', s * (l / 2 - .03), .42, 0, .08, .2, w - .1, C['iron'], .03)
        for x in ((-l * .3, l * .3) if not tram else (-l * .32, -l * .2, l * .2, l * .32)): wheel(o, x, .33 if not tram else .26, s * (w / 2 - .13), .34 if not tram else .25, .22)
        o.box('paint', 0, .98, s * (w / 2 - .005), l - .3, .06, .03, C['cream'], .01)
    [o.box('metal', x, h + .0, 0, .9, .10, w * .5, C['iron'], .03) for x in ((-l * .25, l * .2) if not tram else (0,))]
def kiosk(o, l, w, h, r):
    c = tint(C['tile2'], r, .06); o.box('concrete', 0, .1, 0, l, .2, w, C['stone'], .03); o.box('wood', 0, .62, 0, l - .06, .9, w - .06, c, .03); o.box('void', 0, 1.6, 0, l - .24, 1.1, w - .24, C['black'], .01); o.box('wood', 0, 2.30, 0, l - .06, .40, w - .06, c, .03); o.box('white', 0, 2.34, w / 2 - .02, l * .7, .24, .03, C['white'] * .8, .005); o.box('metal', 0, 2.62, 0, l, .16, w, C['iron'], .04)
    for sx in (-1, 1):
        for sz in (-1, 1): o.box('wood', sx * (l / 2 - .09), 1.6, sz * (w / 2 - .09), .13, 1.1, .13, c * .9, .02)
    for s, a, q in ((1, l, 0), (-1, l, 0)):
        for i in range(3): r.random() < .8 and o.box('wood', (i - 1) * (a - .3) / 3, 1.6, s * (w / 2 - .06), (a - .4) / 3, 1.08, .04, tint(C['wood'], r, .15), .01)
        o.box('concrete', 0, 1.09, s * (w / 2 - .02), l - .1, .07, .08, C['stone'], .015)
    for s in (-1, 1): o.box('wood', s * (l / 2 - .06), 1.6, 0, .04, 1.08, w - .4, tint(C['wood'], r, .15), .01)
    for i in range(7): o.box('paper', r.uniform(-1, 1) * (l * .4), r.uniform(.5, .9), (w / 2 - .02), .26, .36, .012, tint(C['paper'], r, .15), .002)
def booth(o, l, w, h, r):
    """a transformer house of the tramway: brick, iron doors, a lid of concrete"""
    o.box('concrete', 0, .14, 0, l, .28, w, C['stone'], .03); o.box('brick', 0, h / 2, 0, l - .08, h - .3, w - .08, tint(C['brick'], r, .05), .03); o.box('concrete', 0, h - .12, 0, l, .24, w, C['stone'], .04)
    for s in (-1, 1): [o.box('metal', x, 1.3, s * (w / 2 - .03), 1.0, 1.95, .05, C['tile2'] * .8, .02) for x in (-.55, .55)]; [o.box('metal', x, 1.7 + j * .13, s * (w / 2 - .005), .6, .05, .03, C['iron'], .01) for x in (-.55, .55) for j in range(5)]; o.box('white', 0, 2.55, s * (w / 2 - .02), .5, .34, .03, C['white'], .01)
def barrier(o, l, w, h, r): cbox('concrete', o.p(0, h / 2, 0), (l / 2, h / 2, w / 2), o.R, tint(C['stone'], r), .06, taper=.0); o.box('concrete', 0, .14, 0, l, .28, w, C['stone2'], .05); [o.box('white', x, h * .62, s * (w / 2 - .002), .34, .16, .02, C['red'] if i % 2 else C['white'], .004) for s in (-1, 1) for i, x in enumerate(np.linspace(-l * .38, l * .38, 5))]
def planter(o, l, w, h, r):
    o.box('concrete', 0, .53, 0, l, 1.06, w, tint(C['stone'], r), .05); o.box('concrete', 0, 1.07, 0, l, .13, w, tint(C['stone'], r), .03); o.box('earth', 0, 1.10, 0, l - .24, .10, w - .24, C['earth'], .01)
    for _ in range(int(l * 9)): x, z = r.uniform(-.5, .5) * (l - .35), r.uniform(-.5, .5) * (w - .35); tuft(o.p(x, 1.12, z), r.uniform(.16, .34), r)
    for s in (-1, 1): [o.box('concrete', x, .46, s * (w / 2 - .01), l / 3 - .16, .5, .03, C['stone2'], .01) for x in (-l / 3, 0, l / 3)]
def tuft(p, h, r, n=5, col=None):
    """blades of grass and weed"""
    for _ in range(n):
        a = r.uniform(0, 6.28); d = V3(np.cos(a), 0, np.sin(a)); s = V3(-d[2], 0, d[0]) * r.uniform(.03, .07); t = p + d * h * r.uniform(.2, .8) + UP * h * r.uniform(.7, 1.); m = p + d * h * .22 + UP * h * .6; V = np.array([p - s, p + s, m + s * .8, m - s * .8, t]); n_ = unit(UP * .8 + d * .4); bag.add('leaf', V, np.tile(n_, (5, 1)), tint(C['leaf'] if col is None and r.random() < .6 else C['leaf2'], r, .2), np.array([[0, 1, 2], [0, 2, 3], [3, 2, 4]]), False)
def shelter(o, l, w, h, r):
    o.box('concrete', 0, .05, 0, l, .10, w, C['stone'], .02); o.box('metal', 0, h - .1, 0, l, .2, w, C['tile2'] * .9, .05)
    for x in (-l / 2 + .08, l / 2 - .08): o.box('metal', x, h / 2, 0, .12, h - .1, w - .1, C['tile2'] * .8, .03)
    o.box('metal', 0, h / 2, -w / 2 + .1, l, h - .2, .06, C['tile2'] * .7, .01); o.box('metal', 0, h / 2, w / 2 - .10, l - .2, h - .3, .10, C['tile2'] * .75, .02)
    for i in range(3): x = (i - 1) * l * .29; o.box('paper', x, 1.35, w / 2 - .03, l * .24, 1.5, .03, tint(C['paper'], r, .12), .01); o.box('metal', x, 1.35, w / 2 - .045, l * .26, 1.62, .03, C['iron'], .01)
def skip(o, l, w, h, r):
    c = tint(C['rust'], r, .1); o.box('metal', 0, h / 2, 0, l - .06, h - .06, w - .08, c, .05); o.box('metal', 0, h - .06, 0, l, .12, w, c * .8, .02); [o.box('metal', x, h / 2 - .05, s * (w / 2 - .03), .10, h - .2, .06, c * .85, .015) for x in np.linspace(-l * .38, l * .38, 5) for s in (-1, 1)]; [o.box('metal', s * (l / 2 - .04), .6, 0, .08, .10, w * .8, c * .85, .015) for s in (-1, 1)]
    for _ in range(9): c_ = o.p(r.uniform(-.4, .4) * l, h - .01, r.uniform(-.33, .33) * w); cbox(('brick', 'concrete')[r.random() < .5], c_, r.uniform(.05, .14, 3), axes(*r.uniform(0, 180, 3)), tint(C['brick'] if r.random() < .5 else C['stone'], r, .15), .02)
def fallen(o, l, w, h, r):
    """a piece of house that came down in one: its floors one on the other, crushed brick between them"""
    from ruin import chunk, STUFF, rough_
    o.box('brick', 0, h * .42, 0, l - .56, h * .84, w - .56, C['brick2'] * .5, .12, rough=.14); Y = np.array([.22, .86, 1.25, 1.98, h - .22]) + r.normal(0, .06, 5)
    for i, y0 in enumerate(Y):
        L = l * (1 if i < 1 else r.uniform(.62, .98)); x = (l - L) / 2 * r.choice([-1, 1]) - (0 if i else 0); a = r.uniform(2, 6.5) * (1 if i % 2 else -1) if i else r.normal(); g = rough_(-L / 2, L / 2, -w / 2 + .02, w / 2 + .02, r, .16, .5); q = On(V3(0, 0), 0, V3(1, 0), V3(0, 1)); q.R = o.R @ axes(r.normal() * 1.5, a, r.uniform(-4, 4)); q.o = o.p(x, y0 + .09, 0)      # floors, broken where they broke
        slab('concrete', g, q.o, q.R[:, 0], q.R[:, 2], q.R[:, 1], .18, tint(C['deck'] if i % 2 else C['stone2'], r, .10), C['stone'], back=True)
        for u in np.arange(-L / 2 + .2, L / 2 - .1, .22):                          # iron out of them
            if r.random() < .45: p = q.o + q.R[:, 0] * u + q.R[:, 2] * (w / 2 - .12) - q.R[:, 1] * .09; tube('metal', [p, p + q.R[:, 2] * .14 - UP * .02, p + q.R[:, 2] * .17 - UP * r.uniform(.06, .26) + q.R[:, 0] * r.normal() * .09], .010, C['rust'], 4)
    for f, n_, span in ((0, int(l * 3.4), l), (1, 4, w), (-1, 4, w), (2, int(l * 1.6), l)):      # the front of it is great lumps of wall, no two in one plane
        for k in range(n_):
            e = r.uniform(.22, .46) * V3(1.25, .85, .8); u = ((k + .5) / n_ - .5 + r.normal() * .05) * (span - .5); y = r.uniform(.16, .80) * h * (.75 if abs(u) > span * .36 else 1); q = o.p(u, y, w / 2 - .26) if f == 0 else o.p(u, h * .82, r.uniform(-.2, .2) * w) if f == 2 else o.p(f * (l / 2 - .26), y, u); m, c = [('brick', 'brick'), ('brick', 'brick2'), ('plasterB', None), ('concrete', 'stone')][int(r.integers(4))]; chunk(m, q, e, o.R @ axes(r.normal() * 22, r.normal() * 20, r.normal() * 20) if f in (0, 2) else o.R @ axes(90 + r.normal() * 22, r.normal() * 20, r.normal() * 20), np.ones(3) * .42 if c is None else tint(C[c], r, .12), r)
    for _ in range(int(l * h * 16)):                                              # brick and plaster pressed out between them, more of it below
        y = h * .92 * r.random() ** 1.2; f = r.choice([0, 0, 0, 1, -1]); x, z = (r.uniform(-.48, .48) * l, w / 2 - .07) if f == 0 else (f * (l / 2 - .07), r.uniform(-.45, .47) * w); m = STUFF[int(np.searchsorted(np.cumsum([k[2] for k in STUFF]), r.random() * .999))]; chunk(m[0], o.p(x, y + .06, z), r.uniform(.05, .15) * V3(1.3, .8, 1), axes(*r.uniform(0, 180, 3)), tint(C[m[1]], r, .14), r)
    for _ in range(int(l * 9)): m = STUFF[int(r.integers(4))]; chunk(m[0], o.p(r.uniform(-.46, .46) * l, h - .12 + r.uniform(0, .07), r.uniform(-.42, .42) * w), r.uniform(.05, .15) * V3(1.3, .7, 1), axes(*r.uniform(0, 180, 3)), tint(C[m[1]], r, .14), r)
def lorry(o, l, w, h, r):
    """an old lorry: its cab, and what is left of the canvas over its bed"""
    c = tint(C['tile2'], r, .06) * .9; fr = l / 2; o.box('metal', 0, .52, 0, l - .06, .20, w - .5, C['iron2'], .03)
    o.box('paint', fr - .72, 1.42, 0, 1.36, 1.62, w - .06, c, .10); o.box('paint', fr - .28, .92, 0, .54, .74, w - .10, c * .95, .08); o.box('void', fr - .035, 1.72, 0, .05, .56, w - .40, C['black'], .01); o.box('paint', fr - .02, 1.72, 0, .05, .58, .06, c, .01); o.box('paint', fr - .74, 2.24, 0, 1.30, .10, w - .16, c * .8, .04)
    for s in (-1, 1):
        o.box('void', fr - .72, 1.74, s * (w / 2 - .035), .74, .54, .03, C['black'], .01); o.box('metal', fr - .72, 1.18, s * (w / 2 - .022), .06, .66, .02, C['iron2'], .004); o.box('metal', fr - .02, .86, s * w * .33, .05, .20, .24, C['steel'], .03)
        for x in (fr - .82, -fr + .85): wheel(o, x, .42, s * (w / 2 - .15), .42, .24); o.box('metal', x, .88, s * (w / 2 - .06), 1.0, .07, .16, C['iron2'], .02)
    o.box('metal', fr - .01, .50, 0, .10, .20, w - .04, C['iron'], .03); L = l - 1.52; x0 = -fr + L / 2                      # the bed: boards, hoops, canvas hanging in rags
    for s in (-1, 1): [o.box('wood', x0, .92 + i * .22, s * (w / 2 - .05), L, .20, .06, tint(C['wood'], r, .14), .012) for i in range(3)]
    for q in (-fr + .04, -fr + L - .04): [o.box('wood', q, .92 + i * .22, 0, .06, .20, w - .1, tint(C['wood'], r, .14), .012) for i in range(3)]
    o.box('wood', x0, .80, 0, L - .1, .10, w - .12, C['wood2'], .01); o.box('cloth', x0, 1.98, 0, L - .06, 1.18, w - .16, C['earth'] * 1.5, .16)
    for i in range(4): x = -fr + .10 + (L - .2) * i / 3; [o.box('metal', x, 1.98, s * (w / 2 - .055), .05, 1.24, .05, C['iron'], .012) for s in (-1, 1)]; o.box('metal', x, 2.60, 0, .05, .05, w - .2, C['iron'], .012)
    for s in (-1, 1):                                                              # where the canvas is torn one looks into the dark
        for _ in range(3): x, y = x0 + r.uniform(-.36, .36) * L, r.uniform(1.75, 2.3); q = On(o.p(0, 0, s * (w / 2 - .078)), 0, o.R[:, 0][[0, 2]], (o.R[:, 2] * s)[[0, 2]]); q.R = np.stack([o.R[:, 0], UP, o.R[:, 2] * s], 1); q.o = o.p(0, 0, s * (w / 2 - .076)); from_ = [(x + np.cos(z) * r.uniform(.12, .34), y + np.sin(z) * r.uniform(.12, .38)) for z in np.linspace(0, 6.28, 9)[:-1]]; q.flat('void', G.Polygon(from_).buffer(0), 0, C['black'])
def stoop(o, l, w, h, r):
    """a brick pen for the ash bins, a slab on top"""
    o.box('brick', 0, h / 2 - .05, 0, l - .06, h - .1, w - .06, tint(C['brick'], r, .06), .025); o.box('concrete', 0, h - .07, 0, l, .14, w, tint(C['stone'], r), .03); [o.box('metal', x, .52, w / 2 - .015, l / 2 - .3, .8, .04, C['iron'], .015) for x in (-l / 4, l / 4)]; [o.box('metal', x + (l / 4 - .3) * .7, .56, w / 2 + .01, .05, .2, .04, C['steel'], .01) for x in (-l / 4, l / 4)]
def stall(o, l, w, h, r):
    c = tint(C['wood'], r, .1); o.box('wood', 0, h / 2, 0, l - .05, h - .08, w - .05, c, .03); o.box('wood', 0, h - .05, 0, l, .10, w, c * .85, .02); [o.box('wood', x, h / 2, s * (w / 2 - .012), l / 6 - .05, h - .2, .05, tint(c * 1.25, r, .3), .008) for x in np.linspace(-l * .41, l * .41, 6) for s in (-1, 1)]; [o.box('wood', x, h + .03, z, .5, .07, .4, tint(C['wood2'], r), .01) for x, z in ((-.8, .1), (.5, -.2))]
DRAW = dict(car=car, van=van, bus=coach, tram=lambda *a: coach(*a, tram=True), kiosk=kiosk, booth=booth, barrier=barrier, planter=planter, shelter=shelter, skip=skip, fallen=fallen, lorry=lorry, stoop=stoop, stall=stall)
def things():
    for t in THINGS: o, l, w, h = frame_of(t); DRAW[t['kind']](o, l, w, h, rng(t['kind'], *t['at']))
# ---- the tower ---------------------------------------------------------------------------------------------------------------------
def tower():
    """a water tower of riveted iron on four legs, the pump house wall between them. One half of it: the other half turns with the map"""
    R0, y0, y1 = TANK      # the tank itself: ruin.py
    for x, y in LEGS:
        o = On((x, y), MID, V3(1, 0), V3(0, 1)); h = y0 - MID
        o.box('concrete', 0, .55, 0, 1.1, 1.1, 1.1, C['stone'], .05); cbox('concrete', (x, MID + .04, y), (.70, .05, .70), None, C['stone2'], .02); s_ = -np.sign(y); cbox('brick', (x, MID + 3.5, y + s_ * .565), (.50, 3.5, .015), None, C['brick'], .004); [o.box('metal', sx * .42, h / 2, sz * .42, .22, h, .22, C['rust2'] * 1.25, .02) for sx in (-1, 1) for sz in (-1, 1)]; o.box('metal', 0, h / 2 + .5, 0, .74, h - 1.0, .74, C['rust2'] * .8, .02)
        for i in range(int(h / 1.2)): yy = 1.4 + i * 1.2; [(tube('metal', [o.p(-.42, yy, s * .54), o.p(.42, yy + 1.1, s * .54)], .03, C['rust'], 4), tube('metal', [o.p(s * .54, yy, -.42), o.p(s * .54, yy + 1.1, .42)], .03, C['rust'], 4)) for s in (-1, 1)] if yy + 1.1 < h else None
    for y in (8.4,): beam('metal', (-6.4, y, -4.6), (-6.4, y, 4.6), .4, .5, C['iron'], .03)
    beam('metal', (-6.4, 8.4, -4.6), (0, 8.4, -4.6 * 1), .3, .4, C['iron'], .03); beam('metal', (-6.4, 8.4, 4.6), (0, 8.4, 4.6), .3, .4, C['iron'], .03)
    for z0, z1 in ((-4.6, 4.6), (4.6, -4.6)): beam('metal', (-6.4, 8.5, z0), (-6.4, y0 - .4, z1), .16, .16, C['rust'], .02)
    for s in (-1, 1):                                                               # on the pump house wall
        x = -6.4 + s * .5; n = V3(s, 0); o = On((x, 0), MID, V3(0, 1), n); o.box('concrete', 0, 6.9, 0, 8.1, .3, .16, C['stone'], .03); o.box('concrete', 0, 3.4, 0, 8.1, .22, .10, C['stone'], .02)      # from leg to leg, not into them
        for z in (-3.6, -1.6, -.0 + 4.0 * 0 + 2.15): o.box('void', z, 5.1, .005, 1.2, 1.7, .02, C['black'], .004); [o.box('metal', z + i * .3, 5.1, .02, .05, 1.7, .04, C['iron'], .01) for i in (-1, 0, 1)]; [o.box('metal', z, 5.1 + v, .02, 1.2, .05, .04, C['iron'], .01) for v in (-.4, .4)]; o.box('concrete', z, 4.18, .03, 1.5, .12, .16, C['stone'], .02); o.box('concrete', z, 6.02, .02, 1.5, .16, .10, C['stone'], .02)
        [o.box('concrete', 2.15 + q * 1.36, 1.35, 0, .22, 2.7, .08, C['stone'], .02) for q in (-1, 1)]; o.box('concrete', 2.15, 2.82, 0, 2.94, .24, .1, C['stone'], .02)
    for z in (-1.3, 1.3): tube('metal', [(-3.4, y0 - .75, z), (-3.4, 9.1, z), (-3.9, 8.5, z), (-5.6, 8.3, z), (-6.35, 7.8, z), (-6.4, 6.9, z)], .26, C['iron'], 10); [lathe('metal', (-3.4, y, z), [(.26, -.06), (.36, -.06), (.36, .06), (.26, .06)], C['rust'], n=10) for y in (y0 - 1.2, 9.3)]        # down into the pump house
# ---- the station ------------------------------------------------------------------------------------------------------------------
def station():
    x0, x1, y0, y1 = TRAIN; n = 9
    for x in np.arange(-57, -41, 2.7): beam('metal', (x, ROOF - .18, 9.45), (x, ROOF - .18, 14.9 if -53 < x < -47.3 else 28.3), .22, .36, C['iron'], .02); -53 < x < -47.3 and beam('metal', (x, ROOF - .18, 20.5), (x, ROOF - .18, 28.3), .22, .36, C['iron'], .02)
    for x, y in COLS: o = On((x, y), DECK, V3(1, 0), V3(0, 1)); o.box('concrete', 0, .1, 0, .86, .2, .86, C['stone'], .02); o.box('concrete', 0, ROOF - DECK - .55, 0, 1.1, .3, 1.1, C['stone'], .04)
    for i, x in enumerate((-55.2, -49.5, -43.8)): o = On((x, 28.4), DECK, V3(1, 0), V3(0, -1)); y = 2.9 if i != 1 else 2.72; i == 1 and (o.box('white', 0, y, .02, 3.4, .62, .04, C['white'], .01), o.box('white', 0, y, .035, 3.4, .16, .04, C['tile2'], .005), o.box('metal', 0, y, .0, 3.56, .78, .04, C['iron'], .01))
    for x in (-56.6, -42.4, -51): b = On((x, 27.2), DECK, V3(1, 0), V3(0, -1))
    for s, y in ((1, 9.4), (1, 9.4)): pass
    for a, b in ((x0 + .3, x0 + 1.2), (x1 - 1.2, x1 - .3)): pass
    o = On(((x0 + x1) / 2, y1), METRO, V3(1, 0), V3(0, 1)); L = x1 - x0                         # the car: a cream band, its roof, its bogies
    for y in (.95, 2.22): o.box('paint', 0, y, .0, L, .07, .03, C['cream'], .005) if y > 2 else [o.box('paint', q, y, .0, w, .10, .03, C['cream'], .005) for q, w in ((-L / 2 + .75, 1.4), (0, 1.55), (L / 2 - .75, 1.4))]
    o.box('metal', 0, 2.72, -1.5, L, .08, 3.0, C['iron2'], .02)
# ---- lamps, wires, washing -----------------------------------------------------------------------------------------------------------
def lamp(p, n, r):
    """on a wall: an arm, a shade and the light under it. bag.lamps is what lights"""
    p = np.asarray(p, float); n = np.asarray(n, float); q = p + n * .42; tube('metal', [p, p + n * .2 + UP * .12, q + UP * .1], .025, C['iron'], 5); [lathe('metal', q, k[::e], C['iron'], n=10) for k in [[(.0, .13), (.05, .12), (.20, .0), (.21, -.05)]] for e in (1, -1)]; lathe('glow', q, [(.0, .03), (.10, -.03), (.09, -.15), (0, -.19)], C['white'], n=8); bag.lamps.append([*(q - UP * .2)])
def hung(x, y):
    """in the station: a long lamp under the ceiling"""
    h = 2.05 if y > 12.6 else .62; top = ROOF if y > 12.6 else .74
    for s in (-.5, .5): tube('metal', [(x + s, top + .05, y), (x + s, h + .03, y)], .018, C['iron'], 4)
    cbox('metal', (x, h + .03, y), (.75, .04, .11), None, C['iron'], .012); cbox('glow', (x, h - .02, y), (.68, .025, .06), None, C['white'], .01); bag.lamps.append([x, h - .25, y])
def tube_(x, y, top, h):
    for s in (-.5, .5): tube('metal', [(x + s, top + .03, y), (x + s, h + .03, y)], .018, C['iron'], 4)
    cbox('metal', (x, h + .03, y), (.75, .04, .11), None, C['iron'], .012); cbox('glow', (x, h - .02, y), (.68, .025, .06), None, C['white'], .01); bag.lamps.append([x, h - .25, y])
def rooms():
    """where the crews wait: the hall of a block of flats, and the pumps that kept the metro dry"""
    r = rng('rooms'); f, y = UPPER, -44.5; o = On((-50.8, y), f, V3(1, 0), V3(0, 1))
    for x, z in ((-54, -41), (-48, -41)): tube_(x, z, f + 3.2, f + 2.8)
    for z in (-38.4, -30.6): tube_(-66, z, f + 2.6, f + 2.42)
    for i in range(8):                                                              # letter boxes, some of them open
        for j in range(4): c = tint(C['steel'], r, .12); o.box('metal', -4.4 + i * .36, 1.02 + j * .30, .05, .34, .28, .12, c, .01); r.random() < .8 and o.box('void', -4.4 + i * .36, 1.09 + j * .30, .112, .2, .03, .01, C['black'], .002)
    for x in (.4, 2.0):                                                             # the lifts
        for s in (-1, 1): o.box('metal', x + s * .285, 1.1, .02, .55, 2.2, .05, tint(C['tile2'], r), .01)
        o.box('concrete', x, 2.3, .03, 1.44, .2, .1, C['stone'], .02); [o.box('concrete', x + s * .66, 1.1, .03, .14, 2.2, .1, C['stone'], .02) for s in (-1, 1)]
    o.box('paper', 4.0, 1.6, .02, 1.1, .8, .03, C['paper'], .01); o.box('wood', 4.0, .43, .30, 2.4, .10, .56, C['wood'], .02, solid=True); [o.box('metal', 4.0 + s * 1.0, .2, .30, .08, .4, .48, C['iron'], .01) for s in (-1, 1)]
    f, y = DECK, 37.4; o = On((-50, y), f, V3(1, 0), V3(0, -1))
    for x, z in ((-53, 34.2), (-47, 34.2)): tube_(x, z, f + 3.2, f + 2.8)
    for z, k in ((2.95, .13), (2.6, .09)): tube('metal', [o.p(-5.9, z, .22), o.p(5.9, z, .22)], k, tint(C['tile2'] if k > .1 else C['rust'], r), 10)
    for x in (-3.6, -.6):                                                           # two pumps on their beds, a pipe up from each
        o.box('concrete', x, .14, .72, 2.1, .28, 1.4, C['stone'], .03, solid=True); o.box('metal', x - .35, .72, .72, 1.1, .9, .96, tint(C['tile2'], r), .04, solid=True); [o.box('metal', x - .35 + q, .72, .72, .05, .94, 1.0, C['iron'], .015) for q in (-.45, -.15, .15, .45)]; lathe('metal', o.p(x + .62, .28, .72), [(.42, 0), (.42, .72), (.30, .9), (.12, .95), (0, .95)], tint(C['iron'], r), n=14); bag.solid.append(boxpts(o.p(x + .62, .75, .72), (.36, .47, .36))); tube('metal', [o.p(x + .62, 1.2, .72), o.p(x + .62, 2.3, .72), o.p(x + .62, 2.7, .45), o.p(x + .62, 2.95, .22)], .10, C['tile2'], 10); bag.solid.append(boxpts(o.p(x + .62, 1.8, .72), (.1, .6, .1)))
    o.box('metal', 2.9, 1.05, .22, 1.8, 2.1, .44, tint(C['steel'], r), .02, solid=True); [o.box('metal', 2.45 + q * .9, 1.05, .45, .82, 1.95, .03, tint(C['steel'], r), .01) for q in (0, 1)]; [o.box('glow', 2.2 + q * .16, 1.75, .475, .05, .05, .02, C['white'], .004) for q in range(3)]; [lathe('white', o.p(3.1 + q * .28, 1.7, .47), [(0, 0), (.1, 0), (.1, .02), (0, .02)], C['white'], frame(V3(0, 0, -1)), 12) for q in range(2)]
def boxpts(c, h):
    q = np.array([(a, b, d) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)], float); from scipy.spatial import ConvexHull; V = np.asarray(c) + q * h; H = ConvexHull(V); T = V[H.simplices]; n = (np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]) * H.equations[:, :3]).sum(1) < 0; T[n] = T[n][:, ::-1]; return T.reshape(-1, 3)
def lamps():
    """over the doors, at the mouths of the lanes, down in the station: 10 to 18 m apart"""
    r = rng('lamps')
    for q in DOORS:
        for d in q['doors']: f = d['face']; n = V3(*d['out']); lamp(T3(f + n * .0, q['floor'] + 3.0), T3(n, 0), r)
    for x, y in ((-55.6, 17.0), (-44.6, 17.0), (-56.4, 25.4), (-49.5, 25.4), (-42.6, 25.4), (-49.8, 10.9)): hung(x, y)
    F = [f for f in surfaces() if f.side in ('facade', 'gate', 'portico') and not f.inner and f.g.area > 6]; H = {b['i']: b for b in BUILD}; W = [(T3(f.at(x), y + h / 2), (g.bounds[2] - g.bounds[0]) / 2, h / 2) for f in fronts() if f.side == 'facade' and f.tag.startswith('house') and not f.inner and f.g.bounds[2] - f.g.bounds[0] > .5 and f.g.bounds[3] - f.g.bounds[1] > 1.5 for g, x, y, h, _ in openings(f, H[int(f.tag[5:])])[0]]
    def beside_(p, t):
        """on the wall, never before a window"""
        for _ in range(4):
            q = next(((c, w) for c, w, h in W if abs(c[1] - p[1] - .05) < h + .32 and np.hypot(*(c - p)[[0, 2]]) < w + .40), None)
            if q is None: return p
            d = (p - q[0])[[0, 2]] @ t; p = p + T3(t, 0) * ((q[1] + .45) * (1 if d >= 0 else -1) - d)
        return p
    for x, y, h in WALL_LAMPS:                                                      # the wall nearest to the place, at that height
        best = min(F, key=lambda f: (lambda u: np.hypot(*(f.at(u) - V3(x, y))) + (0 if f.g.contains(G.Point(u, h)) else 9))(np.clip((V3(x, y) - f.o) @ f.t, f.g.bounds[0] + .3, f.g.bounds[2] - .3))); u = np.clip((V3(x, y) - best.o) @ best.t, best.g.bounds[0] + .3, best.g.bounds[2] - .3); lamp(beside_(T3(best.at(u), h), best.t), T3(best.n, 0), r)
WALL_LAMPS = [(-24.5, -23.6, 3.4), (-7.5, -32.2, 3.4), (-7.5, 32.2, 3.4), (-24.2, 22.6, 3.4), (-32.4, 5.6, 5.6), (-33.4, -15.0, 3.4), (-44.5, -9.2, 3.4), (-56.0, -7.4, 3.4), (-49.8, -13, 5.2), (-40.4, -16.6, 6.6), (-37.0, -31.0, 6.0), (-57.4, -34.6, 6.4), (-55.0, -16.8, 6.4), (-65.0, -20.6, 5.2), (-50.0, -1.0, 3.4), (-36.5, 12.3, 2.9), (-37.6, 3.0, 2.9), (-37.8, -4.6, 2.9), (-63.5, 19.0, 1.4), (-70.0, 12.0, 3.0), (-84.6, -6, 3.6), (-84.6, 2.4, 3.6), (-74, -13, 3.6), (-72, 9, 3.6)]
HOUSES_ = shapely.unary_union([b['p'] for b in BUILD])
def wires():
    """from house to house over the street, high enough for everybody: cables, washing, a few dead lamps"""
    r = rng('wires'); F = [f for f in fronts() if f.side == 'facade' and f.tag.startswith('house') and not f.inner and f.g.area > 14]; n = 0; done = []
    for f in F:
        a, lo, c, hi = f.g.bounds
        for u in np.arange(a + 1.2, c - 1, 2.6):
            p = f.at(u); fn = f.dirs(u)[1] if isinstance(f, Bent) else f.n; y = min(max(lo, P.height(*f.at(u, .4), under=lo + 8) or lo) + r.uniform(5.6, 8.5), hi - .6)
            if p[0] > -3 or any(np.hypot(*(p - q)) < 4 for q in done): continue
            for g in F:
                hit = None
                for q0, q1, piece, qa in (g.k if isinstance(g, Bent) else [(g.g.bounds[0], g.g.bounds[2], g, g.g.bounds[0])]):
                    if piece.n @ fn > -.5: continue
                    k = (piece.o - p) @ piece.n / (fn @ piece.n); q = p + fn * k; v = (q - piece.o) @ piece.t - qa + q0
                    if k > 0 and q0 <= v <= q1: hit = (k, q, v); break
                if hit is None: continue
                k, q, v = hit
                if not 5 < k < 14: continue
                z = y + r.uniform(-.6, .6)
                if not g.g.contains(G.Point(v, z)) or G.LineString([p + fn * .15, q - fn * .15]).intersects(HOUSES_): continue
                A_, B_ = T3(p, y), T3(q, z); s = np.linspace(0, 1, 9); sag = r.uniform(.25, .7); L = A_ + (B_ - A_) * s[:, None] - np.outer(4 * s * (1 - s) * sag, UP); tube('metal', L, .016, C['black'] * 2, 4, caps=False); done.append(p); kind = r.random(); n += 1
                if kind < .45:                                                       # washing
                    d = unit((B_ - A_) * [1, 0, 1]); m = np.cross(d, UP)
                    for t in np.arange(.2, .82, .16):
                        if r.random() < .3: continue
                        w, h = r.uniform(.5, 1.0), r.uniform(.6, 1.2); o_ = A_ + (B_ - A_) * t - UP * (4 * t * (1 - t) * sag); X = np.linspace(-w / 2, w / 2, 5); Y = np.linspace(0, -h, 4); V = np.array([o_ + d * x + UP * yy + m * np.sin(x * 7 + yy * 3) * .05 * (yy / -h) for yy in Y for x in X]); i, j = np.mgrid[:3, :4]; e = (i * 5 + j).ravel(); T = np.r_[np.c_[e, e + 1, e + 6], np.c_[e, e + 6, e + 5]]; cc = tint(C['cloth'], r, .2); crew = r.random() < .5
                        for sg in (1, -1): bag.add('crew' if crew else 'cloth', V + m * sg * .004, np.tile(m * sg, (len(V), 1)), np.ones(3) * .5 if crew else cc, T if (np.cross(V[1] - V[0], V[6] - V[0]) @ m) * sg > 0 else T[:, ::-1], False, True)
                elif kind < .6: o_ = A_ + (B_ - A_) * .5 - UP * sag; lathe('metal', o_, [(.03, .1), (.22, -.12), (.23, -.18)], C['iron'], n=9); lathe('void', o_, [(.2, -.17), (0, -.17)], C['black'], n=9)
                break
    print('wires', n)
def banners():
    """the crew's cloth: at its gates, on the bridge screen, by the gallery"""
    for x, y, w, h, top, n in ((-6.93, .25, 1.4, 2.7, 6.6, (-1, 0)), (-3.83, 0, 0, 0, 0, (-1, 0))):
        if w: n = V3(*n); o = On((x, y), 0, V3(-n[1], n[0]), n); hang(o, 0, top, w, h)
    for f, d, w in ((RN, N3 + .85, 4.6), (RS, S3 + .85, 4.6)):
        for s in (-1, 1):
            for e in (-1, 1): q, t = f.side(d, s * w); n = t * e; o = On(q + n * .56, 0, V3(-n[1], n[0]), n); hang(o, 0, 6.2, 1.0, 2.6)
    for f in surfaces():
        if f.side == 'screen' and f.g.area > 12 and f.at(0)[0] is not None:
            a, lo, c, hi = f.g.bounds
            for k in (.25, .75): hang(on(f, a + (c - a) * k, 0), 0, hi - .3, 1.6, 2.2)
def hang(o, x, top, w, h, mat='crew', col=None):
    X = np.linspace(-w / 2, w / 2, 6); Y = np.linspace(0, -h, 8); r = rng('hang', *o.o); V = np.array([o.p(x + q, top + yy - (.12 * abs(np.sin(q * 9 + 1)) if yy == Y[-1] else 0), .05 + .03 * np.sin(q * 6 + yy * 2)) for yy in Y for q in X]); i, j = np.mgrid[:7, :5]; e = (i * 6 + j).ravel(); T = np.r_[np.c_[e, e + 1, e + 7], np.c_[e, e + 7, e + 6]]; n = o.R[:, 2]; T = T if np.cross(V[1] - V[0], V[7] - V[0]) @ n > 0 else T[:, ::-1]; bag.add(mat, V, np.tile(n, (len(V), 1)), np.ones(3) * .5 if col is None else col, T, False, True); o.box('metal', x, top + .02, .05, w + .14, .05, .05, C['iron'], .01)
# ---- small things at the foot of the walls: nothing one could stumble on ----------------------------------------------------------------
def dressing():
    r = rng('dressing'); n = 0
    for f in surfaces():
        if f.side not in ('facade', 'quay', 'gate') or f.inner or f.g.area < 5: continue
        a, lo, c, hi = f.g.bounds
        for u in np.arange(a + .3, c - .2, .55):
            if r.random() > .12: continue
            p = f.at(u, r.uniform(.05, .3)); h = P.height(*p, under=lo + 3.6)
            if p[0] > 0 or h is None or f.g.intersection(G.LineString([(u, -20), (u, h + .3)])).is_empty or any(d['face'] @ d['face'] and np.hypot(*(d['face'] - p)) < 1.8 for q in DOORS for d in q['doors']): continue
            [cbox(('brick', 'concrete')[int(r.random() < .5)], T3(p + r.normal(0, .12, 2), h + .02), r.uniform(.03, .10, 3), axes(*r.uniform(0, 180, 3)), tint(C['brick'] if r.random() < .5 else C['stone'], r, .15), .012) for _ in range(int(r.integers(2, 6)))]
            n += 1
    print('dressing', n)
def rails():
    """on top of the parapets: a rusty handrail; on the screens: posts and ribs"""
    for f in surfaces():
        if f.side == 'screen' and f.g.area > 3:
            a, lo, c, hi = f.g.bounds; o = On(f.o, 0, f.t, f.n)
            for u in np.arange(a + .15, c, 1.05): o.box('metal', u, (hi + MID) / 2, 0, .12, hi - MID, .08, C['iron'], .015)
            for y in (MID + .3, hi - .2): o.box('metal', (a + c) / 2, y, .0, c - a, .12, .07, C['iron'], .015)
def portico():
    o = On((0, -29.6), MID, V3(1, 0), V3(0, 1)); w = 5.4                                  # half of it: the other half is the one across the map, turned
    for x in (-4.9, -2.6): o.box('concrete', x, 2.6, 0, .55, 5.2, .10, C['cream'], .04); o.box('concrete', x, 5.1, .02, .75, .28, .16, C['stone'], .03)
    o.box('concrete', -2.7, 5.75, .02, 5.4, .8, .12, C['stone'], .03); o.box('metal', -1.55, 1.35, 0, 1.6, 2.7, .05, C['teal'] * .7, .015); [o.box('void', -1.55 + s * .4, 1.75, .02, .5, 1.2, .03, C['black'], .01) for s in (-1, 1)]; o.box('white', -1.6, 3.6, .02, 2.6, .9, .06, C['white'] * .7, .02); [o.box('metal', -2.75 + i * .33, 3.12, .05, .16, .05, .06, C['steel'], .01) for i in range(8)]; r = rng('portico'); o.box('void', -3.75, 1.85, .01, 1.3, 1.7, .02, C['black'], .005); o.box('concrete', -3.75, .92, .06, 1.6, .14, .22, C['stone'], .02); o.box('concrete', -3.75, 2.78, .04, 1.6, .18, .16, C['stone'], .02); [o.box('concrete', -3.75 + s * .72, 1.85, .03, .14, 1.7, .10, C['stone'], .02) for s in (-1, 1)]          # where the tickets were sold, nailed shut
    for i, (y, w, a) in enumerate(((1.2, 1.36, 2), (1.55, 1.30, -3), (1.96, 1.38, 1.5), (2.42, 1.28, -2))): cbox('wood', o.p(-3.75 + r.uniform(-.03, .03), y, .05), (w / 2, .14, .02), o.R @ axes(0, a, 0), tint(C['wood'], r, .16), .008)
    s = On((-5.4, -31.8), MID, V3(0, 1), V3(-1, 0))                                       # its side: a window with bars, a pipe, bills on the wall
    for x in (-1.15, .95): s.box('void', x, 3.5, .005, 1.0, 1.7, .02, C['black'], .004); [s.box('metal', x + i * .25, 3.5, .03, .04, 1.7, .04, C['iron'], .008) for i in (-1, 0, 1)]; s.box('metal', x, 3.5, .03, 1.0, .05, .04, C['iron'], .008); s.box('concrete', x, 2.58, .05, 1.3, .14, .18, C['stone'], .02); s.box('concrete', x, 4.42, .04, 1.3, .18, .14, C['stone'], .02)
    s.box('concrete', 0, 6.55, .06, 4.5, .28, .16, C['stone'], .03); s.box('concrete', 0, 5.1, .03, 4.5, .16, .09, C['stone'], .02); s.box('concrete', 0, .3, .02, 4.4, .6, .05, C['stone2'], .02); tube('metal', [s.p(-2.0, 6.4, .1), s.p(-2.0, .5, .1), s.p(-2.0, .3, .2)], .055, C['iron2'], 7)
    for i in range(5): x, y = -1.3 + i * .52 + r.uniform(-.05, .05), 1.45 + r.uniform(-.1, .1); cbox('paper', s.p(x, y, .015), (.21, .3, .006), s.R @ axes(0, r.uniform(-4, 4), 0), tint(C['paper'], r, .2), .002)
def far():
    """the rest of the city in the haze: blocks with holes in them, further than anybody can go"""
    r = rng('far')
    for i in range(150):
        a = r.uniform(0, 2 * np.pi); d = r.uniform(1.12, 3.2); q = V3(np.cos(a) * 95 * d, np.sin(a) * 58 * d * (1 + .3 * abs(np.cos(a))))
        if LAND.buffer(9).contains(G.Point(q)): continue
        w, l, h = r.uniform(7, 17), r.uniform(7, 15), r.uniform(9, 20) * (1 + .5 * (d - 1)) * (1.6 if r.random() < .12 else 1); yaw = r.uniform(0, 90); c = tint(C['stone2'], r, .15); y0 = -6; R = axes(yaw)
        k = r.random(); parts = [(0, 0, w, l, h)] if k < .4 else [(-w * .22, 0, w * .56, l, h), (w * .28, 0, w * .44, l * r.uniform(.6, 1), h * r.uniform(.35, .75))]
        for x, z, ww, ll, hh in parts:
            cbox('stone', V3(q[0], y0 + (hh - y0) / 2, q[1]) + R @ V3(x, 0, z), (ww / 2, (hh - y0) / 2, ll / 2), R, c, .1)
            for s, ax, L_, D_ in ((1, 0, ww, ll), (-1, 0, ww, ll), (1, 1, ll, ww), (-1, 1, ll, ww)):
                n_ = R @ (V3(0, 0, s) if ax == 0 else V3(s, 0, 0)); m = V3(q[0], 0, q[1]) + R @ V3(x, 0, z)
                if (-m) @ n_ < 0: continue
                for yy in np.arange(3, hh - 2, 3.2):
                    for u in np.arange(-L_ / 2 + 1.4, L_ / 2 - 1, 2.6):
                        if r.random() < .8: t_ = R @ (V3(1, 0, 0) if ax == 0 else V3(0, 0, 1)); cbox('stone', m + n_ * (D_ / 2) + t_ * u + UP * yy, (.55, .85, .04), np.stack([t_, UP, np.cross(t_, UP)], 1), C['black'] * 1.5, .01)
    for p in shapely.get_parts(LAND.buffer(420).difference(LAND.buffer(-1))): T = tri2(p); p_ = T.reshape(-1, 2); bag.add('stone', np.c_[p_[:, 0], np.full(len(p_), -1.), p_[:, 1]], np.tile(UP, (len(p_), 1)), C['road'] * .7, np.arange(len(p_)).reshape(-1, 3), False)
