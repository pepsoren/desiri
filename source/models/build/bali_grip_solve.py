"""Finds how Bali's hand closes round the spear, on the finished mesh: the shaft's place in the palm and the turn of every joint, so that all four fingers and the thumb touch and nothing
goes in. In: out/bali/hands.npz (DUMP=1 NOPIC=1 ./rigs.sh bali). Out: build/bali_grips.json: shaft [along the fingers, out of the back, lean, lean] and per finger the joints' turns as rotation vectors.
All in the hand's frame: (towards the fingers, towards the thumb, out of the back of the hand), metres from the wrist. Run with a python that has scipy."""
import sys, json, math, numpy as np
from scipy.optimize import differential_evolution, minimize
from scipy.spatial.transform import Rotation as Ro
Z = dict(np.load('out/bali/hands.npz')); R = .020; unit = lambda v: np.asarray(v, float) / np.linalg.norm(v)
LEN = lambda h, f, k: unit(h.E[f * 3 + 1 + k] - h.H[f * 3 + 1 + k])
class Hand:
    def __init__(s, q):
        s.P, s.W, s.X, s.F, s.H, s.T, s.E = (Z[k + q] for k in 'PWXFHTE'); s.of = [s.W[:, 1 + 3*f:4 + 3*f].sum(1) for f in range(5)]; s.idx = [np.flatnonzero(o > .02) for o in s.of]; s.palm = s.W[:, 0] > .97; s.pads = []
        for f in range(5):      # the soft side of the last joint
            a, b = s.H[3*f + 3], s.E[3*f + 3]; u = unit(b - a); i = s.idx[f]; q_ = s.P[i] - a; o = q_ - (q_ @ u)[:, None] * u; face = unit([-.35, 0, -1] if f < 4 else [.15, -.70, -.70]); s.pads.append((s.W[i, 3*f + 3] > .9) & (o @ face > .35 * np.linalg.norm(o, axis=1)) & (q_ @ u > .15 * np.linalg.norm(b - a)))
    def joints(s, f, x):
        """x: fingers: bend a, spread a, bend b, bend c; thumb: turn of a (3), bend b, bend c -> rotation vectors"""
        if f < 4: y = np.array([0, 1., 0]); return [(Ro.from_rotvec([0, 0, x[1]]) * Ro.from_rotvec(x[0] * y)).as_rotvec(), x[2] * y, x[3] * y]
        d = LEN(s, 4, 1); k = unit(np.cross(d, [-.15, .70, .70])); return [np.array(x[:3]), -x[3] * k * -1, -x[4] * k * -1]
    def move(s, f, rv):
        i = s.idx[f]; P = s.P[i]; out = P * (1 - s.of[f][i])[:, None]; A, o = Ro.identity(), s.H[3*f + 1]; s_ = [o]
        for k in range(3):
            b = 3*f + 1 + k
            if k: o = A.apply(s.H[b] - s.H[b - 1]) + o; s_.append(o)
            A = A * Ro.from_rotvec(rv[k]); out = out + (A.apply(P - s.H[b]) + o) * s.W[i, b][:, None]
        s_.append(A.apply(s.E[3*f + 3] - s.H[3*f + 3]) + o); return out, s_
    def pose(s, G):
        Q = s.P.copy()
        for f in range(5): Q[s.idx[f]] = s.move(f, G['joints'][f])[0]
        return Q
