"""Real stones over the game's own layout (build/layout.json): nothing here decides where a wall is. Every visible face of every box that
no house front covers (skip) gets its courses; tint says the colour of each. World axes are Godot's: x along the map, y up, z across."""
import numpy as np, json, os, math, time
HERE = os.path.dirname(os.path.abspath(__file__)); L = json.load(open(HERE + '/../../build/layout.json')); T0 = time.time()
R4 = lambda v: round(v, 3)
SOL = [(s[0], tuple(R4(v) for v in s[1:])) for s in L['solids']]
SOL = [(k, b) for k, b in SOL if k not in ('cover', 'prop')]     # these are drawn whole, in city.py, with floor and wall behind them
VIS = [b for k, b in SOL]
INNER = (-82.6, 82.6, -1, 60, -25.6, 25.6)                    # nobody sees the backs of the outer walls
def put(kind, x, V, N, C, F): SINK(kind, V, N, C, F)
SINK = TINT = None
skip = lambda kind, ax, s, c, p: False
def rng(*k): return np.random.default_rng(abs(hash(tuple(int(round(v * 100)) if not isinstance(v, str) else sum(map(ord, v)) for v in k))) % (2**32))
OUT = .018; DEEP = .055                                       # stones stand 1.8 cm proud of the wall you touch, joints sink behind it

def stone(kind, O, U, W, N, u0, u1, v0, v1, r, edges=(0, 0, 0, 0), bevel=.026, joint=.011, lift=OUT, tone=1.0, crack=.12, chip=.13, vary=.10, up=None):
    """one stone in the plane O + u U + v W, face toward N. edges: how each side ends (left right bottom top): 0 a joint, 1 the end of the wall"""
    w, h = u1 - u0, v1 - v0
    if w < .02 or h < .02: return
    j = [0 if e else joint * r.uniform(.55, 1.5) for e in edges]; a0, a1, b0, b1 = u0 + j[0], u1 - j[1], v0 + j[2], v1 - j[3]
    if a1 - a0 < .03 or b1 - b0 < .03: return
    bv = min(bevel, (a1 - a0) * .22, (b1 - b0) * .22); wob = min(.012, bv * .4)
    # corners, some of them broken off
    P = []; chipped = r.random(4) < chip
    for i, (cu, cv, du, dv) in enumerate(((a0, b0, 1, 1), (a1, b0, -1, 1), (a1, b1, -1, -1), (a0, b1, 1, -1))):
        big = min(w, h, .8) * (r.uniform(.12, .24) if abs(N[1]) > .5 else r.uniform(.14, .32)) if chipped[i] and not any(edges) else bv * r.uniform(.5, 1.1)
        s, t = big * r.uniform(.6, 1.25), big * r.uniform(.6, 1.25); pa, pb = (cu, cv + dv * t), (cu + du * s, cv)
        pts = [pa, pb] if du * dv > 0 else [pb, pa]
        if chipped[i] and big > .1: m = ((pa[0] + pb[0]) / 2 + du * r.uniform(-.2, .3) * big, (pa[1] + pb[1]) / 2 + dv * r.uniform(-.2, .3) * big); pts.insert(1, m)
        P.append(pts)
    ring = []
    for i in range(4):          # a wobble in the middle of the long sides
        ring += P[i]; q0, q1 = P[i][-1], P[(i + 1) % 4][0]; d = math.dist(q0, q1); n = 1 if d > .7 else 0
        for k in range(n): f = r.uniform(.35, .65); ring.append((q0[0] + (q1[0] - q0[0]) * f + (0 if i % 2 == 0 else r.normal() * wob), q0[1] + (q1[1] - q0[1]) * f + (r.normal() * wob if i % 2 == 0 else 0)))
    R = np.array(ring); c = R.mean(0); n = len(R)
    lo, hi = np.array((a0, b0)), np.array((a1, b1)); d = R - c
    inner = c + d * np.maximum(1 - bv / np.maximum(np.abs(d).max(1, keepdims=True), 1e-4), .3); inner = np.clip(inner, lo + bv * .8, hi - bv * .8)
    top = lift - (0 if any(edges) else r.uniform(0, .014)); at = lambda q, dep: O + q[:, :1] * U + q[:, 1:] * W + N * dep
    V0 = at(inner, top); V1 = at(R, -DEEP * .55)
    tint = tone * (1 + r.normal() * vary); tint = min(max(tint, .72), 1.3); hue = np.array((1 + r.normal() * .02, 1, 1 + r.normal() * .025))
    out2 = d / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6); nb = (out2[:, :1] * U + out2[:, 1:] * W) * .13 + N; nb /= np.linalg.norm(nb, axis=1, keepdims=True)
    upw = (out2[:, :1] * U + out2[:, 1:] * W)[:, 1] if up is None else out2 @ np.array(up)          # edges that face up catch a thin pale line, those that face down go dark
    edge = np.where(upw > .5, 1.42, np.where(upw < -.5, .84, 1.08)) if abs(N[1]) < .5 else np.full(n, 1.22)
    tilt = N + U * r.normal() * .035 + W * r.normal() * .035; tilt /= np.linalg.norm(tilt)
    V = np.concatenate([V0, V0, V1]); Nn = np.concatenate([np.tile(tilt, (n, 1)), nb, nb])
    col = np.concatenate([np.full(n, 1.), edge, np.where(np.array(edges).any(), .62, .40) * np.ones(n)])[:, None] * tint * hue
    i = np.arange(n); k = (i + 1) % n; F = [np.stack([np.zeros(n - 2, int), i[1:-1], i[2:]], 1)]
    for a, b in ((1, 2),): F += [np.stack([a * n + i, b * n + i, b * n + k], 1), np.stack([a * n + i, b * n + k, a * n + k], 1)]
    F = np.concatenate(F)
    if np.dot(np.cross(U, W), N) < 0: F = F[:, ::-1]
    x = (O + U * c[0] + W * c[1])[0]; put(kind, x, V, Nn, col, F)
    if r.random() < crack and w > .5 and h > .4: cracks(kind, x, O, U, W, N, r, (a0, a1, b0, b1), top + .0025, tint * .45, .018)

