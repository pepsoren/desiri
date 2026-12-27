"""The skin: every floor and wall of the plan drawn exactly where it is touched, then stones on it. Nothing stands out more than NEAR where a body can come."""
from layout import *
import shapely, shapely.ops
C_ = {k: lin(v) for k, v in dict(stone='747772', stone2='646c6e', warm='837b6c', dark='434a4c', seam='2a3032', rock='4e565c', rock2='5d6468', pale='b3a890', pale2='978d79', moss='465a34', moss2='5c7338', earth='625747', earth2='4e463b', quarry='9a8d78', timber='5d4431', timber2='7a5a3e', timber3='402f25', plaster='b0836a', plaster2='9c6450', plaster3='a08b78', roof='85503a', roof2='72442f', roof3='5f544c', slate='4a5960', iron='454b4c', rust='5c3d33', bronze='46513f', bronze2='586248', canvas='8f8468', canvas2='6f5a58', leaf='2b4436', leaf2='3f5a38', red='74252e', glass='7fb09c', chain='3a3f42', rope='7d6a4c', bone='a9a493', flag='857f72', flag2='78766d', flag3='8f8370', black='14191c', brass='6c6a48', mud='4b4136', water='1d4a4c', blue='2c5a86').items()}
BASE_.update(C_); DYED['roof'] = ('roof', 'roof')
W3 = lambda xy, h: np.array([xy[0], h - OFF, xy[1]])
def shade(c, r, v=.12, warm=.05): return np.clip(c * (1 + r.normal() * v) * (1 + np.array([1, 0, -1]) * r.normal() * warm), 0, 1.5)
def noise(x, y, seed, oct=4):
    q = np.random.default_rng(seed); o = 0; a = 1.
    for k in range(oct): d = q.uniform(0, 6.28, 6); f = 2. ** k; o = o + a * (np.sin(x * f + d[0] + 1.3 * np.sin(y * f * .7 + d[1])) + np.sin(y * f * 1.1 + d[2] + 1.1 * np.sin(x * f * .8 + d[3]))) * .5; a *= .5
    return o
def crag(c, rx, rz, h, r, steps=3, taper=.5, green=.9, foot=2., n=40, m=30, rough=1., mat='rock', col=None, solid=False):
    """a rock standing by itself, in steps, split by deep upright cracks, green where it is flat. c: middle of its foot"""
    sd = int(r.integers(1e6)); a = np.linspace(0, 2 * np.pi, n + 1); a[-1] = 0; v = np.linspace(0, 1, m); s = v * steps; k = np.minimum(np.floor(s), steps - 1); f = s - k; up = (k + np.clip(f / .72, 0, 1)) / steps; go = (k + np.clip((f - .72) / .28, 0, 1)) / steps; ux, uz = np.cos(a)[:, None], np.sin(a)[:, None]
    wob = .16 * noise(ux * 1.5, uz * 1.5, sd, 3); lev = 1 + .22 * noise(ux * 1.3 + 5, uz * 1.3, sd + 1, 2) * (go < .999); crack = np.abs(noise(ux * 4.2, uz * 4.2 + k[None] * .7, sd + 2, 2)); R_ = (1 - taper * go[None] ** 1.2 - .05 * (f / .72).clip(0, 1)[None]) * (1 + wob) * (1 - rough * .13 * (1 - np.clip(crack * 2.4, 0, 1))) * (1 + rough * .035 * noise(ux * 7, uz * 7 + up[None] * 6, sd + 3, 2)); R_[:, -1] = 0; R_[:, -2] *= .55
    y = -foot + (h + foot) * up[None] * np.where(up[None] > 0, lev, 1) + .04 * h * noise(ux * 3, uz * 3 + go[None] * 4, sd + 4, 2) * go[None]; y = np.maximum.accumulate(y, 1); y[:, -1] = np.maximum(y[:, -2].mean() + .02 * h, y[:, -2].max()); V = np.stack([c[0] + ux * R_ * rx, c[1] + y, c[2] + uz * R_ * rz], 2)
    du = np.roll(V[:-1], -1, 0) - np.roll(V[:-1], 1, 0); du = np.r_[du, du[:1]]; dv = np.gradient(V, axis=1); N = np.cross(dv, du); N /= np.linalg.norm(N, axis=2, keepdims=True).clip(1e-9); N[:, -1] = [0, 1, 0]; k_ = (C_['rock'] if col is None else col) * (1 + .12 * noise(V[:, :, 1:2] / h * 5, ux[:, :, None] * 2, sd + 5, 2)); flat = np.clip((N[:, :, 1:2] - .62) / .12, 0, 1) * green; K = k_ * (1 - flat) + C_['moss'] * .85 * flat; I, J = np.mgrid[:n, :m - 1]; q = (I * m + J).ravel(); F = np.r_[np.c_[q, q + 1, q + m + 1], np.c_[q, q + m + 1, q + m]]; V, N = V.reshape(-1, 3), N.reshape(-1, 3); w = np.einsum('ij,ij->', np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), N[F[:, 0]]); out = np.einsum('ij,ij->', N * [1, 0, 1], V - c); N = N if out > 0 else -N; w = w if out > 0 else -w; N[m - 1::m] = [0, 1, 0]; bag.add(mat, V, N, K.reshape(-1, 3), F if w > 0 else F[:, ::-1], False); F = F if w > 0 else F[:, ::-1]; g_ = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); fl = (g_ * N[F].sum(1)).sum(1) < 0; F[fl] = F[fl][:, ::-1]; g_[fl] *= -1; b_ = ((g_ * (V[F].mean(1) - c) * [1, 0, 1]).sum(1) < 0) | (g_[:, 1] < 0); at_ = np.zeros(len(V), bool); at_[F[b_]] = True; b_ = at_[F].any(1); g_ /= np.linalg.norm(g_, axis=1, keepdims=True).clip(1e-9); b_.any() and bag.add('metal', (V[F[b_]] + g_[b_][:, None] * -.004).reshape(-1, 3), -np.repeat(g_[b_], 3, 0), C_['dark'], np.arange(3 * b_.sum()).reshape(-1, 3)[:, ::-1], False, True)      # where it folds over itself
    if solid:
        V = V.reshape(n + 1, m, 3)
        for j in range(steps): bag.hull(np.concatenate([V[::3, max(0, int(m * j / steps))], V[::3, min(m - 2, int(m * (j + .7) / steps))]]))
def turn(w, ends, i):
    """how far to run a stone past this end: only round an outer corner"""
    o = [v for v in ends.get(tuple(np.round(w['p'][i], 2)), []) if v['n'] @ w['n'] < .75]
    return 1 if o and all((v['p'].mean(0) - w['p'][i]) @ w['n'] < -.001 for v in o) else 0
def chains(ws):
    """walls that carry on into one another, as runs"""
    from scipy.spatial import cKDTree
    if not ws: return []
    A_, B_ = np.array([w['p'][0] for w in ws]), np.array([w['p'][1] for w in ws]); near = cKDTree(A_).query_ball_point(B_, .02); used = set(); out = []; pre = set()
    ok = lambda w, v: v['n'] @ w['n'] > .75 and abs(v['hi'][0] - w['hi'][1]) < (.5 if min(w['hi'][1] - w['lo'][1], v['hi'][0] - v['lo'][0]) > 2.2 else .06) and v['lo'][0] < w['hi'][1] and v['hi'][0] > w['lo'][1]
    go = [[j for j in l if j != i and ok(ws[i], ws[j])] for i, l in enumerate(near)]
    for l in go: pre.update(l)
    for i in sorted(range(len(ws)), key=lambda i: i in pre):
        if i in used: continue
        used.add(i); c = [i]
        while True:
            l = [j for j in go[c[-1]] if j not in used]
            if not l: break
            j = max(l, key=lambda j: ws[j]['n'] @ ws[c[-1]]['n']); used.add(j); c.append(j)
        c = [dict(ws[k]) for k in c]
        for k, w in enumerate(c):                                 # a splinter of floor too thin to be kept leaves a wall that goes down for ever: end it where its neighbours do
            if w['lo'].min() < -20 and len(c) > 1:
                l = [v['lo'][1] for v in c[:k][::-1] if v['lo'][1] > -20][:1] + [v['lo'][0] for v in c[k + 1:] if v['lo'][0] > -20][:1]
                if l and np.hypot(*(w['p'][1] - w['p'][0])) < 1: w['deep'] = w['lo']; w['lo'] = np.array([l[0], l[-1]])
        out.append(c)
    return out
