"""The hill: where everything is. Blue half; the other half is the same turned half round. Plan metres, heights as in the plan (point 9.6)."""
from ground import *; import os
P = Plan(); S_ = lambda q: smooth(q, True)
A_ = [(0, 0, 9.5), (-10.2, -10.2, 9.5), (-19, -22.5, 7.4), (-34, -30, 5), (-51, -25.5, 3.4), (-63, -11, 2.4), (-68.6, 6, .8), (-68.3, 17, 0), (-68, 27, 0)]
B_ = [(0, 0, 9.5), (-12, 6.5, 8.6), (-23, 11.5, 5), (-35, 14, 2.2), (-48, 20.5, .6), (-58, 28, 0), (-68, 30, 0)]
BASE = (-68., 30.); YARD = (-49., -8.)
OUT0 = S_([(12, -33), (-6, -39), (-24, -45), (-46, -44), (-65, -32), (-77, -12), (-84, 10), (-85, 32), (-73, 45), (-53, 45), (-36, 41), (-20, 41), (-6, 39), (10, 35), (20, 0)])
P.ground(OUT0, 0, 'moss', 'cliff', tag='edge')
P.ground(S_([(6, -31), (-16, -39), (-36, -41), (-56, -34), (-70, -16), (-74, 2), (-62, 4), (-55, -4), (-44, -4), (-44, 6), (-26, 30), (-14, 28), (4, 24), (14, 0)]), 3, 'yard', 'block')
P.ground(S_([(2, -23), (-16, -27), (-31, -21), (-42, -14), (-40, 0), (-46, 8), (-44, 24), (-32, 31), (-14, 27), (2, 23), (10, 0)]), 6.5, 'moss', 'block')
P.ground(S_([(2, -17), (-13, -19), (-22, -11), (-34, -2), (-34, 7), (-20, 9), (-12, 18), (2, 17), (8, 0)]), 9.5, 'pave', 'block')
P.ground(S_([(-16, 15), (-24, 16), (-34, 20), (-38, 27), (-28, 29), (-15, 26)]), 8.4, 'moss', 'block')
P.road(B_[1:], 12.5, 'earth', 'rock')
RA = P.road(A_, 7.5, 'road', 'block'); RB = P.road(B_, 6, 'earth', 'rock', lift=.04)
# the quarry's floor falls with the gorge's way, so the cart's path and its sides are one ground
QF = Up(RB, 0); P.ground(S_([(-44, 14), (-50, 10), (-62, 12), (-64, 22), (-52, 28), (-44, 30), (-42, 22)]), QF, 'quarry', 'cut', cuts=RB.cuts(26))
CLEAR = RB.poly(9.6)                                          # nothing stands here: the cart and room to pass it
P.ground(ring(0, 0, 14, 40), 9.5, 'pave', 'block', one=True)
P.road([(-7, 3.6, 9.5), (-9.4, 5.0, 9.5), (-12, 6.5, 8.6), (-17, 8.9, 6.9), (-23, 11.5, 5.04)], 7.5, 'earth', 'rock')
P.ground(ring(0, 0, 9, 48), 9.5, 'pave', 'block', one=True); P.ground(ring(0, 0, 8.4, 48), 9.56, 'dais', 'block', one=True)
# the gorge's own walls: a rim of rock on either side
RIM = []
for sg in (-1, 1):
    for z0, off in ((9.4, 6.9), (10.6, 8.2)): RIM.append(P.road([(x - .35 * sg * off, y + .94 * sg * off, max(z * .45 + 4.6, 0) + (z0 - 9.4)) for x, y, z in [(-17, 8.8, 6.7)] + (B_[2:5] if sg < 0 else B_[2:4] + [(-39.5, 16.2, 1.6)])], 2.4, 'rocktop', 'rock'))