def cracks(kind, x, O, U, W, N, r, box, dep, shade, w, n=1):
    """long crooked cracks with side branches"""
    for _ in range(n):
        p = crackline(r, *box); line(kind, x, O, U, W, N, p, dep, shade, w)
        for _ in range(int(r.integers(0, 3))):
            i = int(r.integers(1, len(p) - 1)); q = [p[i]]; a = r.uniform(0, 6.28)
            for _ in range(3): a += r.normal() * .5; l = r.uniform(.07, .16); q.append((min(max(q[-1][0] + math.cos(a) * l, box[0] + .02), box[1] - .02), min(max(q[-1][1] + math.sin(a) * l, box[2] + .02), box[3] - .02)))
            line(kind, x, O, U, W, N, q, dep, shade, w * .6)
def crackline(r, a0, a1, b0, b1):
    """from one edge a crooked way in, or right across"""
    w, h = a1 - a0, b1 - b0; side = r.random() < .5; x = a0 + w * r.uniform(.2, .8); y = b1 if side else b0; dy = -1 if side else 1; n = int(r.integers(4, 7)); step = h * r.uniform(.55, 1.05) / n; pts = [(x, y)]
    for i in range(n): x += r.normal() * step * .9; x = min(max(x, a0 + .05), a1 - .05); y += dy * step * r.uniform(.6, 1.3); y = min(max(y, b0 + .02), b1 - .02); pts.append((x, y))
    return pts
def line(kind, x, O, U, W, N, pts, dep, shade, w=.020):
    P = np.array(pts, float); n = len(P); t = np.gradient(P, axis=0); t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-6); s = np.stack([-t[:, 1], t[:, 0]], 1); ww = (w * (1 - np.linspace(0, .85, n)))[:, None]
    q = np.concatenate([P - s * ww / 2, P + s * ww / 2]); V = O + q[:, :1] * U + q[:, 1:] * W + N * dep; i = np.arange(n - 1)
    F = np.concatenate([np.stack([i, i + 1, n + i + 1], 1), np.stack([i, n + i + 1, n + i], 1)]); e1, e2 = V[F[0][1]] - V[F[0][0]], V[F[0][2]] - V[F[0][0]]
    if np.dot(np.cross(e1, e2), N) < 0: F = F[:, ::-1]
    put(kind, x, V, np.tile(N, (2 * n, 1)), np.full((2 * n, 3), shade), F)