class Run:
    def __init__(s, c):
        s.l = np.array([np.hypot(*(w['p'][1] - w['p'][0])) for w in c]); s.cum = np.r_[0, np.cumsum(s.l)]; s.c = c; s.L = s.cum[-1]
    def at(s, d):
        i = min(max(np.searchsorted(s.cum, d) - 1, 0), len(s.c) - 1); w = s.c[i]; t = np.clip((d - s.cum[i]) / max(s.l[i], 1e-6), 0, 1); return w['p'][0] + (w['p'][1] - w['p'][0]) * t, w['n'], w['lo'][0] + (w['lo'][1] - w['lo'][0]) * t, w['hi'][0] + (w['hi'][1] - w['hi'][0]) * t
NEAR, REACH = .045, 2.35                                      # how far a stone may stand out of its wall up to this height over the ground before it
def foot(w):
    """the ground one stands on before this wall"""
    if 'foot' not in w:
        m = w['p'].mean(0)[None]; t = [float(c[1](m)[0]) for c in P.faces[w['beyond']][1]] if w['beyond'] is not None else []; t = [q for q in t if q <= w['lo'].max() + .3]; w['foot'] = max(t) if t else -30.
    return w['foot']
def back(w, mat, col, sink=.0, top=None, dark=True):
    a, b = w['p'] - w['n'] * sink; t_ = b - a; t_ = t_ / max(np.hypot(*t_), 1e-9) * .03; a, b = (a - t_ if abs(a[0]) < .004 else a), (b + t_ if abs(b[0]) < .004 else b); h = w['hi'] if top is None else np.minimum(w['hi'], top); l = np.minimum(np.maximum(w.get('deep', w['lo']), -13), h)
    if (h - l).max() < 1e-4 or sink and np.hypot(*(w['p'][1] - w['p'][0])) < .06: return      # a jog of a centimetre would stay standing out where the rest is set back
    V = np.array([W3(a, l[0]), W3(b, l[1]), W3(b, h[1]), W3(a, h[0])]); n = np.array([w['n'][0], 0, w['n'][1]]); F = np.array([[0, 1, 2], [0, 2, 3]]); F = F if np.cross(V[1] - V[0], V[2] - V[0]) @ n + np.cross(V[2] - V[0], V[3] - V[0]) @ n > 0 else F[:, ::-1]; bag.add(mat, V, np.tile(n, (4, 1)), col, F); dark and bag.add('wood', V - n * .0005, np.tile(-n, (4, 1)), C_['black'], F[:, ::-1], False)      # dark from behind too
    if sink:                                              # set back: a lid under it, over it and at both ends, or one looks past it into nothing
        A, B = w['p']; O_ = np.array([W3(A, l[0]), W3(B, l[1]), W3(B, h[1]), W3(A, h[0])])
        for i, j in ((0, 1), (1, 2), (2, 3), (3, 0)):
            Q = np.array([O_[i], O_[j], V[j], V[i]]); m = unit_(np.cross(Q[1] - Q[0], Q[2] - Q[0])[None])[0]
            for sg in (1, -1): bag.add(mat, Q + m * sg * .0004, np.tile(m * sg, (4, 1)), C_['black'], np.array([[0, 1, 2], [0, 2, 3]])[:, ::sg], False)
X2 = lambda a, b: a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]
class Bow:
    """how a wall's line runs beside the chord q0..q1: for a stone that bends with it. s metres along the chord, o metres out, m which way it looks"""
    def __init__(s, q0, q1, n, pts, ns):
        t = (q1 - q0) / np.hypot(*(q1 - q0)); d = np.asarray(pts) - q0; s.s, s.o = d @ t, d @ n; ns = np.asarray(ns); k = ns[1:] + ns[:-1]; s.m = np.r_[ns[:1], k / np.linalg.norm(k, axis=1, keepdims=True), ns[-1:]]; s.at = s.s[1:-1]
    def out(s, x): return np.interp(x, s.s, s.o)
    def way(s, x): m = np.c_[np.interp(x, s.s, s.m[:, 0]), np.interp(x, s.s, s.m[:, 1])]; return m / np.linalg.norm(m, axis=1, keepdims=True)
    def split(s, p):
        """a point more wherever the outline crosses a bend"""
        out = []
        for a, b in zip(p, np.roll(p, -1, 0)):
            out.append(a); x = s.at[(s.at - a[0]) * (s.at - b[0]) < -1e-6] if abs(b[0] - a[0]) > .02 else []; x = [v for v in x if min(abs(v - a[0]), abs(v - b[0])) > .008]; out += [a + (b - a) * (v - a[0]) / (b[0] - a[0]) for v in (sorted(x) if b[0] > a[0] else sorted(x)[::-1])]
        return np.array(out)
    def tris(s, g):
        x = np.r_[-9, s.at, 99]; T = [tri2(shapely.make_valid(g).intersection(G.box(a, -99, b, 99))) for a, b in zip(x, x[1:])]; T = [t for t in T if len(t)]; return np.concatenate(T) if T else np.zeros((0, 3, 2))
