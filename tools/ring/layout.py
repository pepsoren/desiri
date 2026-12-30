"""Danton ("downtown"; its files are still called ring): where everything is. One crew's half (x < 0); the other is the same turned half round. Game metres: x east, z south (the plan's y), heights as in the game.
What one touches and what one sees are both made from this plan, so nothing can stand in the air: a thing is `set_` on the ground that is under it."""
from base import *; import base; base.KEEP_BEHIND = True
MID, LOW, UPPER, HOME, METRO, DECK, GAL = .4, -2.3, 3.4, .4, -2.0, -.9, 3.9   # ring road, basin, terrace, base, metro track, platform, gallery
BASE, BR = (-74., -2.), 11.
RN = Way([(0, 0), (0, -22.5), *arc(27, 260, 222.5, 12), (-27.8, -20.4), (-40.6, -28.2), (-49.4, -28.2), (-58.6, -19.6), (-67.6, -10.6), (-72.4, -4.6)], [((-28.0, -20.6), MID), ((-40.0, -27.4), UPPER), ((-58.4, -19.8), UPPER), ((-66.6, -11.7), HOME)])
RS = Way([(0, 0), (0, 22.5), *arc(27, 100, 140, 12), (-26.0, 17.2), (-59.6, 17.2), (-63.6, 12.8), (-68.8, 6.6), (-72.4, .6)], [((-32.2, 17.2), MID), ((-40.5, 17.2), METRO), ((-62.1, 14.4), METRO), ((-66.7, 8.4), HOME)])
N0, N1, N2, N3 = (where(RN, q) for q in ((-28.0, -20.6), (-40.0, -27.4), (-58.4, -19.8), (-66.6, -11.7)))
S0, S1, S2, S3 = (where(RS, q) for q in ((-32.2, 17.2), (-41, 17.2), (-62.1, 14.4), (-66.7, 8.4)))
# ---- where one can go ----------------------------------------------------------------------------------------------------------
ROAD, BASIN, ISLE = disc(33, 72), disc(21, 72), disc(10.5, 40); BRIDGE = G.box(-3.8, -21.5, 3.8, 21.5)
TERRACE = G.Polygon([(-37.6, -34.6), (-57.4, -34.6), (-61.2, -31.0), (-61.8, -23.6), (-61.8, -20), (-55.2, -17.2), (-49.6, -18.4), (-44, -20.6), (-37, -21.8)])
N_UP, N_DOWN = strip(RN, N0 - 6, N1, -5.4, 5.4), strip(RN, N2, N3 + 2, -5, 5)
S_DOWN, S_UP = strip(RS, S0 - 6, S1 + .5, -5.4, 4.9), strip(RS, S2 - 5, S3 + 2, -5, 5)
TERRACE = P._p(TERRACE.difference(U(strip(RN, N0, N1, -12, 12), strip(RN, N2, N3, -12, 12)))); TERRACE = max(shapely.get_parts(TERRACE), key=lambda q: q.area)
ALLEY = way([(-67, -2.0), (-60, -2.9), (-52, -4.6), (-42, -5.4), (-30.5, -3.0)], 6.8)
NOSE = G.box(-35.0, -.56, -33.0, .0); ALLEY = P._p(ALLEY.difference(NOSE))      # the house over the walk ends in a square corner there, with a pillar right under it, not in a knife's edge
YARD = disc(BR, 48, BASE)
GALLERY, GRAMP = sector(33, 38.8, 180, 204), sector(33, 36.2, 162, 180)     # over the arcade at the alley's mouth, and the way up to it
PASS = way([(-35.6, -11.6), (-41.0, -15.2), (-46.4, -22.0)], 4)
ST_N, ST_M, ST_W = G.box(-53.8, -19.6, -49.8, -6), G.box(-46, -4.0, -42, 9.6), G.box(-58.0, -2.4, -54.4, 9.6)
HALL = G.box(-58.0, 9.4, -41, 28.4); S_DOWN, S_UP = S_DOWN.difference(HALL), S_UP.difference(HALL); PLAT = G.box(-58.0, 21.0, -41, 28.4); WELL = G.box(-52.7, 15.0, -47.5, 20.4)
OPEN = U(ROAD, TERRACE, N_UP, N_DOWN, S_DOWN, S_UP, ALLEY, YARD, GRAMP, PASS, ST_N, ST_M, ST_W)      # open to the sky
notch = OPEN.union(HALL).union(GALLERY); notch = P._p(notch.buffer(.8, join_style='mitre').buffer(-.8, join_style='mitre').difference(notch)); NOTCH = [q for q in shapely.get_parts(notch) if q.area > .02]    # corners too narrow for a body belong to the street
LAND = P._p(both(U(disc(46, 40), U(OPEN, HALL).buffer(12.5, quad_segs=3))).buffer(3).buffer(-3).simplify(.4)); HOUSES = P._p(LAND.difference(both(U(OPEN, *NOTCH))))
# ---- the ground between the streets, cut into houses, each with its own height ----------------------------------------------------
def blocks():
    cuts = [G.LineString([rad(a, 32), rad(a, 75)]) for a in (-101, -115, -128, 101, 115, 128)]          # round the ring, square to it
    cuts += [G.LineString(q) for q in ([(-39, -60), (-39, -30)], [(-49.5, -60), (-49.5, -32)], [(-68, -60), (-58, -30)], [(-95, -26), (-62, -20)], [(-95, -13), (-72, -8)], [(-95, -2), (-80, -2)], [(-95, 9), (-76, 3)], [(-80, 40), (-66, 10)], [(-63, 50), (-62, 14)], [(-50, 50), (-50, 26)], [(-40.2, 50), (-40.2, 20)], [(-50.6, 12), (-50.6, -4)], [(-36.2, 13), (-42.4, 4)], [(0, -60), (0, -30)], [(0, 60), (0, 30)])]
    net = shapely.unary_union([shapely.boundary(HOUSES)] + cuts, grid_size=.002); west = [f for f in shapely.get_parts(shapely.polygonize([net])) if f.representative_point().within(HOUSES) and f.representative_point().x < 0 and f.area > .3]
    for i, f in enumerate(sorted(west, key=lambda f: f.centroid.x)):
        c = f.centroid; r = rng('house', round(c.x), round(c.y)); seam = f.bounds[2] > -.02; outer = f.distance(LAND.exterior) < 1
        h = 14.2 if seam else round(float(r.uniform(12.6, 17.6) if outer else r.uniform(9.6, 11.8)), 1); BUILD.append(dict(p=f, h=h, i=i, outer=outer, seam=seam)); P.ground(f, h, 'roof', 'facade', tag=f'house{i}')
