"""The hill: where everything is. Blue half; the other half is the same turned half round. Plan metres, heights as in the plan (point 9.6)."""
from ground import *; import os
P = Plan(); S_ = lambda q: smooth(q, True)
TOP = 9.6                                                     # the terrace round the point
A_ = [(0, 0, TOP), (-10.2, -10.2, TOP), (-19, -22.5, 7.4), (-34, -30, 5), (-51, -25.5, 3.4), (-63, -11, 2.4), (-68.6, 6, .8), (-68.3, 17, 0), (-68, 27, 0)]
B_ = [(0, 0, TOP), (-9.4, 5.1, TOP), (-12, 6.5, 8.75), (-17.4, 9.0, 6.9), (-23, 11.5, 5.05), (-35, 14, 2.2), (-48, 20.5, .6), (-58, 28, 0), (-68, 30, 0)]
BASE = (-68., 30.); YARD = (-49., -8.)
RA, RB = Along(A_), Along(B_); RAIL = 1.1                     # a low wall: cover, and one can still jump it
# One height for each stretch of open ground, so that what meets is one ground: a way, level to its sides, then a slope into the land about it.
WIDE = [(22, 3.75), (31, 6.2), (92, 6.2), (94, 5.4)]          # half the street's width along the way: the town's paving reaches the houses
half = lambda d: np.interp(d, *zip(*WIDE))
class Beside:
    def __init__(s, f, half, w, g): s.f, s.half, s.w, s.g = f, half if callable(half) else (lambda d: np.full(len(d), float(half))), w, fn(g)
    def __call__(s, P): d, D = s.f.at(P); t = np.clip((D - s.half(d)) / s.w * 1.04 - .02, 0, 1); return np.interp(d, s.f.cum, s.f.h) * (1 - t) + s.g(P) * t
class Sum:
    def __init__(s, *f): s.f = f
    def __call__(s, P): return sum(f(P) for f in s.f)
GORGE = 6.2                                                   # half the gorge's floor, a little more where its walls bend
TOWN = Beside(RA, half, 5., 3.)                               # old town: the street's height at the houses' feet, the yard's height behind them
GARDEN = Beside(RA, half, 3.4, 6.5)                           # the same against the garden terrace
LOW = Sum(Beside(RA, half, 4., 0), Beside(RB, GORGE + .8, 6., 0))    # everything at the hill's foot
def ribs(f, w0, w1, d0, d1, n=1.5): return [G.LineString([f.side(d, w0 * sg)[0], f.side(d, w1 * sg)[0]]) for sg in (-1, 1) for d in np.arange(d0, d1, n)]
def along(f, o, d0=0, d1=1e3, n=1.): return [G.LineString([f.side(d, sg * (o(d) if callable(o) else o))[0] for d in np.arange(d0, min(d1, f.cum[-1]), n)]) for sg in (-1, 1)]
def strip(f, d0, d1, a, b, n=.75):
    """the ground beside a way from d0 to d1 metres along it, between a and b out (left negative); a, b may change along the way"""
    a, b = [q if callable(q) else (lambda d, q=q: q) for q in (a, b)]; ds = np.linspace(d0, d1, max(2, int((d1 - d0) / n) + 1)); l, m = [f.side(d, a(d))[0] for d in ds], [f.side(d, b(d))[0] for d in ds]; q = shapely.make_valid(G.Polygon(l + m[::-1]))
    return P._p(q if q.geom_type == 'Polygon' and q.is_valid and G.Polygon(l + m[::-1]).is_valid else shapely.unary_union([G.MultiPoint([l[i], l[i + 1], m[i], m[i + 1]]).convex_hull for i in range(len(l) - 1)]))