def back(kind, O, U, W, N, u0, u1, v0, v1, dep=-DEEP * .5, shade=.36):
    V = np.array([O + u * U + v * W + N * dep for u, v in ((u0, v0), (u1, v0), (u1, v1), (u0, v1))]); F = np.array([[0, 1, 2], [0, 2, 3]])
    if np.dot(np.cross(U, W), N) < 0: F = F[:, ::-1]
    put(kind, V[:, 0].mean(), V, np.tile(N, (4, 1)), np.full((4, 3), shade), F)

# ---- how each kind is laid: course height, stone length, and so on
STYLE = dict(screen=dict(course=.72, long=(1.0, 1.9)), wall=dict(course=.74, long=(1.15, 2.1)), block=dict(course=.72, long=(1.1, 1.95)), inner=dict(course=.65, long=(.9, 1.6)), pillar=dict(course=.70, long=(.95, 1.5), crack=.2),
             parapet=dict(course=.55, long=(.9, 1.5), bevel=.045), raised=dict(course=.70, long=(1.1, 1.9)), cover=dict(solid=True), roof=dict(course=.42, long=(2.2, 3.8), joint=.007, bevel=.014, crack=.10, chip=.03, vary=.16), floor=dict(course=1.0, long=(1.3, 2.4)))
FLOORS = dict(course=.98, long=(1.25, 2.3), joint=.012, bevel=.024, crack=.13, chip=.16, vary=.085)
def rows(breaks, lo, hi, course):
    """course lines: evenly spread between the heights where something starts or ends"""
    out = [lo]
    for b in [b for b in breaks if lo < b < hi] + [hi]:
        n = max(1, round((b - out[-1]) / course)); a = out[-1]; out += [a + (b - a) * (i + 1) / n for i in range(n)]
    return out
LEVELS = [0., 1.3, 2.6, 3.0, 3.6, 4.0, 5.2, 5.6, 6.2, 7.0, 8.0]

def lay(kind, O, U, W, N, us, vs, on, style, seed, wall):
    """fill the open cells of a plane with courses of stones. us, vs: grid lines; on[i, j]: open"""
    course = style['course']; kw = {k: v for k, v in style.items() if k in ('bevel', 'joint', 'crack', 'chip', 'vary')}
    for i in range(len(us) - 1):
        for j in range(len(vs) - 1):
            if not on[i, j]: continue
            q = [us[i], us[i + 1], vs[j], vs[j + 1]]; mu, mv = (q[0] + q[1]) / 2, (q[2] + q[3]) / 2
            for e, (u, v) in enumerate(((q[0] - .03, mv), (q[1] + .03, mv), (mu, q[2] - .03), (mu, q[3] + .03))):
                if inside(O + u * U + v * W + N * .03): q[e] += (-.07, .07)[e % 2]
            back(kind, O, U, W, N, *q)
    V = rows([v for v in (LEVELS if wall else vs)], vs[0], vs[-1], course); V = sorted(set(V) | set(vs))
    keep = [V[0]]                                            # drop slivers unless the opening really changes there
    for v in V[1:]:
        hard = v in vs and any(on[i, vs.index(v) - 1] != (on[i, vs.index(v)] if vs.index(v) < len(vs) - 1 else False) for i in range(len(us) - 1))
        if v - keep[-1] < course * .45 and not hard: continue
        if v - keep[-1] < course * .45 and len(keep) > 1 and keep[-1] not in vs: keep.pop()
        keep.append(v)
    V = keep
    for q in range(len(V) - 1):
        v0, v1 = V[q], V[q + 1]; mid = (v0 + v1) / 2; j = max(k for k in range(len(vs) - 1) if vs[k] <= mid); i = 0
        while i < len(us) - 1:
            if not on[i, j]: i += 1; continue
            k = i
            while k + 1 < len(us) - 1 and on[k + 1, j]: k += 1
            u0, u1 = us[i], us[k + 1]; r = rng(seed, v0, u0, *N); cuts = [u0]; a, b = style['long']; x = u0 + (r.uniform(.35, .65) if q % 2 else r.uniform(.85, 1.1)) * (a + b) / 2
            while x < u1 - a * .55: cuts.append(x); x += r.uniform(a, b)
            cuts.append(u1)
            for s in range(len(cuts) - 1):
                e = (s == 0 and open_end(O, U, W, N, u0, mid, -1), s == len(cuts) - 2 and open_end(O, U, W, N, u1, mid, 1), wall and not_solid(O, U, W, N, (cuts[s] + cuts[s + 1]) / 2, v0 - .05), wall and not_solid(O, U, W, N, (cuts[s] + cuts[s + 1]) / 2, v1 + .05))
                stone(kind, O, U, W, N, cuts[s], cuts[s + 1], v0, v1, r, edges=tuple(int(x) for x in e), **kw)
            i = k + 1