blocks()
# ---- streets --------------------------------------------------------------------------------------------------------------------
P.ground(ROAD, MID, 'road', 'facade', one=True); P.ground(BASIN, LOW, 'basin', 'quay', one=True)
slope((-10.52, 0), MID, (-17.0, 0), LOW, 4)
for a in (-133, 133): slope(rad(a, 20.88), MID, rad(a, 14.4), LOW, 4)
P.ground(ISLE, MID, 'plaza', 'quay', one=True); P.ground(BRIDGE, MID, 'road', 'quay', one=True)
for z in (-15.2, 15.2): P.dig(G.box(-3.9, z - 2, 3.9, z + 2), LOW, .1, 'basin', 'quay', one=True)      # under the bridges from one half of the basin to the other
for a, b in (((-10.52, 0), (-17.0, 0)), *((rad(a, 20.88), rad(a, 14.4)) for a in (-133, 133))):      # a parapet on either side of the ramps
    a, b = V3(*a), V3(*b); d = unit(b - a); n = V3(-d[1], d[0])
    for s in (-1, 1): P.put('rail', G.LineString([a + n * s * 2.12, b + n * s * 2.12]).buffer(.125, cap_style='flat'), Line(a, MID, b, LOW), None, 'rail', 'rail')
P.ground(PASS, Line((-37.4, -12.6), GAL, (-43.0, -17.6), UPPER), 'pave', 'facade'); P.ground(TERRACE, UPPER, 'pave', 'facade')
P.ground(N_UP.difference(ROAD), RN, 'road', 'facade', cuts=ribs(RN, 5.6, N0, N1 + 1)); P.ground(N_DOWN.difference(TERRACE), RN, 'road', 'facade', cuts=ribs(RN, 5.2, N2 - 1, N3 + 1))
P.ground(ALLEY.difference(ROAD), MID, 'pave', 'facade')
STAIRS = [((-51.8, -17.0), UPPER, (-51.8, -10.2), MID, 4), ((-44, 7.0), METRO, (-44, .8), MID, 4), ((-56.2, 7.6), METRO, (-56.2, 1.4), MID, 3.6)]
for q, (a, ha, b, hb, w) in zip((ST_N, ST_M, ST_W), STAIRS): P.ground(q.difference(U(ALLEY, TERRACE)), Line(a, ha, b, hb), 'steps', 'facade', cuts=[G.LineString([(x - w, y), (x + w, y)]) for x, y in (a, b)])      # cut where the slope begins and ends, or it would run from end to end over the steps
P.ground(S_DOWN.difference(U(ROAD, HALL)), RS, 'road', 'facade', cuts=ribs(RS, 5.6, S0, S1 + 1)); P.ground(S_UP.difference(HALL), RS, 'road', 'facade', cuts=ribs(RS, 5.2, S2, S3 + 1))
P.ground(YARD, HOME, 'yard', 'facade')
CLIMB = Turn((167, MID), (180, GAL)); P.ground(GRAMP, CLIMB, 'slab', 'facade', cuts=[G.LineString([rad(a, 32.9), rad(a, 36.3)]) for a in range(163, 180)])
for q in NOTCH:                                                                 # as high as the street it belongs to
    c = np.array(q.representative_point().coords[0]); f = min(((RN, 'N'), (RS, 'S')), key=lambda k: k[0].at(c)[1][0])[0] if q.distance(U(N_UP, N_DOWN, S_DOWN, S_UP)) < .05 else None
    h = f if f is not None else UPPER if q.distance(TERRACE) < .05 else MID if q.distance(U(ROAD, ALLEY)) < .05 else HOME; P.ground(q, h, 'pave', 'facade')
