"""Valla ("the valley"): where everything is. A deep canyon of pale tuff that people have dug their houses into. No lanes: a chain of courts, and the two ways of the cart cross in the gorge, one over the bridge and one under it.
One crew's half (x < 0); the other is the same turned half round. Game metres: x east, z south (the plan's y), heights as in the game. Everything shared with the other maps is in tools/ring/base.py."""
from base import *
MID, GOR, HIGH, HOME, WALK = 0., -2.3, 2.6, 1.5, 3.4      # the round and the tree court; the gorge, the alcove and the cones; the bridge and the gardens; base; the ledge round the middle
BASE, BR = (-73., 3.), 11.
over = Way([(0, 0), (-12, -8.4), (-20.5, -16.5), (-28, -17.5), (-33.4, -11.8), (-42.4, 2), (-47.4, 10.2), (-52, 18.2), (-58.6, 17.6), (-66, 10.6), (-71.2, 5)], [((-28.6, -17.2), MID), ((-38.6, -3.8), HIGH), ((-60.4, 16.0), HIGH), ((-65.6, 11.0), HOME)], 3.2)
under = Way([(0, 0), (-8.4, 10.6), (-14.4, 17.6), (-22, 22), (-30.6, 19.2), (-36.6, 10.8), (-42.4, 2), (-47.4, -6.4), (-50.4, -13.2), (-53.6, -17.8), (-57.6, -17.8), (-61.2, -12.8), (-66.4, -5.2), (-71.4, 1.6)], [((-10.4, 13.0), MID), ((-18.2, 20.2), GOR), ((-57.0, -17.8), GOR), ((-66.0, -5.8), HOME)], 3.2)
O1, O2, O3, O4 = (where(over, q) for q in ((-28.6, -17.2), (-38.6, -3.8), (-60.4, 16.0), (-65.6, 11.0)))
D1, D2, D3, D4 = (where(under, q) for q in ((-10.4, 13.0), (-18.2, 20.2), (-57.0, -17.8), (-66.0, -5.8)))
# ---- where one can go: the courts first, their walls worn by water -------------------------------------------------------------------
def worn(p, much, *seed):
    """an outline as the river left it: pushed outwards here and there, never in"""
    p = P._p(p); L = p.exterior; r = rng('worn', *seed); d = np.arange(0, L.length, 1.1); q = np.array([L.interpolate(s).coords[0] for s in d]); t = np.roll(q, -1, 0) - np.roll(q, 1, 0); t /= np.hypot(*t.T)[:, None]; n = np.c_[t[:, 1], -t[:, 0]]; n = n if p.contains(G.Point(q[0] - n[0] * .1)) else -n
    a = d / L.length * 2 * np.pi; w = sum(np.sin(a * k + r.uniform(0, 6.3)) / k ** .5 for k in (3, 5, 8, 13)); w = (w - w.min()) / np.ptp(w); return P._p(G.Polygon(q + n * (w * much)[:, None]).buffer(0))
def oval(x, y, a, b, deg=0): return A.rotate(A.scale(disc(1, 48), a, b), deg) if (x, y) == (0, 0) else A.translate(A.rotate(A.scale(disc(1, 48), a, b, origin=(0, 0)), deg, origin=(0, 0)), x, y)
FRONTS = []
def cut_flat(p, c, deg, w, back=.5, tag='home'):
    """a flat front cut into the wall that one meets from c in this direction: people live behind it"""
    c = V3(*c); d = V3(np.cos(np.radians(deg)), np.sin(np.radians(deg))); t = V3(-d[1], d[0]); hit = [G.LineString([c + t * o, c + t * o + d * 60]).intersection(p.boundary) for o in np.linspace(-w / 2, w / 2, 7)]; far = max(np.hypot(*(np.array(q.coords[0]) - c - t * o)) for h, o in zip(hit, np.linspace(-w / 2, w / 2, 7)) for q in [min(getattr(h, 'geoms', [h]), key=lambda k: k.distance(G.Point(c)))]) + back
    FRONTS.append(dict(o=c + d * far, n=-d, t=t, w=w, tag=tag)); return P._p(p.union(G.Polygon([c + t * w / 2, c + t * w / 2 + d * far, c - t * w / 2 + d * far, c - t * w / 2])))
