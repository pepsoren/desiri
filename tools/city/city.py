"""The city's look: stones on every wall, houses along the ways, roofs, and everything that stands about. Nothing here decides where anything is:
that is build/layout.json, out of map/map_data.gd (dump.gd). Each thing drawn fills the body the game has for it, or hangs above anyone's reach.
Authored for the left half (crew 0's); the right one is the same turned half round, in its own colours.
usage: city.py [out.glb]        RAYS=12 for a quick look"""
from parts import *
import stones as S, finish, sys, time
T0 = time.time(); say = lambda *a: print(*a, round(time.time() - T0, 1), flush=True)
class Turned(Bag):
    turn = 0
    def add(s, mat, V, N, C, F, fine=True, sure=False):
        q = [1, 1, 1] if not s.turn else [-1, 1, -1]; Bag.add(s, mat, np.asarray(V, float) * q, np.asarray(N, float) * q, C, F, fine, sure)
bag.__class__ = Turned; lamps_ = []
def at_lamp(): lamps_.extend([[-p[0], p[1], -p[2]] if bag.turn else p for p in bag.lamps]); bag.lamps.clear()
# ---- the two halves: haulers' clay and rust in the west, bone and sea green in the east. No amber, no bright blue or red: those are the cart's and the crews'
HALF = [dict(a='7d5a4f', b='645a5e', way='66684f', out='5c6465', field='6b5046', block='7f7d74', tiles=('tile', 'tile2', 'tile3'), cloth='6e4636', stripe='aaa390', shut='4c5a50', mark='aaa390', wood='5c4636'),
        dict(a='9fa093', b='4a6b61', way='7f765e', out='4c6367', field='45665f', block='7b847f', tiles=('slate', 'slate2', 'slate3'), cloth='aea793', stripe='3c5a57', shut='6a4a40', mark='2e4a4e', wood='6a5f50')]
def pal(h): return {k: (lin(v) if isinstance(v, str) else [C_[q] for q in v]) for k, v in HALF[h].items()}
HALL, HALL2, FLOOR = lin('9f9882'), lin('8b8674'), lin('817c6d')
# ---- stones: what the layout gives, less the walls that have a front of their own
FRONTS = []                                                   # (axis, plane, lo, hi, y0, y1): authored side
def skip(kind, ax, s, c, p):
    if ax == 1: return False
    for h in (1, -1):
        q = p * [h, 1, h]
        for a, c_, lo, hi, y0, y1, sd in FRONTS:
            if (a == 'x') == (ax == 0) and abs(c * h - c_) < .01 and (1 if s else -1) * h == sd and lo < q[2 if a == 'x' else 0] < hi and y0 < q[1] < y1: return True
    return False
def tint(kind, m):
    x, y, z = m; h = int(x > 0); P = PALS[h]
    if kind in ('floor', 'ramp', 'raised'): return FLOOR * (1.06 if kind == 'floor' else 1.12) * ([1.03, 1, .95] if h == 0 else [.95, 1, 1.03])
    if kind == 'point': return lin('a09a86')
    if kind == 'mark': return lin('c2bba4')
    if kind == 'inner': return lin('6f7a78')
    if kind == 'pillar': return lin('958d78') if abs(x) < 16 else P['block'] * 1.15
    if kind == 'parapet': return P['block'] * 1.2
    if kind == 'wall' and abs(x) < 15.2 and abs(z) < 18.7: return HALL if abs(z) < 15.6 else HALL2
    if kind == 'screen': return P['out'] * 1.25
    if kind == 'wall': return P['out'] if y < 5 else P['out'] * 1.06
    return P['block']
PALS = [pal(0), pal(1)]
def sink(kind, V, N, C, F):
    if len(V) == 4 and C[0][0] < .5: bag.add('plain', V, N, C * tint(kind, V.mean(0)), F, False); return          # what is behind the joints
    if kind == 'roof' and abs(N[0][1]) < .5 and (abs(V[:, 2].mean()) > 15.4 or abs(abs(V[:, 0].mean()) - 15) < .1): kind = 'wall'          # the hall's own wall outside its balcony roof
    if kind == 'roof': bag.add('wood', V, N, np.asarray(C) * C_['timber2'] * .95, F, False); return
    bag.add('stone', V, N, np.clip(np.asarray(C), 0, 1.3) * tint(kind, V.mean(0)), F, False)
S.SINK = sink; S.skip = skip
# ---- a house front
def front(F, y0, y1, col, P, r, doors=(), wins=(), foot=1.25, corner=(1, 1), band=None, cornice=True, gable=0., eye=0., top=None):
    """doors: (from, to, height above y0) along the wall; wins: (x, sill, w, h, kind). gable: the rise of its pointed top"""
    w = F.w; D = shapely.unary_union([G.box(a, y0 - .1, b, y0 + h) for a, b, h in doors] or [G.Polygon()]); W = [(x, y, a, h, k) for x, y, a, h, k in wins]; holes = shapely.unary_union([arch2(a, h, 10, x, y) for x, y, a, h, k in W] or [G.Polygon()])
    body = G.box(0, y0 + foot, w, y1); body = body.union(G.Polygon([(0, y1 - .01), (w, y1 - .01), (w / 2, y1 + gable)])) if gable else body; body = body.difference(D).difference(holes).buffer(0)
    if eye: body = body.difference(round_window(F, w / 2, y1 + gable * .36, eye, r, PALE))
    F.panel('plaster', body, shade(col, r, .05), t=.05); stone = [P['block'] * 1.05, P['block'] * .92, C_['warm'], P['block']]
    if foot: stones(F, 0, w, y0, y0 + foot, D, r, stone, .5); F.panel('plain', G.box(0, y0, w, y0 + foot).difference(D), C_['seam'], -.03, .02)
    ys = levels(y0 + foot, max(y1 - (.2 if cornice else 0), y0 + foot + .4), r, .46) if any(corner) else []
    for e in (0, 1):
        for k, (a, b) in enumerate(zip(ys, ys[1:])):
            if corner[e]: l = (.62 if k % 2 else .40) + r.uniform(-.04, .04); x = (l / 2) if not e else w - l / 2; cbox('stone', F.p(x, (a + b) / 2, .024 - .13), (l / 2 - .006, (b - a) / 2 - .009, .13), frame(F.A), shade(stone[r.integers(4)], r), .035, .006, 0, r)
    for a, b, h in doors:                                    # a door in squared stones, flat enough to walk along
        for x in (a - .17, b + .17):
            z = y0
            while z < y0 + h - .05: ch = min(r.uniform(.5, .7), y0 + h - z); cbox('stone', F.p(x, z + ch / 2, .038 - .13), (.17, ch / 2 - .008, .13), frame(F.A), shade(PALE[r.integers(3)], r, .08), .03, .004, 0, r); z += ch
        n = 5
        for k in range(n): q = (b - a + .68) / n; cbox('stone', F.p(a - .34 + q * (k + .5), y0 + h + .21 + (.05 if k == 2 else 0), .038 - .13), (q / 2 - .008, .21 + (.05 if k == 2 else 0), .13), frame(F.A), shade(PALE[r.integers(3)], r, .08), .03, .004, 0, r)
    for x, y, a, h, k in W:
        low = y - y0 < 2.6
        if low: arch_window(F, x, y, a, h, r, PALE, P['shut'], 4, .038, .12); closed(F, x, y, a, h, P, r)
        else: arch_window(F, x, y, a, h, r, PALE, P['shut'], k, .10, .12 if k == 4 else .32)
    if band: moulding(F, 0, w, band, r, P['block'] * 1.25, .16, .10)
    if cornice: moulding(F, 0, w, y1 - .13, r, P['block'] * 1.3, .24, .22)