# quarry benches
for i, (x, y, W, D) in enumerate(((-55, 13., 15, 7), (-57, 11.6, 10, 5))): P.ground(P._p(box(x, y, W, D, 12)).difference(CLEAR), 1.6 + 1.5 * i, 'quarry', 'cut')
P.ground(box(-60.2, 11.2, 5, 4.4, 12), 3.1, 'quarry', 'cut')
CUT = ((-51, 29.6, 20, 3, 2, 1.7), (-61.5, 18.6, 10, 3, 2, 1.7), (-53.4, 17.4, 40, 3, 2, 1.4), (-58.6, 19.0, 0, 2.6, 2, 1.7))
for x, y, g, W, D, h in CUT: P.add(box(x, y, W, D, g), 0, .3 + h, 'none', 'none', tag=('cutstone', x, y, g, W, D, h))
# the well yard, the crew's yard
P.ground(ring(*YARD, 2.3, 20), 3.7, 'none', 'none', tag='well')
P.ground(ring(*BASE, 11, 48), 0, 'yard2', 'block')
GATES = (-91, -8)                                             # degrees, Old town and Gorge
def ringwall(c, r, w, a0, a1, b, t, kind='add', n=28, **k): P.put(kind, G.Polygon(np.r_[ring(*c, r + w / 2, n, a0=a0, a1=a1), ring(*c, r - w / 2, n, a0=a0, a1=a1)[::-1]]), t, b, **k)
hg = np.degrees(4.6 / 11); ringwall(BASE, 11, 1.4, -91 + hg, -8 - hg, 0, 5, mat='none', side='none'); ringwall(BASE, 11, 1.4, -8 + hg, 269 - hg, 0, 5, mat='none', side='none', n=60)
P.ground(ring(-81, 20, 4, 24), 10, 'none', 'none')
# steps (you walk a slope, you see stairs)
STAIRS = [((-13, 31.5, 0), (-10, 17, 9.5), 4), ((-46, -4, 3), (-38, -3.5, 6.5), 3.4), ((-34, -13.5, 6.5), (-25, -9, 9.5), 3.4), ((-51, 8, .5), (-50, -2, 3), 3.4)]
for a, b, w in STAIRS: P.road([a, b], w, 'none', 'block', tag='stairs')
# down to the cellar's garden door: a sunk landing and steps
P.ground(box(-37.2, -17.7, 2.9, 3.0, 0), 3, 'pave', 'block'); STAIRS.append(((-36.4, -17.4, 3), (-29.2, -14.6, 6.5), 2.4)); P.road(STAIRS[-1][:2], 2.4, 'none', 'block', tag='stairs')
# garden beds, a round temple, the ruin, low walls
HEDGE = [(-37.5 + i * .3, -14.5 + i * 3., 8.5, 1.1, 14, 1.15) for i in range(4)] + [(-25 + i * .4, 22.2 + i * 2.2, 7, .9, -14, 1.05) for i in range(3)]
for x, y, W, D, g, h in HEDGE: P.lift(box(x, y, W, D, g).tolist(), h, 'none', 'none', tag='hedge')
# houses ---------------------------------------------------------------- x, y, width along the street, depth, turn, floor, wall height, seed, open below
HOUSES = [(-28, -37.4, 9, 7, 12, 3, 7.0, 2, 0), (-38, -38, 9, 7, -6, 3, 6.4, 3, 1), (-47.5, -35.5, 8, 7, -26, 3, 7.4, 4, 0), (-56.5, -30, 8.5, 7, -40, 3, 6.2, 5, 1), (-64, -22, 9, 7, -58, 3, 7.0, 6, 0), (-70.8, -12, 9, 7, -66, 2, 6.6, 7, 0),
    (-29, -22, 8, 6.5, 20, 3, 6.6, 8, 0), (-38.5, -22.5, 8, 6.5, -8, 3, 7.4, 9, 2), (-48.7, -16.5, 7, 6.5, -42, 3, 6.4, 10, 1), (-55.4, -7.6, 8.4, 6.5, -60, 3, 7.2, 11, 1), (-60.5, 1.6, 7.5, 6, -72, 1, 7.6, 12, 0)]
