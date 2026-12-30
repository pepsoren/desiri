"""What every map drawn from a plan shares (the ruined city in tools/ring, the canyon in tools/courts): the plan itself, a cart's way, rooms, things that stand on the ground, and the walls put together to whole faces.
One crew's half (x < 0); the other is the same turned half round. Game metres: x east, z south (the plan's y), heights as in the game."""
from ground import *; import os
P = Plan(); BUILD, THINGS, DOORS, KEEP = [], [], [], []      # KEEP: shapes in which nothing is stood
rad = lambda a, r: (r * np.cos(np.radians(a)), r * np.sin(np.radians(a)))
arc = lambda r, a0, a1, n=6: [rad(a, r) for a in np.linspace(a0, a1, n)]
def sector(r0, r1, a0, a1, n=None): n = n or max(3, int(abs(a1 - a0) / 4) + 2); return G.Polygon(arc(r1, a0, a1, n) + arc(r0, a1, a0, n))
disc = lambda r, n=60, c=(0, 0): G.Polygon(ring(*c, r, n))
turned = lambda g: A.rotate(g, 180, origin=(0, 0)); both = lambda g: shapely.unary_union([g, turned(g)]); U = lambda *g: shapely.unary_union(g)
rect = lambda x, y, w, d, deg=0: G.Polygon(box(x, y, w, d, deg))
class Turn:
    """height by the angle round the middle (degrees, 0..360)"""
    def __init__(s, *kv): s.a, s.h = zip(*kv)
    def __call__(s, Q): Q = np.asarray(Q); return np.interp(np.degrees(np.arctan2(Q[:, 1], Q[:, 0])) % 360, s.a, s.h)
# ---- the two ways of the cart -------------------------------------------------------------------------------------------------
class Way(Along):
    """a cart's way: straight pieces and pieces of the ring, rounded off so that no turn is tighter than a cart can take; `hs`: heights at places along it, straight between them"""
    def __init__(s, pts, hs, soft=2.6):
        q = np.array(pts, float); L = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]; d = np.linspace(0, L[-1], int(L[-1] / .25) + 1); p = np.c_[np.interp(d, L, q[:, 0]), np.interp(d, L, q[:, 1])]
        n = int(3 * soft / .25); k = np.exp(-.5 * (np.arange(-n, n + 1) * .25 / soft) ** 2); k /= k.sum(); ext = np.r_[2 * p[0] - p[n:0:-1], p, 2 * p[-1] - p[-2:-n - 2:-1]]; p = np.c_[np.convolve(ext[:, 0], k, 'valid'), np.convolve(ext[:, 1], k, 'valid')]
        s.p = p[::2] if len(p) % 2 else np.r_[p[::2], p[-1:]]; s.cum = np.r_[0, np.cumsum(np.hypot(*np.diff(s.p, axis=0).T))]; D = [float(s.cum[np.argmin(np.hypot(*(s.p - np.array(a)).T))]) for a, _ in hs]; s.h = np.interp(s.cum, D, [h for _, h in hs])
where = lambda f, x: float(f.cum[np.argmin(np.hypot(*(f.p - np.array(x)).T))])
def strip(f, d0, d1, a, b, n=.75):
    ds = np.linspace(d0, d1, max(2, int((d1 - d0) / n) + 1)); return P._p(shapely.unary_union([G.MultiPoint([f.side(u, a)[0], f.side(v, a)[0], f.side(u, b)[0], f.side(v, b)[0]]).convex_hull for u, v in zip(ds, ds[1:])]).buffer(.004).buffer(-.004))
ribs = lambda f, w, d0, d1, n=1.: [G.LineString([f.side(d, -w)[0], f.side(d, w)[0]]) for d in np.arange(d0, d1, n)]
way = lambda pts, w: G.LineString(smooth(pts) if len(pts) > 2 else pts).buffer(w / 2, cap_style='flat', join_style='round', quad_segs=5)
def slope(a, ha, b, hb, w, mat='slab', side='quay', **k): P.ground(G.LineString([a, b]).buffer(w / 2, cap_style='flat'), Line(a, ha, b, hb), mat, side, **k)
def room(name, route, floor, height, poly, doors):
    """doors: (name, inner end, face on the street, out, width). A way of the door's width leads from the room to the face."""
    g = P._p(poly); r = dict(name=name, route=route, floor=floor, height=height, poly=[list(map(float, q)) for q in g.exterior.coords[:-1]], doors=[])
    P.dig(g, floor, floor + height, 'room', 'room')
    for n, pts, w in doors: P.dig(G.LineString(pts).buffer(w / 2, cap_style='flat', join_style='mitre'), floor, floor + 2.6, 'room', 'room'); a, b = V3(*pts[-2]), V3(*pts[-1]); d = unit(b - a); at = b - d * 1.0; r['doors'].append(dict(name=n, at=[at[0], floor, at[1]], out=[d[0], d[1]], width=w, arch=[2.2, .4], face=b))
    DOORS.append(r)