def closed(F, x, y, w, h, P, r):
    """shutters in the opening itself"""
    f = arch2(w - .05, h - .03, 10, x, y); n = 6
    for k in range(n): q = f.intersection(G.box(x - w / 2 + w * k / n + .008, y, x - w / 2 + w * (k + 1) / n - .008, y + h)); F.panel('wood', q, shade(P['shut'], r, .08), -.05, .04)
    for q in (.22, .72): bm(F.p(x - w / 2 + .04, y + h * q, -.05), F.p(x + w / 2 - .04, y + h * q, -.05), .05, .12, r, P['shut'] * .75, up=F.N, rough=.003)
def field(F, x, y, w, h, col, r):
    """a blind arch on a town wall: a ring of stones round a patch of the half's own plaster"""
    F.panel('plaster', arch2(w, h, 10, x, y), shade(col, r, .05), .03, .03); ring_of(F, x, y, w, h, r, PALE, .30, .11, .12)
def pilaster(F, a, y0, y1, P, r, w=.62, out=.15):
    """from its bracket up; under it the wall is bare, so nobody catches on it"""
    fr = frame(F.A); c = P['out'] * 1.45
    for k, (q, o) in enumerate(((.30, .06), (.62, .11), (1., out + .05))): cbox('stone', F.p(a, y0 + .13 + k * .25, o - .16), (w * q / 2 + .06 * k, .12, .16), fr, shade(c, r, .07), .04, .005, 0, r)
    ys = levels(y0 + .76, y1, r, .72); [cbox('stone', F.p(a, (p + q) / 2, out - .16), (w / 2 - r.uniform(0, .015), (q - p) / 2 - .008, .16), fr, shade(c, r, .08), .035, .006, 0, r) for p, q in zip(ys, ys[1:])]
def coping(along, a, b, lo, hi, base, col, r):
    """ridge stones, as steep as the game's own"""
    U = V3(1, 0, 0) if along == 0 else V3(0, 0, 1); V = V3(0, 0, 1) if along == 0 else V3(1, 0, 0); half = (hi - lo) / 2; rise = half * 1.12; mid = V * (lo + hi) / 2; n = max(1, int(round((b - a) / 1.25))); t = np.linspace(a, b, n + 1); t[1:-1] += r.uniform(-.15, .15, n - 1); sl = np.hypot(half, rise)
    for p, q in zip(t, t[1:]):
        for s in (-1, 1): d = unit(V * s * half - Y3 * rise); nn = unit(V * s * rise + Y3 * half); cbox('stone', U * (p + q) / 2 + mid + V * s * half * .52 + Y3 * (base + rise * .49) - nn * .05, ((q - p) / 2 - .01, .075, sl / 2 + .05), np.stack([U, nn, np.cross(U, nn)], 1), shade(col, r, .09), .04, .008, 0, r)
        tube('stone', [U * (p + .02) + mid + Y3 * (base + rise + .01), U * (q - .02) + mid + Y3 * (base + rise + .01)], min(.10, half * .35), shade(col, r) * .92, 6)
def slope(O, U, dn, n_, L_, w0, w1, r, cols, step=.36, rows=.5):
    """tiles on a slope that widens from w0 to w1 on its way down"""
    k = max(1, int(round(L_ / rows))); rows = L_ / k; a = np.linspace(0, np.pi, 4); prof = np.c_[np.cos(a), np.sin(a)]; B = np.stack([U, n_, np.cross(U, n_)], 1)
    for j in range(k):
        s0, s1 = j * rows, (j + 1) * rows + .06; w = w0 + (w1 - w0) * (j + .5) / k; m = max(1, int(round(w / step))); u = np.linspace(-w / 2, w / 2, m + 1); st = u[1] - u[0]; cbox('wood', O + dn * (s0 + s1) / 2 - n_ * .06, (w / 2, .05, rows / 2), B, C_['timber3'] * .7, .01)
        for i in range(m): q0, q1 = O + U * (u[i] + u[i + 1]) / 2 + dn * s0 + n_ * .02, O + U * (u[i] + u[i + 1]) / 2 + dn * s1 + n_ * (.07 + r.uniform(0, .02)); V = np.concatenate([q + np.outer(prof[:, 0] * st * .51, U) + np.outer(prof[:, 1] * st * .31, n_) for q in (q0, q1)]); N = np.concatenate([np.outer(prof[:, 0], U) + np.outer(prof[:, 1], n_)] * 2); z = np.arange(3); c = shade(cols[r.integers(len(cols))], r, .12); bag.add('roof', V, N, c, np.r_[np.c_[z, z + 1, z + 5], np.c_[z, z + 5, z + 4]], False); E = np.r_[V[4:8], q1[None] - n_ * .03]; bag.add('roof', E, np.tile(dn, (5, 1)), c * .45, np.array([(4, b, b + 1) for b in range(3)]), False)
class Side(Face):
    """one side of an upright eight-sided body"""
    def __init__(s, c, R, i, half=np.pi / 8): m = 2 * np.pi * (i + 1) / 8; s.N = V3(np.cos(m), 0, np.sin(m)); s.A = np.cross(-s.N, Y3); s.w = 2 * R * np.sin(half); s.O = np.asarray(c, float) * [1, 0, 1] + s.N * R * np.cos(half) - s.A * s.w / 2; s.axis = None
def cap(c, R, y0, y1, r, cols):
    """an eight-sided pointed roof"""
    ap = R * np.cos(np.pi / 8)
    for i in range(8): m = 2 * np.pi * (i + 1) / 8; N = V3(np.cos(m), 0, np.sin(m)); foot = c * [1, 0, 1] + N * ap + Y3 * y0; O = c * [1, 0, 1] + N * .03 + Y3 * y1; d = foot - O; U = np.cross(-N, Y3); slope(O, U, unit(d), unit(np.cross(U, d) * np.sign(np.cross(U, d)[1])), np.linalg.norm(d), .06, 2 * R * np.sin(np.pi / 8), r, cols)
    for i in range(8): m = 2 * np.pi * (i + .5) / 8; tube('roof', [c * [1, 0, 1] + Y3 * (y1 + .03), c * [1, 0, 1] + V3(np.cos(m), 0, np.sin(m)) * (R + .03) + Y3 * (y0 + .06)], .09, shade(cols[0], r) * .85, 6)