def inside(p): return any(b[0] < p[0] < b[1] and b[2] < p[1] < b[3] and b[4] < p[2] < b[5] for b in VIS)
def not_solid(O, U, W, N, u, v): return not inside(O + u * U + v * W - N * .05) and not inside(O + u * U + v * W + N * .05)
def open_end(O, U, W, N, u, v, s): return not_solid(O, U, W, N, u + s * .05, v)

AX = np.eye(3)
def faces():
    """every visible face of every box, box by box joined into planes"""
    planes = {}
    for kind, b in SOL:
        for ax in range(3):
            for s in (0, 1):
                c = b[2 * ax + s]; o = [a for a in range(3) if a != ax]
                if ax == 1: o = [0, 2]
                elif ax == 0: o = [2, 1]
                else: o = [0, 1]
                key = 'raised' if False else kind
                if INNER[2 * ax] < c < INNER[2 * ax + 1]: planes.setdefault((key, ax, s, c), []).append((b[2 * o[0]], b[2 * o[0] + 1], b[2 * o[1]], b[2 * o[1] + 1]))
    return planes
WATER = [w for w in L['water']]
P0 = next(h for h in L['hulls'] if h['kind'] == 'point')
PT = np.array(P0['points']); PR = (PT[:, 0].min(), PT[:, 0].max(), PT[:, 2].min(), PT[:, 2].max())
ONLY = os.environ.get('ONLY')
def wedge_covers(p):                                          # inside a ramp?
    for r in L['ramps']:
        b = r['box']
        if b[0] < p[0] < b[1] and b[4] < p[2] < b[5]:
            t = (p[0] - b[0]) / (b[1] - b[0]) if abs(r['rise'][0]) > .5 else (p[2] - b[4]) / (b[5] - b[4]); t = t if r['rise'][0] + r['rise'][2] > 0 else 1 - t
            if p[1] < b[2] + (b[3] - b[2]) * t: return True
    return False