# the two rooms under it all, for the crew that chases
rot = lambda g: np.array([[np.cos(np.radians(g)), -np.sin(np.radians(g))], [np.sin(np.radians(g)), np.cos(np.radians(g))]])
class House:
    """u along the street, v away from it: v = -D/2 is the street front"""
    def __init__(s, x, y, W, D, g, base, h, seed, mode):
        s.c = np.array([x, y], float); s.W, s.D, s.base, s.seed, s.mode = W, D, base, seed, mode; f = s.c + rot(g) @ [0, -D / 2]; b = s.c + rot(g) @ [0, D / 2]; s.g = g if RA.at(f)[1][0] < RA.at(b)[1][0] else g + 180; s.R = rot(s.g)
        s.front = float(RA(s.w([[0, -D / 2]]))[0]) - .05 if x > -66 else base; s.floor0 = max(s.front, base); s.top = max(base + h, s.floor0 + 5.7); s.mid = s.floor0 + 3.0 + .25 * (seed % 2)      # mid: where the upper floor starts
    def w(s, uv): return np.asarray(uv, float) @ s.R.T + s.c
    def box(s, u0, u1, v0, v1): return G.Polygon(s.w([(u0, v0), (u1, v0), (u1, v1), (u0, v1)]))
# the street reaches the houses on both sides
FA = Along(A_[1:]); town = Up(RA, -.05); _T = A_ and G.LineString(RA.p[18:52]).buffer(6.2, cap_style='flat', quad_segs=4); P.ops.insert([i for i, o in enumerate(P.ops) if o['mat'] == 'road'][0], None); P.ops = [o for o in P.ops if o]
_k = [i for i, o in enumerate(P.ops) if o['mat'] == 'road'][0]; _n = len(P.ops); P.ground(_T, town, 'pave', 'block', cuts=RA.cuts(12.4)); P.ops = P.ops[:_k] + P.ops[_n:] + P.ops[_k:_n]
H = [House(*q) for q in HOUSES]; T_ = .45
for h in H:
    W, D = h.W, h.D; P.add(h.box(-W / 2, W / 2, -D / 2, D / 2), h.base - 3, h.top, 'none', 'none', tag='house')
    if h.mode == 1:                                           # a way through: two arches on the street, a door behind
        back = P_h = h.base; fl = Line(h.w([[0, -D / 2 + .5]])[0], h.front, h.w([[0, D / 2 - .8]])[0], back); ce = Flat(h.mid - .25); h.fl = fl
        P.dig(h.box(-W / 2 + T_, W / 2 - T_, -D / 2 + T_, D / 2 - T_), fl, ce, 'flag', 'none', tag='open'); h.arches = [-W * .235, W * .235]; h.back = W * .12 * (-1) ** h.seed
        for u in h.arches: P.dig(h.box(u - 1.25, u + 1.25, -D / 2 - .3, -D / 2 + T_ + .05), fl, Up(fl, 2.62), 'flag', 'none', tag='open')
        P.dig(h.box(h.back - 1.1, h.back + 1.1, D / 2 - T_ - .05, D / 2 + .3), fl, Up(fl, 2.5), 'flag', 'none', tag='open')