def stone(q0, q1, n, pts, e, col, bev=.045, mat='stone', back_=.06, r=None, shut=False, bow=None):
    """one stone in a wall: `pts` its outline as (along q0..q1 in 0..1, height), its face `e` in front of the wall. bow: the wall bends under it, and so does the stone"""
    p = np.asarray(pts, float); t = q1 - q0; L = np.hypot(*t); P2 = np.c_[p[:, 0] * L, p[:, 1]]; 
    if len(p) > 3 and L > .01 and not (w_ := G.Polygon(P2)).is_valid:      # pinched, as over the crown of an arch: each half is a stone
        for g in shapely.get_parts(shapely.make_valid(w_).buffer(-.005, join_style='mitre').buffer(.004, join_style='mitre', mitre_limit=1.5)):
            if g.geom_type == 'Polygon' and g.area > .02: stone(q0, q1, n, np.array(g.exterior.coords)[:-1] / [L, 1], e, col, bev, mat, back_, r, shut, bow)
        return
    k = np.hypot(*(P2 - np.roll(P2, 1, 0)).T) > .012; P2 = P2[k]; P2 = P2 if bow is None or len(P2) < 3 else bow.split(P2); m = len(P2)
    if m < 3: return
    a_ = (P2[:, 0] * np.roll(P2[:, 1], -1) - P2[:, 1] * np.roll(P2[:, 0], -1)).sum() / 2; P2 = P2 if a_ > 0 else P2[::-1]
    if abs(a_) < max(.006, .045 * np.hypot(*np.ptp(P2, axis=0))): return      # no splinters
    d1 = np.roll(P2, -1, 0) - P2; l1 = np.hypot(*d1.T)[:, None]; d1 /= l1; d0 = np.roll(d1, 1, 0); in1, in0 = np.c_[-d1[:, 1], d1[:, 0]], np.c_[-d0[:, 1], d0[:, 0]]; bev = min(bev, abs(a_) / l1.max() * .3); mi = (in0 + in1) / (1 + (in0 * in1).sum(1, keepdims=True)).clip(.35); shr = -((np.roll(mi, -1, 0) - mi) * d1).sum(1); bev = min(bev, (.8 * l1[:, 0] / shr.clip(1e-6)).min()); Q = P2 + mi * bev      # a short side is never rounded away past itself
   
    f = lambda v, o: (lambda o: np.c_[q0[0] + t[0] / L * v[:, 0] + n[0] * o, v[:, 1] - OFF, q0[1] + t[1] / L * v[:, 0] + n[1] * o])(o if bow is None else o + bow.out(v[:, 0])); w = np.array([n[0], 0, n[1]]); w_ = lambda v: np.tile(w, (len(v), 1)) if bow is None else np.insert(bow.way(v[:, 0]), 1, 0, 1); u = np.array([t[0] / L, 0, t[1] / L]); A3, M3, B3 = f(P2, np.full(m, -back_)), f(P2, np.full(m, e - bev * .55)), f(Q, np.full(m, e)); o = -(mi[:, :1] * u + mi[:, 1:] * [0, 1, 0]); o /= np.linalg.norm(o, axis=1, keepdims=True).clip(1e-6); N = np.r_[o, o * .75 + w_(P2) * .65, w_(Q) + o * .12]; N /= np.linalg.norm(N, axis=1, keepdims=True); V = np.r_[A3, M3, B3]; j = np.arange(m); h = (j + 1) % m
    F = np.r_[np.c_[j, h, h + m], np.c_[j, h + m, j + m], np.c_[j + m, h + m, h + 2 * m], np.c_[j + m, h + 2 * m, j + 2 * m]]; cv = bow is None and (X2(d0, d1) > -1e-6).all(); T = np.c_[np.full(m - 2, 0), np.arange(1, m - 1), np.arange(2, m)] + 2 * m
    if not cv:                                                # a hollow in its outline: no fan then
        for z in (1, .4, .1, 0):
            Q = P2 + mi * bev * z; g = G.Polygon(Q)
            try: tr = (tri2(g) if bow is None else bow.tris(g)) if g.is_valid else np.zeros((0, 3, 2))
            except shapely.errors.GEOSException: tr = np.zeros((0, 3, 2))
            if len(tr): V[2 * m:] = f(Q, np.full(m, e)); V = np.r_[V, f(tr.reshape(-1, 2), np.full(len(tr) * 3, e))]; N = np.r_[N, w_(tr.reshape(-1, 2))]; T = np.arange(len(tr) * 3).reshape(-1, 3) + 3 * m; break
    if shut and not cv: t_ = (tri2(G.Polygon(P2)) if bow is None else bow.tris(G.Polygon(P2))) if G.Polygon(P2).is_valid else np.zeros((0, 3, 2)); len(t_) and bag.add(mat, f(t_.reshape(-1, 2), np.full(len(t_) * 3, -back_)), np.tile(-w, (len(t_) * 3, 1)), col * .5, np.arange(len(t_) * 3).reshape(-1, 3), False)
    if shut and cv: bag.add(mat, V[:m], np.tile(-w, (m, 1)), col * .5, np.c_[np.full(m - 2, 0), np.arange(1, m - 1), np.arange(2, m)], False)      # at an outer corner one sees past it to its back
    F = np.r_[F, T]; g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); fl = (g * N[F].sum(1)).sum(1) < 0; F[fl] = F[fl][:, ::-1]; bag.add(mat, V, N, np.r_[np.tile(col * .7, (m, 1)), np.tile(col * .92, (m, 1)), np.tile(col, (len(V) - 2 * m, 1))], F, False)
def blocks(run, col, course=.62, long=(.8, 1.7), far=.062, r=None, bevel=.045, gap=.012, mat='stone', lowest=-13.5, near=NEAR, follow=False, ends=(0, 0), under=0.):
    """courses of stone, each cut to the wall it is in: nearly flush where one stands, bolder out of reach. follow: the courses run along the top of the wall instead of level"""
    J = np.minimum(.002, run.l / 4); dd = np.c_[run.cum[:-1] + J, run.cum[1:] - J].ravel(); lo, hi = (np.array([w[k] for w in run.c]).ravel() for k in ('lo', 'hi')); lo = np.maximum(lo, lowest); base = hi if follow else hi * 0; lo_, hi_ = lo - base, hi - base; top = hi_.max(); y = top - np.ceil((top - lo_.min()) / course - .2) * course if follow else np.floor(lo_.min() / course) * course; fo = max(foot(w) for w in run.c)
    while y < top - .02:
        joints = [0.]; w = r.uniform(long[0] * .45, long[1])
        while run.L - joints[-1] - w > long[0] * .6: joints.append(joints[-1] + w); w = r.uniform(*long)
        joints.append(run.L); joints = bends(run, joints)
        for a, b in zip(joints, joints[1:]):
            ds = np.r_[a, dd[(dd > a + .006) & (dd < b - .006)], b]; at_ = np.r_[a + .0021, ds[1:-1], b - .0021]; l, h = np.interp(at_, dd, lo_), np.interp(at_, dd, hi_); y0, y1 = y, y + course; T = .17
            if h.max() - y1 < T: y1 = max(h.max(), y1)
            if y0 - l.min() < T: y0 = min(l.min(), y0)
            if y0 > top or min(y1, h.max()) - max(y0, l.min()) < .06: continue
            x = [a, b]                                            # where the wall's edge crosses the stone's
            for k in range(len(ds) - 1):
                x += [ds[k], ds[k + 1]]
                for g in (l, h):
                    for yy in (y0, y1):
                        if (g[k] - yy) * (g[k + 1] - yy) < 0: x.append(ds[k] + (yy - g[k]) / (g[k + 1] - g[k]) * (ds[k + 1] - ds[k]))
            thin_ = max(.17, .12 + under)
            for yy in (y0, y1):
                for k_ in range(len(ds) - 1):
                    if (h[k_] - yy - thin_) * (h[k_ + 1] - yy - thin_) < 0: z_ = ds[k_] + (yy + thin_ - h[k_]) / (h[k_ + 1] - h[k_]) * (ds[k_ + 1] - ds[k_]); sg_ = np.sign(h[k_ + 1] - h[k_]); x += [z_ - .0006 * sg_, z_ + sg_ * (.0006 if yy == y1 else 2 * gap)]
            x = [z_ for z_ in x if a <= z_ <= b]
            x = np.unique(np.round(x, 4)); h_x = np.interp(x, ds, h); t0 = np.maximum(np.interp(x, ds, l), y0); t1 = np.where((h_x - y1 < thin_) & (y1 < top - .02), h_x, np.minimum(h_x, y1)) if not follow else np.minimum(h_x, y1); low0_ = (h_x - y0 < thin_) & (y0 > l.min() + .02) & (np.interp(x, ds, l) < y0 - .1) & (not follow); t1 = np.where(low0_, t0 - 1, t1); k = t1 - t0 > .004; k = k | ((np.r_[k[1:], False] | np.r_[False, k[:-1]]) & (t1 - t0 > -.004))
            if k.sum() < 2: continue
            x, t0, t1 = x[k], t0[k], np.maximum(t1, t0)[k]; c0, c1 = a == 0 and ends[0], b == run.L and ends[1]; odd = int(round((y - top if follow else y) / course)) % 2; g0, g1 = (-.023 if c0 else gap), gap;      # at an outer corner the stones of the wall that begins there go round it, those of the one that ends there stop behind them: nothing comes out through a face
            q0, n0, _, _ = run.at(a + .005); q1, _, _, _ = run.at(b - .005); t = q1 - q0; L = np.hypot(*t)
            if L < .06: continue
            n = np.array([t[1], -t[0]]) / L; n = n if n @ n0 > 0 else -n; in_ = run.cum[(run.cum > a + .02) & (run.cum < b - .02)]; B_ = None
            if len(in_) and max(abs((run.at(z)[0] - q0) @ n) for z in in_) > .003: i_ = np.searchsorted(run.cum, (np.r_[a, in_] + np.r_[in_, b]) / 2) - 1; B_ = Bow(q0, q1, n, [q0, *(run.at(z)[0] for z in in_), q1], [run.c[k_]['n'] for k_ in i_])
            u = (x - a) / (b - a) if B_ is None else np.interp(x, np.r_[a, in_, b], np.maximum.accumulate(B_.s)) / L; u[0] += g0 / L if u[0] < .01 else 0; u[-1] -= g1 / L if u[-1] > .99 else 0; bb = np.interp(x, dd, base)
            lo2, hi2 = t0 + bb + 2 * gap * (t0 > l.min() + .02), t1 + bb - gap - under * (t1 > np.interp(x, ds, h) - .002); mid = (lo2 + hi2) / 2; thin = hi2 < lo2; lo2, hi2 = np.where(thin, mid, lo2), np.where(thin, mid, hi2); pts = np.r_[np.c_[u, lo2], np.c_[u, hi2][::-1]]; low_ = (t0 + bb).min() < fo + REACH; e = .024 if c0 or c1 else r.uniform(.016, min(near, .03)) if h.max() - y1 < .1 else r.uniform(.016, near) if low_ else r.uniform(.03, far)
            stone(q0, q1, n, _lean(pts * [L, 1]) / [L, 1], e, shade(col[0] if r.random() < .8 else col[1 + r.integers(len(col) - 1)], r), bevel, mat, .06, shut=True, bow=B_)
        y += course