def lay_all():
    for (kind, ax, s, c), rects in faces().items():
        if kind == 'floor' and not (ax == 1 and s == 1): continue
        N = AX[ax] * (1 if s else -1); O = AX[ax] * c; U, W = (AX[2], AX[1]) if ax == 0 else ((AX[0], AX[2]) if ax == 1 else (AX[0], AX[1])); ua = 2 if ax == 0 else 0; va = 2 if ax == 1 else 1
        extra = []
        for _, b in SOL:
            if b[2 * ax] - .001 <= c + (.02 if s else -.02) <= b[2 * ax + 1] + .001: extra.append(b)
        us = {v for r in rects for v in r[:2]} | {v for b in extra for v in (b[2 * ua], b[2 * ua + 1])}; vs = {v for r in rects for v in r[2:]} | {v for b in extra for v in (b[2 * va], b[2 * va + 1])}
        lo = [min(r[0] for r in rects), min(r[2] for r in rects)]; hi = [max(r[1] for r in rects), max(r[3] for r in rects)]
        if kind == 'floor':
            for w in WATER: us |= {R4(w[0]), R4(w[1])}; vs |= {R4(w[4]), R4(w[5])}
            us |= {R4(PR[0]), R4(PR[1])}; vs |= {R4(PR[2]), R4(PR[3])}
            for q in L['ramps']: us |= {R4(q['box'][0]), R4(q['box'][1])}; vs |= {R4(q['box'][4]), R4(q['box'][5])}
        us = sorted(v for v in us if lo[0] <= v <= hi[0]); vs = sorted(v for v in vs if lo[1] <= v <= hi[1]); on = np.zeros((len(us) - 1, len(vs) - 1), bool)
        for i in range(len(us) - 1):
            for j in range(len(vs) - 1):
                u, v = (us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2
                if not any(r[0] < u < r[1] and r[2] < v < r[3] for r in rects): continue
                p = O + U * u + W * v + N * .02
                if any(b[0] < p[0] < b[1] and b[2] < p[1] < b[3] and b[4] < p[2] < b[5] for b in extra): continue
                if not (INNER[0] < p[0] < INNER[1] and INNER[4] < p[2] < INNER[5]): continue
                if kind == 'floor' and (any(w[0] < p[0] < w[1] and w[4] < p[2] < w[5] for w in WATER) or (PR[0] < p[0] < PR[1] and PR[2] < p[2] < PR[3]) or any(q['box'][0] < p[0] < q['box'][1] and q['box'][4] < p[2] < q['box'][5] for q in L['ramps'])): continue
                on[i, j] = not skip(kind, ax, s, c, p)
        # one connected piece of wall at a time, so that courses do not run through from a wall elsewhere in the same plane
        seen = np.zeros_like(on); n = 0
        for i0, j0 in np.argwhere(on):
            if seen[i0, j0]: continue
            stack = [(i0, j0)]; seen[i0, j0] = True; mask = np.zeros_like(on)
            while stack:
                i, j = stack.pop(); mask[i, j] = True
                for a, b in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
                    if 0 <= a < on.shape[0] and 0 <= b < on.shape[1] and on[a, b] and not seen[a, b]: seen[a, b] = True; stack.append((a, b))
            ii, jj = np.argwhere(mask).min(0), np.argwhere(mask).max(0); su, sv, so = us[ii[0]:jj[0] + 2], vs[ii[1]:jj[1] + 2], mask[ii[0]:jj[0] + 1, ii[1]:jj[1] + 1]
            k2 = {'floor': 'floor', 'raised': 'raised'}.get(kind, kind); wall = ax != 1; st = STYLE[kind]
            if ax == 1 and kind != 'roof' and kind != 'cover' and s: st = FLOORS
            if ax == 1 and kind == 'raised' and not s: st = FLOORS
            if kind == 'raised' and wall: k2 = 'block'
            n += 1; seed = kind
            if ax == 1 and s and c > 5.4 and kind != 'roof':
                for i in range(len(su) - 1):
                    for j in range(len(sv) - 1):
                        if so[i, j]: back(k2, O, U, W, N, su[i], su[i + 1], sv[j], sv[j + 1], 0, .95)
                continue
            if st.get('solid'): continue
            flip = (ax == 1) and (sv[-1] - sv[0] > su[-1] - su[0]) and kind != 'floor'          # floor slabs run along the longer side
            if flip: lay(k2, O, W, U, N, sv, su, so.T, st, seed, wall)
            else: lay(k2, O, U, W, N, su, sv, so, st, seed, wall)
    if True:
        x0, x1, z0, z1 = -84, 84, -27, 27; back('floor', np.array((0, -.07, 0.)), AX[0], AX[2], AX[1], x0, x1, z0, z1, 0, .30)          # nothing shows through a seam
    print('flat faces', round(time.time() - T0, 1))

    # ---- slopes: the point's edge, ramps, stairs
    def slab(kind, a, b, c, d, style, seed, tone=1.0):
        """a sloped or flat four-sided piece, a-b along the bottom, d-c along the top"""
        a, b, c, d = (np.array(p, float) for p in (a, b, c, d)); U = b - a; lu = np.linalg.norm(U); U /= lu; W = d - a; W -= U * (W @ U); lv = np.linalg.norm(W); W /= lv; N = np.cross(U, W); N = N if N[1] > 0 else -N; r0 = rng(seed, *a)
        s0, s1 = (d - a) @ U, lu - (c - b) @ -U * 1; s1 = (c - a) @ U; V = rows([], 0, lv, style['course']); kw = {k: v for k, v in style.items() if k in ('bevel', 'joint', 'crack', 'chip', 'vary')}
        for q in range(len(V) - 1):
            t = (V[q] + V[q + 1]) / 2 / lv; u0, u1 = s0 * t, lu + (s1 - lu) * t; back(kind, a, U, W, N, u0, u1, V[q], V[q + 1]); x = u0 + r0.uniform(.4, 1.1) * style['long'][0]; cuts = [u0]
            while x < u1 - .5: cuts.append(x); x += r0.uniform(*style['long'])
            cuts.append(u1)
            for k in range(len(cuts) - 1): stone(kind, a, U, W, N, cuts[k], cuts[k + 1], V[q], V[q + 1], r0, tone=tone, **kw)
    top = PT[PT[:, 1] > .1]; tx, tz = top[:, 0].max(), top[:, 2].max(); bx, bz, ph = PR[1], PR[3], PT[:, 1].max(); PS = dict(FLOORS, course=1.05, long=(1.3, 2.1)); EDGE = dict(FLOORS, course=.8, long=(.9, 1.5), crack=.08)
    for sx in (1,):
        rim = .62                                                 # a border of paler stones marks the ring of the point
        slab('point', (-tx + rim, ph, tz - rim), (tx - rim, ph, tz - rim), (tx - rim, ph, -tz + rim), (-tx + rim, ph, -tz + rim), PS, 'pt')
        for a, b, c, d in (((-1, 1), (1, 1), (1, 1), (-1, 1)), ((1, 1), (1, -1), (1, -1), (1, 1)), ((1, -1), (-1, -1), (-1, -1), (1, -1)), ((-1, -1), (-1, 1), (-1, 1), (-1, -1))):
            A, B2 = np.array(a), np.array(b); t = lambda q, h: (q[0] * (tx - h), ph, q[1] * (tz - h)); e = lambda q: (q[0] * bx, 0, q[1] * bz)
            slab('mark', t(A, 0), t(B2, 0), t(B2, rim), t(A, rim), dict(FLOORS, course=.62, long=(1.0, 1.5), crack=.06, chip=.10), 'rim'); slab('point', e(A), e(B2), t(B2, 0), t(A, 0), EDGE, 'apron', .92)
    for r in L['ramps']:
        b = r['box']; x0, x1, y0, y1, z0, z1 = b; rx, _, rz = r['rise']; wide = (x1 - x0) if abs(rx) < .5 else (z1 - z0); length = (z1 - z0) if abs(rx) < .5 else (x1 - x0)
        P = lambda along, across, y: ((x0 + along * (x1 - x0) if rx > 0 else x1 - along * (x1 - x0)), y, z0 + across * (z1 - z0)) if abs(rx) > .5 else (x0 + across * (x1 - x0), y, (z0 + along * (z1 - z0) if rz > 0 else z1 - along * (z1 - z0)))
        if wide < 2.6:                                            # narrow: steps, with the slope you walk on through their middle
            n = round((y1 - y0) / .20); rr = rng('steps', x0, z0)
            for i in range(n):
                ya, yb = y0 + (y1 - y0) * i / n, y0 + (y1 - y0) * (i + 1) / n; mid = (y1 - y0) / n / 2; ya -= mid; yb -= mid; f0, f1 = i / n, (i + 1) / n
                slab('ramp', P(f0, 0, yb), P(f0, 1, yb), P(f1, 1, yb), P(f1, 0, yb), dict(FLOORS, course=2, long=(1.0, 1.7), bevel=.028, chip=.2, crack=.05), 'st%d' % i, rr.uniform(.92, 1.08))
                q0, q1 = np.array(P(f0, 0, max(ya, y0))), np.array(P(f0, 1, max(ya, y0))); N = np.array((-rx, 0, -rz), float); U = (q1 - q0) / np.linalg.norm(q1 - q0); back('ramp', q0, U, AX[1], N, 0, np.linalg.norm(q1 - q0), 0, yb - max(ya, y0) + .01, 0, .62)
        else: slab('ramp', P(0, 0, y0), P(0, 1, y0), P(1, 1, y1), P(1, 0, y1), dict(FLOORS, course=.95, long=(1.2, 2.0)), 'ramp')
        for side in (0, 1):                                       # the closed sides
            tri = np.array([P(0, side, y0), P(1, side, y0), P(1, side, y1)], float); nn = np.cross(tri[1] - tri[0], tri[2] - tri[0]); nn /= np.linalg.norm(nn); ctr = np.array(((x0 + x1) / 2, 0, (z0 + z1) / 2)); F = np.array([[0, 1, 2]])
            if nn @ (tri[0] - ctr) < 0: nn = -nn; F = F[:, ::-1]
            put('block', tri[:, 0].mean(), tri, np.tile(nn, (3, 1)), np.full((3, 3), .8), F)
    print('slopes', round(time.time() - T0, 1))