# the covered footbridge from house to house
FB = [np.array(H[2].w([[1.2, -3.2]])[0]), np.array(H[8].w([[.4, -3.0]])[0])]; FBZ = (8.5, 11.0); P.add(G.LineString(FB).buffer(1.15, cap_style='flat'), *FBZ, 'none', 'none')
# rooms: a floor, a lid, and ways in through a stone porch
def hall(p, q, w): return G.LineString([p, q]).buffer(w / 2, cap_style='flat')
C7 = H[7]; CELLAR = dict(poly=[(-42.0, -25.2), (-34.6, -26.2), (-33.8, -20.4), (-41.2, -19.4)], floor=3.0, h=2.8); P.dig(CELLAR['poly'], 3.0, 5.8, 'flag', 'none')
UNDER = dict(poly=[(-35, 20.5), (-26, 20.5), (-26, 27.5), (-35, 27.5)], floor=1.6, h=3.3); P.dig(UNDER['poly'], 1.6, 4.9, 'flag', 'room')
DOORS = []                                                    # name, outside point, inside point, width, floor outside, floor inside, head room
for room, name, o, i, w, z0, z1, porch in ((0, 'street', (-38.6, -26.6), (-38.25, -23.6), 2.2, 4.36, 3.0, 0), (0, 'garden', (-37.2, -19.0), (-37.4, -20.6), 2.2, 3.0, 3.0, 0), (0, 'well', (-42.7, -21.95), (-40.9, -22.2), 2.2, 3.0, 3.0, 0),
        (1, 'gorge', (-30.5, 17.3), (-30.5, 20.7), 2.6, 2.95, 1.6, 1), (1, 'graves', (-29.5, 33.2), (-29.5, 27.3), 2.6, 0, 1.6, 1), (1, 'quarry', (-46.6, 24.6), (-34.8, 24.2), 2.6, .3, 1.6, 1)):
    o, i = V3(*o), V3(*i); d = unit(i - o); up = 2.55 if room == 0 else 2.85; out = {'street': town, 'gorge': RB, 'quarry': QF}.get(name, Flat(z0)); z0 = float(out(o[None])[0]); deep = 3.4 if name != 'quarry' else 5.2; p0 = o - d * .3; q0 = o + d * 1.3; w2 = V3(-d[1], d[0]) * w
    f = Blend(out, Line(q0, z0, i - d * .1, z1), p0, d, 1.6); cuts = [G.LineString([p0 + d * t - w2, p0 + d * t + w2]) for t in (.55, 1.1, 1.6)]      # outside it lies as the ground there does, then it levels
    if porch: P.add(hall(o + d * .2, o + d * deep, w + 2.2), z0 - 2, z0 + 3.9, 'rocktop', 'none', tag='porch')
    if name == 'street': P.add(hall(o + d * .5, i + d * .1, w), 2, f, 'flag', 'block', cuts=cuts)
    P.dig(hall(p0, i + d * .1, w), f, Up(f, up), 'flag', 'room' if porch else 'none', tag='open', cuts=cuts); DOORS.append(dict(room=room, name=name, o=o, i=i, w=w, z0=z0, z1=z1, up=up, d=d, porch=porch, f=f, deep=deep))
# observatory: two pieces of its wall on each side, with tall windows
DRUM = [(172, 204, [180, 196]), (246, 300, [255, 273, 291])]
for a0, a1, wins in DRUM:
    ringwall((0, 0), 13.6, 1.5, a0, a1, 9.4, 15.6, mat='none', side='none', n=20)
    for a in wins: ringwall((0, 0), 13.6, 1.9, a - 3.4, a + 3.4, 11.0, 14.3, kind='dig', n=5, mat='none', side='none', tag='open')
# stone things in the open
def posts(p, w, d, g, b, t): P.add(box(*p, w, d, g), b, t, 'none', 'none')
GATES2 = [(-41.5, -29.2, 78, 10.4, 6.5, 4.4), (-67, -1, -4, 10.4, 6.5, 1.6)]
for x, y, g, span, h, b in GATES2:
    d = V3(np.cos(np.radians(g)), np.sin(np.radians(g))) * span / 2; c = V3(x, y); posts(c - d, 1.8, 2.2, g, b - 3, b + h + .5); posts(c + d, 1.8, 2.2, g, b - 3, b + h + .5); P.add(G.LineString([c - d, c + d]).buffer(.8, cap_style='flat'), b + h - 1.5, b + h, 'none', 'none')
BRIDGES = [([(-22.6, 3.2, 9.54), (-25.6, 11, 9.85), (-28, 20.6, 8.44)], 2.2), ([(-33.2, 4.2, 9.54), (-37.6, 14, 8.7), (-39.8, 25.4, 6.54)], 2.2)]; BR = []
for q, w in BRIDGES: f = Along(q); P.add(f.poly(w), Up(f, -.3), f, 'none', 'none', cuts=f.cuts(w)); BR.append(f)
WALLS = [([(-50, 34.5), (-46, 32.8), (-42, 33.6)], 0, 2.4), ([(-9, -28.6), (-16, -31), (-23, -34)], 2.8, 5.)]
for q, b, t in WALLS: P.add(G.LineString(smooth(q)).buffer(.42, cap_style='flat'), b - 3, t, 'none', 'none')
RUIN = House(-14.5, -36, 8, 6, 8, 3, 4.6, 5, 3); RUIN.top = 7.6; _t = .7
def ruinwalls():
    W, D = 8, 6; full = G.box(-W/2, -D/2, W/2, D/2).difference(G.box(-W/2 + _t, -D/2 + _t, W/2 - _t, D/2 - _t)); full = full.difference(G.box(-1.9, D/2 - 1.2, 1.3, D/2 + .5)).difference(G.box(-W/2 - .5, -1.4, -W/2 + 1.2, 1.5)).difference(G.box(W/2 - 1.2, .4, W/2 + .5, 3)); return full