ROUND = worn(disc(15.6, 60), 1.4, 1)
TREE = worn(oval(-23.4, -20.4, 8.4, 11.2, 12), 1.0, 2)
ALCOVE = worn(G.Polygon([(-18.4, 14.6), (-31.0, 12.6), (-34.6, 17.4), (-34.4, 27.6), (-28, 31.0), (-19.0, 30.2), (-16.8, 24.4)]).buffer(-2).buffer(2), .8, 3)
GORGE = worn(oval(-42.4, 2, 9.0, 12.6), .9, 4)
CONES = worn(G.Polygon([(-46.4, -13), (-46.8, -27), (-52.6, -32.6), (-59.6, -29.4), (-61.2, -18), (-55.4, -10.6)]).buffer(-3).buffer(3), 1.0, 5)
GARDEN = worn(G.Polygon([(-44.6, 13.6), (-44.8, 27.4), (-52, 30.6), (-58.6, 27.4), (-60.6, 16.6), (-55, 10.4)]).buffer(-2.5).buffer(2.5), .8, 6)
CAMP = worn(oval(*BASE, 9.8, 11.6), .8, 7)
TREE = cut_flat(cut_flat(TREE, (-23.4, -20.4), 262, 9.0), (-24, -21), 340, 6); ALCOVE = cut_flat(cut_flat(ALCOVE, (-26, 21), 90, 12, tag='village'), (-26, 23.5), 6, 6)
CONES = cut_flat(CONES, (-54, -21), 262, 7.5); GARDEN = cut_flat(GARDEN, (-52, 20), 96, 9); CAMP = cut_flat(cut_flat(CAMP, BASE, 180, 9), BASE, 262, 6)
# the ways between them
R1, R2, R3 = strip(over, 0, O1 + 8, -4.7, 4.7), strip(over, O1, O2 + 2, -4.7, 4.7), strip(over, O2, over.cum[-1] - 4, -4.7, 4.7); Q1, Q2 = strip(under, 0, D3 + 2, -4.7, 4.7), strip(under, D3 - 1, under.cum[-1] - 4, -4.7, 4.7)
LINK_ = [(-22.6, 15.6, GOR), (-22.8, 11.8, GOR), (-24.2, 5.4, -1.2), (-24.6, -2.6, MID), (-23.4, -11, MID)]; NORTH_ = [(-28.6, -25.2, MID), (-31.6, -26.2, MID), (-38.4, -28.0, -1.1), (-45.4, -25.4, GOR), (-48.4, -24.4, GOR)]; SOUTH_ = [(-32.8, 24.6, GOR), (-35.6, 25.4, GOR), (-39.8, 26.2, .2), (-43.6, 25.0, HIGH), (-47, 24.0, HIGH)]; BURROW_ = [(-64.6, 2.6, HOME), (-62.4, 2.4, HOME), (-57.6, 1.2, .2), (-52.8, 1.0, GOR), (-49, 1.0, GOR)]
LINK, NORTH, SOUTH, BURROW = (Along(q) for q in (LINK_, NORTH_, SOUTH_, BURROW_)); lane = lambda f, w: P._p(f.poly(w))
LK, NO, SO, BU = lane(LINK, 6), lane(NORTH, 4.8), lane(SOUTH, 4.6), lane(BURROW, 4.2)
DEN_N, DEN_S = worn(oval(-38.2, -29.4, 5.0, 4.0), .5, 8), worn(oval(-39.6, 27.8, 3.8, 3.4), .4, 9)      # rooms dug where the two side ways are longest
SKY = U(ROUND, TREE, ALCOVE, GORGE, CONES, GARDEN, CAMP, R1, R2, R3, Q1, Q2, LK); SKY = P._p(SKY.buffer(1.1).buffer(-1.1)); SKY = P._p(G.Polygon(max(shapely.get_parts(SKY), key=lambda q: q.area).exterior, [h for h in max(shapely.get_parts(SKY), key=lambda q: q.area).interiors if G.Polygon(h).area > 6]))      # open to the sky
OPEN = SKY; DUG = U(NO, SO, BU, DEN_N, DEN_S)
ROOMS = (G.box(-77.5, -36.5, -67.0, -27.5), G.box(-76.5, 26.0, -66.5, 34.5)); LAND = P._p(both(U(U(SKY, DUG).buffer(11, quad_segs=4), *[q.buffer(3) for q in ROOMS])).buffer(4).buffer(-4).simplify(.5)); LAND = P._p(G.Polygon(LAND.exterior if LAND.geom_type == 'Polygon' else max(shapely.get_parts(LAND), key=lambda q: q.area).exterior))
# ---- the rock: in steps, higher the further from the river ------------------------------------------------------------------------------
def rock():
    r = rng('rock'); S = both(SKY); T1, T2 = worn_all(S.buffer(3.6), 11), worn_all(S.buffer(7.6), 12)
    cuts = [G.LineString([(0, -60), (0, 60)])] + [G.LineString([rad(a, 14), rad(a, 110)]) for a in (108, 131, 152, 173, 196, 218, 240, 256)]
    for i, (g, h0) in enumerate(((LAND, 19.5), (T2.intersection(LAND), 14.6), (T1.intersection(LAND), 10.4))):
        net = shapely.unary_union([shapely.boundary(g)] + cuts, grid_size=.002)
        for f in sorted((f for f in shapely.get_parts(shapely.polygonize([net])) if f.representative_point().within(g) and f.representative_point().x < 0 and f.area > .3), key=lambda f: (round(f.centroid.x), f.centroid.y)):
            m = np.degrees(np.arctan2(f.centroid.y, f.centroid.x)) % 360; k = 0 if f.bounds[2] > -.02 else [.0, 1.3, -.9, 1.8, .4, -1.2, 1.1, -.4, .7][int(np.searchsorted([108, 131, 152, 173, 196, 218, 240, 256], m))]
            P.ground(f, h0 + k * (1 + .4 * (2 - i)), 'top', 'rock', tag=f'rock{i}')