def bends(run, js, corner=24., most=44., least=.3):
    """a joint at every real corner; over a gentle bend the stones bend with the wall, but none goes too far round. No stone narrower than `least` if its neighbour can take it"""
    way = lambda d: np.degrees(np.arctan2(*run.at(d)[1])); turn_ = lambda a, b: abs((a - b + 180) % 360 - 180)
    must = [z for z in run.cum[1:-1] if turn_(way(z - .004), way(z + .004)) > corner]; i = 0
    while i < len(must) - 1:                                      # two corners a hand apart are one, cut off: the stones go round it
        if must[i + 1] - must[i] < .4: a, b = must[i:i + 2]; must[i:i + 2] = [(a + b) / 2] if turn_(way(a - .004), way(b + .004)) > most else []
        else: i += 1
    out = [js[0]]; hard = set(must); js = [z for z in js if all(abs(z - q) > .2 for q in must) or z in (js[0], js[-1])]; js = sorted(set(js) | hard)
    for a, b in zip(js, js[1:]):
        todo = [(a, b)]
        while todo:
            a, b = todo.pop(0); z = run.cum[(run.cum > a + .01) & (run.cum < b - .01)]
            if len(z) and turn_(way(a + .004), way(b - .004)) > most and b - a > 2 * least: m = (a + b) / 2; todo = [(a, m), (m, b)] + todo; continue
            out.append(b)
    k = 1
    while k < len(out):                                           # too narrow: the joint nobody needs goes
        if out[k] - out[k - 1] < least and len(out) > 2:
            free = [i for i in (k - 1, k) if 0 < i < len(out) - 1 and out[i] not in hard]
            if free: del out[min(free, key=lambda i: out[i + 1] - out[i - 1])]; k = max(k - 1, 1); continue
        k += 1
    return out
def _lean(p, tol=.006):
    """without points that lie on a straight line between their neighbours, one at a time so that no corner is lost"""
    o = np.array(p, float); p = [(*q, i) for i, q in enumerate(o)]; k = 0; m = len(o)      # what went before counts too, or a curve is eaten up bit by bit
    while k < len(p) and len(p) > 3:
        a, q, b = p[k - 1], p[k], p[(k + 1) % len(p)]; l = np.hypot(b[0] - a[0], b[1] - a[1]); z = o[np.arange(a[2] + 1, b[2] + (m if b[2] <= a[2] else 0)) % m]; d = np.abs((b[0] - a[0]) * (z[:, 1] - a[1]) - (b[1] - a[1]) * (z[:, 0] - a[0])).max() / l if l > .01 else 0
        if d < tol or np.hypot(q[0] - a[0], q[1] - a[1]) < .004: del p[k]; k = max(k - 1, 0)
        else: k += 1
    return np.array(p)[:, :2]
def joined(ws):
    """walls over one another on the same line made one"""
    d = {}; out = []
    for w in ws: d.setdefault(tuple(np.round(np.r_[w['p'].ravel(), w['n']], 3)), []).append(w)
    for l in d.values():
        l.sort(key=lambda w: w['lo'].min()); c = [dict(l[0])]
        for w in l[1:]:
            if np.abs(w['lo'] - c[-1]['hi']).max() < .02: c[-1]['hi'] = w['hi']
            else: c.append(dict(w))
        out += c
    return out
def columns(run, col, r, wide=(.7, 1.5), deep=.35, over=(-.35, -.05), low=-1., mat='rock', lean=1.2, reach=REACH, base=None):
    """upright slabs of rock, shoulder to shoulder: flush up to `reach` over the ground, then standing out"""
    d = -r.uniform(0, .5)
    while d < run.L:
        w = r.uniform(*wide); a, b = max(d, 0), min(d + w, run.L); d += w
        if b - a < .2: continue
        (q0, _, l0, h0), (q1, _, l1, h1) = run.at(a), run.at(b); i = min(max(np.searchsorted(run.cum, (a + b) / 2) - 1, 0), len(run.c) - 1); f = foot(run.c[i]); h, l = min(h0, h1), max(min(l0, l1), low); t = q1 - q0; L = np.hypot(*t)
        if h - l < .3 or L < .1: continue
        n = np.array([t[1], -t[0]]) / L; n = n if n @ run.c[i]['n'] > 0 else -n; bow = max((run.at((a + b) / 2)[0] - (q0 + q1) / 2) @ n, 0); z = .5; F = frame((t[0], 0, t[1])); m = (q0 + q1) / 2; c = col[r.integers(len(col))]
        cut = max(min(h, f + reach + r.uniform(0, .5)), l); ys = [l - .05]
        while ys[-1] < cut - 1.1: ys.append(min(ys[-1] + r.uniform(1.0, 2.0), cut))
        ys[-1] = cut if len(ys) > 1 else ys[-1]; ys += [cut] if ys[-1] < cut else []
        for u, v in zip(ys, ys[1:]):
            if v - u > .1: cbox(mat, W3(m + n * (r.uniform(.015, NEAR) + bow - z), (u + v) / 2), (L / 2, (v - u) / 2 - .01, z), F, shade(c, r, .08), min(.12, L * .16), .01, 0, r)
        if h - cut < .5: continue
        y1 = h + r.uniform(*over); ys = [cut, y1] if y1 - cut < 1.8 or r.random() < .4 else [cut, cut + (y1 - cut) * r.uniform(.35, .7), y1]; e = r.uniform(.08, deep)
        for u, v in zip(ys, ys[1:]): cbox(mat, W3(m + n * (e + bow - z), (u + v) / 2), (L / 2, (v - u) / 2 - .015, z), F @ axes(0, r.normal() * lean, r.normal() * lean), shade(c, r, .08), min(.18, L * .2), .04, .06, r); e = np.clip(e + r.normal() * .09, .05, deep)