def gap(Q, sh): u = unit([sh[2], 1, sh[3]]); q = Q - np.array([sh[0], 0, sh[1]]); return np.linalg.norm(q - (q @ u)[:, None] * u, axis=1) - R
def tube(Q, S, r): return np.min([np.linalg.norm(Q - a - np.clip((Q - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)[:, None] * (b - a), axis=1) for a, b in zip(S, S[1:])], 0) - r
few = lambda v: float(np.sort(v)[:3].mean())
def finger(h, f, sh, want):
    lim = [(.2, 1.62), (-.16, .16), (.3, 1.85), (.1, 1.30)]; W = h.W[h.idx[f]]; near = [W[:, 3*f + 1 + k] > .75 for k in range(3)]
    def c(x):
        Q, S = h.move(f, h.joints(f, x)); d = gap(Q, sh); far = Q[h.pads[f]][np.argsort(d[h.pads[f]])[:3], 2].mean() - (sh[1] - .010)
        return (np.sum(np.clip(want * .5 - d, 0, None)**2) * 4e7 + ((few(d[h.pads[f]]) - want) * 1000)**2 * 2 + (max(few(d[near[1]]) - want - .001, 0) * 1000)**2 * .5 + (max(few(d[near[0]]) - want - .002, 0) * 1000)**2 * .15 + (max(far, 0) * 1000)**2 * .4 + (x[3] - .62 * x[2])**2 * 3 + (x[1] / .12)**2 * .5)
    a = differential_evolution(c, lim, seed=1, maxiter=60, popsize=10, tol=1e-8, polish=False); b = minimize(c, a.x, method='Nelder-Mead', options=dict(maxiter=400, xatol=1e-4, fatol=1e-4)); return b.x, b.fun
def thumb(h, sh, want, S4, lay):
    """round the other side of the shaft; lay: it may lie on the fingertips instead of beside them"""
    lim = [(-1.2, 1.2), (-1.2, 1.2), (-1.2, 1.2), (-.2, .9), (-.1, 1.15)]
    def c(x):
        Q, S = h.move(4, h.joints(4, x)); d = gap(Q, sh); W = h.W[h.idx[4]]; own = W[:, 13:].sum(1) > .5; cl = np.min([tube(Q[own], s_, .0100 * 1.17) for s_ in S4], 0); p = h.pads[4]; far = Q[p][np.argsort(d[p])[:3], 2].mean() - (sh[1] - .011)
        return (max(S[3][1] - .069, 0) * 1000)**2 * .8 + (max(S[2][1] - .078, 0) * 1000)**2 * .3 + np.sum(np.clip(want * .5 - d[own], 0, None)**2) * 4e7 + np.sum(np.clip(.0006 - cl, 0, None)**2) * 2e7 + ((few(d[p]) - want) * 1000)**2 * 2 + (max(far, 0) * 1000)**2 * .5 + (max(few(d[W[:, 14] > .8]) - want - .002, 0) * 1000)**2 * .3 + np.sum((np.array(x[:3]) / (.6, .6, .6))**2) * 1 + (x[3] - .35)**2 * 1.5 + (x[4] - .45)**2 * 1.5
    a = differential_evolution(c, lim, seed=2, maxiter=110, popsize=12, tol=1e-8, polish=False); b = minimize(c, a.x, method='Nelder-Mead', options=dict(maxiter=700, xatol=1e-4, fatol=1e-4)); return b.x, b.fun
def close(a):
    name, t, lean, lean2, want = a; h = Hand('R'); lo, hi = -.09, -.015      # the shaft as deep in the palm as it goes
    for _ in range(30): n = (lo + hi) / 2; ok = gap(h.P[h.palm], (t, n, lean, lean2)).min() > want; lo, hi = (n, hi) if ok else (lo, n)
    sh = [t, lo, lean, lean2]; X = [finger(h, f, sh, want) for f in range(4)]; J_ = [h.joints(f, x) for f, (x, _) in enumerate(X)]; S4 = [h.move(f, j)[1] for f, j in enumerate(J_)]; x, c = thumb(h, sh, want, S4, False); J_.append(h.joints(4, x)); cost = sum(v for _, v in X) + c
    return name, cost, dict(shaft=sh, joints=[[list(map(float, r)) for r in j] for j in J_]), [x_.round(2).tolist() for x_, _ in X] + [x.round(2).tolist()]
def fist(a=None):
    """fingers rolled in till their pads rest on the palm, the thumb across the front of them"""
    from scipy.interpolate import NearestNDInterpolator
    h = Hand('R'); m = h.palm & (h.P[:, 2] < -.008); low = NearestNDInterpolator(h.P[m][:, :2], h.P[m][:, 2]); X = []
    for f in range(4):
        i = h.idx[f]; own = h.W[i, 3*f + 2:3*f + 4].sum(1) > .8; pad = h.pads[f]
        def c(x):
            Q, S = h.move(f, h.joints(f, x)); d = low(Q[:, :2]) - Q[:, 2]; d = np.where(Q[:, 0] < .092, d, .001); return np.sum(np.clip(.0002 - d[own], 0, None)**2) * 4e7 + (few(d[pad]) * 1000 - .8)**2 + ((x[0] - 1.50) / .05)**2 + ((x[2] - 1.60) / .08)**2 + ((x[3] - .60) / .30)**2 + ((x[1] - (.03, .0, -.02, -.05)[f]) / .03)**2 + 0 * S[0][0]
        X.append(minimize(c, [1.48, 0, 1.55, .4], method='Nelder-Mead', options=dict(maxiter=500)).x)
    J_ = [h.joints(f, x) for f, x in enumerate(X)]; MV = [h.move(f, j) for f, j in enumerate(J_)]; S4 = [s for _, s in MV]
    # the thumb bone by bone: beside the first finger, then across the front of it and of the second; its pad to the fingers
    under = lambda q, k: q[2] * k + q[1] * (1 - k) + np.array([0, 0, -.0236]); want = [np.array([.054, .053, -.037]), under(S4[0], .55) + np.array([0, .012, .002]), under(S4[0], .30) * .45 + under(S4[1], .30) * .55]; D0 = [LEN(h, 4, k) for k in range(3)]
    def turns(x):
        A = Ro.identity(); out = []
        for k in range(3):
            u = np.array([math.cos(x[2*k]) * math.cos(x[2*k + 1]), math.sin(x[2*k]) * math.cos(x[2*k + 1]), math.sin(x[2*k + 1])]); v = A.inv().apply(u); ax = np.cross(D0[k], v); n = np.linalg.norm(ax); r = Ro.from_rotvec(ax / max(n, 1e-9) * math.atan2(n, D0[k] @ v))
            if k == 0: r = Ro.from_rotvec(u * x[6]) * r
            out.append(r.as_rotvec()); A = A * r
        return out
    W = h.W[h.idx[4]]; own = W[:, 14:].sum(1) > .7; tip = W[own, 15] > .8; pad = h.pads[4]
    def c(x):
        rv = turns(x); Q, S = h.move(4, rv); cl = np.min([tube(Q[own], s_, .0100 * 1.17) for s_ in S4], 0); near = np.min([tube(Q[pad], s_, .0100 * 1.17) for s_ in S4], 0)
        return np.sum(np.clip(.0004 - cl, 0, None)**2) * 1e7 + (few(near) * 1000 - .6)**2 * 2 + (near.mean() * 1000 / 4)**2 + sum(np.sum(((S[k + 1] - want[k]) * 1000 / w)**2) for k, w in enumerate((4, 5, 4))) + sum((max(0, np.linalg.norm(rv[k]) - 1.05) * 6)**2 for k in (1, 2)) + (x[6] / 1.0)**2
    a = differential_evolution(c, [(-3.1, 3.1), (-1.5, .5), (-3.1, 3.1), (-1.5, .5), (-3.1, 3.1), (-1.0, 1.0), (-1.6, 1.6)], seed=2, maxiter=260, popsize=14, tol=1e-8, polish=False); b = minimize(c, a.x, method='Nelder-Mead', options=dict(maxiter=900)); J_.append(turns(b.x)); Q, S = h.move(4, J_[4])
    print('thumb', [q.round(3).tolist() for q in S], 'wanted', [q.round(3).tolist() for q in want], 'turns', [round(math.degrees(np.linalg.norm(r))) for r in J_[4]], 'cost', round(b.fun, 1)); return dict(shaft=None, joints=[[list(map(float, r)) for r in j] for j in J_])
def plain(F4, th): h = Hand('R'); return dict(shaft=None, joints=[[list(map(float, r)) for r in h.joints(f, x)] for f, x in enumerate(F4 + [th])])
def tell(h, G):
    Q = h.pose(G); d = gap(Q, G['shaft']); a, b, c = (Q[h.T[:, k]] for k in range(3)); e = np.concatenate([(a + b) / 2, (b + c) / 2, (a + c) / 2, (a + b + c) / 3]); de = gap(e, G['shaft'])
    return dict(inside=int((d < 0).sum()), deepest_mm=round(max(0, -d.min(), -de.min()) * 1000, 2), fingers_mm=[round(float(d[h.idx[f]][h.pads[f]].min()) * 1000, 1) for f in range(4)], thumb_mm=round(float(d[h.idx[4]][h.pads[4]].min()) * 1000, 1), palm_mm=round(float(d[h.palm].min()) * 1000, 1))
WANT = dict(closed=.0014, loose=.0024)
if __name__ == '__main__' and 'fist' in sys.argv:                          # only the bare fist anew
    out = json.load(open('build/bali_grips.json')); out['fist'] = fist(); json.dump(out, open('build/bali_grips.json', 'w'), indent=1); sys.exit()
if __name__ == '__main__':
    from concurrent.futures import ProcessPoolExecutor
    best = {}
    with ProcessPoolExecutor(3) as ex:
        for name, c, G, x in ex.map(close, [(n, t, l, m, WANT[n]) for n in WANT for t, l, m in ((.086, .20, 0), (.089, .24, -.02), (.086, .10, 0))]):
            print(name, 'cost %.1f' % c, [round(v, 3) for v in G['shaft']], x); [print('  ', q, tell(Hand(q), G)) for q in 'RL']
            if name not in best or c < best[name][0]: best[name] = (c, G)
    out = {n: v[1] for n, v in best.items()}; out['fist'] = fist(); out['open'] = plain([(.06, .08, .22, .14), (.07, .02, .24, .16), (.12, -.03, .26, .16), (.20, -.10, .30, .16)], (.10, .05, .15, .05, .10)); out['ease'] = plain([(.20, .02, .28, .18), (.26, .0, .34, .22), (.32, .0, .38, .24), (.38, -.01, .40, .24)], (-.15, .05, .0, .10, .20))
    json.dump(out, open('build/bali_grips.json', 'w'), indent=1)