def worn_all(g, s): return alike(P._p(shapely.unary_union([worn(G.Polygon(q.exterior), 1.2, s) for q in shapely.get_parts(g) if q.geom_type == 'Polygon'])).buffer(1).buffer(-1).simplify(.15))
def alike(g, near=9.):
    """an outline that crosses the line between the halves at places which are each other's turned: bent there, over `near` metres, to the middle of what both halves have"""
    H = P._p(g.intersection(HALF)); cut = sorted(q for l in shapely.get_parts(H.boundary.intersection(G.box(-.001, -70, .001, 70))) for q in (l.bounds[1], l.bounds[3]) if abs(q) < 69); up, dn = [q for q in cut if q > 0], [-q for q in cut if q < 0][::-1]
    if not (len(up) == len(dn) == 2 or len(up) == len(dn) == 1): raise SystemExit(f'the seam is crossed {len(up)} and {len(dn)} times')
    to = {}
    for a, b in zip(up, dn): to[a] = (a + b) / 2; to[-b] = -(a + b) / 2
    def move(q):
        q = np.array(q, float); k = np.array(sorted(to)); d = np.array([to[v] - v for v in k]); w = np.clip(1 - abs(q[:, 0]) / near, 0, 1); w = w * w * (3 - 2 * w); q[:, 1] += np.interp(q[:, 1], k, d) * w; q[:, 0][abs(q[:, 0]) < .002] = 0; return q
    H = shapely.transform(shapely.segmentize(H, 1.5), move); return P._p(both(H).buffer(.003).buffer(-.003))