def _inner(g, b):
    """the flat top of a stone with this outline: a point for each of its corners"""
    p = np.array(g.exterior.coords)[:-1]; d1 = np.roll(p, -1, 0) - p; d1 /= np.hypot(*d1.T)[:, None].clip(1e-9); d0 = np.roll(d1, 1, 0); in1, in0 = np.c_[-d1[:, 1], d1[:, 0]], np.c_[-d0[:, 1], d0[:, 0]]; k = G.Polygon(p + (in0 + in1) / (1 + (in0 * in1).sum(1, keepdims=True)).clip(.4) * b)
    return k if k.is_valid and k.area > .97 * g.buffer(-b, join_style='mitre', mitre_limit=2).area and k.area < g.area and len(k.exterior.coords) == len(g.exterior.coords) else None
CAPH = .11                                                    # how thick the stones on top of a wall are
def unit_(v): return v / np.linalg.norm(v, axis=1, keepdims=True).clip(1e-9)
def flags(poly, f, r, cells, col, lift=(0, .014), gap=.03, mat='stone', bev=.05, tris=None, over=None):
    """flat stones on a floor: cells are polygons, cut to `poly`, laid at height f"""
    tree = shapely.STRtree(cells); poly = poly.buffer(-.01) if over is None else over      # over: stones on top of a wall, a finger's breadth out over its sides
    for i in tree.query(poly, predicate='intersects'):
        c = cells[i].intersection(poly).buffer(-gap - .03, join_style='mitre').buffer(.03, quad_segs=1) if over is None else cells[i].buffer(-gap - .008, join_style='mitre').buffer(.008, quad_segs=1).intersection(poly)
        for g in shapely.get_parts(c):
            if g.geom_type != 'Polygon' or g.area < .012: continue
            g = G.polygon.orient(g.simplify(.02)); ii = next((q for q in (_inner(g, b) for b in (bev, bev * .5, .01, .003)) if q is not None), G.Polygon()); z = r.uniform(*lift); tl = r.normal(0, .004, 2); h_ = f(np.array(g.exterior.coords)); z, tl = (z, tl) if np.ptp(h_) < .04 else (-.006, tl * 0); k = shade(col[0] if r.random() < .75 else col[r.integers(len(col))], r, .10)
            if ii.geom_type != 'Polygon' or ii.is_empty or g.interiors: continue
            T = tri2(ii); a, b = (np.array(k_.exterior.coords)[:-1] for k_ in (g, ii))
            if not len(T): continue
            bent = False
            if tris and max(np.abs(f(p_ * u_ + q_ * (1 - u_)) - f(p_) * u_ - f(q_) * (1 - u_)).max() for a_, b_ in ((0, 1), (1, 2), (2, 0)) for p_, q_ in [(T[:, a_], T[:, b_])] for u_ in (.25, .5, .75)) > .005:      # the ground bends under it: the stone is bent just as much
                under_ = tris(ii); c_ = [k_ for t_ in [*under_, *shapely.get_parts(ii.difference(shapely.unary_union(under_)))] for k_ in shapely.get_parts(t_.intersection(ii)) if k_.geom_type == 'Polygon' and k_.area > 1e-6]; T = np.concatenate([tri2(k_) for k_ in c_]); t_ = np.stack([T[..., 0], f(T.reshape(-1, 2)).reshape(-1, 3), T[..., 1]], 2); g_ = np.cross(t_[:, 1] - t_[:, 0], t_[:, 2] - t_[:, 0]); T = T[np.abs(g_[:, 1]) > .45 * np.linalg.norm(g_, axis=1)];      # no hairs along a bend: they would stand upright
                bent = True; z, tl = -.004, tl * 0; e_ = shapely.get_coordinates([t_.exterior for t_ in under_]).reshape(-1, 4, 2); e_ = np.concatenate([e_[:, k_:k_ + 2] for k_ in range(3)]); lip = 0 if over is None else .08 / np.hypot(*(e_[:, 1] - e_[:, 0]).T).clip(.05); na, nb = [], []
                for a0, a1, b0, b1 in zip(a, np.roll(a, -1, 0), b, np.roll(b, -1, 0)):
                    d_, w_ = b1 - b0, e_[:, 1] - e_[:, 0]; hr_ = min(.02, .003 / max(np.hypot(*d_), .01)); D_ = X2(d_, w_); ok = np.abs(D_) > 1e-9; D_ = np.where(ok, D_, 1); u_ = X2(e_[:, 0] - b0, w_) / D_; v_ = X2(e_[:, 0] - b0, np.broadcast_to(d_, w_.shape)) / D_; u_ = np.unique(np.r_[0, u_[ok & (u_ > hr_) & (u_ < 1 - hr_) & (v_ > -1e-6 - lip) & (v_ < 1 + 1e-6 + lip)].round(4)])[:, None]; na.append(a0 + (a1 - a0) * u_); nb.append(b0 + d_ * u_)
                a, b = np.concatenate(na), np.concatenate(nb)
            q = T.reshape(-1, 2); m = q.mean(0); V = np.c_[q[:, 0], f(q) - OFF + z + .01 + (q - m) @ tl, q[:, 1]]; F = np.arange(len(V)).reshape(-1, 3); c_ = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, 1] < 0; F[c_] = F[c_][:, ::-1]; bag.add(mat, V, np.tile([0, 1., 0], (len(V), 1)), k, F)
            n = len(a); o = a - b; o /= np.linalg.norm(o, axis=1, keepdims=True).clip(1e-6); j = np.arange(n); k2 = (j + 1) % n; B3 = np.c_[b[:, 0], f(b) - OFF + z + .01 + (b - m) @ tl, b[:, 1]]
            if over is None:
                A3 = np.c_[a[:, 0], f(a) - OFF - .03, a[:, 1]]; V = np.r_[A3, B3]; N = np.r_[np.c_[o[:, 0] * .8, np.full(n, .6), o[:, 1] * .8], np.tile([0, 1., 0], (n, 1))]; F = np.r_[np.c_[j, k2, k2 + n], np.c_[j, k2 + n, j + n]]; fl = (np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]) * N[F].sum(1)).sum(1) < 0; F[fl] = F[fl][:, ::-1]; bag.add(mat, V, N, k * .8, F, False); continue
            # a stone on a wall is a slab: a narrow bevel, an upright edge a hand high, and its underside. Where the wall's top goes down a step the edge reaches down to the next stone
            fb = f(b); fa = np.clip(f(a), fb - .045, fb + .045); in_ = shapely.contains_xy(over, *(a + o * .07).T); low = np.where(in_, np.maximum(np.minimum(f(a + o * .07), f(a + o * .14)) - .03, fa - .5), 9e9); low = np.minimum(np.where(np.isfinite(low), low, 9e9), np.minimum(fa, fb) - CAPH)
            A3, D3, E3 = np.c_[a[:, 0], np.minimum(fa, fb + .02) - OFF - .012, a[:, 1]], np.c_[a[:, 0], low - OFF, a[:, 1]], np.c_[b[:, 0], fb - OFF - CAPH, b[:, 1]]
            def ring_of(lo_, hi_, n_, dark):
                V = np.r_[lo_, hi_]; cut = [np.r_[np.c_[j, k2, k2 + n], np.c_[j, k2 + n, j + n]], np.r_[np.c_[j, k2, j + n], np.c_[k2, k2 + n, j + n]]]; w = np.r_[n_ + n_[k2], n_ + n_[k2]]; c = [np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]) for F in cut]; sg = 1 if sum(((q * w).sum(1)).sum() for q in c) > 0 else -1      # all of it turns one way; each piece is cut along the diagonal that folds less
                g = [((q * w).sum(1) * sg / np.linalg.norm(q, axis=1).clip(1e-9)).reshape(2, n).min(0) for q in c]; F = np.where(np.tile(g[1] > g[0] + 1e-6, 2)[:, None], cut[1], cut[0]); F = F if sg > 0 else F[:, ::-1]; bag.add(mat, V, np.r_[n_, n_], k * dark, F, False); bent and bag.add(mat, V - np.r_[n_, n_] * .002, -np.r_[n_, n_], k * .3, F[:, ::-1], False)      # dark from behind where the stone bends and may leave a hair open
            side_ = np.c_[o[:, 0], np.zeros(n), o[:, 1]]; ring_of(A3, B3, unit_(side_ * .7 + [0, .7, 0]), .95); ring_of(D3, A3, side_, .8); ring_of(D3, E3, np.tile([0, -1., 0], (n, 1)), .5)
            for t_, d_, n_ in ((tri2(grid(ii.buffer(-.004), .3)), .02, 1), (T, CAPH, -1)):      # its heart, for the hair's breadth a bent stone may leave open, and its underside
                q_ = t_.reshape(-1, 2); V = np.c_[q_[:, 0], f(q_) - OFF - d_, q_[:, 1]]; F = np.arange(len(V)).reshape(-1, 3); fl = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, 1] * n_ < 0; F[fl] = F[fl][:, ::-1]; bag.add(mat, V, np.tile([0, float(n_), 0], (len(V), 1)), k if n_ > 0 else k * .5, F, False)