# ---- the metro: a hall dug under the flats, a platform on one side, the wreck of a train on the other -----------------------------
ROOF = 2.6
P.dig(HALL, METRO, ROOF, 'track', 'tile'); P.ground(WELL, METRO, 'track', 'facade')
P.add(PLAT, METRO - .5, DECK, 'platform', 'edge')
for x0, s in ((-58.0, 1), (-41, -1)):                                            # up to the platform at either end, a parapet beside it
    a, b = x0 + s * 1.8, x0 + s * 6.4; P.dig(G.box(min(x0, b), 21.0, max(x0, b), 24.2), Line((a, 0), METRO, (b, 0), DECK), ROOF, 'track', 'edge'); [P.put('rail', G.box(min(a, b), z, max(a, b), z + .2), Line((a, 0), METRO, (b, 0), DECK), None, 'platform', 'edge') for z in (21.0, 24.2)]
COLS = [(x, 24.8) for x in (-55.8, -52.4, -49.5, -46.6, -43.2)]
for x, y in COLS: P.add(rect(x, y, .8, .8), DECK - .2, ROOF + .2, 'tile', 'column')
TRAIN = (-54.2, -46.2, 9.4, 12.6)
def train():
    x0, x1, y0, y1 = TRAIN; W, F, S = .16, METRO, y1 - .16; b = lambda a, c, lo, hi: P.add(G.box(a, S, c, y1), F + lo, F + hi, 'train', 'train')
    doors = [(x0 + 1.5, x0 + 3.2), (x1 - 3.2, x1 - 1.5)]; ends = [x0] + [v for d in doors for v in d] + [x1]
    for a, c in zip(ends[::2], ends[1::2]):                                      # panels with a window between the doors
        b(a, a + .3, -.1, 2.7); b(c - .3, c, -.1, 2.7); b(a + .3, c - .3, -.1, 1.12); b(a + .3, c - .3, 2.1, 2.7)
    for a, c in doors: b(a, c, 2.2, 2.7)
    for x in (x0, x1 - W): P.add(G.box(x, y0, x + W, y0 + .7), F - .1, F + 2.7, 'train', 'train'); P.add(G.box(x, y1 - .7, x + W, y1), F - .1, F + 2.7, 'train', 'train'); P.add(G.box(x, y0, x + W, y1), F + 2.2, F + 2.7, 'train', 'train')
    P.add(G.box(x0, y0, x1, y1), F + 2.5, F + 2.7, 'train', 'train')