near_A = ribs(RA, 3.75, 12, 21, 120) + along(RA, half, 21) + along(RA, lambda d: half(d) + 3.4, 21, 60) + along(RA, lambda d: half(d) + 4, 88) + along(RA, lambda d: half(d) + 5, 30, 96) + along(RA, lambda d: half(d) + 2, 21)
near_B = ribs(RB, 6, 13.2, 38, 70) + along(RB, GORGE + .8, 38) + along(RB, GORGE + 3.8, 38) + along(RB, GORGE + 6.8, 38)
OUT0 = S_([(12, -33), (-6, -39.6), (-24, -45), (-46, -45), (-65.8, -33), (-79, -12), (-84.6, 10), (-85.4, 32), (-73, 45.4), (-53, 45.4), (-36, 43), (-20, 41.4), (-6, 39.6), (10, 35), (20, 0)])
LAND = P._p(shapely.unary_union([G.Polygon(OUT0), A.rotate(G.Polygon(OUT0), 180, origin=(0, 0))]).simplify(.03)); SEAM = G.box(-100, -60, 0, 60)
cut_ = lambda p, l: [c for c in (q.intersection(p) for q in l) if c.length > .2 and c.geom_type in ('LineString', 'MultiLineString')]
P.ground(LAND, LOW, 'moss', 'cliff', tag='edge', one=True, cuts=[c for c in near_A + near_B if c.centroid.y > -4])
# old town's ground, held by a wall where it ends beside the gate; behind the houses it falls away
YARD3 = P._p(G.Polygon([tuple(q) for q in smooth([(9, -20), (8, -28), (-3, -34.6), (-16, -39), (-36, -41), (-56, -34), (-70, -18), (-76, -4), (-76.2, -.3)])] + [(-66, -.9), (-60, -1.8), (-54, -2.2), (-48.8, -2.2), (-48.8, 4), (-44, 6.4), (-38, 6), (0, 0)]))
_g = np.radians(12); YARD3 = P._p(YARD3.difference(G.Polygon([(-28 + u * np.cos(_g) - v * np.sin(_g), -37.4 + u * np.sin(_g) + v * np.cos(_g)) for u, v in ((-4.5, -4.), (4.5, -4.), (4.5, -3.), (-4.5, -3.))])))      # the terrace ends at the first house's sides: behind it, it would lie almost in the house's own wall
P.ground(YARD3, 3, 'yard', 'block'); P.ground(YARD3.intersection(G.box(-48.8, -1.9, -30, 9)), 3, 'moss', 'block'); P.ground(YARD3.difference(strip(RA, 0, 43, -40, 40)).intersection(strip(RA, 43, 106, -13, 13)), TOWN, 'yard', 'block', cuts=[c for c in near_A if c.centroid.y < 2])
# the garden terrace, up to the backs of the houses
PLAT = P._p(shapely.unary_union([G.Polygon(S_([(2, -23), (-14.6, -26.4), (-31, -21), (-42.2, -14), (-41, 0), (-46, 8), (-45, 24), (-32, 31), (-14, 27), (2, 23), (10, 0)])), G.Polygon([(-26, -20), (-34.4, -23), (-41.9, -19.6), (-42.2, -15.6), (-30, -10)])]))
P.ground(PLAT, 6.5, 'moss', 'block'); P.ground(PLAT.intersection(strip(RA, 8, 44, -13, 13)), GARDEN, 'moss', 'block', cuts=[c for c in near_A if c.centroid.x > -36])
TERR = P._p(S_([(2, -17), (-13, -19), (-22, -11), (-34, -2), (-34, 7), (-20, 9), (-12, 18), (2, 17), (8, 0)]))
_a, _b = V3(-32.4, -10.1), V3(-24.6, -6.4); _d = unit(_b - _a); _n = V3(-_d[1], _d[0]); _q = lambda t0, t1, w, v=None: G.Polygon([_b + _d * t0 - _n * w, _b + _d * t1 - _n * w, _b + _d * t1 + _n * (v or w), _b + _d * t0 + _n * (v or w)])      # its edge lies square across the head of the garden stairs
TERR = P._p(TERR.difference(_q(-9, 0, 5, 1.68)).union(_q(0, 3, 2.1)).buffer(-.01).buffer(.01)); P.ground(TERR, TOP, 'pave', 'block')
GARDEN2 = P._p(S_([(-18, 15), (-24, 16), (-33.6, 17), (-35.2, 24), (-29.5, 28.6), (-18, 26.6)])); P.ground(GARDEN2, 8.4, 'moss', 'block')
# the two ways. The street: road and paved sides are one floor. The gorge: its walls bend a little, its floor runs out into the quarry
P.ground(strip(RA, 10.5, 95, lambda d: -half(d), half), TOWN, 'pave', 'block', cuts=ribs(RA, 0, 6.3, 11, 95)); P.ground(strip(RA, 10.5, RA.cum[-1], -3.75, 3.75), TOWN, 'road', 'block', cuts=ribs(RA, 0, 3.8, 11, 122))
bend = lambda sg: lambda d: sg * (GORGE + .22 * np.sin(d * .55 + sg) + .16 * np.sin(d * 1.17 + 2 * sg)) 
P.ground(strip(RB, 10.6, RB.cum[-1] - 8, bend(-1), bend(1)), LOW, 'earth', 'rock', cuts=ribs(RB, 0, 7, 11, 74) + along(RB, 3, 10.6))
QUARRY = P._p(S_([(-44, 14), (-49, 9.4), (-63, 11), (-64, 22), (-52, 28.6), (-44, 30), (-42, 22)])); P.ground(QUARRY.difference(PLAT), LOW, 'quarry', 'cut', cuts=[c for c in near_B])
CLEAR = RB.poly(8.4)                                          # nothing stands here: the cart and room to pass it
P.ground(ring(0, 0, 8.4, 48), TOP, 'dais', 'block', one=True)
# quarry benches
for i, (x, y, W, D) in enumerate(((-55.6, 12.6, 13.4, 7), (-57, 11.6, 9.6, 5))): P.ground(P._p(box(x, y, W, D, 12)).difference(RB.poly(12.4)), 1.7 + 1.5 * i, 'quarry', 'cut')
CUT = ((-61.0, 19.0, 10, 3, 2, 1.25), (-50.6, 30.2, 20, 3, 2, 2.4))
for x, y, g, W, D, h in CUT: P.lift(box(x, y, W, D, g), h, 'quarry', 'cut', tag='cutstone')
# the well yard, the crew's yard
P.ground(ring(*YARD, 2.3, 24), 3 + RAIL, 'cap', 'block', tag='well'); P.ground(ring(*YARD, 1.85, 24), 3 + RAIL - .65, 'water', 'block', tag='well')
P.ground(ring(*BASE, 11, 48), LOW, 'yard2', 'block')
GATES = (-91, -8)                                             # degrees, Old town and Gorge
def ringwall(c, r, w, a0, a1, b, t, kind='add', n=28, **k): P.put(kind, G.Polygon(np.r_[ring(*c, r + w / 2, n, a0=a0, a1=a1), ring(*c, r - w / 2, n, a0=a0, a1=a1)[::-1]]), t, b, **k)
hg = np.degrees(4.6 / 11); ringwall(BASE, 11, 1.4, -91 + hg, -8 - hg, 0, 5, mat='cap', side='block'); ringwall(BASE, 11, 1.4, -8 + hg, 269 - hg, 0, 5, mat='cap', side='block', n=60)
TOWER = (-82.4, 16.4, 4.); P.ground(ring(*TOWER, 32), 10, 'cap', 'block', tag='tower')
class Dip:
    """the ground beside a slope from a (height za) to b (zb): along its upper half it comes down to it"""
    def __init__(s, a, za, b, zb, w0, w1, g): s.a, s.L = np.array(a, float), np.hypot(*(np.array(b, float) - a)); s.d = (np.array(b, float) - a) / s.L; s.za, s.zb, s.w0, s.w1, s.g = za, zb, w0, w1, g
    def __call__(s, P): q = np.asarray(P) - s.a; t = np.clip(q @ s.d / s.L, 0, 1); o = np.clip((np.abs(q @ [-s.d[1], s.d[0]]) - s.w0) / (s.w1 - s.w0), 0, 1); k = np.clip((t - .22) / .36, 0, 1); return s.g - .85 * (s.g - s.za - (s.zb - s.za) * t) * (k * k * (3 - 2 * k)) * (1 - o * o * (3 - 2 * o))