def coping(u, r, size=1.15):
    """stones across a narrow wall's top, one after the other along it"""
    out = []
    for g in shapely.get_parts(u):
        if g.geom_type != 'Polygon' or g.area < .02: continue
        w = next((k for k in np.linspace(.9, .05, 18) if not g.buffer(-k).is_empty), .02); mid = shapely.get_parts(g.buffer(-w * .93)); pts = []
        for m in mid:
            l = m.exterior.length
            for d in np.arange(0, l, .06):
                q = np.array(m.exterior.interpolate(d).coords[0])
                if all(np.hypot(*(q - p)) > s for p, s in pts): pts.append((q, size * r.uniform(.75, 1.2)))
        out += [c.intersection(g.buffer(.06, join_style='mitre')) for c in shapely.get_parts(shapely.voronoi_polygons(G.MultiPoint([p for p, _ in pts]), extend_to=g.buffer(1)))] if len(pts) > 1 else [g.buffer(.06, join_style='mitre')]
    return [q for c in out for q in shapely.get_parts(c) if q.geom_type == 'Polygon' and q.is_valid]
def road_cells(f, w, course=(.75, 1.15), r=None, n=4):
    out = []; d = 0
    while d < f.cum[-1] - .2:
        c = r.uniform(*course); x = [-w / 2]; 
        while x[-1] < w / 2 - .5: x.append(x[-1] + r.uniform(.9, 1.9))
        x[-1] = w / 2; x = np.array(x); x[1:-1] += r.uniform(-.2, .2)
        for a, b in zip(x, x[1:]): out.append(G.Polygon([f.side(d, a)[0], f.side(d, b)[0], f.side(min(d + c, f.cum[-1]), b)[0], f.side(min(d + c, f.cum[-1]), a)[0]]))
        d += c
    return [c for c in out if c.is_valid]
def polar_cells(c, rs, r, size=1.3, a0=0):
    out = []
    for r0, r1 in zip(rs, rs[1:]):
        n = max(5, int(2 * np.pi * (r0 + r1) / 2 / size)); o = r.uniform(0, 1)
        for i in range(n): a = np.radians(np.linspace(360 * (i + o) / n, 360 * (i + 1 + o) / n, 4)); out.append(G.Polygon(np.r_[np.c_[c[0] + r1 * np.cos(a), c[1] + r1 * np.sin(a)], np.c_[c[0] + r0 * np.cos(a), c[1] + r0 * np.sin(a)][::-1]]))
    return out
def crazy_cells(b, size, r):
    """old paving: big slabs split again and again, never quite square"""
    x0, y0, x1, y1 = b; c = G.Point((x0 + x1) / 2, (y0 + y1) / 2); todo = [A.rotate(G.box(x0 - 3, y0 - 3, x1 + 3, y1 + 3).buffer(max(x1 - x0, y1 - y0) * .25, join_style='mitre'), r.uniform(12, 38), origin=c)]; out = []
    while todo:
        p = todo.pop(); q = np.array(p.minimum_rotated_rectangle.exterior.coords)[:4]; e0, e1 = q[1] - q[0], q[2] - q[1]; l0, l1 = np.hypot(*e0), np.hypot(*e1)
        if l0 < l1: e0, e1, l0, l1 = e1, e0, l1, l0
        if p.area < (size * r.uniform(.95, 1.75)) ** 2 and l0 < size * 2.3 or l0 < size * .7: out.append(p); continue
        m = np.array(p.centroid.coords[0]) + e0 / l0 * l0 * r.uniform(-.17, .17); d = e1 / l1 + e0 / l0 * r.normal() * .10; d = d * 400
        for g in shapely.get_parts(shapely.ops.split(p, G.LineString([m - d, m + d]))): todo.append(g)
    return out
FLOOR = dict(moss=('soft', 'moss'), earth=('soft', 'earth'), quarry=('soft', 'quarry'), pave=('stone', 'seam'), road=('stone', 'seam'), yard=('stone', 'seam'), yard2=('stone', 'seam'), dais=('stone', 'seam'), flag=('stone', 'seam'), steps=('stone', 'seam'), timber=('wood', 'black'), cap=('stone', 'seam'), none=('stone', 'seam'), hedge=('hedge', 'leaf'), plank=('wood', 'timber3'), water=('metal', 'water'))
def base_floor(p, g, mat, col, up=1, sink=0.):
    T = tri2(p).reshape(-1, 2)
    if not len(T): return
    V = np.c_[T[:, 0], g(T) - OFF - sink, T[:, 1]]; F = np.arange(len(V)).reshape(-1, 3); n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); c = n[:, 1] * up < 0; F[c] = F[c][:, ::-1]; n[c] *= -1; n /= np.linalg.norm(n, axis=1, keepdims=True).clip(1e-9); bag.add(mat, V, np.repeat(n, 3, 0), col, F); bag.add('wood', V - np.repeat(n, 3, 0) * .0005, -np.repeat(n, 3, 0), C_['black'], F[:, ::-1], False)      # and dark from behind: no light through a joint
def boards(run, r, wide=.2, pal=('timber2', 'timber', 'timber2')):
    """level planks along the side of a bridge"""
    for w in run.c:
        t = w['p'][1] - w['p'][0]; L = np.hypot(*t); h = (w['hi'] - w['lo']).mean(); k = max(1, int(round(h / wide)))
        for i in range(k):
            f0, f1 = i / k, (i + 1) / k; a = W3(w['p'][0], w['lo'][0] + (w['hi'][0] - w['lo'][0]) * (f0 + f1) / 2); b = W3(w['p'][1], w['lo'][1] + (w['hi'][1] - w['lo'][1]) * (f0 + f1) / 2); n = np.array([w['n'][0], 0, w['n'][1]]); beam('wood', a + n * (r.uniform(.005, .02) - .01), b + n * (r.uniform(.005, .02) - .01), .03, h / k - .012, shade(C_[pal[r.integers(len(pal))]], r, .1), .006, 0)
def over_steps(q):
    """is it the ground, not the stairs' own slope, that one stands on here?"""
    for a2, b2, d, n_, L_, f, w, cr in STEPS:
        if isinstance(f, Max) and 0 <= (q[0] - a2) @ d <= L_ and abs((q[0] - a2) @ [-d[1], d[0]]) <= w / 2: return f.g(q)[0] > f.f(q)[0] - .02
    return False