# ---- what fills a body on the ground
def ctr(b): return V3((b[0] + b[1]) / 2, b[2], (b[4] + b[5]) / 2)
def size(b): return V3(b[1] - b[0], b[3] - b[2], b[5] - b[4])
def crates(b, r, P, tall=1.25):
    s = size(b); a = 0 if s[0] >= s[2] else 2; n = max(1, int(round(s[a] / 1.05))); t = np.linspace(b[2 * a], b[2 * a + 1], n + 1); t[1:-1] += r.uniform(-.09, .09, n - 1); m = max(1, int(round(s[1] / tall)))
    for p, q in zip(t, t[1:]):
        c = ctr(b); c[a] = (p + q) / 2; z = s.copy(); z[a] = q - p - .02; hs = np.array([1.]) * s[1] if m == 1 and r.random() < .55 else np.array([.56, .44] if m < 2 else np.full(m, 1 / m)) * s[1]; y = b[2]
        for h in hs: z[1] = h - .008; crate(c * [1, 0, 1] + Y3 * y, z - [.0, 0, .0], r, 0, shade(P['wood'] * r.choice([.85, 1.15, 1.4]), r)); y += h
def blocks(b, r, col, course=.44):
    """dressed stone waiting to be used, or what fell: big blocks, joints broken"""
    s = size(b); a = 0 if s[0] >= s[2] else 2; o = 2 - a; ys = levels(b[2], b[3], r, course)
    for k, (y, z) in enumerate(zip(ys, ys[1:])):
        n = max(1, int(round(s[a] / 1.15))) + k % 2; t = np.linspace(b[2 * a], b[2 * a + 1], n + 1); t[1:-1] += r.uniform(-.12, .12, n - 1)
        for p, q in zip(t, t[1:]): c = ctr(b); c[a] = (p + q) / 2; c[1] = (y + z) / 2; h = V3(0, 0, 0); h[a] = (q - p) / 2 - .012; h[o] = s[o] / 2 - r.uniform(0, .025); h[1] = (z - y) / 2 - .008; cbox('stone', c, h, None, shade(col, r, .09), .065, .010, 0, r)
def timbers(b, r, P):
    """squared beams on bearers"""
    s = size(b); a = 0 if s[0] >= s[2] else 2; o = 2 - a; m = max(2, int(round(s[1] / .32))); n = max(2, int(round(s[o] / .36)))
    for k in range(m):
        for i in range(n):
            y = b[2] + s[1] * (k + .5) / m; x = b[2 * o] + s[o] * (i + .5) / n; p, q = V3(0, y, 0), V3(0, y, 0); p[o] = q[o] = x; p[a] = b[2 * a] + r.uniform(0, .10); q[a] = b[2 * a + 1] - r.uniform(0, .10); beam('wood', p, q, s[o] / n - .02, s[1] / m - .02, shade(P['wood'] * r.choice([.9, 1.2, 1.5]), r), .035, .008, r=r)