_a5, _b5 = V3(-36.4, -17.4), V3(-29.2, -14.6); _d5 = unit(_b5 - _a5); _n5 = V3(-_d5[1], _d5[0]); _L5 = np.hypot(*(_b5 - _a5)); _q5 = lambda t, o: _a5 + _d5 * _L5 * t + _n5 * o; DIP = P._p(G.Polygon([_q5(.2, 1.1), _q5(1, 1.1), _q5(1, 4.1), _q5(.2, 4.1)])); P.ground(DIP, Dip(_a5, 3., _b5, 6.5, 1.6, 4.1, 6.5), 'moss', 'block', cuts=[G.LineString([_q5(t, 1), _q5(t, 4.2)]) for t in np.arange(.22, 1, .06)] + [G.LineString([_q5(.2, o), _q5(1, o)]) for o in (1.6, 2.1, 2.6, 3.1, 3.6)])
# steps: you walk a slope, you see stairs. Low walls stand at both sides all the way, and round the head where the stairs are cut into the higher ground
STAIRS = [((-13, 31.5, 0), (-10, 17, TOP), 4), ((-46.2, -3.9, 3), (-38.6, -3.4, 6.5), 3.4), ((-32.4, -10.1, 6.5), (-24.6, -6.4, TOP), 3.4), ((-50.5, 8, 0), (-50.5, -2.2, 3), 3.4), ((-35.65, -17.11, 3), (-29.2, -14.6, 6.5), 2.4)]
class Edge:
    """level with another floor at the nearest place on the line where it ends"""
    def __init__(s, f, line): s.f, s.l = f, line
    def __call__(s, P): return s.f(shapely.get_coordinates(shapely.line_interpolate_point(s.l, shapely.line_locate_point(s.l, shapely.points(np.asarray(P, float))))))
_u, _n9, _e9 = V3(.808, .589), V3(.589, -.808), V3(-21.0, -31.5); _b9 = _e9 + _n9 * 1.15; H9 = float(TOWN(_e9[None])[0]); _a9 = _b9 + _u * (H9 - 3) / np.tan(np.radians(30)); STAIRS.append(((*_a9, 3), (*_b9, H9), 2.4))
LAND9 = P._p(G.Polygon([_b9 - _n9 * 1.35, _b9 + _n9 * 1.2, _b9 + _n9 * 1.2 - _u * 5.8, _b9 - _n9 * 1.35 - _u * 5.8])); _l9 = Edge(TOWN, G.LineString([_b9 - _n9 * 1.36 - _u * 6, _b9 - _n9 * 1.36])); P.ground(LAND9, _l9, 'pave', 'block')
_k = next(k for k, o in enumerate(P.ops) if o['top'] is TOWN); P.ground(P._p(G.Polygon([_b9 - _n9 * o - _u * t for o, t in ((1.3, 2), (1.3, 5.8), (2.6, 5.8), (2.6, 2))])), Max(TOWN, _l9), 'pave', 'block'); P.ops[_k:_k] = [P.ops.pop(), P.ops.pop()][::-1]      # under the town's own floor: only where that leaves a hole beside the tower
PIT = P._p(G.Polygon([(-38.8, -16.0), (-38.8, -19.3), (-36.0, -19.3), (-35.15, -19.3), (-35.15, -16.0)])); P.ground(PIT, 3, 'flag', 'block')      # the sunk landing before the cellar's garden door
STEPS = []
for a, b, w in STAIRS:
    a2, b2 = V3(*a[:2]), V3(*b[:2]); d = unit(b2 - a2); n = V3(-d[1], d[0]); L_ = np.hypot(*(b2 - a2)); f = Max(Line(a2, a[2], b2, b[2]), LOW) if not a[2] else Line(a2, a[2], b2, b[2]); cr = [G.LineString([a2 + d * L_ * t - n * 3, a2 + d * L_ * t + n * 3]) for t in sorted({(z - a[2]) / (b[2] - a[2]) for z in (3, 6.5, 8.4) if a[2] < z < b[2]})]
    if not a[2]: k_ = np.ceil(b[2] / .155); cr += [G.LineString([a2 + d * L_ * j / k_ - n * w / 2, a2 + d * L_ * j / k_ + n * w / 2]) for j in range(1, 6)] + [G.LineString([a2 + n * w * j / 8, a2 + n * w * j / 8 + d * L_ * 5 / k_]) for j in range(-3, 4)]      # the ground there is uneven: the body follows it closely
    P.ground(G.LineString([a2, b2]).buffer(w / 2, cap_style='flat'), f, 'steps', 'block', tag='stairs', cuts=cr); STEPS.append((a2, b2, d, n, L_, f, w, cr))