train()
# ---- the gallery: an arcade below, a walk above ------------------------------------------------------------------------------------
P.dig(GALLERY, MID, 7.6, 'pave', 'facade'); P.add(GALLERY, GAL - .6, GAL, 'gallery', 'edge')
PILLARS = [rad(a, 33.45) for a in (180.9, 192.2, 197.6, 203.2)]
for q in PILLARS: P.add(G.Point(q).buffer(.42, quad_segs=3), MID - .2, GAL - .5, 'gallery', 'column')
P.add(rect(-33.25, -.28, .44, .44), GAL - .1, 7.7, 'gallery', 'edge')      # where the parapet of the walk ends against the houses
# ---- the two tunnel rooms ----------------------------------------------------------------------------------------------------------
room('Stairwell', 0, UPPER, 3.2, G.box(-57, -44.5, -44.6, -37.6), [('stop', [(-45.8, -38), (-45.8, -34.6)], 2.4), ('corner', [(-56.6, -41.4), (-66.0, -41.4), (-66.0, -26.6), (-61.5, -26.6)], 2.4)])
room('Pump room', 1, DECK, 3.2, G.box(-56, 31.4, -44, 37.4), [('platform west', [(-55.0, 31.8), (-55.0, 28.4)], 2.4), ('platform east', [(-45.2, 31.8), (-45.2, 28.4)], 2.4)])
# ---- walls and rails: what keeps people from falling, and the gates of the base ------------------------------------------------------
rail = lambda g, h, mat='rail', **k: P.put('rail', g, h, None, mat, 'rail', **k)
for a0, a1 in ((115.5, 127.4), (138.6, 171), (189, 221.4), (232.6, 245.5)): P.lift(sector(20.98, 21.3, a0, a1, 14), 1.1, 'rail', 'rail')       # round the basin, open at the bridges, the ramps and before the alley
for a0, a1 in ((103, 115.5), (245.5, 257)): P.lift(sector(20.98, 21.3, a0, a1, 6), 3.6, 'rail', 'screen')
P.lift(G.box(-3.8, 10.2, -3.5, 20.0), 1.1, 'rail', 'rail'); P.lift(G.box(-3.8, -20.0, -3.5, -10.2), 3.6, 'rail', 'screen')      # the bridges: open on one side, tall on the other, so nobody looks across the whole ring
P.put('rail', sector(33.0, 33.3, 166.2, 180), CLIMB, None, 'rail', 'rail'); P.add(sector(33.0, 33.3, 180, 203.6), GAL - .1, GAL + 1.1, 'rail', 'rail')
P.add(GALLERY.intersection(sector(38.5, 38.8, 180, 204)).intersection(ALLEY.buffer(.05)), GAL - .1, GAL + 1.1, 'rail', 'rail')
for f, d, w, o in ((RN, N3, 3.8, 5.3), (RS, S3, 3.8, 5.3)):
    for s in (-1, 1): P.ground(strip(f, d + .3, d + 1.4, s * w, s * o), 6.4, 'roof', 'gate')
    P.add(strip(f, d + .3, d + 1.4, -o, o), HOME + 4.7, 6.4, 'roof', 'gate')