def dress(): floors(); sides()
def floors():
    r = rng('ground'); by = {}; flight_ = {}; STAIRS = shapely.unary_union([G.Polygon([a2 + s * w / 2, a2 + d * L_ + s * w / 2, a2 + d * L_ - s * w / 2, a2 - s * w / 2]) for a2, b2, d, n_, L_, f, w, cr in STEPS for s in [np.array([-d[1], d[0]])]]); ROWS = np.array([G.Polygon([a2 + d * L_ * i / k + s * w * (j / 8 - .5), a2 + d * L_ * (i + 1) / k + s * w * (j / 8 - .5), a2 + d * L_ * (i + 1) / k + s * w * ((j + 1) / 8 - .5), a2 + d * L_ * i / k + s * w * ((j + 1) / 8 - .5)]) for a2, b2, d, n_, L_, f, w, cr in STEPS for s in [np.array([-d[1], d[0]])] for k in [int(np.ceil((float(f(b2[None])[0]) - float(f(a2[None])[0])) / .155))] for i in range(k) for j in range(8)]); ROWS_T = shapely.STRtree(ROWS); FIRST = np.array([i == 0 for a2, b2, d, n_, L_, f, w, cr in STEPS for k in [int(np.ceil((float(f(b2[None])[0]) - float(f(a2[None])[0])) / .155))] for i in range(k) for j in range(8)])
    for k_, (f, col) in enumerate(P.faces):
        for i, c in enumerate(col):
            o = c[2]; m, k = FLOOR[o['mat']]
            if o['tag'] in ('house', 'fb'): base_floor(f, c[1], 'stone', C_['black']); continue      # under a roof
            if o['tag'] == 'pillar': continue
            
            if o['tag'] == 'stairs':                          # under the steps the slope lies deep; beside them it is what one stands on
                on_ = f.intersection(STAIRS)
                for iq in ROWS_T.query(on_):                  # where the ground is higher than the lowest steps it lies over them
                    g_ = ROWS[iq].intersection(on_)
                    if g_.area > 1e-5: hid = over_steps(np.array(g_.representative_point().coords)); base_floor(g_, c[1], *(('soft', C_['moss']) if hid or any(over_steps(q_[None]) for x_, y_, X_, Y_ in [ROWS[iq].buffer(.2).bounds] for q_ in np.stack(np.meshgrid(np.linspace(x_, X_, 6), np.linspace(y_, Y_, 6)), -1).reshape(-1, 2)) else (m, C_[k])), 1, 0. if hid else .085)
                base_floor(f.difference(STAIRS), c[1], m, C_[k]); f = on_
            elif o['mat'] in ('road', 'pave', 'yard', 'yard2', 'dais', 'flag', 'cap') and (o['mat'] == 'cap' or not isinstance(c[1], Flat)): base_floor(f, c[1], m, C_[k], 1, .035); flight_.setdefault((id(o), id(c[1])), [c[1], [], .034 if o['mat'] == 'cap' else -.0005])[1].append(f)      # the bed under paving that rises and falls lies deep enough never to show through its stones
            else: base_floor(f, c[1], m, C_[k])
            if o['tag'] == 'stairs': flight_.setdefault(id(o), [c[1], []])[1].append(f)
            if o['tag'] in ('pillar', 'timber'): continue
            if o['tag'] in ('stairs', 'hedge', 'bridge', 'bridgerail'): continue
            by.setdefault((id(o), type(c[1]).__name__, id(o) if c[1] is o['top'] else round(float(c[1](np.array(f.representative_point().coords))[0]), 1) if o['mat'] == 'cap' else id(c[1])), [o, [], {}])[1].append((f, c[1]))
        for c in col:
            if c[0] is not None: b = c[3]['mat'] == 'plank'; base_floor(f, c[0], 'wood' if b else 'stone', C_['timber3'] * .8 if b else C_['dark'], -1)
    for g, fs, *dp in flight_.values():                            # the slope under the steps lies a little deep: shut down to it all round
        for f in shapely.get_parts(shapely.unary_union(fs, grid_size=.002)):
            f = G.polygon.orient(f)
            for a, b in [e for k in (f.exterior, *f.interiors) for q in [np.array(k.coords)] for e in zip(q, q[1:])]:
                dp_ = dp[0] if dp else -.0005; h = g(np.array([a, b])); m = (b - a)[::-1] * [-1, 1]; m = m / max(np.hypot(*m), 1e-9); back(dict(p=np.array([a, b]) + m * .0003, n=m, lo=h - .09, hi=h - dp_), 'stone', C_['seam'], dark=False); back(dict(p=np.array([a, b]), n=-m, lo=h - .09, hi=h - max(dp_, 0)), 'stone', C_['seam'], dark=False)
    tops = [(k, *q) for k, v in by.items() if v[0]['mat'] == 'cap' for q in v[1]]; own = {k: by.pop(k)[0] for k in {q[0] for q in tops}}; by.update({('top', i): [own[l[0][0]], [(f, g) for _, f, g in l], {}] for i, l in enumerate(tops_joined(tops))})
    town_c = road_cells(RA, 8.2, r=r); pol = polar_cells(BASE, [0, 1.6, 3.2, 4.8, 6.4, 8, 9.6, 11.2], r); dai = polar_cells((0, 0), [0, 1.2, 2.4, 3.4, 4.7, 6., 7.2, 8.4], r, 1.5)
    top = polar_cells((0, 0), [8.4, 9.6, 10.9, 12.4, 14, 15.6, 17.4], r, 1.7)
    by = [(o, fs, shapely.unary_union([f for f, _ in fs], grid_size=.002).buffer(.03, join_style='mitre').buffer(-.03, join_style='mitre')) for o, fs, _ in by.values()]
    for k_, (o, fs, u) in enumerate(by):
        m = o['mat']      # hairlines between its pieces are no edges
        if m == 'road': cells = town_c
        elif m == 'yard2': cells = pol
        elif m == 'dais': cells = dai
        elif m in ('cap', 'flag') and u.area / max(u.length / 2, .01) < (.95 if m == 'cap' else .62): cells = coping(u, r)
        elif m in ('pave', 'yard', 'flag', 'cap'): cells = crazy_cells(u.bounds, dict(pave=1.35, cap=1.15).get(m, 1.1), r)
        else: continue
        colr = dict(road=['flag', 'flag3', 'flag2'], pave=['flag2', 'flag', 'stone2'], yard=['flag3', 'flag', 'warm'], yard2=['flag', 'flag3', 'flag2'], dais=['flag', 'flag3', 'flag2'], flag=['stone2', 'flag2', 'stone'], cap=['stone', 'warm', 'stone'])[m]
        t = shapely.STRtree([f for f, _ in fs]); flags(u, lambda q, t=t, fs=fs: on(t, fs, q), r, cells, [C_[c] for c in colr], gap=.03 if m != 'cap' else .006, bev=.05 if m != 'cap' else .032, tris=lambda g, t=t, fs=fs: under(t, fs, g), over=u.buffer(.035, join_style='mitre', mitre_limit=1.5) if m == 'cap' else None)