# houses ---------------------------------------------------------------- x, y, width along the street, depth, turn, floor, wall height, seed, open below
HOUSES = [(-28, -37.4, 9, 7, 12, 3, 7.0, 2, 0), (-38, -38, 9, 7, -6, 3, 6.4, 3, 1), (-47.5, -35.5, 8, 7, -26, 3, 7.4, 4, 0), (-56.5, -30, 8.5, 7, -40, 3, 6.2, 5, 1), (-64, -22, 9, 7, -58, 3, 7.0, 6, 0), (-70.8, -12, 9, 7, -66, 2, 6.6, 7, 0),
    (-29, -22, 8, 6.5, 20, 3, 6.6, 8, 0), (-38.5, -22.5, 8, 6.5, -8, 3, 7.4, 9, 2), (-48.7, -16.5, 7, 6.5, -42, 3, 6.4, 10, 1), (-55.4, -7.6, 8.4, 6.5, -60, 3, 7.2, 11, 1), (-60.5, 1.6, 7.5, 6, -72, 1, 7.6, 12, 0)]
# the two rooms under it all, for the crew that chases
rot = lambda g: np.array([[np.cos(np.radians(g)), -np.sin(np.radians(g))], [np.sin(np.radians(g)), np.cos(np.radians(g))]])
class House:
    """u along the street, v away from it: v = -D/2 is the street front"""
    def __init__(s, x, y, W, D, g, base, h, seed, mode):
        s.c = np.array([x, y], float); s.W, s.D, s.base, s.seed, s.mode = W, D, base, seed, mode; f = s.c + rot(g) @ [0, -D / 2]; b = s.c + rot(g) @ [0, D / 2]; s.g = g if RA.at(f)[1][0] < RA.at(b)[1][0] else g + 180; s.R = rot(s.g)
        s.front = float(TOWN(s.w([[0, -D / 2]]))[0]); s.floor0 = max(s.front, base); e = float(max(TOWN(s.w([[-W / 2, -D / 2], [W / 2, -D / 2]])))); s.top = max(base + h, s.floor0 + 5.7); s.mid = max(e, base) + 3.0 + .25 * (seed % 2)      # mid: where the upper floor starts
    def w(s, uv): return np.asarray(uv, float) @ s.R.T + s.c
    def box(s, u0, u1, v0, v1): return G.Polygon(s.w([(u0, v0), (u1, v0), (u1, v1), (u0, v1)]))
class Vault:
    """the underside of a low arch over a way: `up` clear at its sides, `rise` more in the middle"""
    def __init__(s, o, d, w, f, up, rise): s.o, s.d, s.w, s.f, s.up, s.rise = np.asarray(o, float), unit(np.asarray(d, float)), w, fn(f), up, rise; s.R = (w * w / 4 + rise * rise) / (2 * rise)
    def over(s, u): return s.up + np.sqrt(np.maximum(s.R ** 2 - np.clip(u, -s.w / 2, s.w / 2) ** 2, 0)) - (s.R - s.rise)
    def __call__(s, P): return s.f(P) + s.over((np.asarray(P) - s.o) @ [-s.d[1], s.d[0]])
    def cuts(s, a, b, n=8): m = V3(-s.d[1], s.d[0]); return [G.LineString([s.o + s.d * a + m * u, s.o + s.d * b + m * u]) for u in -np.cos(np.linspace(0, np.pi, n + 1))[1:-1] * s.w / 2]
def way_in(o, d, a, b, w, f, top, up, rise, side='room', cuts=(), mat='flag'):
    """cut a way with an arched head through what stands at o, from a to b metres along d. f its floor, top what the arch springs over"""
    k = Vault(o, d, w, top, up, rise); d = k.d; P.dig(G.LineString([k.o + d * a, k.o + d * b]).buffer(w / 2, cap_style='flat'), f, k, mat, side, tag='open', cuts=k.cuts(a, b) + list(cuts)); return k
H = [House(*q) for q in HOUSES]; T_ = .45
MOUTH = P._p(H[7].box(1.55 - 1.3, 1.55 + 1.42, 3., 4.05).difference(H[7].box(-4, 4, -3.25, 3.25))); PIT = P._p(shapely.unary_union([PIT, MOUTH])); P.ground(MOUTH, 3, 'flag', 'block')      # the landing runs up to that door
# houses that nearly touch are one row: masonry in the wedge between them. Between 6 and 7 a niche stays open to the street
FILL = [(H[0], -1, H[1], 1, 0.), (H[1], -1, H[2], 1, 0.), (H[3], -1, H[4], 1, 0.)]
def corner(h, u, v, k=0): return h.w([[u * h.W / 2, v * h.D / 2]])[0]
def joint(a, b, g, z):
    """fills what is open between house a's side and house b's, from the street front (g metres in) to the back"""
    pa, pb = np.array(a.box(-a.W/2, a.W/2, -a.D/2, a.D/2).exterior.coords)[:4], np.array(b.box(-b.W/2, b.W/2, -b.D/2, b.D/2).exterior.coords)[:4]
    fa, fb = min(((p, q) for p in pa[:2] for q in pb[:2]), key=lambda t: np.hypot(*(t[0] - t[1]))); ba, bb = min(((p, q) for p in pa[2:] for q in pb[2:]), key=lambda t: np.hypot(*(t[0] - t[1])))
    ia, ib = unit(a.c - fa) * .2, unit(b.c - fb) * .2; e = lambda p, q: p + (q - p) * g; q = G.MultiPoint([e(fa, ba), e(fa, ba) + (a.c - fa) * .1, e(fb, bb), e(fb, bb) + (b.c - fb) * .1, ba, ba + (a.c - ba) * .1, bb, bb + (b.c - bb) * .1]).convex_hull; P.add(q, 0, z, 'cap', 'block', tag='fill')