rock()
# ---- floors: one soft piece of ground, as wind and water lay it. The ways and the courts have their heights, everything between is drawn over them like a skin -------------
E0, E1 = (f(s for s in np.arange(O1, O3, .1) if GORGE.contains(G.Point(over.pt(s)))) for f in (min, max))       # where the bridge begins and ends
UP2 = P._p(U(strip(over, O1 + 3, E0 + 1, -4.7, 4.7), strip(over, E1 - 1, O3, -4.7, 4.7), GARDEN).intersection(SKY).difference(U(GORGE, TREE, strip(under, D2, D3, -4.7, 4.7), ALCOVE)))       # what lies high beside the gorge: there the ground breaks off
UP2 = P._p(U(*[q for q in shapely.get_parts(UP2) if q.area > 2]))
class Ground:
    """heights on a grid of half metres, soft between the places where they are given"""
    S = .5; X0, Y0 = -92., -46.
    def __init__(s):
        from scipy.sparse import coo_matrix; from scipy.sparse.linalg import spsolve; from scipy.ndimage import distance_transform_edt as edt
        nx, ny = int(94 / s.S), int(92 / s.S); X, Y = np.meshgrid(s.X0 + np.arange(nx) * s.S, s.Y0 + np.arange(ny) * s.S, indexing='ij'); Q = np.c_[X.ravel(), Y.ravel()]; inside = lambda g: shapely.contains_xy(g, Q[:, 0], Q[:, 1])
        all_ = both(SKY); dom = inside(all_.buffer(.8)); hi = inside(UP2.buffer(.02)); lo = inside(P._p(U(GORGE, strip(under, D2 + 2, D3 - 2, -4.7, 4.7)).intersection(SKY))) & ~hi; fix = np.full(len(Q), np.nan); ways = shapely.unary_union([G.LineString(f.p) for f in (over, under)]).buffer(6.5)
        for g, h in ((ROUND, MID), (TREE, MID), (ALCOVE, GOR), (GORGE, GOR), (CONES, GOR), (GARDEN, HIGH), (CAMP, HOME)): fix[inside(g.buffer(-1.0 if g is not GORGE else 0).difference(ways) if g is not GORGE else g)] = h
        fix[inside(LK.intersection(G.box(-40, -20, 0, -.6)))] = MID; fix[inside(LK.intersection(G.box(-40, 11.4, 0, 30)))] = GOR
        for f, bridge in ((under, None), (over, (E0, E1))):
            d, D = f.at(Q); d = f.cum[0] + d if False else d; k = (D < (4.9 if bridge else 3.7)) & (~lo if bridge else ~hi); fix[k] = np.interp(d[k], f.cum, f.h)
        for q, h in (((-55.4, -30.8), GOR), ((-59.2, -24.6), GOR), ((-55.6, 28.6), HIGH), ((-58.6, 22.4), HIGH)): fix[(np.hypot(*(Q - q).T) < 2.4)] = h
        for f in (NORTH, SOUTH, BURROW, BACK):
            for q, h in ((f.pt(0), f.h[0]), (f.pt(f.cum[-1]), f.h[-1]))[:1 if f is BACK else 2]: fix[(np.hypot(*(Q - q).T) < 2.6) & np.isnan(fix)] = h
        fix[inside(G.box(-.6, -40, 3, 40))] = MID; free = dom & np.isnan(fix); idx = np.full(len(Q), -1); idx[free] = np.arange(free.sum()); known = dom & ~np.isnan(fix); R, C_, V, b, D_ = [], [], [], np.zeros(free.sum()), np.zeros(free.sum()); N = np.arange(len(Q)).reshape(nx, ny)
        for a, c in ((N[1:], N[:-1]), (N[:-1], N[1:]), (N[:, 1:], N[:, :-1]), (N[:, :-1], N[:, 1:])):
            a, c = a.ravel(), c.ravel(); k = free[a] & dom[c] & ~(hi[a] & lo[c]) & ~(lo[a] & hi[c]); a, c = a[k], c[k]; np.add.at(D_, idx[a], 1); f = free[c]; R.append(idx[a[f]]); C_.append(idx[c[f]]); V.append(-np.ones(f.sum())); np.add.at(b, idx[a[~f]], fix[c[~f]])
        n = len(D_); D_[D_ == 0] = 1; M = coo_matrix((np.concatenate(V + [D_]), (np.concatenate(R + [np.arange(n)]), np.concatenate(C_ + [np.arange(n)]))), shape=(n, n)).tocsr(); h = fix.copy(); h[free] = spsolve(M, b); s.raw = h
        shape = lambda v: v.reshape(nx, ny); out = []
        for bad in (~dom | hi & (edt(~shape(lo)).ravel() * s.S < 1.6), ~dom | lo): B = shape(bad | np.isnan(h)); i = edt(B, return_distances=False, return_indices=True); out.append(shape(h)[tuple(i)])
        s.low, s.high = out
    def of(s, F):
        def f(Q):
            Q = np.asarray(Q, float); u = np.clip((Q[:, 0] - s.X0) / s.S, 0, F.shape[0] - 1.001); v = np.clip((Q[:, 1] - s.Y0) / s.S, 0, F.shape[1] - 1.001); i, j = u.astype(int), v.astype(int); a, b = u - i, v - j; return (F[i, j] * (1 - a) + F[i + 1, j] * a) * (1 - b) + (F[i, j + 1] * (1 - a) + F[i + 1, j + 1] * a) * b
        return f
BACK_ = [(-23.8, -3.4, MID), (-21.4, -3.2, MID), (-19.6, -2.0, MID), (-19.0, .4, .5), (-18.9, 4.6, 2.9), (-17.4, 6.5, WALK), (-14.2, 6.0, WALK)]; BACK = Along(BACK_); BACK.h = np.interp(BACK.cum, [2.6, 3.4, BACK.cum[-1] - 5.0, BACK.cum[-1] - 4.2], [MID, MID + .12, WALK - .12, WALK])
class Soft(Along):
    """one even climb all the way across: measured along the middle alone it is steep on the inner side of a bend, and one gets stuck there"""
    def __call__(s, Q): q = np.atleast_2d(Q); w = np.exp(-((q[:, None] - s.even) ** 2).sum(-1) / 2 / .95 ** 2) + 1e-30; return (w * s.eh).sum(1) / w.sum(1)