class Face_:
    """one flat piece of wall: o its corner in the plan, t along it, n out of it, g its outline in (metres along, height)"""
    def __init__(s, o, t, n, g, side, mat, tag, inner): s.o, s.t, s.n, s.g, s.side, s.mat, s.tag, s.inner = o, t, n, g, side, mat, tag, inner
    def at(s, u, out=0.): return s.o + s.t * u + s.n * out
DIGS = []       # (where, how high) of floors under a roof of rock, for what stands on them
def ground(q):
    """the floor itself at a place, under whatever stands on it"""
    q = V3(*q); q = -q if q[0] > 0 else q
    for g, f in DIGS:
        if g.contains(G.Point(q)): return float(f(q[None])[0]) if callable(f) else f
    P.height(*q); i = P._t.query(G.Point(q), predicate='intersects'); return float(P.floor[i[0]][0](q[None])[0])
def behind():
    """a wall goes on behind what stands against it: begun at its top only, it would leave a slit one sees the sky through"""
    for w in P.walls:
        if w['op']['side'] == 'thing' or w['p'].mean(0)[0] > .1: continue
        q = w['p'].mean(0) + w['n'] * .06; t = next((t for t in THINGS if t['p'].distance(G.Point(q)) < .02), None)
        if t is not None and w['lo'].min() < ground(t['at']) + 3.6: w['lo'] = np.minimum(w['lo'], [ground(k + w['n'] * .06) for k in w['p']])
def surfaces():
    """the walls of the plan put together again to whole flat pieces"""
    if KEEP_BEHIND: behind()
    G_ = {}
    for w in P.walls:
        L = np.hypot(*(w['p'][1] - w['p'][0]))
        if L < 1e-3: continue
        a = round(np.degrees(np.arctan2(*w['n'][::-1])) * 20) % 7200; n = V3(np.cos(np.radians(a / 20)), np.sin(np.radians(a / 20))); t = np.array([-n[1], n[0]]); off = w['p'].mean(0) @ n; u = w['p'] @ t; by = P.faces[w['beyond']][1] if w['beyond'] is not None else []; o = w['op']
        inner = bool(o['tag'].startswith('house')) and any(c[2]['mat'] == 'rubble' and float(c[1](w['p'].mean(0)[None])[0]) < w['hi'].max() - .3 for c in by); lo, hi = np.maximum(w['lo'], -9), w['hi']
        G_.setdefault((a, round(off * 50), o['side'], o['mat'], o['tag'], inner), []).append((G.Polygon([(u[0], lo[0]), (u[1], lo[1]), (u[1], hi[1]), (u[0], hi[0])]), n, off, w['p']))
    out = []
    for (a, _, side, mat, tag, inner), l in G_.items():
        n = np.mean([q[1] for q in l], 0); n /= np.hypot(*n); t = np.array([-n[1], n[0]]); off = np.mean([q[2] for q in l]); g = shapely.unary_union([shapely.make_valid(q[0]).buffer(.004, join_style='mitre') for q in l]).buffer(-.004, join_style='mitre')
        for q in shapely.get_parts(g):
            if q.geom_type != 'Polygon' or q.area <= .004: continue
            p = np.concatenate([k[3] for k in l if k[0].intersects(q)]); e = p @ t; a_, b_ = p[e.argmin()], p[e.argmax()]; t2, n2, o2, g2 = t, n, off, q      # the line through its own ends: the mean of all that lie nearly in one plane can be half a centimetre off
            if np.hypot(*(b_ - a_)) > .3: t2 = unit(b_ - a_); n2 = np.array([t2[1], -t2[0]]); o2 = a_ @ n2; g2 = shapely.affinity.translate(q, a_ @ t2 - a_ @ t, 0)
            out.append(Face_(n2 * o2, t2, n2, g2, side, mat, tag, inner))
    return out