joint(H[0], H[1], 0, 9.2); joint(H[1], H[2], .0, 8.6); joint(H[3], H[4], .0, 7.6); joint(H[7], H[6], .2, 8.6)
for h in H:
    W, D = h.W, h.D; P.add(h.box(-W / 2, W / 2, -D / 2, D / 2), h.base - 3.5, h.top, 'none', 'block', tag='house'); h.open = []; h.fl = TOWN
    if h.mode == 1:                                           # a way through: two arches on the street, a door behind; the ground runs through it
        P.dig(h.box(-W / 2 + T_, W / 2 - T_, -D / 2 + T_, D / 2 - T_), TOWN, h.mid - .25, 'flag', 'room', tag='open', cuts=[c for c in near_A if c.distance(G.Point(h.c)) < 6]); h.back = W * .12 * (-1) ** h.seed; dv = h.R @ [0, 1.]
        for n, u, w in (('front', -W * .235, 2.5), ('front', W * .235, 2.5), ('back', h.back, 2.2)):
            sg = -1 if n == 'front' else 1; o = h.w([[u, sg * D / 2]])[0]; z = float(TOWN(o[None])[0]); a, b = (-.02, T_ + .02) if n == 'front' else (-T_ - .02, .02); way_in(o, dv, a, b, w, TOWN, z, 2.2, .45); h.open.append((n, u, w, z, 2.2, .45))
# cover: plain blocks of stone. In the street they stand out from a house front, elsewhere beside the way
def out_from(h, s, l=1.7, w=1.1): u = s - h.W / 2; return h.box(u - w / 2, u + w / 2, -h.D / 2 - l, -h.D / 2 + .05)
COVER = [out_from(H[0], 2.2), out_from(H[7], 1.4, .8, 2.), out_from(H[2], 1.2, 1.3, 1.5), out_from(H[5], 1.6, .95, 2.), out_from(H[10], 5.6, .85, 2.)] + [P._p(box(x, y, 2.4, 1.1, g)) for x, y, g in ((-1.4, -8.2, -10), (-2.6, 7.4, 20), (-72.55, 7.4, 90), (-53.6, 30.6, 40))]
for q in COVER:                                               # the cart and a man beside it get past every one
    assert min(q.distance(G.LineString([f.side(d, 0)[0] for d in np.arange(0, f.cum[-1], .5)])) for f in (RA, RB)) > 2.98, q.centroid
    P.lift(q, 1.25, 'cap', 'block', tag='cover')
# F2, the gorge's buttresses: they hold the quarry's banks up, and one hides behind them. s along the way: middle, floor, how long, turn, side
BUTTS = [(-15.50, 13.08, 2.8, 65, 1), (-24.62, 7.26, 2.8, 76, -1), (-27.75, 16.76, 2.8, 81, 1), (-37.55, 10.16, 2.8, 69, -1), (-40.30, 20.99, 2.2, 63, 1)]; GFLOOR = strip(RB, 10.6, RB.cum[-1] - 8, bend(-1), bend(1)); BUTT = []
for x, y, l, g, sg in BUTTS:
    d = V3(np.cos(np.radians(g)), np.sin(np.radians(g))) * sg; c = V3(x, y); m = V3(-d[1], d[0]) * .6; c = c + d * max(0, 3.0 - G.Polygon([c - d * l / 2 - m, c - d * l / 2 + m, c]).distance(G.LineString(RB.p))); q = P._p(G.Polygon([c - d * l / 2 - m, c + d * (l / 2 + 1.4) - m, c + d * (l / 2 + 1.4) + m, c - d * l / 2 + m])).intersection(GFLOOR); BUTT.append((q, c, d, l)); assert q.distance(G.LineString(RB.p)) > 2.98; P.lift(q, 1.25, 'cap', 'block', tag='cover')
# F7: broken yard walls across part of the southern rim, from its outer rail or from the inner bank. Their tops are rough: landmarks.py lays the last stones
RIMW = [((-50, 40.2), (-50, 45.6)), ((-20, 35.7), (-20, 41.6)), ((-3, 31.0), (-3, 35.3))]
for a, b in RIMW: P.add(P._p(G.box(a[0] - .6, a[1], a[0] + .6, b[1])).intersection(LAND), -3, 2.3, 'cap', 'block', tag='rimwall')
# F1: a wall in the crew's yard: nobody outside sees who comes back
YWALL = G.box(-71.6, 22.0, -71.0, 31.5); P.add(P._p(YWALL), -1, 3.6, 'cap', 'block', tag='yardwall'); SPAWNS = [(-74.4, 24.6), (-76.2, 25.6), (-76.5, 27.7), (-74.8, 27.9), (-76.3, 29.8)]
# F13: beams stacked in the corner behind the last house, up to the yard's own height: one walks out on them
STACK = P._p(G.Polygon([(-60, -2.6), (-52.6, -2.6), (-52.6, 1.0), (-60, 1.0)])).difference(shapely.unary_union([h.box(-h.W / 2, h.W / 2, -h.D / 2, h.D / 2) for h in H] + [YARD3])); STACK = max(shapely.get_parts(STACK), key=lambda g: g.area); STACK_H = Edge(TOWN, G.LineString([(-66, -.9), (-60, -1.8), (-54, -2.2), (-48.8, -2.2)])); P.add(STACK, -1, STACK_H, 'timber', 'none', tag='timber', cuts=[G.LineString([(x, -3), (x, 2)]) for x in np.arange(-58, -52.5, .75)])
STACK_T = float(max(STACK_H(np.array(STACK.exterior.coords)))) + RAIL; STACK_R = STACK.intersection(G.box(-60, .62, -52.6, 1.)); P.add(STACK_R, -1, STACK_T, 'timber', 'none', tag='timber')      # its front row is higher: nobody walks off it by mistake
# the covered footbridge from house to house
FB = [np.array(H[2].w([[1.2, -3.2]])[0]), np.array(H[8].w([[.4, -3.0]])[0])]; FBZ = (8.5, 10.5); P.add(G.LineString(FB).buffer(1.15, cap_style='flat'), *FBZ, 'none', 'none', tag='fb')
# the town's two gates
GATES2 = [(-41.5, -29.2, 78, 10.4, 6.5, 4.4), (-67, -1, -4, 10.8, 6.5, 1.6)]; POSTS = []
for x, y, g, span, h, b in GATES2:
    d = V3(np.cos(np.radians(g)), np.sin(np.radians(g))) * span / 2; c = V3(x, y)
    for sg in (-1, 1): POSTS.append((*(c + d * sg), g, b + h + .8)); P.add(P._p(box(*(c + d * sg), 1.8, 2.2, g)).difference(H[10].box(H[10].W / 2, H[10].W / 2 + .6, -9, 9)), b - 4, b + h + .8, 'cap', 'block', tag='post')      # flush with the house it leans on
    P.add(G.LineString([c - d, c + d]).buffer(.8, cap_style='flat'), b + h - 1.5, b + h, 'cap', 'block', tag='beam')