BACK.__class__ = Soft; _d = np.arange(-3, BACK.cum[-1] + 3, .1); BACK.eh = np.interp(_d, BACK.cum, BACK.h); BACK.even = np.array([BACK.pt(np.clip(d, 0, BACK.cum[-1])) + min(d, 0) * unit(BACK.p[1] - BACK.p[0]) + max(d - BACK.cum[-1], 0) * unit(BACK.p[-1] - BACK.p[-2]) for d in _d])
GND = Ground(); FL, FH = GND.of(GND.low), GND.of(GND.high); x0, y0, x1, y1 = SKY.bounds
NET = [c for c in [G.LineString([(x, y0 - 1), (x, y1 + 1)]).intersection(SKY) for x in np.arange(np.ceil(x0), x1, 1.)] + [G.LineString([(x0 - 1, y), (x1 + 1, y)]).intersection(SKY) for y in np.arange(np.ceil(y0), y1, 1.)] if not c.is_empty]
def lay(g, mat):
    g = P._p(g).intersection(SKY); g.is_empty or P.ground(g, FL, mat, 'rock'); h = g.intersection(UP2); h.is_empty or P.ground(h, FH, mat, 'rock')
P.ground(SKY, FL, 'sand', 'rock', cuts=NET); P.ground(UP2, FH, 'sand', 'rock')
lay(GORGE, 'bed'); lay(P._p(TREE).buffer(-.5), 'green'); lay(P._p(GARDEN).buffer(-.5), 'green'); lay(ALCOVE.buffer(-.4), 'yard'); lay(CAMP.buffer(-.6), 'yard')
lay(U(*[strip(f, a, b, -2.5, 2.5) for f, a, b in ((over, 0, E0 + .5), (over, E1 - .5, over.cum[-1] - 1), (under, 0, under.cum[-1] - 1))]).difference(GORGE), 'track')
# ---- what is dug: two side ways with a room in each, the burrow out of the base, the stair behind the ledge -------------------------------------
for f, g, up in ((NORTH, NO, 2.9), (SOUTH, SO, 2.9), (BURROW, BU, 2.9), (NORTH, DEN_N, 3.5), (SOUTH, DEN_S, 3.4)): P.dig(g.difference(SKY), f, Up(f, up), 'cave', 'cave', cuts=f.cuts(12))
rail = lambda g, h, mat='slab', **k: P.put('rail', g, h, None, mat, 'rail', **k)
# the bridge: a road of the old world, laid over the gorge long before anybody lived here
DECK = strip(over, E0 - 3, E1 + 3, -3.9, 3.9).intersection(GORGE); STAIR = Along([(-34.7, 6.2, GOR), (-35.0, -.6, 2.6)])
STEP = P._p(U(*[G.MultiPoint([STAIR.side(a, -1.1)[0], STAIR.side(b, -1.1)[0], STAIR.side(a, 5.4)[0], STAIR.side(b, 5.4)[0]]).convex_hull for a, b in zip(np.arange(.0, STAIR.cum[-1], .5), np.arange(.5, STAIR.cum[-1] + .5, .5))])).intersection(SKY).difference(DECK)
P.ground(P._p(STEP.buffer(.45)).intersection(DECK), Up(over, -.5), 'sand', 'rock'); TOP = P._p(G.box(-37.5, -7, -31, -.6).intersection(GORGE.union(SKY)).difference(U(DECK, STEP))); P.ground(TOP, lambda Q: (lambda w, Q: 2.6 * (1 - w) + over(Q) * w)(np.clip((-.6 - np.asarray(Q, float)[:, 1]) / 1.5, 0, 1), Q), 'sand', 'rock')      # the stair leans on a wall under the bridge, and ends beside the road, level with it
P.ground(STEP, STAIR, 'steps', 'rock', cuts=STAIR.cuts(8, .6)); [P.ground(q, over, 'sand', 'rock') for q in shapely.get_parts(P._p(GORGE.difference(U(DECK, STEP, TOP)))) if q.area < 6]        # no hole between stair and bridge
P.add(DECK, Up(over, -.5), over, 'road', 'deck', cuts=ribs(over, 5, E0 - 3, O2 + 1))
STAIRS = [((-34.7, 6.2), GOR, (-35.0, -.6), 2.6, 2.2)]
gap = lambda d: abs(d - (E0 + E1) / 2 - 1.5) < 1.3
for sgn in (-1, 1):
    ds = np.arange(E0 - 1.5, E1 + 1.5, .5); free = [d for d in ds if not gap(d)]
    keep = [strip(over, a, a + .5, sgn * 3.6, sgn * 3.9) for a in free]; g = P._p(U(*keep)).intersection(DECK); g = g.difference(P._p(STAIR.poly(3.4)).buffer(.6)) if g.intersects(STEP.buffer(.4)) else g; g = P._p(g.difference(TOP.buffer(.6))); P.put('add', g, Up(over, 1.1), Up(over, -.2), 'deck', 'rail')