RW = ruinwalls()
for g_ in RW.geoms if hasattr(RW, 'geoms') else [RW]:
    q = [RUIN.w(np.array(r.coords)) for r in (g_.exterior,)]; P.add(G.Polygon(q[0]), 2, 5.6, 'none', 'none')
P.add(RUIN.box(-4, -1.2, -3, -2.3), 2, 7.6, 'none', 'none'); P.add(RUIN.box(-4, -3.3, -3, 0), 2, 7.6, 'none', 'none')
TOMB = (-38, 36, 7, 6, 10, 0, 4.4); P.add(box(-38, 36, 7, 6, 10), -1, 4.4, 'none', 'none')
def aside(x, y, off):
    for f, off in ((RA, off), (RB, off + 1.2)):
        _, D = f.at([(x, y)]); 
        if D[0] < off: i = np.linalg.norm(f.p - [x, y], axis=1).argmin(); n = V3(x, y) - f.p[i]; n = unit(n) if np.linalg.norm(n) > .3 else unit(V3(-(f.p[min(i+1, len(f.p)-1)] - f.p[i-1])[1], (f.p[min(i+1, len(f.p)-1)] - f.p[i-1])[0])); x, y = f.p[i] + n * off
    return x, y
COVER = [(*aside(*aside(x, y, 4.3), 4.3), g) for x, y, g in [(-16, -16.5, 50), (-28, -26.6, 25), (-36, -31.5, 0), (-50, -27.6, -30), (-58.6, -18, -52), (-66.4, 2, 80), (-70.4, 12, 90), (-18, 8, 60), (-24.6, 13.2, 24), (-42, 16, 70), (-5.4, -5.6, -40), (-6, 5, 35), (-55, 29.5, 70)]]
for x, y, g in COVER: P.lift(box(x, y, 2.6, 1.0, g), 1.25, 'none', 'none')
PILLARS = [(-29 + 4.2 * np.cos(np.radians(200 + i * 38)), -5.5 + 3.4 * np.sin(np.radians(200 + i * 38))) for i in range(5)]
for x, y in PILLARS: P.lift(ring(x, y, .7, 10), 3, 'none', 'none')
def graves(x, y, W, D, deg, seed):
    rr = np.random.default_rng(seed); a = np.radians(deg); out = []
    for i in np.arange(-W/2, W/2, 2.3):
        for j in np.arange(-D/2, D/2, 3.3):
            if rr.uniform() < .18: continue
            u, v = i + rr.uniform(-.25, .25), j + rr.uniform(-.3, .3); out.append((x + u*np.cos(a) - v*np.sin(a), y + u*np.sin(a) + v*np.cos(a), deg + rr.uniform(-6, 6), rr.integers(0, 4)))
    return out
GRAVES = graves(-24, 35.5, 22, 9, -2, 4) + graves(-7, 30.5, 9, 10, 4, 8); GRAVES = [q for q in GRAVES if abs(q[0] + 29.5) > 2.4 and np.hypot(q[0] + 12.2, max(0, abs(q[1] - 26) - 7)) > 2.8 and G.Polygon(OUT0).contains(G.Point(q[:2]).buffer(1.2)) and np.hypot(q[0] + 38, q[1] - 36) > 5]
if __name__ == '__main__':
    import time; t = time.time(); P.build(); S = P.solid(); print(len(S), 'triangles', round(time.time() - t, 1), 's'); print({m: round(sum(f.area for f, c in P.faces if c and c[-1][2]['mat'] == m)) for m in {c[-1][2]['mat'] for _, c in P.faces if c}})
    for q in ((-60, -14), (-38.6, -24), (-30.5, 19), (-40, 24.4), (-29.5, 30), (-68, 30), (-5, 5), (-38, -38)): print(q, P.height(*q), P.height(*q, 5.0))
    from collections import Counter; print(Counter((w['op']['side'], w['op']['mat']) for w in P.walls))
