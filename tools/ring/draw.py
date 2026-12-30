"""Drawing on the walls and floors of a plan, whatever map it is: colours, a place on a wall, fronts that go round a bend, bands along a way."""
from layout import *
C = {k: lin(v) for k, v in dict(road='5a6466', road2='616c6e', walk='8b9290', walk2='7f8785', kerb='a4a7a0', line='a9aa9c', slab='8f918a', deck='73776f', stone='92938d', stone2='7e8380', dark='46525a', black='10161a', roofing='3b4246', brick='6f5a50', brick2='5e4b44', tile='c6c6b2', tile2='44706a', iron='454b4c', iron2='363d40', rust='5c463b', rust2='4a3a33', steel='7d8583', wood='5c4433', wood2='46352a', glass='24403f', glass2='3a5c58', cream='b3a88e', moss='55683a', leaf='3b5a38', leaf2='5a7a40', red='70403a', ballast='4c4a47', rail='90948f', earth='4c443a', paper='a8a08a', cloth='8a8474', white='b9bab0', teal='2f6460', bark='4a3f34').items()}
UP = V3(0, 1, 0); T3 = lambda q, h: np.array([q[0], h, q[1]])
def tint(c, r, v=.10, w=.03): return np.clip(c * (1 + r.normal() * v) * (1 + np.array([1, 0, -1]) * r.normal() * w), 0, 1.5)
class On:
    """a place to build at: x along, y up, z towards the viewer (out of the wall, or the thing's own front)"""
    def __init__(s, o, h, t, n): s.o, s.R = T3(o, h), np.stack([T3(t, 0), UP, T3(n, 0)], 1); s.R = s.R
    def p(s, x, y, z=0.): return s.o + s.R @ V3(x, y, z)
    def box(s, mat, x, y, z, w, h, d, col, bevel=.02, **k):                   # middle, whole sizes
        cbox(mat, s.p(x, y, z), (w / 2, h / 2, d / 2), s.R, col, bevel, **k)
    def bar(s, mat, a, b, r, col, n=6): tube(mat, [s.p(*a), s.p(*b)], r, col, n)
    def flat(s, mat, g, z, col): sheet(mat, g, lambda q: s.o + q[:, :1] * s.R[:, 0] + q[:, 1:] * UP + z * s.R[:, 2], s.R[:, 2], col)
def on(f, u, h, out=0.): return On(f.at(u, out), h, f.t, f.n)
def on_at(f, x):
    """a place to build at whose x is still measured along the whole front"""
    if not isinstance(f, Bent): return On(f.o, 0, f.t, f.n)
    t, n = f.dirs(x); return On(f.at(x) - t * x, 0, t, n)
def across(f, x, w):
    """the same for something w wide: it lies on the wall at both its ends"""
    if not isinstance(f, Bent): return On(f.o, 0, f.t, f.n)
    a, b = f.at(x - w / 2), f.at(x + w / 2); t = unit(b - a); n = V3(t[1], -t[0]); return On((a + b) / 2 - t * x, 0, t, n)
def skin(f, mat, g, z, col):
    if not isinstance(f, Bent): On(f.o, 0, f.t, f.n).flat(mat, g, z, col); return
    for u0, u1, q, a in f.k: h = g.intersection(G.box(u0 - .003, -99, u1 + .003, 99)); h.is_empty or [On(q.at(a - u0), 0, q.t, q.n).flat(mat, p, z, col) for p in shapely.get_parts(h) if p.geom_type == 'Polygon' and p.area > 1e-4]
def ribbon(mat, f, d0, d1, off, w, col, lift=.012, n=.25):
    """a flat band painted along a cart's way"""
    ds = np.linspace(d0, d1, max(2, int((d1 - d0) / n) + 1)); A_ = np.array([f.side(d, off - w / 2)[0] for d in ds]); B_ = np.array([f.side(d, off + w / 2)[0] for d in ds]); hh = lambda Q: np.array([(P.height(*q, under=np.interp(d, f.cum, f.h) + .5) or 0) + lift for q, d in zip(Q, ds)]); V = np.r_[np.c_[A_[:, 0], hh(A_), A_[:, 1]], np.c_[B_[:, 0], hh(B_), B_[:, 1]]]; k = np.arange(len(ds) - 1); m = len(ds); F = np.r_[np.c_[k, k + 1, k + m + 1], np.c_[k, k + m + 1, k + m]]; bag.add(mat, V, np.tile(UP, (len(V), 1)), col, F, False)
def hem(q, g, mat, col, deep=.05):
    """a hand's breadth down all round a piece of floor: two pieces that meet with other corners would let the sky through in fine dots. It leans in under the floor: lying in one plane with the wall below it would flicker"""
    for s in shapely.get_parts(shapely.boundary(shapely.orient_polygons(q))):
        s = np.array(s.coords); a, b = s[:-1], s[1:]; ok = np.hypot(*(b - a).T) > .02; a, b = a[ok], b[ok]; n = len(a)
        if n: ha, hb = g(a), g(b); m = b - a; m = np.c_[-m[:, 1], m[:, 0]] / np.hypot(*m.T)[:, None] * .02; V = np.concatenate([np.c_[a[:, 0], ha, a[:, 1]], np.c_[b[:, 0], hb, b[:, 1]], np.c_[b[:, 0] + m[:, 0], hb - deep, b[:, 1] + m[:, 1]], np.c_[a[:, 0] + m[:, 0], ha - deep, a[:, 1] + m[:, 1]]]); k = np.arange(n); F = np.r_[np.c_[k, k + n, k + 2 * n], np.c_[k, k + 2 * n, k + 3 * n]]; bag.add(mat, V, np.tile(UP, (4 * n, 1)), col, np.r_[F, F[:, ::-1]], False)
