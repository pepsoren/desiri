"""The ground as columns: shapes are painted one over the other, every patch of plan then knows what is solid above it, and walls stand exactly where that changes."""
import numpy as np, shapely, shapely.geometry as G, shapely.affinity as A, sys
from kit import *
def smooth(pts, closed=False, n=10):
    p = np.array(pts, float); N = len(p); out = []
    for i in range(N if closed else N - 1):
        g = lambda k: p[k % N] if closed else p[min(max(k, 0), N - 1)]
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for t in np.arange(n) / n:
            out.append(.5 * (2*b + (c-a)*t + (2*a-5*b+4*c-d)*t*t + (3*b-a-3*c+d)*t**3))
    if not closed: out.append(p[-1])
    return np.array(out)

def box(cx, cy, w, h, deg=0):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return np.array([(cx + x*c - y*s, cy + x*s + y*c) for x, y in ((-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2))])
def ring(cx, cy, r, n=28, ry=None, a0=0, a1=360):
    a = np.radians(np.linspace(a0, a1, n, endpoint=(a1-a0) < 360)); return np.c_[cx + r*np.cos(a), cy + (ry or r)*np.sin(a)]

HALF = G.box(-100, -70, 0, 70); VOID = -40.
class Along:
    """height along a way: pts (x, y, height)"""
    def __init__(s, pts, n=10):
        q = np.array(pts, float); s.p = smooth(q[:, :2], n=n) if len(q) > 2 else np.array([q[0, :2] + (q[1, :2] - q[0, :2]) * t for t in np.linspace(0, 1, 9)]); h = np.interp(np.linspace(0, len(q) - 1, len(s.p)), np.arange(len(q)), q[:, 2]); s.h = h; s.cum = np.r_[0, np.cumsum(np.hypot(*np.diff(s.p, axis=0).T))]
    def at(s, P):
        a, b = s.p[:-1], s.p[1:]; d = b - a; l2 = (d * d).sum(1); P = np.atleast_2d(P); t = np.clip(((P[:, None] - a) * d).sum(-1) / l2, 0, 1); D = np.linalg.norm(P[:, None] - a - t[..., None] * d, axis=-1); i = D.argmin(1); k = np.arange(len(P)); return s.cum[i] + t[k, i] * np.sqrt(l2[i]), D[k, i]
    def __call__(s, P): return np.interp(s.at(P)[0], s.cum, s.h)
    def poly(s, w, flat=True): return G.LineString(s.p).buffer(w / 2, cap_style='flat' if flat else 'round', join_style='round', quad_segs=4)
    def pt(s, d): return np.array([np.interp(d, s.cum, s.p[:, 0]), np.interp(d, s.cum, s.p[:, 1])])
    def side(s, d, off): t = s.pt(min(d + .3, s.cum[-1])) - s.pt(max(d - .3, 0)); t /= np.hypot(*t); return s.pt(d) + off * np.array([-t[1], t[0]]), t
    def cuts(s, w, step=1.5):
        out = []
        for d in np.arange(step, s.cum[-1], step): (a, t), (b, _) = s.side(d, w / 2 + .3), s.side(d, -w / 2 - .3); out.append(G.LineString([a, b]))
        return out
class Up:
    def __init__(s, f, d): s.f, s.d = f, d
    def __call__(s, P): return s.f(P) + s.d
class Max:
    def __init__(s, f, g): s.f, s.g = f, g
    def __call__(s, P): return np.maximum(s.f(P), s.g(P))
class Over:
    def __init__(s, f, g, d): s.f, s.g, s.d = f, g, d
    def __call__(s, P): return np.maximum(s.f(P), s.g(P)) + s.d
class Flat:
    def __init__(s, h): s.h = h
    def __call__(s, P): return np.full(len(P), float(s.h))
class Turned:
    def __init__(s, f): s.f = f
    def __call__(s, P): return s.f(-np.asarray(P))
class Line:
    """straight slope: height a at point p, b at point q, level beyond"""
    def __init__(s, p, a, q, b): s.p, s.q, s.a, s.b = np.array(p, float), np.array(q, float), a, b
    def __call__(s, P): d = s.q - s.p; t = np.clip(((np.asarray(P) - s.p) @ d) / (d @ d), 0, 1); return s.a + (s.b - s.a) * t
class Bank:
    """beside a way: level with it at its edge (`half` from its middle), `w` metres further out level with the ground there"""
    def __init__(s, f, half, w, g): s.f, s.half, s.w, s.g = f, half, w, fn(g)
    def __call__(s, P): d, D = s.f.at(P); t = np.clip((D - s.half) / s.w, 0, 1); return np.interp(d, s.f.cum, s.f.h) * (1 - t) + s.g(P) * t