# rooms: a floor, a lid, and ways in through a stone porch
def hall(p, q, w): return G.LineString([p, q]).buffer(w / 2, cap_style='flat')
C7 = H[7]; CELLAR = dict(poly=[tuple(q) for q in C7.w([(-3.55, -2.8), (3.55, -2.8), (3.55, 2.8), (-3.55, 2.8)])], floor=3.0, h=2.8); P.dig(CELLAR['poly'], 3.0, 5.8, 'flag', 'room')
UNDER = dict(poly=[(-34.6, 21.3), (-26, 21.3), (-26, 27.5), (-34.6, 27.5)], floor=1.6, h=3.3); P.dig(UNDER['poly'], 1.6, 4.9, 'flag', 'room')
CHEEK = []; DOORS = []                                                    # name, outside point, inside point, width, floor outside, floor inside. o lies on the face of the wall or porch
_f, _b, _l = [C7.w([q])[0] for q in ((.25, -3.25), (1.55, 3.25), (-4, 1.65))]; _fi, _bi, _li = [C7.w([q])[0] for q in ((.25, -.4), (1.55, 2.2), (-2.8, 1.65))]
for room, name, o, i, w, z1, porch in ((0, 'street', _f, _fi, 2.2, 3.0, 0), (0, 'garden', _b, _bi, 2.2, 3.0, 0), (0, 'well', _l, _li, 2.2, 3.0, 0),
        (1, 'gorge', (-30.6, 18.3), (-30.6, 21.6), 2.6, 1.6, 1.2), (1, 'graves', (-29.5, 32.6), (-29.5, 27.3), 2.6, 1.6, 1.6), (1, 'quarry', (-46.6, 24.6), (-34.3, 24.2), 2.6, 1.6, 1.6)):
    o, i = V3(*o), V3(*i); d = unit(i - o); up, rise = (2.15, .42) if room == 0 else (2.3, .5); out = TOWN if room == 0 and name != 'garden' else {'gorge': LOW, 'quarry': LOW}.get(name, Flat(3. if room == 0 else 0)); z0 = float(out(o[None])[0]); L_ = np.hypot(*(i - o)); m = V3(-d[1], d[0]) * w
    f = Blend(out, Flat(z1), o + d * .05, d, L_ - (.35 if porch else .3)); cuts = [G.LineString([o + d * t - m, o + d * t + m]) for t in np.linspace(.05, L_ - .2, max(3, int(L_ / .55)))]
    if porch: P.add(hall(o, i - d * .5, w + 2.2), z0 - 3, z0 + (3.6 if name == 'gorge' else 3.9), 'cap', 'block', tag='porch')
    if z0 > z1 + .05 and not porch:                           # the slope runs on into the room between two low cheeks
        P.add(hall(o + d * .4, i, w), z1 - 1, f, 'flag', 'block', cuts=cuts); CHEEK.append((o, i, d, w, f, cuts))
    k = way_in(o, d, -.02, L_ + .1, w, f, Blend(Flat(z0), Flat(z1), o + d * .05, d, L_ - (.35 if porch else .3)), up, rise, cuts=cuts); DOORS.append(dict(room=room, name=name, o=o, i=i, w=w, z0=z0, z1=z1, up=up + rise, spring=up, rise=rise, d=d, porch=porch, f=f, deep=L_))
for o, i, d, w, f, cuts in CHEEK:
    m = V3(-d[1], d[0])
    for sg in (-1, 1): q = P._p(G.Polygon([o + d * .44 + m * sg * w / 2, i - d * .25 + m * sg * w / 2, i - d * .25 + m * sg * (w / 2 + .3), o + d * .44 + m * sg * (w / 2 + .3)])).intersection(P._p(G.Polygon(CELLAR['poly']))); P.add(q, 2, Up(f, RAIL), 'cap', 'block', tag='cheek', cuts=cuts)
for d_ in DOORS:                                              # nothing before a door, and the way in reaches the room
    k_ = hall(d_['o'] - d_['d'] * 1.5, d_['o'], d_['w'] - .1); assert all(q.distance(k_) > .3 for q in COVER), d_['name']; assert G.Polygon((CELLAR, UNDER)[d_['room']]['poly']).distance(G.Point(d_['i'])) < .02, d_['name']