class Bent(Face_):
    """several flat pieces one after the other round a bend, seen as one front: u runs along all of them"""
    def __init__(s, fs):
        s.o, s.n, s.t, s.side, s.mat, s.tag, s.inner = fs[0].o, fs[0].n, fs[0].t, fs[0].side, fs[0].mat, fs[0].tag, fs[0].inner; u = 0; s.k, g = [], []
        for f in fs: a, _, b, _ = f.g.bounds; s.k.append((u, u + b - a, f, a)); g.append(shapely.affinity.translate(f.g, u - a, 0).buffer(.006, join_style='mitre')); u += b - a
        q = shapely.unary_union(g).buffer(-.006, join_style='mitre'); s.g = max(shapely.get_parts(q), key=lambda p: p.area) if q.geom_type != 'Polygon' else q; s.lost = q.area - s.g.area; s.cuts = [k[0] for k in s.k[1:]]
    def of(s, u): return next((k for k in s.k if u < k[1]), s.k[-1])
    def at(s, u, out=0.): k = s.of(u); return k[2].at(u - k[0] + k[3], out)
    def dirs(s, u):
        """a front turns with the bend, not in jerks"""
        k = s.of(u); return k[2].t, k[2].n
def fronts():
    """all walls, those of a bend put together"""
    F = surfaces(); L = {}; used = set(); out = []
    for i, f in enumerate(F): L.setdefault((f.side, f.mat, f.tag, f.inner), []).append(i)
    for key, ids in L.items():
        ends = [(F[i].at(F[i].g.bounds[0]), F[i].at(F[i].g.bounds[2])) for i in ids]; nxt = {}
        for a, i in enumerate(ids):
            c = [(b, abs(F[ids[b]].g.bounds[3] - F[i].g.bounds[3])) for b in range(len(ids)) if b != a and np.hypot(*(ends[b][0] - ends[a][1])) < .03 and F[ids[b]].n @ F[i].n > .955 and F[ids[b]].g.bounds[1] < F[i].g.bounds[3] - .5 and F[i].g.bounds[1] < F[ids[b]].g.bounds[3] - .5]
            if c: nxt[a] = min(c, key=lambda q: q[1])[0]
        back = {}; [back.setdefault(b, a) for a, b in nxt.items()]; nxt = {a: b for b, a in back.items()}; seen = set()
        for a in range(len(ids)):
            if a in back or a in seen: continue
            q = [a]; seen.add(a)
            while q[-1] in nxt and nxt[q[-1]] not in seen: q.append(nxt[q[-1]]); seen.add(q[-1])
            if len(q) > 1:
                b = Bent([F[ids[k]] for k in q])
                if b.lost < .02: out.append(b); continue
            out += [F[ids[k]] for k in q]
        out += [F[i] for a, i in enumerate(ids) if a not in seen]
    return out
def set_(kind, x, y, deg=0, L=None):
    l, d, h = KIND[kind]; l = L or l; g = rect(x, y, l, d, deg); THINGS.append(dict(kind=kind, at=(x, y), deg=deg, size=(l, d, h), p=g))
    P.stand(g.difference(shapely.unary_union([b['p'] for b in BUILD] + KEEP)), h, 'thing', 'thing', tag=kind)       # where its back is in a wall there is wall only: nothing on the roof over it
def beside(kind, f, d, s, wall, L=None): l, dp, _ = KIND[kind]; q, t = f.side(d, s * (wall - dp / 2 + .06)); set_(kind, *q, np.degrees(np.arctan2(t[1], t[0])), L)      # its back in the wall
KEEP_BEHIND = False      # a map says so itself: in the canyon the rock does it (city.py, down)
KIND = dict(booth=(3.8, 2.5, 3.2), car=(4.2, 1.8, 1.2), van=(4.8, 2.0, 2.3), bus=(9.6, 2.6, 2.9), tram=(9.0, 2.6, 3.0), kiosk=(2.8, 2.6, 2.7), barrier=(2.4, .6, 1.1), planter=(3.0, 1.4, 1.15), shelter=(4.4, 1.5, 2.6), skip=(3.2, 1.7, 1.25), fallen=(4.0, 1.9, 2.5), lorry=(5.0, 2.0, 2.7), stoop=(3.2, 1.7, 1.2), stall=(2.8, 1.6, 1.15), pump=(1.6, 1.6, 2.5), bench=(2.6, .7, 1.1))