class Blend:
    """height f until point p, then over `l` metres along d into g"""
    def __init__(s, f, g, p, d, l): s.f, s.g, s.p, s.d, s.l = f, g, np.array(p, float), np.array(d, float), l
    def __call__(s, P): t = np.clip(((np.asarray(P) - s.p) @ s.d) / s.l, 0, 1); return s.f(P) * (1 - t) + s.g(P) * t
fn = lambda h: h if callable(h) else Flat(h)
class Plan:
    def __init__(s): s.ops = []; s.extra = []; s.through = []      # through: lines in the plan where a dug hole goes on into something that is not of the plan: no wall there
    def _p(s, p): p = p if hasattr(p, 'geom_type') else G.Polygon(p); p = shapely.set_precision(shapely.make_valid(p), .002); return p if p.geom_type != 'GeometryCollection' else shapely.unary_union([q for q in shapely.get_parts(p) if 'Polygon' in q.geom_type])      # stray lines would lose it its edge
    def put(s, kind, p, top=None, bot=None, mat='pave', side='block', cuts=(), one=False, tag=''):
        p = s._p(p)
        for k in ((0,) if one else (0, 1)):
            q = A.rotate(p, 180, origin=(0, 0)) if k else p; f = lambda h: None if h is None else Turned(fn(h)) if k else fn(h)
            if not q.intersects(HALF): continue
            s.ops.append(dict(kind=kind, p=q, top=f(top), bot=f(bot), mat=mat, side=side, tag=tag)); s.extra += [A.rotate(c, 180, origin=(0, 0)) if k else c for c in cuts]
    def ground(s, p, h, mat, side='block', **k): s.put('ground', p, h, None, mat, side, **k)
    def add(s, p, b, t, mat='pave', side='block', **k): s.put('add', p, t, b, mat, side, **k)
    def lift(s, p, d, mat='pave', side='block', **k): s.put('lift', p, d, None, mat, side, **k)
    def stand(s, p, d, mat='pave', side='block', **k): s.put('stand', p, d, None, mat, side, **k)
    def dig(s, p, b, t, mat='pave', side='room', **k): s.put('dig', p, t, b, mat, side, **k)
    def road(s, pts, w, mat, side='block', lift=0, flat=True, kind='ground', **k): f = Along(pts); s.put(kind, f.poly(w, flat), Up(f, lift) if lift else f, None, mat, side, cuts=f.cuts(w), **k); return f
    def strip(s, f, sg, d0, d1, o0, o1, step=.75):
        """the ground beside a way, on one side of it, from d0 to d1 metres along and o0 to o1 out"""
        ds = np.linspace(d0, d1, max(2, int((d1 - d0) / step) + 1)); return s._p(G.Polygon([f.side(d, sg * o0)[0] for d in ds] + [f.side(d, sg * o1)[0] for d in ds[::-1]]))
    def bank(s, f, sg, d0, d1, half, w, g, mat, side='block', **k):
        """a slope from the way's edge to the ground beside it"""
        cuts = [G.LineString([f.side(d, sg * half)[0], f.side(d, sg * (half + w))[0]]) for d in np.arange(d0 + 1, d1, 1.)]; s.ground(s.strip(f, sg, d0, d1, half - .01, half + w), Bank(f, half, w, g), mat, side, cuts=cuts, **k)
    def build(s, log=print):
        s.__dict__.pop('_t', None)
        L = [shapely.boundary(o['p']) for o in s.ops] + [c for c in s.extra if c.intersects(HALF)] + [shapely.boundary(HALF)]; net = shapely.unary_union(L, grid_size=.002); net = shapely.intersection(net, HALF, grid_size=.002); faces = [f for f in shapely.get_parts(shapely.polygonize([net])) if f.area > 1e-7]
        faces = [f for f in faces if f.representative_point().x < 0]; pts = np.array([f.representative_point().coords[0] for f in faces]); tree = shapely.STRtree([o['p'] for o in s.ops]); hit = {}
        i, j = tree.query(shapely.points(pts), predicate='within'); 
        for a, b in zip(i, j): hit.setdefault(a, []).append(b)
        s.faces = []; s.floor = {}
        for k, f in enumerate(faces):                         # its column: [bottom fn or None, top fn, op of the top, op of the bottom]
            col = []; x = pts[k][None]; v = lambda g: VOID if g is None else float(g(x)[0])
            for q in sorted(hit.get(k, [])):
                o = s.ops[q]
                if o['kind'] == 'ground':
                    if o['mat'] != 'none': s.floor[k] = (o['top'], o)
                    col = [[None, o['top'], o, o, [(o['top'], o)]]]
                elif o['kind'] == 'rail':                     # a low wall on the higher of the ground and a slope beside it
                    if col: t = Over(col[0][1], o['top'], 1.1); col[0] = [col[0][0], t, o, col[0][3], col[0][4] + [(t, o)]]
                elif o['kind'] == 'lift':
                    if col: d = o['top'](x)[0]; t = Up(col[-1][1], d); col[-1] = [col[-1][0], t, o, col[-1][3], col[-1][4] + [(t, o)]]
                elif o['kind'] == 'stand':                    # the same, on the lowest floor there: under a roof too
                    if col: d = o['top'](x)[0]; t = Up(col[0][1], d); col[0] = [col[0][0], t, o, col[0][3], col[0][4] + [(t, o)]]
                elif o['kind'] == 'add':
                    b, t = v(o['bot']), v(o['top']); new = [o['bot'], o['top'], o, o, [(o['top'], o)]]; out = []
                    for c in col:
                        cb, ct = v(c[0]), v(c[1])
                        if ct < b - .01 or cb > t + .01: out.append(c)
                        else:
                            if ct > v(new[1]): new[4] = [q for q in new[4] if v(q[0]) < cb] + c[4] if cb >= v(new[0]) - .01 else c[4]; new[1], new[2] = c[1], c[2]
                            else: new[4] = c[4] + [q for q in new[4] if v(q[0]) > ct]
                            if cb < v(new[0]): new[0], new[3] = c[0], c[3]
                    col = sorted(out + [new], key=lambda c: v(c[0]))
                elif o['kind'] == 'dig':
                    b, t = v(o['bot']), v(o['top']); out = []
                    for c in col:
                        cb, ct = v(c[0]), v(c[1])
                        if ct <= b or cb >= t: out.append(c); continue
                        if cb < b: q = [u for u in c[4] if v(u[0]) < b - .01]; n_ = [u for u in c[4] if v(u[0]) >= b - .01]; out.append([c[0], o['bot'], o, c[3], q + [(o['bot'], n_[0][1])]])
                        if ct > t + .15: out.append([o['top'], c[1], c[2], o, [u for u in c[4] if v(u[0]) > t]])
                    col = out
            s.faces.append((f, col))
        E = {}; s._splinters()
        for k, (f, _) in enumerate(s.faces):
            f = G.polygon.orient(f)
            for rg in (f.exterior, *f.interiors):
                c = [tuple(q) for q in np.round(np.array(rg.coords), 4)]
                for a, b in zip(c, c[1:]):
                    if a != b: E.setdefault((a, b) if a < b else (b, a), []).append((k, a < b))
        s.walls = []; s.odd = 0
        for (a, b), us in E.items():
            if min(a[0], b[0]) > -1e-3: continue               # the seam with the other half
            P = np.array([a, b]); us = us + [(None, not us[0][1])] if len(us) == 1 else us; s.odd += len(us) > 2
            for (k, fwd), (m, _) in ((us[0], us[1]), (us[1], us[0])):
                if k is None: continue
                A_, B_ = s.faces[k][1], [] if m is None else s.faces[m][1]; d = P[1] - P[0]; n = np.array([d[1], -d[0]]) / np.hypot(*d) * (1 if fwd else -1)     # outward from a ring going round to the left
                ev = lambda g: np.full(2, VOID) if g is None else g(P)
                for c in A_:
                    parts = [(ev(c[0]), ev(c[1]), True)]
                    for q in B_:
                        qb, qt = ev(q[0]), ev(q[1]); new = []
                        for lo, hi, top in parts: new += [(lo, np.minimum(hi, qb), top and not (qb < hi).any()), (np.maximum(lo, qt), hi, top)]
                        parts = new
                    tops = [ev(q[0]) for q in c[4]]
                    for lo, hi, top in parts:
                        at = lo
                        for i, (q, t) in enumerate(zip(c[4], tops)):       # every height of it has its own stone
                            last = i == len(c[4]) - 1; h = np.maximum(np.minimum(hi, t), at) if not last else np.maximum(hi, at)
                            if (h - at).max() > 1e-4: s.walls.append(dict(p=P if fwd else P[::-1], lo=at if fwd else at[::-1], hi=h if fwd else h[::-1], n=n, op=q[1], top=top and last, face=k, beyond=m))
                            at = h
        s.walls = [w for w in s.walls if not any(all(l.distance(G.Point(q)) < .012 for q in w['p']) and w['hi'].max() <= h for l, h in s.through)]
        log('faces', len(s.faces), 'walls', len(s.walls), 'odd', s.odd); return s
    def _splinters(s, thin=.03):
        """a patch narrower than this is no floor and no wall: it takes the column of the neighbour it shares most of its rim with"""
        F = [f for f, _ in s.faces]; rim = {}
        for k, f in enumerate(F):
            for rg in (f.exterior, *f.interiors):
                c = [tuple(q) for q in np.round(np.array(rg.coords), 4)]
                for a, b in zip(c, c[1:]): a != b and rim.setdefault((a, b) if a < b else (b, a), []).append(k)
        bad = {k for k, f in enumerate(F) if f.area < .05 * max(f.length, .1) and f.buffer(-thin / 2).is_empty}; by = {k: {} for k in bad}; s.thin = len(bad)
        for (a, b), ks in rim.items():
            if len(ks) == 2:
                for k, m in (ks, ks[::-1]):
                    if k in by: by[k][m] = by[k].get(m, 0) + np.hypot(a[0] - b[0], a[1] - b[1])
        while bad:
            done = {k: max((m for m in by[k] if m not in bad), key=lambda m: by[k][m], default=None) for k in bad}; done = {k: m for k, m in done.items() if m is not None}
            if not done: break
            for k, m in done.items(): s.faces[k] = (F[k], s.faces[m][1])
            bad -= set(done)
    def height(s, x, y, under=None):
        """top of the ground at a point (either half); under: the highest floor not above this"""
        if x > 0: x, y = -x, -y
        if not hasattr(s, '_t'): s._t = shapely.STRtree([f for f, _ in s.faces])
        i = s._t.query(G.Point(x, y), predicate='intersects')
        if not len(i): return None
        h = [float(c[1](np.array([[x, y]]))[0]) for c in s.faces[i[0]][1]]; h = [v for v in h if under is None or v <= under]; return max(h) if h else None
    def within(s, x, z, h):
        """is there masonry at this plan height?"""
        if x > 0: x, z = -x, -z
        if not hasattr(s, '_t'): s._t = shapely.STRtree([f for f, _ in s.faces])
        i = s._t.query(G.Point(x, z), predicate='intersects'); q = np.array([[x, z]]); return bool(len(i)) and any((c[0] is None or c[0](q)[0] < h) and c[1](q)[0] > h for c in s.faces[i[0]][1])
    def bare(s, x, y):
        """the ground itself, None where something stands on it or it has been built over"""
        if x > 0: x, y = -x, -y
        if not hasattr(s, '_t'): s._t = shapely.STRtree([f for f, _ in s.faces])
        i = s._t.query(G.Point(x, y), predicate='intersects')
        if not len(i) or i[0] not in s.floor or s.faces[i[0]][1][-1][2]['kind'] == 'add' or s.faces[i[0]][1][-1][2]['mat'] == 'none' and s.faces[i[0]][1][-1][2]['kind'] != 'lift': return None
        return float(s.floor[i[0]][0](np.array([[x, y]]))[0])
    def solid(s):
        """triangles you can touch: plan heights, both halves"""
        out = []
        P3 = lambda p, h: np.c_[p[:, 0], h - OFF, p[:, 1]]
        for f, col in s.faces:
            T = tri2(f)
            if not len(T) or not col: continue
            p = T.reshape(-1, 2)
            for c in col:
                for g, up in ((c[1], 1), (c[0], -1)):
                    if g is None: continue
                    V = P3(p, g(p)).reshape(-1, 3, 3); n = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0])[:, 1] * up < 0; V[n] = V[n][:, ::-1]; out.append(V)
        for w in s.walls:
            a, b, c, d = P3(np.r_[w['p'], w['p'][::-1]], np.maximum(np.r_[w['lo'], w['hi'][::-1]], -14)); q = np.array([[a, b, c], [a, c, d]]); n = np.cross(b - a, c - a) + np.cross(c - a, d - a); q = q if n @ np.array([w['n'][0], 0, w['n'][1]]) > 0 else q[:, ::-1]; out.append(q)
        S = np.concatenate(out); ar = np.linalg.norm(np.cross(S[:, 1] - S[:, 0], S[:, 2] - S[:, 0]), axis=1); return S[ar > 1e-6]