# observatory: two pieces of its wall on each side, with tall windows
DRUM = [(172, 204, [180, 196]), (246, 306, [255, 273, 291])]
DRUMS = shapely.unary_union([G.Polygon(np.r_[ring(0, 0, 14.35, 20, a0=a, a1=b), ring(0, 0, 12.85, 20, a0=a, a1=b)[::-1]]) for a, b, _ in DRUM]); DRUMS = DRUMS.union(A.rotate(DRUMS, 180, origin=(0, 0)))      # both halves' pieces
for a0, a1, wins in DRUM:
    ringwall((0, 0), 13.6, 1.5, a0, a1, 9.2, 15.6, mat='cap', side='block', n=20)
    for a in wins: ringwall((0, 0), 13.6, 1.9, a - 3.4, a + 3.4, TOP + RAIL, 14.3, kind='dig', n=5, mat='cap', side='room', tag='open')
# stone things in the open
WALLS = [([(-49.5, 34.6), (-46, 33.4), (-41, 34.4)], 0, 2.4), ([(-41.8, 27.7), (-36.3, 30.6), (-30.2, 31.5)], 0, 8.8)]      # the second keeps people off the tomb's roof
for q, b, t in WALLS: P.add(G.LineString(smooth(q)).buffer(.42, cap_style='flat'), b - 3, t, 'cap', 'block')
RUIN = House(-8.9, -31.3, 7.2, 5.4, 8, 3, 4.6, 5, 3); RUIN.top = 7.6; _t = .7; RW_, RD_ = RUIN.W / 2, RUIN.D / 2
def ruinwalls():
    W, D = 2 * RW_, 2 * RD_; full = G.box(-W/2, -D/2, W/2, D/2).difference(G.box(-W/2 + _t, -D/2 + _t, W/2 - _t, D/2 - _t)); return full.difference(G.box(-1.7, D/2 - 1.2, 1.3, D/2 + .5)).difference(G.box(-W/2 - .5, -1.2, -W/2 + 1.2, 1.2)).difference(G.box(W/2 - 1.2, -.3, W/2 + .5, 1.6))
RW = ruinwalls(); RUIN_HIGH = ((-RW_, -RW_ + _t, -RD_, -1.2), (-RW_, -RW_ + 2.1, -RD_, -RD_ + _t))
for g_ in RW.geoms if hasattr(RW, 'geoms') else [RW]: P.add(G.Polygon(RUIN.w(np.array(g_.exterior.coords))), 2, 5.6, 'cap', 'block', tag='ruin')
for q in RUIN_HIGH: P.add(RUIN.box(*q), 2, 7.6, 'cap', 'block', tag='ruin')
TOMB = (-38, 35.6, 7, 6, 10, 0, 4.4); _r = rot(10); ARCHES = [(k['o'], k['d'], k['w'] / 2 + 1.1, k['z0'] + 3.92) for k in DOORS if k['porch']] + [(k['o'], k['d'], 5., 6.6) for k in DOORS if k['room'] == 0 and k['name'] == 'garden'] + [(V3(-38, 35.6) + _r @ [0, -3.], _r @ [0, 1.], 3.5, 4.42), (V3(-38, 35.6) + _r @ [3.5, 0.], _r @ [-1., 0], 3., 4.42)];      # fronts whose stones are laid round an arch
P.add(box(-38, 35.6, 7, 6, 10), -1, 4.4, 'cap', 'block', tag='tomb')
# garden beds: hedges, straight and flat on top
HEDGE = [(-39.75, -12.59, 4.85, 1.1, 14, 2.4), (-39.2, -9.08, 6, 1.1, 14, 2.4), (-26.4, 21.6, 7, 1.1, -14, 2.4), (-25.6, 24.6, 7, 1.1, -14, 2.4)]
# landmarks.py clips them to a soft shape: they stand on the ground as it lies, so they are no part of the plan
PILLARS = [(-28.8 + 4.2 * np.cos(np.radians(a)), -.8 + 4.2 * np.sin(np.radians(a))) for a in (105, 153, 201, 249, 297)]
for k_, q_ in enumerate(PILLARS):                               # each stands whole on the terrace, none looks out through its wall
    while not TERR.buffer(-.05).contains(G.Point(q_).buffer(.72)): q_ = (q_[0] + (-28.8 - q_[0]) * .02, q_[1] + (-.8 - q_[1]) * .02)
    PILLARS[k_] = q_
PILLAR_H = [2.6, 3.4, 4.6, 2.4, 3.8]
for (x, y), h in zip(PILLARS, PILLAR_H): P.lift(ring(x, y, .6, 18), h, 'none', 'none', tag='pillar')
def graves(x, y, W, D, deg, seed):
    rr = np.random.default_rng(seed); a = np.radians(deg); out = []
    for i in np.arange(-W/2, W/2, 2.3):
        for j in np.arange(-D/2, D/2, 3.3):
            if rr.uniform() < .18: continue
            u, v = i + rr.uniform(-.25, .25), j + rr.uniform(-.3, .3); out.append((x + u*np.cos(a) - v*np.sin(a), y + u*np.sin(a) + v*np.cos(a), deg + rr.uniform(-6, 6), rr.integers(0, 4)))
    return out
# bridges over the gorge: flush with the ground at both ends, a little higher in the middle
class Arc:
    def __init__(s, p, a, q, b, up): s.p, s.q, s.a, s.b, s.up = np.array(p, float), np.array(q, float), a, b, up; s.L = np.hypot(*(s.q - s.p)); s.d = (s.q - s.p) / s.L
    def __call__(s, P): t = np.clip(((np.asarray(P) - s.p) @ s.d) / s.L, 0, 1); return s.a + (s.b - s.a) * t + s.up * np.sin(np.pi * t)