def sides():
    runs = {}
    inside = shapely.unary_union([h.box(-h.W / 2, h.W / 2, -h.D / 2, h.D / 2).buffer(-.02) for h in H]); shapely.prepare(inside)
    for w in P.walls:
        o = w['op']; t = o['tag']; x = w['p'].mean(0) + w['n'] * .06
        if t == 'fb': back(w, 'stone', C_['black'], .10); continue      # houses.py draws it
        if t == 'pillar': continue      # landmarks.py turns them round, with a dark core of their own
        if t == 'timber': back(w, 'wood', C_['black'], .06); continue      # stacked beams, landmarks.py
        f_ = next((e for e in ARCHES if (t in ('porch', 'open', 'tomb') or o['side'] in ('none', 'block')) and w['hi'].max() < e[3] and abs((w['p'] - e[0]) @ e[1]).max() < .025 and abs((w['p'] - e[0]) @ [-e[1][1], e[1][0]]).max() < e[2] + .012 and w['n'] @ e[1] < -.98), None)
        if f_: back(w, 'stone', C_['seam'], .10 if f_[2] == 5. else 0.); continue      # the front of a gate in the hill: its stones are laid round its arch; or of a house: houses.py lays them
        if t == 'house' and not shapely.contains_xy(inside, *x): back(w, 'stone', C_['black'], .10); continue       # houses.py draws the front of it
        runs.setdefault(('house', 0) if t == 'house' else (o['side'], id(o) if o['side'] in ('cut', 'plank') else 0), []).append(w)
    corners = {}
    for w in P.walls: [corners.setdefault(tuple(np.round(q, 2)), []).append(w) for q in w['p']]
    for (s, _), ws in runs.items():
        for c in chains(joined(ws)):
            R = Run(c); drop = max((w['hi'] - w['lo']).max() for w in c); r = rng('w', *c[0]['p'][0], R.L)
            if s in ('block', 'none', 'room', 'house'):
                for w in c: back(w if w['op']['mat'] != 'cap' else dict(w, hi=np.maximum(w['hi'] - .034, np.minimum(w['lo'], w['hi']))), 'stone', C_['seam'])      # under the stones of its top: it would show in their joints
                pal = [C_['stone'], C_['stone2'], C_['warm'], C_['stone']] if s in ('block', 'none') else [C_['stone2'], C_['dark'] * 1.2, C_['warm'] * .85]
                if drop > .06 and R.L > .06: blocks(R, pal, .62 if drop > 1.6 else max(.3, min(.62, drop / max(1, round(drop / .5)))), (.8, 1.7) if s == 'block' else (.7, 1.4), r=r, follow=drop <= 1.6, under=CAPH - .012 if c[0]['op']['mat'] == 'cap' else 0., ends=(turn(c[0], corners, 0), turn(c[-1], corners, 1)))
            elif s == 'rock':
                for w in c: back(w, 'rock', C_['dark'])
                if drop > .3 and R.L > .3: columns(R, [C_['rock'], C_['rock2'], C_['rock']], r)
            elif s == 'cut':
                for w in c: back(w, 'stone', C_['pale2'] * .5)
                if drop > .12 and R.L > .2: blocks(R, [C_['pale'], C_['pale2'], C_['pale']], 1.5 if drop > 1.4 else .7, (1.3, 2.6), .1, r, .07, ends=(turn(c[0], corners, 0), turn(c[-1], corners, 1)))
            elif s == 'hedge':
                for w in c: back(w, 'hedge', C_['leaf'])
            elif s == 'plank':
                for w in c: back(w, 'wood', C_['timber3'])
                boards(R, r)
            elif s == 'cliff':
                for w in c: back(w, 'rock' if drop > 3 else 'stone', C_['dark'] if drop > 3 else C_['seam'])
                if drop > 3: columns(R, [C_['rock'], C_['rock2'], C_['dark'] * 1.3], r, (1.8, 3.6), .7, (-2.6, -1.9), -13.5, 'rock', 2, reach=99 if foot(c[0]) > -20 else -99); columns(R, [C_['rock'], C_['dark'] * 1.3], r, (1.5, 3.2), 1.6, (-9, -3), -13.5, 'rock', 4, reach=-99) if foot(c[0]) < -20 else None; foot(c[0]) < -20 and blocks(R, [C_['stone'], C_['stone2'], C_['warm']], .55, r=r, lowest=max(w['hi'].max() for w in c) - 2.9)
                else: blocks(R, [C_['stone'], C_['stone2'], C_['warm']], .55, r=r, under=CAPH - .012 if c[0]['op']['mat'] == 'cap' else 0.)
_seen = {}
def tops_joined(l, tol=.03):
    """the tops of walls that carry on into one another at one height, whatever they were made by: one row of stones"""
    F_ = [q[1] for q in l]; t = shapely.STRtree(F_); up = list(range(len(l)))
    def root(i):
        while up[i] != i: up[i] = up[up[i]]; i = up[i]
        return i
    for i, j in zip(*t.query(F_, predicate='dwithin', distance=.004)):
        if i >= j or root(i) == root(j): continue
        c = F_[i].buffer(.006).intersection(F_[j].buffer(.006))
        if c.is_empty or c.length < .1: continue
        q = shapely.get_coordinates(c); q = np.r_[q[q[:, 0].argmin()][None], q[q[:, 0].argmax()][None], q.mean(0)[None]]
        if np.abs(l[i][2](q) - l[j][2](q)).max() < tol: up[root(i)] = root(j)
    d = {}; [d.setdefault(root(i), []).append(q) for i, q in enumerate(l)]; return list(d.values())
def under(t, fs, g):
    """the plan's triangles under a stone"""
    return [k for i in t.query(g, predicate='intersects') for k in map(G.Polygon, tri2(fs[i][0])) if k.intersects(g)]
def on(t, fs, q):
    """the touched height at these points: the plan's own triangles, not the smooth function they come from"""
    i, j = t.query(shapely.points(q), predicate='dwithin', distance=.02); h = np.full(len(q), np.nan); far = np.setdiff1d(np.arange(len(q)), i)
    if len(far): i2, j2 = t.query(shapely.points(q[far]), predicate='dwithin', distance=.09); o_ = np.argsort(shapely.distance(shapely.points(q[far][i2]), t.geometries[j2]), kind='stable'); i2, j2 = i2[o_], j2[o_]; i, j = np.r_[i, far[i2]], np.r_[j, j2]      # a little past the edge: carried on
    seen = _seen.setdefault(id(fs), {})
    best = np.full(len(q), -np.inf)
    for a, b in zip(i, j):
        if best[a] >= -1e-6: continue
        if b not in seen: T = tri2(fs[b][0]); seen[b] = (T, fs[b][1](T.reshape(-1, 2)).reshape(-1, 3))
        if not len(seen[b][0]): continue
        T, H_ = seen[b]; d = T[:, 1:] - T[:, :1]; e = q[a] - T[:, 0]; D = d[:, 0, 0] * d[:, 1, 1] - d[:, 0, 1] * d[:, 1, 0]; u = (e[:, 0] * d[:, 1, 1] - e[:, 1] * d[:, 1, 0]) / D; v = (d[:, 0, 0] * e[:, 1] - d[:, 0, 1] * e[:, 0]) / D; m = np.minimum(np.minimum(u, v), 1 - u - v); k = m.argmax()
        if m[k] < -1e-6:                                      # beside all of them: the nearest, and from one narrower than a hand only its edge
            g_ = [G.Polygon(t_).distance(G.Point(q[a])) for t_ in T]; k = int(np.argmin(g_)); m = m.copy(); m[k] = -1e-3 - g_[k]; w = np.array([1 - u[k] - v[k], u[k], v[k]]); l_ = np.linalg.norm(T[k] - np.roll(T[k], 1, 0), axis=1).max()
            if abs(D[k]) / max(l_, 1e-9) < .15: w = w.clip(0); w /= w.sum()
        else: w = np.array([1 - u[k] - v[k], u[k], v[k]])
        if m[k] > best[a] and m[k] > -.12: best[a] = m[k]; h[a] = H_[k] @ w
    bad = ~np.isfinite(h)
    if bad.any(): h[bad] = fs[0][1](q[bad])
    return h
if __name__ == '__main__':
    P.build(); dress(); print({k: (sum(map(len, v[0])), sum(map(len, v[3]))) for k, v in bag.b.items()})