# the ledge round the middle: a stair up along the wall, a gallery, and a way through the rock behind it
flush = lambda g: P._p(max(shapely.get_parts(P._p(g).intersection(both(SKY))), key=lambda q: q.area)); SHELF = flush(sector(12.4, 19.5, 146, 168, 9)); RISE = flush(sector(12.9, 19.5, 168, 193, 12)); CLIMB = Turn((168, WALK), (191.5, MID))
P.ground(RISE, CLIMB, 'steps', 'rock', cuts=[G.LineString([rad(a, 12), rad(a, 19.6)]) for a in np.arange(169, 193, 1.5)])
P.add(SHELF, WALK - .5, WALK, 'slab', 'deck'); PILLARS = [rad(a, 13.0) for a in (147.8, 157.5, 167.0)]
for q in PILLARS: P.add(G.Point(q).buffer(.42, quad_segs=3), MID - .2, WALK - .4, 'slab', 'column')
P.add(sector(12.4, 12.7, 146, 163.5, 9), WALK - .1, WALK + 1.1, 'slab', 'rail'); P.add(sector(12.4, 14.6, 146, 147.3, 3), WALK - .1, WALK + 1.1, 'slab', 'rail')
BK = lane(BACK, 2.4); P.dig(BK.difference(SKY), BACK, Up(BACK, 2.7), 'steps', 'cave', cuts=BACK.cuts(3.2, .5))
# ---- the one thing that is there once only: from the village by the gorge under the rock to the green court of the others, dug by the two households at its ends -----------------------
PORCH = 2.3, 2.6, .7                                          # how wide, how high, how deep the hole behind each of its two doors
PASS_A, PASS_B = dict(f=FRONTS[2], u=-4., floor=GOR), dict(f=FRONTS[1], u=0., floor=MID)      # `u` metres along that front. The first is open on the west half and shut on the turned one, the second the other way round
for q in (PASS_A, PASS_B):
    f = q['f']; q['o'] = f['o'] + f['t'] * q['u']; w, h, dp = PORCH; q['p'] = P._p(G.Polygon([q['o'] + f['t'] * a + f['n'] * b for a, b in ((-w / 2, .05), (w / 2, .05), (w / 2, -dp), (-w / 2, -dp))])); P.dig(q['p'].difference(SKY), q['floor'], q['floor'] + h, 'cave', 'cave'); P.through.append((G.LineString([q['o'] + f['t'] * a - f['n'] * dp for a in (-w / 2, w / 2)]), q['floor'] + h + .01))
PASS = Along([(*(PASS_A['o'] - PASS_A['f']['n'] * d), GOR) for d in (PORCH[2], 2.6)] + [(-20.4, 35.4, GOR), (-17.6, 35.2, GOR), (-13.6, 32.0, -2.2), (-8.4, 27.2, -1.6), (-3.4, 24.0, -1.2), (.4, 23.1, -1.2), (4.0, 23.6, -1.0), (8.4, 25.5, -.3), (11.2, 25.8, MID)] + [(*-(PASS_B['o'] - PASS_B['f']['n'] * d), MID) for d in (1.7, PORCH[2])])      # in the game's own metres, across the seam
CELLAR = PASS.at([(-1.2, 23.5)])[0][0]; PASS_W = lambda d: 1.15 + 1.45 * np.exp(-((d - CELLAR) / 2.9) ** 4)      # half its width: a store in the middle
# ---- the two rooms where a crew comes back in ------------------------------------------------------------------------------------------------
room('Cistern', 1, GOR, 3.2, ROOMS[0], [('north', [(-67.4, -34.0), (-60.0, -34.0), (-55.4, -34.0), (-55.4, -30.8)], 2.4), ('west', [(-67.4, -29.6), (-64.2, -29.6), (-64.2, -24.6), (-59.2, -24.6)], 2.4)])
room('Granary', 0, HIGH, 3.2, ROOMS[1], [('south', [(-66.9, 33.2), (-60.5, 33.2), (-55.6, 33.2), (-55.6, 28.6)], 2.4), ('west', [(-66.9, 27.4), (-64.0, 27.4), (-64.0, 22.4), (-58.6, 22.4)], 2.4)])
for k in DOORS:      # a door stands in its passage, just before the first corner of the open court
    for d in k['doors']:
        o = V3(*d['out']); f = V3(*d['face']); t = V3(-o[1], o[0]); far = max(next((s_ for s_ in np.arange(0, 4, .05) if not SKY.contains(G.Point(*(f - o * s_ + t * w)))), 0) for w in np.linspace(-1.2, 1.2, 7))
        at = f - o * (far + .45); d['at'] = [at[0], k['floor'], at[1]]