def counter(b, r, P, wall):
    """a market counter: cloth before it, a board on top, goods up to the height of the body. wall: -1/1, where the wall is"""
    c = ctr(b); s = size(b); y = .98; cbox('wood', c + Y3 * (y + .03), (s[0] / 2, .035, s[2] / 2), None, shade(P['wood'] * 1.4, r), .015, .004, 0, r); cbox('wood', c + Y3 * y / 2, (s[0] / 2 - .06, y / 2, s[2] / 2 - .06), None, shade(P['wood'] * .7, r), .02)
    for sx, sz, w in ((0, -wall, s[0]), (1, 0, s[2]), (-1, 0, s[2])):
        n = V3(sx, 0, sz); A = np.cross(-n, Y3); m = max(5, int(w / .2) // 2 * 2 + 1); q = c + n * (s[2 if sz else 0] / 2 - .045); g = np.array([[q + A * (w * (i / (m - 1) - .5)) * .97 + Y3 * (y - .82 * k / 2) + n * .02 * np.sin(i * 1.9) * k for k in range(3)] for i in range(m)]); cloth(g, P['cloth'], r, P['stripe'])
    t = y + .065; x = c[0] - s[0] / 2 + .3
    for k in range(2):
        for j in range(2):
            p = V3(x + k * .5, t, c[2] - .38 + j * .76); kind = r.integers(3); h = b[3] - t
            if kind == 0: crate(p, (.46, h, .62), r, 0, shade(P['wood'] * 1.2, r))
            elif kind == 1: sack(p, (.48, h * 1.05, .62), r)
            else: lathe('metal', p, [(.20, 0), (.24, h * .4), (.17, h * .8), (.20, h), (0, h * .9)], shade(lin('7a6a52'), r), None, 12); lathe('metal', p + V3(.0, 0, .0), [(0, h), (0, h)], C_['iron'])
def barge(b, r, P):
    """a flat lighter against the quay wall, its hatch boards level with its sides"""
    x0, x1, y0, y1, z0, z1 = b; n = 4; h = (y1 - y0) / n
    for k in range(n):
        y = y0 + h * (k + .5); in_ = .16 * (1 - (k + .5) / n); q = shade(P['wood'] * (1.5 if k == n - 1 else 1.0), r)
        for z in (z1 - .06 - in_ * .3, z0 + .06): beam('wood', (x0 + in_, y, z), (x1 - in_, y, z), .12, h - .015, q, .03, .006, r=r)
        for x in (x0 + .06 + in_, x1 - .06 - in_): beam('wood', (x, y, z0 + .1), (x, y, z1 - .1), .12, h - .015, q, .03, .006, r=r)
    m = 14
    for i in range(m): x = x0 + .14 + (x1 - x0 - .28) * (i + .5) / m; cbox('wood', (x, y1 - .035, (z0 + z1) / 2), ((x1 - x0 - .28) / m / 2 - .008, .03, (z1 - z0) / 2 - .14), None, shade(P['wood'] * 1.3, r, .16), .012, .004, 0, r)
    for x in np.linspace(x0 + .5, x1 - .5, 5): beam('wood', (x, y0 + .05, z1 - .02), (x, y1 - .03, z1 - .02), .13, .07, shade(P['wood'] * .7, r), .02, .004, up=(0, 0, 1), r=r)
def quay(b, r, P):
    """a landing: stones below, boards on top"""
    x0, x1, y0, y1, z0, z1 = b; blocks([x0 + .05, x1 - .05, y0, y1 - .12, z0 + .05, z1], r, P['block'] * 1.1, .55); m = int((x1 - x0) / .3)
    for i in range(m): cbox('wood', (x0 + (x1 - x0) * (i + .5) / m, y1 - .06, (z0 + z1) / 2), ((x1 - x0) / m / 2 - .008, .06, (z1 - z0) / 2 - r.uniform(0, .03)), None, shade(P['wood'] * 1.4, r, .15), .02, .005, 0, r)
def tank(b, r, P):
    """the roof's water: an iron trough on bearers"""
    c = ctr(b); s = size(b); cbox('metal', c + Y3 * s[1] / 2, (s[0] / 2 - .05, s[1] / 2, s[2] / 2 - .05), None, C_['iron'] * 1.5, .05)
    for y in (.08, s[1] - .06): cbox('metal', c + Y3 * y, (s[0] / 2, .06, s[2] / 2), None, C_['rust'], .02)
    for x in np.linspace(b[0] + .05, b[1] - .05, 6): cbox('metal', (x, b[2] + s[1] / 2, b[4] + .03), (.05, s[1] / 2, .03), None, C_['rust'], .015)
def planter(b, r, P):
    """a bed of brick on the roof, something green still in it"""
    x0, x1, y0, y1, z0, z1 = b; blocks([x0, x1, y0, y1 - .10, z0, z1], r, P['way'] * .9, .3); c = ctr(b); s = size(b); cbox('stone', c + Y3 * (s[1] - .06), (s[0] / 2, .06, s[2] / 2), None, shade(P['block'] * 1.25, r), .03); cbox('soft', c + Y3 * (s[1] - .02), (s[0] / 2 - .16, .03, s[2] / 2 - .16), None, C_['timber3'] * .6, .01)
    for k in range(int(s[2] * 26)): p = c + V3(r.uniform(-.5, .5) * (s[0] - .4), s[1], r.uniform(-.5, .5) * (s[2] - .4)); a = r.uniform(0, 6.28); d = V3(np.cos(a), 0, np.sin(a)); l = r.uniform(.16, .30); e = np.cross(d, Y3) * .06; V = np.array([p - e, p + d * l * .4 + Y3 * l * .7 - e * 1.3, p + d * l + Y3 * l * .8, p + d * l * .4 + Y3 * l * .7 + e * 1.3, p + e]); n = unit(Y3 + d * -.5); bag.add('leaf', np.r_[V, V], np.tile(n, (10, 1)), shade(C_['leaf' if r.random() < .5 else 'leaf2'], r, .16), np.array([(0, 1, 2), (0, 2, 4), (2, 3, 4), (7, 6, 5), (9, 7, 5), (9, 8, 7)]), False)
def shelf(b, r, P, side):
    """a rack against a wall, filled. side: (axis, sign) its open front"""
    s = size(b); c = ctr(b); a, sg = side; o = 2 - a; dn = np.eye(3)[a] * sg; du = np.eye(3)[o]; L = s[o]; D = s[a]; n = max(2, int(round(L / 1.3)))
    for i in range(n + 1): p = c + du * (L * (i / n - .5) * .97); [beam('wood', p + dn * q * (D / 2 - .05), p + dn * q * (D / 2 - .05) + Y3 * s[1], .09, .09, shade(P['wood'], r), .02, .004, up=(1, 0, 0), r=r) for q in (-1, 1)]
    cbox('wood', c - dn * (D / 2 - .02) + Y3 * s[1] / 2, np.abs(dn) * .02 + np.abs(du) * L / 2 + Y3 * s[1] / 2, None, P['wood'] * .55, .005)
    for k, y in enumerate((.18, .92, 1.62, s[1] - .04)):
        cbox('wood', c + Y3 * y, np.abs(dn) * D / 2 + np.abs(du) * L / 2 + Y3 * .035, None, shade(P['wood'] * 1.3, r), .012, .004, 0, r)
        for i in range(n * 2 if k < 3 else 0):
            p = c + du * (L * ((i + .5) / (n * 2) - .5)) + Y3 * (y + .035); h = r.uniform(.4, .58); w = L / n / 2 * .82; q = r.random(); z = np.abs(du) * w + np.abs(dn) * (D - .12) + Y3 * h
            if q < .5: crate(p, z, r, 0, shade(P['wood'] * r.choice([.8, 1.1, 1.5]), r))
            elif q < .8: sack(p, z, r)
            else: barrel(p, min(w, D - .1) / 2, h, r)
def bench(b, r, P):
    """where the cart is mended"""
    s = size(b); c = ctr(b); cbox('wood', c + Y3 * (s[1] - .06), (s[0] / 2, .06, s[2] / 2), None, shade(P['wood'] * 1.5, r), .02, .006, 0, r); cbox('wood', c + Y3 * .5 * (s[1] - .12), (s[0] / 2 - .08, (s[1] - .12) / 2, s[2] / 2 - .06), None, P['wood'] * .7, .02); x = b[0] + .4
    for k in range(3): cbox('wood', (b[0] + s[0] * (k + .5) / 3, s[1] * .45, b[4] + .05 if c[2] > 0 else b[5] - .05), (s[0] / 6 - .06, s[1] * .32, .03), None, shade(P['wood'], r), .02)
    cbox('metal', (b[1] - .4, s[1] + .10, c[2]), (.16, .10, .10), None, C_['iron'] * 1.3, .02); beam('wood', (x, s[1] + .03, c[2] - .1), (x + .5, s[1] + .03, c[2] + .12), .05, .05, C_['timber2'], .015); cbox('metal', (x + .5, s[1] + .05, c[2] + .12), (.05, .05, .12), None, C_['iron'], .015)
def wheel(c, R_, n_, r, P):
    """leaning spare wheels of the cart"""
    B = np.stack([np.cross(Y3, n_), n_ * 1., Y3 * 1.], 1); B[:, 0] = np.cross(B[:, 1], B[:, 2]); a = np.linspace(0, 2 * np.pi, 21)[:-1]; ring = [c + (B[:, 0] * np.cos(q) + B[:, 2] * np.sin(q)) * R_ for q in a]; tube('wood', ring, .085, shade(P['wood'], r), 8, True, up=n_); tube('metal', [c + (p - c) * 1.075 for p in ring], .03, C_['iron'], 5, True, up=n_); [beam('wood', c, c + (B[:, 0] * np.cos(q) + B[:, 2] * np.sin(q)) * R_, .07, .07, shade(P['wood'] * 1.2, r), .02) for q in np.arange(8) * np.pi / 4]; lathe('metal', c, [(0, -.13), (.14, -.13), (.14, .13), (0, .13)], C_['iron'], B, 10)
# ---- both halves
BOX = [(s[0], s[1:]) for s in S.L['solids'] if s[0] in ('cover', 'prop')]
def half(h):
    bag.turn = h; P = PALS[h]; r = rng('half', h + 1); z_ = lambda b: b if not h else [-b[1], -b[0], b[2], b[3], -b[5], -b[4]]
    FR = lambda *q: Face(*q)
    # the houses on the canal: four of them, each front with its own gable
    for i, (x0, x1) in enumerate(((-57, -49.5), (-49.5, -42), (-38, -30), (-30, -22))):
        col = P['a' if i < 2 else 'b'] * (1., 1.16)[i % 2]; w = x1 - x0; g = w / 2 * 1.12; F = FR('z', -14.5, x0, x1, -1); d = [(F.at(-53), F.at(-55), 2.6)] if i == 0 else []; k = [(0, 2, 1), (3, 1, 0), (2, 0, 1), (1, 0, 3)][i]
        front(F, 0, 6, col, P, r, d, [(w * q, 3.25, 1.15, 2.05, k[j]) for j, q in enumerate((.2, .5, .8))] + ([(w * .24, 1.27, 1.1, 1.25, 4), (w * .62, 1.27, 1.1, 1.25, 4)] if i in (2, 3) else []), corner=(1, 1), band=2.84, gable=g, eye=.55)
        F = FR('z', -5, x0, x1, 1); d = [(F.at(-46), F.at(-44), 2.6)] if i == 1 else []
        front(F, 0, 6, col * .95, P, r, d, [(w * q, 3.0, 1.7, 1.75, 4) for q in (.27, .73)], gable=g, cornice=False, band=2.76)
        gable_roof(V3((x0 + x1) / 2, 0, -9.75), (0, 0, 1), 9.5 + .3, w, 6, g, r, P['tiles'], [1, 0, 2, 1][(i + h) % 4])
    for x, sd, c, ws in ((-57, -1, P['a'], (.2, .5, .8)), (-42, 1, P['a'] * 1.16, (.16, .84)), (-38, -1, P['b'], (.2, .5, .8)), (-22, 1, P['b'] * 1.16, (.2, .5, .8))):
        F = FR('x', x, -14.5, -5, sd); d = [tuple(sorted((F.at(-10.5), F.at(-8.5)))) + (2.6,)] if x == -42 else []
        front(F, 0, 6, c, P, r, d, [(9.5 * q, 3.25, 1.15, 2.05, int(r.integers(4))) for q in ws] + ([(9.5 * q, 1.27, 1.1, 1.25, 4) for q in ((.35, .65) if x == -57 else (.5,))] if x != -42 else []), band=2.84)
    # the low houses under the roof way, and the market hall's wall above it
    for x, sd, z0, z1 in ((-57, -1, 5, 14.5), (-22, 1, 5, 14.5)):
        F = FR('x', x, z0, z1, sd); d = [tuple(sorted((F.at(8.5), F.at(10.5)))) + (2.6,)] if x == -57 else []; front(F, 0, 3, P['way'], P, r, d, [(9.5 * q, .85, 1.2, 1.55, 4) for q in ((.17, .8) if x == -57 else (.2, .5, .8))], foot=.7, cornice=False); moulding(F, 0, 9.5, 2.9, r, P['block'] * 1.3, .18, .10)
    for x0, x1 in ((-57, -42), (-38, -22)):
        F = FR('z', 5, x0, x1, -1); w = x1 - x0; front(F, 0, 5, P['way'] * .95, P, r, [], [(w * q, 3.0, 1.7, 1.75, 4) for q in (.13, .38, .62, .87)], cornice=False, band=2.76)
    for x0, x1, xs in ((-57, -42, (-55.4, -49.2, -44.6)), (-38, -22, (-35.6, -27.4, -24.0))): F = FR('z', 5.5, x0, x1, 1); front(F, 3, 7, P['way'] * 1.1, P, r, [], [(F.at(x), 4.0, 1.25, 1.75, 4) for x in xs], foot=.6, band=None)
    F = FR('z', 5.5, -42, -38, 1); front(F, 5, 7, P['way'] * 1.1, P, r, foot=0, corner=(0, 0)); moulding(F, 0, 4, 5.09, r, P['block'] * 1.3, .18, .08)
    for i in range(7):                                        # seven small roofs over the market
        x = -57 + 5 * i; gable_roof(V3(x + 2.5, 0, 0), (0, 0, 1), 10, 5, 5.5, 2.8, r, P['tiles'], [0, 1, 0, 2, 0, 1, 0][(i + 3 * h) % 7]); F = FR('z', 5, x, x + 5, 1); F.panel('plaster', G.Polygon([(.9, 6.4), (4.1, 6.4), (2.5, 8.28)]), P['way'] * 1.2, .0, .05); F = FR('z', -5, x, x + 5, -1); F.panel('wood', G.Polygon([(0, 5.5), (5, 5.5), (2.5, 8.28)]), P['wood'], .0, .05)
        for z in (-4.95, 4.95): bm((x + 2.5, 4.99, z), (x + 2.5, 4.1, z), .22, .22, r, P['wood'] * 1.1, up=(1, 0, 0)) if i in (1, 5) else None
        beam('wood', (x + 2.5, 4.86, -5), (x + 2.5, 4.86, 5), .30, .30, shade(P['wood'] * 1.15, r), .04, .006, r=r)
    for x in (-57.0, -22.0):                                   # its two mouths: a beam on brackets
        beam('wood', (x, 4.84, -5), (x, 4.84, 5), .34, .36, shade(P['wood'] * 1.35, r), .05, .008, r=r); [bm((x, 4.7, z * 5), (x, 3.7, z * 4.99), .3, .16, r, P['wood'], up=(1, 0, 0)) for z in (-1, 1)]; [bm((x, 3.75, z * 4.97), (x, 4.68, z * 4.05), .2, .2, r, P['wood'] * 1.1, up=(1, 0, 0)) for z in (-1, 1)]
    # the hut over the stairs
    for a in ((('z', 14.5, -52.9, -46.3, 1), [(-48.6, -46.9)]), (('z', 12, -52.9, -46.3, -1), []), (('x', -52.9, 12, 14.5, -1), []), (('x', -46.3, 12, 14.5, 1), [])):
        F = FR(*a[0]); front(F, 3, 6, P['a'] * 1.1, P, r, [tuple(sorted((F.at(p), F.at(q)))) + (2.6,) for p, q in a[1]], [(F.at(-51), 4.1, .9, 1.25, 4)] if a[0][1] == 14.5 else [], foot=.4, cornice=False, gable=1.4 if a[0][0] == 'x' else 0)
    gable_roof(V3(-49.6, 0, 13.25), (1, 0, 0), 6.9, 2.5, 6, 1.4, r, P['tiles'])
    # the town wall
    for s in (-1, 1):
        F = FR('z', 25.5 * s, -66, 0, -s); bay = 5.5
        for i in range(12):
            x = -66 + bay * i; roofway = s == 1 and -58 < x + bay / 2 < -21; y0 = 5.9 if roofway else 2.9
            if -4.2 < x + bay * .5 or x < -65: pass
            if x > -65.5 and x < -4.5: pilaster(F, F.at(x), y0 if not (s == 1 and -58 < x < -21) else 5.9, 7.7, P, r)
            m = x + bay / 2
            if m > -4.3: continue
            (field(F, F.at(m), 3.5, 2.5, 3.5, P['field'], r) if i % 2 == 0 else banner(F, F.at(m), 6.9, 1.5, 3.1, P['cloth'], P['mark'], r)) if not roofway else (field(F, F.at(m), 6.0, 2.0, 1.45, P['field'], r) if i % 2 else None)
        moulding(F, 0, 66, 7.86, r, P['out'] * 1.5, .26, .24)
        F = FR('x', -66, min(13 * s, 25.5 * s), max(13 * s, 25.5 * s), 1); [pilaster(F, F.at(q * s), 2.9, 7.7, P, r) for q in (14.0, 19.2, 24.6)]; [field(F, F.at(q * s), 3.5, 2.5, 3.5, P['field'], r) for q in (16.6, 21.9)]; moulding(F, 0, 12.5, 7.86, r, P['out'] * 1.5, .26, .24)
        F = FR('z', 13 * s, -75, -68, -s); [pilaster(F, F.at(x), 2.9, 7.7, P, r) for x in (-74.4, -68.5)]; field(F, F.at(-71.5), 3.5, 2.8, 3.5, P['field'], r); moulding(F, 0, 7, 7.86, r, P['out'] * 1.5, .26, .24)
        F = FR('x', -75, -13, 13, 1); banner(F, F.at(10.5 * s), 7.0, 1.5, 3.2, P['cloth'], P['mark'], r); [pilaster(F, F.at(q * s), 2.9 if q > 8.2 else 4.6, 7.7, P, r) for q in (12.6, 8.5, 3.4)]
        F = FR('z', 13 * s, -82, -76, -s); field(F, F.at(-79), 3.5, 2.5, 3.5, P['field'], r); moulding(F, 0, 6, 7.86, r, P['out'] * 1.5, .26, .24)
        F = FR('x', -82, -13, 13, 1); field(F, F.at(11.2 * s), 3.5, 2.2, 3.4, P['field'], r); banner(F, F.at(4.2 * s), 6.9, 1.5, 3.1, P['cloth'], P['mark'], r); [pilaster(F, F.at(q * s), 2.9, 7.7, P, r) for q in (2.6, 9.6)]
        F = FR('x', -76, -13, 13, -1); [pilaster(F, F.at(q * s), 4.6 if q < 9 else 2.9, 7.7, P, r) for q in (3.4, 8.6)]
    F = FR('x', -75, -13, 13, 1); moulding(F, 0, 26, 7.86, r, P['out'] * 1.5, .26, .24); field(F, F.at(0), 3.4, 3.4, 4.0, P['field'], r); banner(F, F.at(0), 6.6, 1.7, 3.0, P['cloth'], P['mark'], r)
    F = FR('x', -82, -13, 13, 1); moulding(F, 0, 26, 7.86, r, P['out'] * 1.5, .26, .24); field(F, F.at(0), 3.4, 3.2, 4.0, P['field'], r)
    F = FR('x', -76, -13, 13, -1); moulding(F, 0, 26, 7.86, r, P['out'] * 1.5, .26, .24)
    # copings and ribs, straight from the layout
    for q in S.L['hulls']:
        p = np.array(q['points']); c = p.mean(0)
        if q['kind'] == 'coping' and (c[0] < 0) == (h == 0): p = p * ([-1, 1, -1] if h else 1); lo, hi = p.min(0), p.max(0); a = 0 if hi[0] - lo[0] > hi[2] - lo[2] else 2; b_ = 2 - a; a, b_ = (a, b_) if abs((hi[1] - lo[1]) - (hi[b_] - lo[b_]) * .56) < .02 else (b_, a); inh = abs(c[0]) < 15.2 and abs(c[2]) < 18.7; coping(a, lo[a], hi[a], lo[b_], hi[b_], lo[1], HALL * .85 if inh else P['out'] * 1.35, r)
    for s in (-1, 1):                                          # the hall: cornices, the roofs over its balconies, what is left of its ribs
        gable_roof(V3(-7.5, 0, 12.55 * s), (1, 0, 0), 15, 5.9, 7, 2.95 * 1.12, r, [C_['slate'], C_['slate3'], C_['slate2']], 2); F = FR('x', -15, min(9.6 * s, 15.5 * s), max(9.6 * s, 15.5 * s), -1); front(F, 6.98, 7, HALL * .8, P, r, foot=0, corner=(0, 0), cornice=False, gable=2.95 * 1.12, eye=.6); moulding(F, 0, 5.9, 6.95, r, HALL * 1.15, .24, .20)
        F = FR('z', 15.5 * s, -15, 0, s); moulding(F, 0, 15, 6.9, r, HALL * 1.15, .26, .22); [pilaster(F, F.at(x), 3.0, 6.75, dict(out=HALL * .72), r, .6) for x in (-14.4, -8.9)]
        F = FR('z', 9.6 * s, -15, 0, -s); beam('wood', F.p(0, 5.74, .02), F.p(15, 5.74, .02), .22, .30, shade(P['wood'] * 1.2, r), .04, .006, r=r); moulding(F, 0, 15, 6.88, r, HALL * 1.1, .2, .14); moulding(F, 0, 15, 2.86, r, HALL * 1.1, .2, .07)
        for k in range(6):
            for j, off in ((0, 0), (1, 0)): t = np.radians(7 * (k + .5)); d = V3(0, np.sin(t), np.cos(t) * s); L_ = 9.975 * np.radians(7) / 2; cbox('stone', V3(-6, 7, 0) + d * 9.975 + V3(-.2 + .4 * j, 0, 0), (.195, .375, L_ - .012), np.stack([V3(1, 0, 0), d, np.cross(V3(1, 0, 0), d)], 1), shade(HALL * 1.05, r, .08), .04, .008, 0, r)
    # on the ground
    mine = [(k, z_(b)) for k, b in BOX if (b[0] + b[1] < 0) == (h == 0)]
    for k, b in mine:
        x, z = (b[0] + b[1]) / 2, (b[4] + b[5]) / 2; a = abs(z); n = lambda *q: abs(x - q[0]) < .5 and abs(a - q[1]) < .5
        if k == 'prop':
            if x < -80: shelf(b, r, P, (0, 1))
            elif n(-65.1, 24.55): crates([b[0], b[1], 0, 2.3, b[4], b[5]], r, P, 1.1)
            elif n(-62.4, 25.1): bench(b, r, P)
            else: s = np.sign(z); shelf(b, r, P, (2, -s))
        elif n(-66.5, 5.4) or n(-65.15, 3.55): crates(b, r, P)
        elif n(-69.2, 10.6): timbers(b, r, P)
        elif n(-65.6, 15.6): blocks(b, r, P['block'] * 1.35)
        elif n(-31, 24.2): barge(b, r, P)
        elif n(-46, 15.85): quay(b, r, P)
        elif n(-36.5, 24.45): tank(b, r, P)
        elif b[2] > 2.9: planter(b, r, P)
        elif x < -24: counter(b, r, P, np.sign(z))
        elif n(-21.35, 8.4): (crates if z < 0 else blocks)(b, r, P if z < 0 else P['block'] * 1.3)
        else: blocks(b, r, HALL * 1.08 if x > -6 else HALL2 * 1.1, .5)
    # cloth: over the counters, the bench and the landing; washing between the hall's wall and the hut
    for x, s, w in ((-25.5, 1, 3.6), (-30, -1, 3.8), (-52.6, -1, 4.0), (-54.6, 1, 3.6)): F = FR('z', 5 * s, -57, -22, -s); awning(F, F.at(x) - w / 2, F.at(x) + w / 2, 4.6, 1.3, 1.65, P['cloth'], P['stripe'], r)
    for s in (-1, 1): F = FR('z', 25.5 * s, -66, 0, -s); m = F.at(-61.8); awning(F, m - 3.2, m + 3.2, 5.2, 1.7, 2.2, P['cloth'] * .9, P['stripe'] * .9, r)
    F = FR('z', -14.5, -57, -22, -1); awning(F, F.at(-46) - 2.4, F.at(-46) + 2.4, 4.7, 1.35, 1.5, P['stripe'], P['cloth'], r) if h == 0 else awning(F, F.at(-34) - 2.4, F.at(-34) + 2.4, 4.7, 1.35, 1.5, P['cloth'], P['stripe'], r)
    for x in (-51.7, -48.2):
        a, b = V3(x, 6.75, 5.52), V3(x + .5, 6.35, 11.98); rope(a, b, .22, .014); t = .14
        while t < .8: w = r.uniform(.6, 1.0); q = lambda u: a + (b - a) * u - Y3 * (.88 * u * (1 - u)); t2 = t + w / 6.5; d = r.uniform(.5, .75); cloth([[q(t + (t2 - t) * i / 3) - Y3 * (d * j / 3) + V3(.04 * np.sin(i * 2 + j), 0, 0) * j for j in range(4)] for i in range(4)], shade([P['cloth'], P['stripe'], P['field']][r.integers(3)], r, .08), r); t = t2 + r.uniform(.03, .08)
    # lamps: at doors, gates, the feet of ramps and the mouths of ways
    WL = lambda f, v, y: wall_lamp(FR(*f), FR(*f).at(v), y, r)
    WL(('z', -14.5, -57, -42, -1), -55.7, 3.0 + .5); WL(('z', -5, -57, -42, 1), -47.2, 3.2); WL(('x', -42, -14.5, -5, 1), -7.6, 3.1); WL(('x', -57, 5, 14.5, -1), 7.6, 2.75 + .35)
    for s in (-1, 1): WL(('x', -75, -13, 13, 1), 9.3 * s, 3.6); WL(('x', -82, -13, 13, 1), 2.6 * s, 2.9 + .4); WL(('x', -15, -16, 16, -1), 8.0 * s, 4.0); WL(('z', 25.5 * s, -66, 0, -s), -17.2, 3.4 + .2); hung_lamp(V3(-13.9 + .35, 4.75, 12.4 * s), 5.6, r)
    WL(('x', -57, -14.5, -5, -1), -6.0, 3.4); WL(('x', -22, -14.5, -5, 1), -6.0, 3.4); WL(('x', -38, -14.5, -5, -1), -6.2, 3.2); WL(('z', 25.5, -66, 0, -1), -58.8, 3.6); WL(('z', 25.5, -66, 0, -1), -20.4, 3.6); WL(('z', 14.5, -52.9, -46.3, 1), -49.6, 5.45); WL(('z', 5.5, -57, -22, 1), -31.0, 6.0)
    for x in (-54.5, -44.5, -39.5, -29.5, -24.5)[::2]: hung_lamp(V3(x, 4.1, 0), 4.8, r)
    WL(('z', -25.5, -66, 0, 1), -38.5, 3.8)
    at_lamp(); bag.turn = 0
# ---- the two landmarks on the back lanes: the old bell tower north, a white mill south
HIGH = 16.0                                                   # of both landmarks: where the belfry begins, 5.5 m under the foot of their pointed roofs
def tower():
    r = rng('tower'); c = V3(0, 0, -22.15); st = [lin('7d8a90'), lin('6c7a82'), lin('8a8f8c'), lin('77848a')]
    house(r, lin('6f7c84'), PALS[0], 0); skirt(c, r, [C_['slate'], C_['slate2'], C_['slate3']])
    for i in range(8):
        F = Side(c, 2.9, i); w = F.w; h_ = arch2(1.15, 2.3, 10, w / 2, HIGH + 2.5); slit = arch2(.5, 1.7, 8, w / 2, 9.6).union(arch2(.5, 1.7, 8, w / 2, 14.2)) if i % 2 == 0 else G.Polygon(); holes = h_.union(slit)
        F.panel('plain', G.box(0, 7.5, w, HIGH + 5.5).difference(holes), C_['seam'], -.03, .05); stones(F, 0, w, 7.5, HIGH + 5.5, holes, r, st, .55, (.7, 1.2)); arch_window(F, w / 2, HIGH + 2.5, 1.15, 2.3, r, PALE, C_['timber'], 2 if 0 else 0, .06, 1.1)
        for y in (9.6, 14.2) if i % 2 == 0 else (): arch_window(F, w / 2, y, .5, 1.7, r, PALE, C_['timber'], 5, .05, .5)
        moulding(F, -.06, w + .06, HIGH + 1.95, r, lin('a8a690'), .26, .16); moulding(F, -.08, w + .08, HIGH + 5.35, r, lin('a8a690'), .32, .26)
    cap(c, 2.98, HIGH + 5.5, HIGH + 9.1, r, [lin('55706c'), lin('4a625f'), lin('648078')]); tube('metal', [c * [1, 0, 1] + Y3 * (HIGH + 8.9), c * [1, 0, 1] + Y3 * (HIGH + 10.7)], .05, C_['iron'], 6); ball('metal', c * [1, 0, 1] + Y3 * (HIGH + 9.6), .2, C_['bronze'], 3, 0.); cbox('metal', c * [1, 0, 1] + V3(.35, HIGH + 10.3, 0), (.45, .14, .02), None, C_['bronze'], .01)
def house(r, col, P, mill):
    for F, w in ((Face('z', -18.8, -4, 4, 1), 8), (Face('x', -4, -25.5, -18.8, -1), 6.7), (Face('x', 4, -25.5, -18.8, 1), 6.7)):
        front(F, 0, 6, col, P, r, [], [(w * q, 3.3, 1.15, 2.0, k) for q, k in ((.24, 0), (.76, 1 + mill))] + [(w * .5, 1.27, 1.2, 1.28, 4)], band=2.86)
def skirt(c, r, cols):
    for i in range(4):
        m = np.pi / 2 * i; N = V3(np.cos(m), 0, np.sin(m)); lo, hi, w0, w1 = (4.0, 1.0, .7, 6.7) if i % 2 == 0 else (3.35, .35, 2.0, 8.0); O = c * [1, 0, 1] + N * hi + Y3 * (6 + 3.36); d = c * [1, 0, 1] + N * lo + Y3 * 6 - O; U = np.cross(-N, Y3); slope(O, U, unit(d), unit(np.cross(U, d) * np.sign(np.cross(U, d)[1])), np.linalg.norm(d), w0, w1, r, cols, rows=.6)
        for q in (-1,): tube('roof', [O + U * w0 / 2 * q + Y3 * .05, O + d + U * w1 / 2 * q + Y3 * .08], .13, cols[0] * .9, 7)
def mill():
    bag.turn = 1; r = rng('mill'); c = V3(0, 0, -22.15); w_ = lin('bdb8a6'); house(r, w_, PALS[1], 1); skirt(c, r, [C_['tile'], C_['tile2'], C_['tile3']]); a = c * [1, 0, 1]; R_ = 2.76
    ys = np.linspace(7, HIGH + 5.1, 18)
    lathe('plaster', a, [(R_, y) for y in ys], w_, None, 32); lathe('stone', a, [(R_ + a_, HIGH + b_) for a_, b_ in ((0, 4.9), (.2, 5.0), (.22, 5.35), (.1, 5.5), (-.1, 5.5))], lin('a8a690'), None, 24); lathe('stone', a, [(R_, 13.4), (R_ + .1, 13.45), (R_ + .1, 13.7), (R_, 13.75)], lin('a8a690'), None, 24)
    cap(c, 2.98, HIGH + 5.5, HIGH + 9.1, r, [C_['tile'], C_['tile2'], C_['tile3']])
    for m in (0, .9, np.pi - .9, np.pi, 1.5 * np.pi):
        N = V3(np.cos(m), 0, np.sin(m)); F = Side(c, 2.9, 0); F.N, F.A = N, np.cross(-N, Y3); F.w = 1.; F.O = a + N * (R_ + .02) - F.A * .5; arch_window(F, .5, 8.9 if m in (0, np.pi) else 15.2, .75, 1.35, r, PALE, C_['shut'] if 'shut' in C_ else C_['timber'], 0, .06, .3)
    beam('wood', a + V3(0, HIGH + 3.6, 2.2), a + V3(0, HIGH + 3.6, 3.45), .42, .42, C_['timber3'], .06); bag.turn = 0
def sails():
    """turning slowly round their own axle (map/city/look.gd): its middle is the origin, it faces +z"""
    r = rng('sails'); lathe('metal', V3(0, 0, 0), [(0, -.3), (.34, -.3), (.34, .22), (.2, .34), (0, .36)], C_['iron'], np.stack([V3(1, 0, 0), V3(0, 0, 1), V3(0, -1, 0)], 1), 12)
    for k in range(4):
        a = np.pi / 2 * k; d = V3(np.sin(a), np.cos(a), 0); e = V3(np.cos(a), -np.sin(a), 0); n = V3(0, 0, 1); bm(d * -.2, d * 6.4, .20, .18, r, C_['timber2'], up=(0, 0, 1)); g = 1.35
        for q in np.linspace(1.3, 6.2, 9): bm(d * q - e * .08 + n * .08, d * q + e * g + n * .16, .06, .06, r, C_['timber'], up=(0, 0, 1))
        for w in (g * .5, g): bm(d * 1.25 + e * w + n * .13, d * 6.25 + e * w + n * .13, .06, .06, r, C_['timber'], up=(0, 0, 1))
        t0, t1 = (1.3, 6.2) if k != 2 else (3.6, 6.2)                                  # one is torn
        cloth([[d * (t0 + (t1 - t0) * i / 6 - (.25 * np.sin(j * 1.7) if k == 2 and i == 0 else 0)) + e * (.08 + (g - .1) * j / 4) + n * (.21 + .07 * np.sin(np.pi * j / 4)) for j in range(5)] for i in range(7)], lin('b5ae9b') if k != 1 else lin('8f8468'), r)
if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else S.HERE + '/../../map/city/look.glb'
    sails(); finish.finish_far(os.path.dirname(out) + '/sails.glb'); bag.b.clear(); bag.shade.clear()
    for x0, x1 in ((-57, -42), (-38, -22)): FRONTS.extend([('z', -14.5, x0, x1, 0, 6, -1), ('z', -5, x0, x1, 0, 6, 1), ('z', 5, x0, x1, 0, 5, -1)])
    FRONTS.extend([('x', -57, -14.5, -5, 0, 6, -1), ('x', -42, -14.5, -5, 0, 6, 1), ('x', -38, -14.5, -5, 0, 6, -1), ('x', -22, -14.5, -5, 0, 6, 1), ('x', -57, 5, 14.5, 0, 3, -1), ('x', -22, 5, 14.5, 0, 3, 1), ('z', 5.5, -57, -42, 3, 7, 1), ('z', 5.5, -38, -22, 3, 7, 1), ('z', 5.5, -42, -38, 5, 7, 1),
        ('z', 14.5, -52.9, -46.3, 3, 6, 1), ('z', 12, -52.9, -46.3, 3, 6, -1), ('x', -52.9, 12, 14.5, 3, 6, -1), ('x', -46.3, 12, 14.5, 3, 6, 1), ('z', -18.8, -4, 4, 0, 6, 1), ('x', -4, -25.5, -18.8, 0, 6, -1), ('x', 4, -25.5, -18.8, 0, 6, 1)])
    S.lay_all(); say('stones'); half(0); half(1); say('halves'); tower(); mill(); say('landmarks')
    json.dump([[round(v, 2) for v in p] for p in lamps_], open(os.path.dirname(out) + '/lamps.json', 'w')); say('lamps', len(lamps_))
    finish.finish(None, out, 1.6, cast=np.concatenate(bag.shade).reshape(-1, 3, 3) if bag.shade else None); say('done')