for y0, y1 in ((-6.6, -4.5), (-.1, 1.9)): P.ground(G.box(-64.6, y0, -63.6, y1), 6.4, 'roof', 'gate')
P.add(G.box(-64.6, -6.6, -63.6, 1.9), HOME + 4.7, 6.4, 'roof', 'gate')
# ---- the tower in the middle -------------------------------------------------------------------------------------------------------
LEGS = [(-6.4, -4.6), (-6.4, 4.6)]; TANK = (8.6, 13.6, 20.4)                      # radius, underside, top
for q in LEGS: P.add(rect(*q, 1.1, 1.1), MID - .2, TANK[1] + .1, 'iron', 'tower')
P.add(disc(TANK[0], 40), TANK[1], TANK[2], 'iron', 'tower', one=True)
for a, b, lo in ((-4.6, .9, MID - .1), (3.4, 4.6, MID - .1), (.9, 3.4, MID + 2.7)): P.add(G.box(-6.9, a, -5.9, b), lo, 7.4, 'iron', 'works')                      # the pump house wall under the tower: from one lane one does not see into the other
HALLWAY = G.box(-5.4, -34, 5.4, -29.6).intersection(ROAD); P.ground(HALLWAY, 7.0, 'roof', 'portico')      # the entrance of the old picture house
KEEP.append(sector(20.98, 21.3, 0, 360, 200))
# ---- cover: a thing that stands there for a reason -----------------------------------------------------------------------------------
def round_(kind, a, r, L=None, turn=0): x, y = rad(a, r); set_(kind, x, y, a + 90 + turn, L)         # along the ring
def cover():
    for a, k, L in ((-121, 'bus', None), (104, 'stoop', 3.4), (121, 'fallen', 4), (133.5, 'kiosk', None)): round_(k, a, 33.0 - KIND[k][1] / 2 + (.1 if k != 'bus' else .14), L)
    for a, k in ((-106, 'planter'), (-121, 'booth'), (106, 'planter'), (121, 'booth')): round_(k, a, 21.31 + KIND[k][1] / 2 - (.09 if k == 'booth' else 0))
    round_('van', 158, 27.4, turn=24); round_('kiosk', 186.2, 27.4); round_('skip', 206, 29.4, turn=-60); round_('planter', 172, 21.0 + 3.6, turn=4)
    for x, y, d in ((-4.7, -7.4, 12), (-4.7, 7.4, -12)): set_('barrier' if x > -7 else 'planter', x, y, d, 2.2 if x > -7 else 2.6)
    round_('car', 160, 16.4, turn=50); round_('skip', 203, 16.6, turn=-30)
    beside('stoop', RN, N0 + 8.5, 1, 5.4); beside('lorry', RN, N0 + 8.6, -1, 5.4)                       # up to the terrace
    set_('shelter', -51.4, -33.9, 0); set_('planter', -41.0, -33.86, 0, 2.6); set_('car', -57.6, -30.0, 118)
    beside('fallen', RN, N2 + 4.2, 1, 5.0); beside('stoop', RN, N2 + 7.6, -1, 5.0)
    beside('lorry', RS, S0 + 2.2, -1, 5.4); beside('stoop', RS, S0 + 6.4, 1, 4.9)
    beside('fallen', RS, S2 + 2.4, -1, 5.0); beside('stoop', RS, S2 + 5.4, 1, 5.0)
    set_('stall', -47.2, -8.3 + .55, 3)
    set_('tram', -79.6, -2, 90, 8.4); set_('planter', -67.6, -2.2, 90, 2.6)