# ---- the gates of the base --------------------------------------------------------------------------------------------------------------------
GO, GU = (max(s for s in np.arange(5, f.cum[-1] - 1, .1) if not CAMP.contains(G.Point(f.pt(s)))) - 1.6 for f in (over, under))
for f, d in ((over, GO), (under, GU)):
    for s in (-1, 1): P.ground(strip(f, d, d + 1.4, s * 3.7, s * 5.6), 8.2, 'top', 'gate')
    P.add(strip(f, d, d + 1.4, -5.6, 5.6), HOME + 4.6, 8.2, 'top', 'gate')
# ---- pillars of rock the river left standing -----------------------------------------------------------------------------------------------------
CONE = [(-54.4, -26.6, 2.0, 10.5), (-57.4, -21.6, 1.35, 6.6), (-49.8, -22.0, 1.2, 5.4), (-9.4, 1.4, 1.5, 7.6), (-31.4, 28.2, 1.3, 6.2)]
for x, y, r_, h in CONE: P.stand(disc(r_, 12, (x, y)), 2.7, 'top', 'cone')
LEG = worn(oval(0, -14.3, 3.1, 2.7), .5, 40); LEGS = [q.intersection(G.box(-9, -40, 0, 40)) for q in (LEG, A.rotate(LEG, 180, origin=(0, 0)))]      # the two feet of the arch over the middle: they also end the long views past it
for q in LEGS: P.ground(P._p(q), 9.0, 'top', 'leg')
for q in ([(-45.8, 14.0), (-44.4, 13.3), (-42.6, 13.6), (-42.6, 15.4), (-43.8, 16.9), (-45.1, 16.5)], [(-52.0, 7.0), (-50.2, 7.2), (-49.9, 8.4), (-50.1, 9.3), (-51.0, 10.0), (-52.2, 9.4)], [(-14.6, 8.0), (-12.6, 8.2), (-12.0, 9.6), (-13.0, 10.6), (-14.8, 10.4)]): P.ground(P._p(G.Polygon(q).difference(DECK)), 10.4, 'top', 'rock')      # corners where a body would get stuck are rock
DIGS += [(DEN_N.union(NO).difference(SKY), NORTH), (DEN_S.union(SO).difference(SKY), SOUTH), (BU.difference(SKY), BURROW), (ROOMS[0], GOR), (ROOMS[1], HIGH)]
KEEP += [disc(r_ + .02, 12, (x, y)) for x, y, r_, h in CONE] + [P._p(LAND.buffer(5).difference(U(SKY, DUG.buffer(.07), *[q.buffer(.07) for q in ROOMS])))]      # nothing stands in the rock
KIND.update(ruin=(3.0, .8, 1.15), boulder=(2.6, 1.8, 1.2), block=(2.9, 2.0, 2.7), jars=(2.6, 1.1, 1.15), bed=(3.4, 1.7, 1.1), rack=(2.8, .9, 2.4), well=(2.2, 2.2, 1.15), tank=(2.6, 2.4, 2.7), oven=(2.2, 1.9, 1.2), crates=(2.4, 1.5, 1.2))
def against(kind, c, deg, L=None, of=None):
    """its back in the wall that one meets from c in this direction"""
    c = V3(*c); d = V3(np.cos(np.radians(deg)), np.sin(np.radians(deg))); l, dp, _ = KIND[kind]; l = L or l; b = P._p(SKY if of is None else of).boundary; t = V3(-d[1], d[0]); F = [min((np.hypot(*(np.array(k.coords[0]) - c - t * o)) for k in getattr(h, 'geoms', [h]) if not k.is_empty), default=99) for o in np.linspace(-l / 2, l / 2, 5) for h in [G.LineString([c + t * o, c + t * o + d * 30]).intersection(b)]]
    a, z = F[0], F[-1]; e = np.arctan2(z - a, l); u = V3(np.cos(np.radians(deg)), np.sin(np.radians(deg))); tt = t * np.cos(e) + u * np.sin(e); nn = u * np.cos(e) - t * np.sin(e); m = c + u * (a + z) / 2; far = max((c + t * o + u * k - m) @ nn for o, k in zip(np.linspace(-l / 2, l / 2, 5), F)); q = m + nn * (far - dp / 2 + .06); set_(kind, *q, np.degrees(np.arctan2(tt[1], tt[0])), L)