GSTRIP = strip(RB, 10.6, RB.cum[-1] - 8, bend(-1), bend(1)); BRIDGES = []; UPPER = shapely.unary_union([TERR, PLAT, GARDEN2])
for p, a, q, b, w in (((-22.6, 3.2), TOP, (-27.9, 20.4), 8.4, 2.4), ((-31.8, 4.4), TOP, (-40.2, 24), 6.5, 2.4)):
    l = G.LineString([p, q]).intersection(GSTRIP); p, q = np.array(l.coords)[[0, -1]]; d = unit(q - p); BRIDGES.append((p - d * .35, q + d * .35, Arc(p + d * .9, a, q - d * .9, b, .6), w))
BWAY = shapely.unary_union([G.LineString([p - f.d * 1.2, q + f.d * 1.2]).buffer(w / 2 + .16, cap_style='flat') for p, q, f, w in BRIDGES])
# ---- low walls: along every edge that must not be walked over by mistake, and where a way sinks into the ground beside it
beside = lambda f, d0, d1, sg, o: strip(f, d0, d1, lambda d: sg * (o(d) - .1), lambda d: sg * (o(d) + .55))
SWAY = shapely.unary_union([G.LineString([a2, b2]).buffer(w / 2, cap_style='flat') for a2, b2, d, n, L_, f, w, cr in STEPS]); BLOCKS = shapely.unary_union([h.box(-h.W / 2, h.W / 2, -h.D / 2, h.D / 2) for h in H] + [G.Polygon(ring(*TOWER, 32)), DRUMS] + [P._p(box(x, y, 1.8, 2.2, g)) for x, y, g, z in POSTS] + [P._p(ring(x, y, .6, 18)) for x, y in PILLARS])
EDGE = LAND.difference(LAND.buffer(-.55, join_style='mitre'))
JUMP = [strip(RB, 30.5, 33.5, 5, 8), strip(RB, 24.5, 27.5, -8, -5)]       # gaps one drops into the gorge through
low = [beside(RA, 11.5, 27, sg, lambda d: 3.75).intersection(TERR).difference(strip(RA, 10, 40, -3.75, 3.75)) for sg in (-1, 1)] + [strip(RB, 9.4, 45, lambda d: bend(sg)(d) - sg * .1, lambda d: bend(sg)(d) + sg * .55).intersection(UPPER if sg > 0 else UPPER.difference(PLAT.difference(GARDEN2).difference(G.box(-30, 0, 0, 40)))).difference(GSTRIP).difference(shapely.unary_union(JUMP)) for sg in (-1, 1)]
low.append(YARD3.intersection(G.Polygon([(-78, -.9), (-72, -1.25), (-72, .4), (-78, .4)]))); low.append(PIT.buffer(.4, join_style='mitre').difference(PIT))
low.append(P._p(G.Polygon([(-35.4, -19.0), (-33.7, -18.2), (-33.0, -20.3), (-35.2, -21.2)])).intersection(PLAT).difference(PIT))      # no blind slot between the landing's wall and the houses
low.append(P._p(G.Polygon([_b9 + _n9 * 1.2 + _u * .05, _b9 + _n9 * 1.6 + _u * .05, _b9 + _n9 * 1.6 - _u * 5, _b9 + _n9 * 1.2 - _u * 5])).intersection(YARD3))      # beside the ruin stair's landing
low.append(P._p(G.Polygon([(-21.15, 3.22), (-20.4, 3.02), (-20.3, 3.52), (-21.15, 3.84)])).intersection(TERR))      # a blunt end by the bridge
low.append(G.box(-52.61, -2.2, -52.2, 1.0))      # the wall between the stacked beams and the stairs stays as high as there
LOWS = shapely.unary_union(low[:-1]).difference(shapely.unary_union([SWAY, BLOCKS, BWAY, G.box(-22.6, 2.6, -21.15, 3.8)])); LOWS = P._p(LOWS.buffer(-.19, join_style='mitre').buffer(.19, join_style='mitre').intersection(LOWS)); P.add(low[-1], -1, STACK_T, 'cap', 'block', tag='rail')      # without tails and swallowtails
P.lift(EDGE.difference(BLOCKS), RAIL, 'cap', 'cliff', one=True, tag='rail'); P.lift(LOWS, RAIL, 'cap', 'block', tag='rail'); done = shapely.unary_union([LOWS, SWAY, BLOCKS, PIT, low[-1]])
P.add(P._p(G.Polygon([(-7.3, 10.2), (-5.7, 9.5), (-4.95, 9.9), (-4.8, 12.6), (-8.0, 11.4)])).intersection(TERR).difference(BLOCKS), -1, TOP + RAIL, 'cap', 'block', tag='rail')      # nor between the low wall's end and the observatory
for a2, b2, d, n, L_, f, w, cr in STEPS:                      # beside the stairs: the wall's top follows the higher of the stairs and the ground
    for sg in (-1, 1): q = P._p(G.Polygon([a2 + n * sg * w / 2, b2 + n * sg * w / 2, b2 + n * sg * (w / 2 + .4), a2 + n * sg * (w / 2 + .4)])).difference(done); done = done.union(q); P.put('rail', q, f, None, 'cap', 'block', tag='rail', cuts=cr)
for p, q, f, w in BRIDGES:
    m = f.d @ [[0, 1], [-1, 0]]; c = [G.LineString([p + f.d * t - m * 2, p + f.d * t + m * 2]) for t in [*np.linspace(0, np.hypot(*(q - p)), 13)[1:-1], 1.25, np.hypot(*(q - p)) - 1.25]]; P.add(G.LineString([p, q]).buffer(w / 2, cap_style='flat'), Up(f, -.3), f, 'plank', 'plank', tag='bridge', cuts=c)
if __name__ == '__main__':
    import time; t = time.time(); P.build(); S = P.solid(); print(len(S), 'triangles', round(time.time() - t, 1), 's')