cover()
SPAWNS = [(-82.2, -5.2), (-82.6, -3.7), (-82.7, -2.2), (-82.6, -.7), (-82.3, .8)]
gate = lambda f, d, way: (lambda c, t: (c, t * way))(*f.side(d, 0))      # where the doors hang, near the inner edge of their frame, and which way is out
GATES = [('to the terrace', *gate(RN, N3 + 1.15, -1)), ('to the metro', *gate(RS, S3 + 1.15, -1)), ('to the lane', (-64.35, -2.3), (1, 0))]
# ---- the ruin: corners broken out of the houses, down to a floor that is still there, and the balconies. All of it is as solid as it looks -----------------
BITES, HOLES, BALCONIES = [], [], []
SECRET = [((-15.2, -29.25), 10.2)]      # (on the front, its floor): something will be found up there
def ruin():
    P.build(log=lambda *a: 0); H = {b['i']: b for b in BUILD}; streets = shapely.unary_union([P._p(OPEN), GALLERY]); used = []
    def cut_(f, h, u0, w, d, y, r, lean=.2):
        """the piece of a house behind a stretch of its front, if there is house enough"""
        q = [*(f.at(u, .02) for u in sorted({u0, u0 + w, *(c for c in getattr(f, 'cuts', []) if u0 < c < u0 + w)})), f.at(u0 + w * r.uniform(1 - lean, 1), -d), f.at(u0 + w * r.uniform(0, lean), -d * r.uniform(.8, 1.1))]; q = P._p(G.Polygon(q).buffer(0)).intersection(h['p'])
        if q.geom_type != 'Polygon' or q.area < 2.5 or q.distance(LAND.exterior) < 2.6: return None
        for i in P._t.query(q, predicate='intersects'):                              # no floor over a room one walks in, nor so low over one
            f_, c = P.faces[i]
            if f_.intersection(q).area > .02 and any(k[0] is not None and float(k[1](V3(*f_.representative_point().coords[0])[None])[0]) > y and float(k[0](V3(*f_.representative_point().coords[0])[None])[0]) > y - .7 for k in c): return None
        return q
    def safe(f, u0, w, y):
        """nobody climbs in: nothing one can stand on near it is less than a storey lower"""
        return all((P.height(*f.at(u, .4)) or -9) < y for u in np.linspace(u0 + .2, u0 + w - .2, 5)) and all((P.height(*f.at(u, o), under=y + 2.4) or -9) < y - 3.7 for u in np.linspace(u0 - 2, u0 + w + 2, 7) for o in (.4, 1.4, 2.6, 4.)) and all(y - 3.7 > ground(t['at']) + t['size'][2] or t['p'].distance(G.LineString([f.at(u0), f.at(u0 + w)])) > 3.4 for t in THINGS)
    for f in sorted((f for f in fronts() if f.side == 'facade' and f.tag.startswith('house')), key=lambda f: -f.g.area):
        h = H[int(f.tag[5:])]; a, lo, b, hi = f.g.bounds; L = b - a; r = rng('ruin', *f.at((a + b) / 2)); m = f.at((a + b) / 2)
        foot = max(P.height(*f.at(u, .4), under=lo + 5) or lo for u in np.linspace(a + .3, b - .3, 5))
        if m[0] > -1 or L < 2.3 or hi - lo < 7 or lo > foot + 1: continue
        f.foot = foot; rows = [y for y in np.arange(foot + 3.9, h['h'] - 2.2, 3.0)]; bit = False
        s_ = [(u, y) for p, y in SECRET for u in [(V3(*p) - f.at(a)) @ (f.at(b) - f.at(a)) / L + a] if a < u < b and np.hypot(*(f.at(u) - p)) < .6]
        if s_:                                                                    # the little room the designer chose: it stays where it is
            u0 = b - 3.3 if s_[0][0] > (a + b) / 2 else a; q = cut_(f, h, u0, 3.3, 3.1, s_[0][1], r, .08); P.dig(q, s_[0][1], 40, 'rubble', 'inner'); used.append(q); BITES.append(dict(p=q, y=s_[0][1], top=h['h'], f=f, u=(u0, u0 + 3.3), d=3.1)); continue
        if len(rows) >= 2 and r.random() < (.92 if L > 5 else .6):               # broken open from the roof down
            for _ in range(8):                                                   # where it can be: this end or that one, more or less of it
                w = min(L, r.uniform(4, 11)); left_ = r.random() < .5; k = int(r.random() ** 1.3 * len(rows)); d = r.uniform(2.4, 4.4)
                if w > L - 1.4: w = L
                u0 = a if left_ else b - w; q = None
                while k < len(rows) and not (safe(f, u0, w, rows[k]) and (q := cut_(f, h, u0, w, d, rows[k], r)) is not None and q.area > 5): k += 1
                if k < len(rows) and all(q.distance(z) > 2.2 for z in used): break
                k = 99
            if k < len(rows):
                y = rows[k]; P.dig(q, y, 40, 'rubble', 'inner'); used.append(q); BITES.append(dict(p=q, y=y, top=h['h'], f=f, u=(u0, u0 + w), d=d)); bit = True
                for yy in rows[k + 1:]:                                          # what is left of the floors above
                    e = r.uniform(.5, 1.5, 4); z = [f.at(u0 - .2, -d - .3), f.at(u0 + w + .2, -d - .3), *(f.at(u0 + w * v, -d + g_) for v, g_ in zip((1, .7, .35, 0), e))]; z = P._p(G.Polygon(z).buffer(0)).intersection(q)
                    if z.geom_type == 'Polygon' and z.area > .5: P.add(z, yy - .28, yy, 'rubble', 'floor')
                if L - w > 2.6 and k + 1 < len(rows):                            # and a shoulder beside it, a storey or two higher
                    w2 = min(L - w, r.uniform(1.8, 4.)); w2 = L - w if L - w - w2 < 1.2 else w2; v0 = u0 + w if left_ else u0 - w2; y2 = rows[min(len(rows) - 1, k + 1 + int(r.random() < .3))]; q2 = cut_(f, h, v0, w2, d * r.uniform(.55, .85), y2, r, .1)
                    if q2 is not None and safe(f, v0, w2, y2): P.dig(q2, y2, 40, 'rubble', 'inner'); used.append(q2); BITES.append(dict(p=q2, y=y2, top=h['h'], f=f, u=(v0, v0 + w2), d=d * .7))
        for _ in range(14 if L > 9 else 7 if L > 4.5 else 3):                     # rooms a wall fell off of, the house standing over them
            if not rows or sum(z['f'] is f for z in HOLES) >= (3 if L > 14 else 2 if L > 9 else 1): break
            y = rows[int(r.random() * len(rows))]; w = min(r.uniform(2.2, 4.6), L - 1.25)
            if w < 1.9: continue
            u0 = r.uniform(a + .6, b - .6 - w); q = cut_(f, h, u0, w, r.uniform(2.0, 3.2), y, r, .12)
            if q is None or y + 2.7 > h['h'] - .7 or any(q.distance(z) < 1.3 for z in used) or not safe(f, u0, w, y): continue
            P.dig(q, y, y + 2.7, 'rubble', 'inner'); used.append(q); HOLES.append(dict(p=q, y=y, top=y + 2.7, f=f, u=(u0, u0 + w), d=2.2)); bit = True
        if hi - lo > 9 and not bit and not isinstance(f, Bent) and r.random() < .6:
            n = max(1, int(L / 5))
            for i in range(n):
                u = a + L * (i + .5) / n; y = rows[int(r.random() * len(rows))] if rows else 0
                if y and L > 3 and not any(G.Point(f.at(u)).distance(k) < 3 for k in used):
                    k = G.Polygon([f.at(u - 1.25, -.05), f.at(u + 1.25, -.05), f.at(u + 1.25, 1.0), f.at(u - 1.25, 1.0)])
                    if k.intersection(streets).area > .81 * k.area and P._p(k).area > 2: P.add(k.difference(h['p']), y - .2, y, 'slab', 'balcony'); BALCONIES.append(dict(f=f, u=u, y=y))
ruin()
INFO = dict(key='ring', name='Danton', low=-9.0, box=[-93, -57.866, 186, 115.733], point=dict(y=MID, radius=7.0), names=['Terrace', 'Metro'], ways=(RN, RS), home=HOME, base=BASE, stairs=STAIRS)
if __name__ == '__main__':
    P.build(); print('land', round(LAND.area), 'houses', len(BUILD), 'ways', round(RN.cum[-1]), round(RS.cum[-1]), 'notches', len(NOTCH))