def cover():
    """each with a reason to be there: walls of what stood here before, stones that fell, what people keep by their doors"""
    for k, x, y, d in [('ruin', -4.4, -10.0, 28), ('boulder', -10.6, -1.9, 88),
                       ('bed', -23.6, -23.0, 10), ('well', -18.6, -24.6, 0), ('block', -28.4, -22.4, 80), ('oven', -29.2, 25.0, 20), ('block', -20.9, 26.2, 74),
                       ('boulder', -44.8, 11.0, 40), ('van', -42.8, -8.0, 24), ('boulder', -49.0, -18.8, 60), ('bed', -50.2, 22.8, 80), ('ruin', -54.8, 23.0, 84)]: set_(k, x, y, d)
    for k, c, d in [('crates', (-22, -6), 176), ('jars', (-28.8, 18), 272), ('crates', (-24.6, 26), 90), ('block', (-54, -27), -38), ('tank', (-52, 18.2), -4), ('crates', (-73, 5), 128), ('rack', (-73, 0), 208), ('jars', (-73, 8), 92)]: against(k, c, d)
cover()
for k, c, d, g in [('rack', (-38.6, -29.6), -96, DEN_N), ('jars', (-36.6, -29.6), -52, DEN_N), ('crates', (-39.8, 27.8), 92, DEN_S), ('tank', (-74.5, -32), 180, ROOMS[0]), ('jars', (-73, -34), -90, ROOMS[0]), ('rack', (-73.4, -30), 90, ROOMS[0]), ('rack', (-73.2, 28), -90, ROOMS[1]), ('crates', (-74, 30.4), 180, ROOMS[1]), ('jars', (-72.6, 32.6), 90, ROOMS[1])]: against(k, c, d, None, g)
SPAWNS = [(-78.6, .0), (-79.2, 1.5), (-79.4, 3.0), (-79.2, 4.5), (-78.6, 6.0)]
gate = lambda f, d, way: (lambda c, t: (c, t * way))(*f.side(d, 0))      # where the doors hang, near the inner edge of their frame, and which way is out
GATES = [('over the bridge', *gate(over, GO + 1.15, -1)), ('under the bridge', *gate(under, GU + 1.15, -1)), ('the burrow', *gate(BURROW, 2.4, 1))]
INFO = dict(key='valla', name='Valla', low=-9.0, box=[-93, -57.866, 186, 115.733], point=dict(y=MID, radius=7.0), names=['Bridge', 'Gorge'], ways=(over, under), home=HOME, base=BASE, stairs=STAIRS)
if __name__ == '__main__':
    print('ways', over.cum[-1].round(1), under.cum[-1].round(1), 'slopes', [round(float(np.degrees(np.arctan(np.abs(np.gradient(f.h, f.cum)).max()))), 1) for f in (over, under)])
    from PIL import Image, ImageDraw; K = 12; im = Image.new('RGB', (92 * K, 110 * K), '#101418'); d = ImageDraw.Draw(im); q = lambda c: [((x + 90) * K, (y + 55) * K) for x, y in c]
    for g, c in ((LAND, '#333a44'), (SKY, '#6a6458'), (ROUND, '#b8a878'), (TREE, '#6f8f58'), (ALCOVE, '#8a7f9a'), (GORGE, '#58808f'), (CONES, '#a08a70'), (GARDEN, '#7f9f60'), (CAMP, '#9a9a9a'), (NO, '#d08060'), (SO, '#d08060'), (BU, '#d08060'), (DEN_N, '#e0a080'), (DEN_S, '#e0a080'), (LK, '#c0b090'), (BK, '#d08060'), (STEP, '#ddd'), (DECK, '#bbb'), (SHELF, '#eee'), (RISE, '#fff'), *((P._p(G.Polygon(k['poly'])), '#c06060') for k in DOORS), *((t['p'], '#402010') for t in THINGS), *((disc(k[2], 12, k[:2]), '#201008') for k in CONE)):
        [d.polygon(q(p.exterior.coords), fill=c) for p in shapely.get_parts(g)]
    for f, c in ((over, 'orange'), (under, 'cyan')): d.line(q(f.p), fill=c, width=3); [d.line(q([f.side(s, o)[0] for s in np.arange(1, f.cum[-1], 1.)]), fill=c) for o in (-3, 3)]
    d.line(q(PASS.p), fill='#40c0ff', width=20)
    for f in FRONTS: d.line(q([f['o'] - f['t'] * f['w'] / 2, f['o'] + f['t'] * f['w'] / 2]), fill='red', width=4)
    for x in range(-90, 1, 10): d.text(((x + 90) * K, 2), str(x), fill='yellow')
    for y in range(-50, 55, 10): d.text((2, (y + 55) * K), str(y), fill='yellow')
    os.makedirs('out', exist_ok=True); im.save('out/sketch.png')
