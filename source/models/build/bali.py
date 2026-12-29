"""Bali, measured off concepts/round-11/bali-turnaround.png (354 px a metre, floor at 718) and bali-face.png (1538 px a metre, chin at 500).
x: his right, y: forward, z: up. 1.80 m with his hair. Right shoulder and arm bare, the left arm in a quilted sleeve with a plain bracer."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
SKIN = mat('skin', '966654'); SKINL = mat('skin_line', '6c4238'); SKIND = mat('skin_deep', '56302d'); BROW = mat('brow', '1c1718'); HAIR = mat('hair', '322b28'); HAIRD = mat('hair_dark', '1a1514')
LINEN = mat('linen', 'dccfb8'); LINENF = mat('linen_fold', 'a3958a'); LINENI = mat('linen_in', '8f8273'); TRIM = mat('trim', '694844'); QUILT = mat('quilt', '68473f'); QUILTD = mat('quilt_line', '412a25'); PIPE = mat('piping', '5d3f38'); BRACER = mat('bracer', '694640')
STRAP = mat('strap', '5a3a36'); OLIVE = mat('olive', '5f6143'); OLIVED = mat('olive_line', '3c3a26'); TROUS = mat('trousers', '583833'); TROUSD = mat('trousers_line', '331f1f'); WRAPB = mat('wrap_brown', '56382f'); WRAPL = mat('wrap_line', '2c1b1a')
PALE = mat('wrap_pale', 'aa9b88'); PALEL = mat('wrap_pale_line', '6a5d50'); STUD = mat('stud', 'b9ae9c')
SHR, ELR, WRR = V3((.206, -.028, 1.408)), V3((.313, -.058, 1.186)), V3((.420, .026, .976)); flip = lambda p: V3(p) * V3((-1, 1, 1)); SHL, ELL, WRL = flip(SHR), flip(ELR), flip(WRR)
HIP, KNEE, ANK = V3((.094, .0, .930)), V3((.150, -.012, .540)), V3((.185, -.064, .105)); HK = 1.17        # HK: size of his hands
def ss_(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def P2(a, b, t): return V3(a) * (1 - t) + V3(b) * t
def outline(X, Z, pts, soft=2):
    """signed distance to any closed outline, its corners rounded `soft` times"""
    P = [np.array(p, float) for p in pts]
    for _ in range(soft): P = [q for a, b in zip(P, P[1:] + P[:1]) for q in (a * .75 + b * .25, a * .25 + b * .75)]
    d = np.full(X.shape, 1e3); ins = np.zeros(X.shape, bool)
    for a, b in zip(P, P[1:] + P[:1]):
        e = b - a; t = np.clip(((X - a[0]) * e[0] + (Z - a[1]) * e[1]) / max(e @ e, 1e-12), 0, 1); d = np.minimum(d, np.hypot(X - a[0] - e[0] * t, Z - a[1] - e[1] * t))
        c = (a[1] > Z) != (b[1] > Z); ins ^= c & (X < (b[0] - a[0]) * (Z - a[1]) / (b[1] - a[1] + 1e-15) + a[0])
    return np.where(ins, -d, d)
def sweep(g, pts, rs, ey=1.0, n=2):
    """one unbroken limb along a bent line, thicker and thinner on the way; ey: how much deeper than wide"""
    P = [V3(p) for p in pts]; R = list(rs)
    for _ in range(n):
        q, w = [P[0]], [R[0]]
        for a, b, c, d in zip(P, P[1:], R, R[1:]): q += [a * .75 + b * .25, a * .25 + b * .75]; w += [c * .75 + d * .25, c * .25 + d * .75]
        P, R = q + [P[-1]], w + [R[-1]]
    y = g.y; g.y = y / ey; f = None
    for a, b, c, d in zip(P, P[1:], R, R[1:]): e = g.cone(tuple(a / V3((1, ey, 1))), tuple(b / V3((1, ey, 1))), c, d); f = e if f is None else np.minimum(f, e)
    g.y = y; return f
def wedge(name, g, f, pts, ws, mt, lift=.0009, k=20):
    """a shadow painted in a fold: a line on the form with its own width at every point"""
    P = np.array(pts, float); W = np.array(ws, float)
    for _ in range(2): P, W = (np.concatenate([A[:1], np.stack([A[:-1] * .75 + A[1:] * .25, A[:-1] * .25 + A[1:] * .75], 1).reshape((-1,) + A.shape[1:]), A[-1:]]) for A in (P, W))
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; T = np.linspace(0, d[-1], k); C = [hug(g, f, [np.interp(t, d, P[:, j]) for j in range(3)], lift) for t in T]; V = []
    for i, p in enumerate(C): t = C[min(i + 1, k - 1)] - C[max(i - 1, 0)]; s = unit(np.cross(slope(g, f, p), t)); w = float(np.interp(T[i], d, W)) / 2; V += [tuple(hug(g, f, p - s * w, lift)), tuple(p), tuple(hug(g, f, p + s * w, lift))]
    return facing(make(name, V, [(3*i+j, 3*i+j+1, 3*i+j+4, 3*i+j+3) for i in range(k - 1) for j in (0, 1)], mt), g, f)
def lightas(ob, n): n = tuple(unit(V3(n))); ob.data.normals_split_custom_set_from_vertices([n] * len(ob.data.vertices)); return ob
FRONTAL, SHADY = (.10, .90, .42), (-.45, .10, -.88)                      # painted folds keep one tone: lit from the front, or in the dark
def isolines(V, Q, h, ok, levels):
    """lines of equal h over a mesh, as chains of points"""
    out = []; T = [t for q in Q for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3])) if ok[q[0]] and ok[q[1]] and ok[q[2]] and ok[q[3]]]; T = np.array(T); H = h[T]; lo, hi = H.min(1), H.max(1)
    for c in levels:
        nb, pt = {}, {}
        for tr in T[(lo < c) & (hi > c)]:
            e = []
            for a, b in ((0, 1), (1, 2), (2, 0)):
                i, j = sorted((int(tr[a]), int(tr[b]))); x, y = h[i], h[j]
                if (x < c) != (y < c): e.append((i, j)); pt[(i, j)] = V[i] + (V[j] - V[i]) * (c - x) / (y - x)
            if len(e) == 2: nb.setdefault(e[0], []).append(e[1]); nb.setdefault(e[1], []).append(e[0])
        left = set(nb)
        while left:
            s = next((e for e in left if len(nb[e]) == 1), None) or next(iter(left)); ch = [s]; left.discard(s)
            while True:
                n = next((e for e in nb[ch[-1]] if e in left), None)
                if n is None: break
                ch.append(n); left.discard(n)
            out.append(np.array([pt[e] for e in ch]))
    return out
AH = V3((-.208, -.026, 1.412)); AN = unit(V3((-.90, 0, -.43)))                     # the seam round his left arm hole: a point in it, and the way out along the arm
def oriented(ob, inside):
    """outward, seen from the points `inside` its faces belong to"""
    p = ob.data.polygons[len(ob.data.polygons) // 2]
    if V3(p.normal) @ (V3(p.center) - V3(inside)) < 0: ob.data.flip_normals()
    return ob
def loft(name, g, f, path, na, mt, rmax=.16, disp=None, lip=0.0, look=None, shear=None):
    """a skin of even rings round a line, laid on the form: it bends cleanly and the edge of its shadow runs smooth. disp(s, angle): in or out; lip: both ends turn in this far; look: the calmer form it is lit as"""
    C = [V3(p) for p in path]; n = len(C); s = np.r_[0, np.cumsum([np.linalg.norm(b - a) for a, b in zip(C, C[1:])])]; T = np.linspace(0, 2 * math.pi, na, endpoint=False); rr = np.linspace(.004, rmax, 90); V, S_ = [], []
    for i, c in enumerate(C):
        t = unit(C[min(i + 1, n - 1)] - C[max(i - 1, 0)]); u = V3((0, 1, 0)); u = unit(u - t * (u @ t)); v = np.cross(t, u); D = np.cos(T)[:, None] * u + np.sin(T)[:, None] * v; F_ = sample(g, f, np.clip((c + D[:, None] * rr[None, :, None]).reshape(-1, 3), g.lo + 1e-4, g.lo + g.step * (np.array(g.n) - 1) - 1e-4)).reshape(na, -1)
        k = np.argmax(F_ > 0, 1); k = np.where(k == 0, len(rr) - 1, k); a, b = F_[np.arange(na), k - 1], F_[np.arange(na), k]; R = rr[k - 1] + (rr[k] - rr[k - 1]) * np.clip(-a / np.where(np.abs(b - a) < 1e-9, 1e-9, b - a), 0, 1)
        if disp is not None: R = R + np.array([disp(s[i], x) for x in T])
        S_.append((c, D, R))
    rows_ = [(c + D * R[:, None]) for c, D, R in S_]
    if shear: rows_ = [w + unit(C[-1] - C[0])[None] * (shear(i / (n - 1)) * np.sin(T))[:, None] for i, w in enumerate(rows_)]
    if lip: rows_ = [S_[0][0] + S_[0][1] * (S_[0][2] - lip)[:, None]] + rows_ + [S_[-1][0] + S_[-1][1] * (S_[-1][2] - lip)[:, None]]
    V = np.concatenate(rows_); m = len(rows_); Q = [(i * na + k, i * na + (k + 1) % na, (i + 1) * na + (k + 1) % na, (i + 1) * na + k) for i in range(m - 1) for k in range(na)]; ob = oriented(make(name, V, Q, mt), C[n // 2])
    if look is not None and not lip: ob.data.normals_split_custom_set_from_vertices([tuple(slope(g, look, v)) for v in V])
    elif lip: ob.data.set_sharp_from_angle(angle=math.radians(50))
    return ob
def pipe(name, g, f, pts, r, mt, closed=True, lift=.0, n=7, smooth=1):
    """a rolled edge lying on the form"""
    P = [V3(p) for p in pts]
    for _ in range(smooth):
        q = [] if closed else [P[0]]
        for a, b in zip(P, P[1:] + ([P[0]] if closed else [])): q += [a * .75 + b * .25, a * .25 + b * .75]
        P = q + ([] if closed else [P[-1]])
    return tube(name, [hug(g, f, p, lift) for p in P], r, mt, n, 0, closed)
def tri(x): return 2 / math.pi * np.arcsin(np.sin(x))
# ---------------------------------------------------------------- body
ZT = [.98, 1.05, 1.10, 1.15, 1.22, 1.29, 1.36, 1.42, 1.46, 1.495, 1.525, 1.56]
def trunk(g):
    """the body under the cloth, without arms"""
    f = profile_body(g, ZT, [.146, .140, .137, .138, .152, .167, .176, .176, .158, .114, .078, .058], [.108, .112, .112, .114, .116, .110, .098, .078, .058, .040, .030, .034], [-.106, -.094, -.092, -.100, -.120, -.138, -.143, -.140, -.127, -.107, -.090, -.072], 2.3)
    f = U(.045, f, g.ball((.084, .054, 1.352), (.080, .050, .058), True)); f = U(.05, f, g.ball((.105, -.085, 1.42), (.075, .055, .10), True))                       # chest and shoulder blades
    neck = profile_body(g, [1.46, 1.50, 1.54, 1.58, 1.64], [.064, .0570, .0540, .0528, .0530], [.026, .024, .031, .035, .032], [-.098, -.084, -.071, -.061, -.050], 2.1)
    return U(.030, f, neck)
def armpath(sh, el, wr): return [V3(sh) + (V3(sh) - V3(el)) * .02, P2(sh, el, .22), P2(sh, el, .50), P2(sh, el, .80), P2(el, wr, .0) + (V3(sh) + V3(wr) - 2 * V3(el)) * .03, P2(el, wr, .20), P2(el, wr, .42), P2(el, wr, .70), P2(el, wr, .92), P2(el, wr, 1.06)]
def armf(g, sh, el, wr, m, crease=True):
    """a trained arm: shoulder cap with a crease under it, two heads of the upper arm, thick forearm, thin wrist"""
    q = lambda p, o: tuple(V3(p) + V3(o) * V3((m, 1, 1)))
    f = sweep(g, armpath(sh, el, wr), [.0525, .0535, .0545, .0460, .0420, .0485, .0475, .0360, .0280, .0270], 1.06)
    f = U(.018, f, g.cone(q(P2(sh, el, .42), (-.004, .021, 0)), q(P2(sh, el, .70), (-.003, .020, 0)), .0400, .0290)); f = U(.018, f, g.cone(q(P2(sh, el, .34), (.007, -.024, 0)), q(P2(sh, el, .62), (.005, -.021, 0)), .0375, .0300))
    f = U(.016, f, g.cone(q(P2(el, wr, .02), (.010, .008, 0)), q(P2(el, wr, .40), (.004, .006, 0)), .0360, .0310)); f = U(.014, f, g.ball(q(sh, (.004, .000, -.006)), (.0590, .0670, .0700)))
    if crease:
        for a, b in ((( .262, .030, 1.349), (.200, .050, 1.376)), ((.258, -.090, 1.352), (.205, -.098, 1.384))): f = cut(.010, f, g.cone(q(a, (0, 0, 0)) if m > 0 else q(V3(a) * V3((-1, 1, 1)), (0, 0, 0)), q(b, (0, 0, 0)) if m > 0 else q(V3(b) * V3((-1, 1, 1)), (0, 0, 0)), .0035, .0060))
    return blur(f, 2)
def bodyf(g): return U(.050, trunk(g), g.cone((.062, -.046, 1.484), (.174, -.034, 1.428), .038, .046), armf(g, SHR, ELR, WRR, 1))
FRONT_T = [(-.066, 1.70), (-.066, 1.545), (-.030, 1.440), (.036, 1.312), (.124, 1.262), (.24, 1.215), (.34, 1.18), (.34, .9), (-.40, .9), (-.40, 1.70)]
BACK_T = [(-.066, 1.70), (-.066, 1.535), (.020, 1.405), (.120, 1.280), (.24, 1.215), (.34, 1.18), (.34, .9), (-.40, .9), (-.40, 1.70)]
FRONT_Q = [(-.104, 1.70), (-.104, 1.538), (-.085, 1.473), (-.055, 1.407), (-.036, 1.362), (-.078, 1.317), (-.122, 1.280), (-.178, 1.260), (-.40, 1.255), (-.40, 1.70)]
BACK_Q = [(-.106, 1.70), (-.106, 1.530), (-.085, 1.450), (-.050, 1.390), (-.032, 1.352), (-.080, 1.310), (-.125, 1.282), (-.178, 1.262), (-.40, 1.255), (-.40, 1.70)]
def region(g, front, back):
    a, b = (outline(g.x[:, 0, :], g.z[:, 0, :], p, 1)[:, None, :] for p in (front, back)); w = ss_(-.05, .05, g.y); return a * w + b * (1 - w)
def quiltf(g): f = trunk(g); return U(.05, f, g.ball(tuple(SHL + V3((.014, 0, .000))), (.056, .068, .066))) - .013
def neck_light(P, N):
    """his chin's shadow on the neck: its edge as in the pictures, from behind the jaw on his right down across the front to the collar"""
    a = np.degrees(np.arctan2(P[:, 1] + .022, P[:, 0])); a = np.where(a < -90, a + 360, a); zb = np.interp(a, [-90, 0, 22, 40, 62, 82, 100, 122, 146, 164, 180, 270], [.10, .066, .050, .016, -.012, -.036, -.056, -.066, -.030, .018, .062, .10]); z = P[:, 2] - CHINZ
    w = np.clip((z - zb) / .030 + .5, 0, 1); lit = N.copy(); lit[:, 2] = np.maximum(lit[:, 2], .05); lit /= np.linalg.norm(lit, axis=1, keepdims=True); near = ss_(.125, .085, np.hypot(P[:, 0], P[:, 1] + .02)) * ss_(-.10, -.08, z); lit = N * (1 - near[:, None]) + lit * near[:, None]
    dark = np.array((-.45, .10, -.88)); w = (w * near)[:, None]; n = lit * (1 - w) + dark * w; return n / np.linalg.norm(n, axis=1, keepdims=True)
def relight(ob, g, calm, fn=neck_light):
    me = ob.data; P = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', P); P = P.reshape(-1, 3); N = np.stack([sample(g, d, P) for d in g.grad(calm.astype(F))], 1); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); me.normals_split_custom_set_from_vertices(fn(P, N).tolist())
def body():
    CAVITY[0] = .45; g = Grid((-.30, -.20, .97), (.47, .19, 1.66), .0056); f = bodyf(g); wr = unit(WRR - ELR); end = (g.x - WRR[0]) * wr[0] + (g.y - WRR[1]) * wr[1] + (g.z - WRR[2]) * wr[2]
    keep = I(.004, f, end - .004, g.z - 1.650); hid = region(g, FRONT_T, BACK_T); keep = I(.004, keep, np.minimum(-(hid + .030), np.maximum(armf(g, SHR, ELR, WRR, 1) - .016, g.z - 1.27))); aw = ss_(.170, .215, g.x); calm = blur(f, 6) * (1 - aw) + blur(f, 2) * aw                    # chest and neck calm, the arm with its muscles
    relight(shape('Skin', g, I(.0, keep, np.minimum(g.z - 1.500, .060 - np.hypot(g.x, g.y + .026))), SKIN, 7400, (calm, 1 + 0 * f)), g, calm)
    n_ = Grid((-.10, -.14, 1.46), (.10, .09, 1.665), .0050); nf = bodyf(n_); relight(loft('Neck', n_, nf - .0008, [(0, float(np.interp(z, [1.48, 1.51, 1.56, 1.65], [-.022, -.024, -.018, -.010])), z) for z in np.linspace(1.484, 1.648, 26)], 56, SKIN, .092), g, calm)       # even rings: the shadow of his chin falls on it with a clean edge
    p = Grid((-.03, .02, 1.26), (.22, .18, 1.55), .0048); q = bodyf(p); L_ = lambda n, pts, w, t=.12, k=18: stroke(n, p, q, pts, w, SKINL, .0009, k, 2, t)
    L_('Collar', [(.146, .05, 1.489), (.114, .06, 1.482), (.075, .06, 1.474), (.032, .06, 1.466), (.014, .06, 1.459), (.010, .06, 1.450)], .0036, .06, 24)
    L_('Notch', [(-.004, .06, 1.456), (-.012, .06, 1.466), (-.030, .06, 1.472)], .0044, .1, 10); L_('Hollow', [(.128, .07, 1.470), (.143, .07, 1.452), (.146, .08, 1.436)], .0044, .05, 12); L_('Breast', [(.004, .12, 1.432), (.003, .12, 1.400), (.006, .12, 1.366)], .0034, .06, 12)
    decal('Nip', p, q, (.129, .12, 1.322), (1, 0, 0), [(.0105 * math.cos(t), .0074 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 11)[:-1]], mat('skin_mark', '774a3e'), .0010, 1)
    a = Grid((.16, -.13, .96), (.46, .12, 1.52), .0050); e = bodyf(a); A_ = lambda n, pts, w, t=.06, k=16: stroke(n, a, e, pts, w, SKINL, .0009, k, 2, t)
    fr = lambda pts, d=1: [(x, (reach(a, e, x, z, d) or 0) + .001 * d, z) for x, z in pts]
    W_ = lambda n, pts, ws, m, d=1: wedge(n, a, e, fr(pts, d), ws, m)
    lightas(W_('ArmDelt', [(.206, 1.369), (.222, 1.368), (.244, 1.361), (.270, 1.350)], (.020, .0165, .0085, .0005), SKIN), SHADY); lightas(W_('ArmPit', [(.207, 1.374), (.211, 1.350), (.217, 1.322), (.228, 1.292), (.238, 1.266)], (.012, .024, .026, .018, .0005), SKIN), SHADY); W_('ArmDeltB', [(.182, 1.362), (.206, 1.378), (.236, 1.366), (.264, 1.348)], (.012, .0095, .0060, .0005), SKINL, -1)
    lightas(W_('ArmBend', [(.270, 1.207), (.286, 1.201), (.308, 1.199)], (.013, .0085, .0005), SKIN), SHADY); W_('ArmBend2', [(.298, 1.190), (.303, 1.160), (.312, 1.128), (.330, 1.094)], (.0005, .0058, .0052, .0005), SKINL)
    W_('ArmTri', [(.254, 1.322), (.268, 1.290), (.288, 1.256)], (.0005, .0050, .0005), SKINL, -1); W_('ArmBack', [(.292, 1.226), (.310, 1.206), (.310, 1.176)], (.0005, .0090, .0005), SKINL, -1); W_('ArmBack2', [(.330, 1.214), (.342, 1.184), (.356, 1.130)], (.0005, .0060, .0005), SKINL, -1)
    j = Grid((.02, .00, 1.25), (.25, .19, 1.44), .0048); jf = bodyf(j); fj = [(x, (reach(j, jf, x, z, 1) or 0) + .001, z) for x, z in ((.203, 1.380), (.194, 1.354), (.180, 1.328), (.158, 1.307), (.128, 1.295), (.096, 1.293), (.062, 1.301))]
    lightas(wedge('PecFold', j, jf, fj, (.010, .0135, .0125, .0095, .0080, .0062, .0005), mat('skin_fold', '6a4036'), .0010, 30), FRONTAL)
    b = Grid((.00, -.21, 1.24), (.26, -.04, 1.56), .0052); h = bodyf(b); B_ = lambda n, pts, w, t=.06, k=18: stroke(n, b, h, pts, w, SKINL, .0009, k, 2, t)
    B_('Blade', [(.128, -.15, 1.480), (.100, -.16, 1.452), (.092, -.17, 1.412), (.104, -.17, 1.376), (.140, -.16, 1.352)], .0030); B_('BackDelt', [(.200, -.12, 1.470), (.184, -.13, 1.440), (.186, -.13, 1.404)], .0026)
def tunic():
    CAVITY[0] = 0; g = Grid((-.24, -.19, 1.02), (.23, .19, 1.62), .0056); b = trunk(g); a = np.arctan2(g.x, g.y); low = ss_(1.262, 1.195, g.z) * ss_(1.146, 1.178, g.z); f = b - .009 - .011 * low * (1 + .35 * np.sin(a * 3 + .6))          # blouses out over the sash
    r = region(g, FRONT_T, BACK_T); top = 1.533 + .010 * ss_(.03, -.06, g.y) - g.z; s = I(.004, f, -(b - .0005), r, -top, g.z - 1.60, 1.035 - g.z, -(region(g, FRONT_Q, BACK_Q) + .024)); shape('Tunic', g, s, LINEN, 3000, (blur(f, 9), 1 + 0 * f))
    fp = lambda pts: [(x, reach(g, f, x, z, 1) or .1, z) for x, z in pts]; bp = lambda pts: [(x, reach(g, f, x, z, -1) or -.1, z) for x, z in pts]
    # the neckline, a folded edge: up from the strap, round his neck, down the back to the strap
    band('NeckEdge', g, f, fp([(.052, 1.298), (.036, 1.322), (.008, 1.372), (-.026, 1.438), (-.052, 1.492), (-.066, 1.520)]) + [(-.074, -.012, 1.534), (-.070, -.052, 1.540)] + bp([(-.050, 1.520), (-.014, 1.462), (.032, 1.394), (.080, 1.328), (.114, 1.284)]), .026, .0034, LINEN, False, 2, .0032)
    band('Edge', g, f, fp([(-.006, 1.306), (.034, 1.254), (.072, 1.204), (.104, 1.158), (.132, 1.118)]), .040, .0040, TRIM, False, 1, .001)
    band('Strap', g, f, fp([(-.066, 1.350), (-.030, 1.334), (.030, 1.306), (.090, 1.278), (.140, 1.254)]) + [(.178, .02, 1.236), (.178, -.04, 1.236)] + bp([(.140, 1.258), (.085, 1.288), (.020, 1.324), (-.046, 1.360)]), .040, .0058, STRAP, False, 1, .003)
    for i, (pts, w) in enumerate((([(-.158, 1.212), (-.110, 1.196), (-.060, 1.176), (-.020, 1.170)], .009), ([(-.166, 1.180), (-.120, 1.170), (-.080, 1.166)], .007), ([(.158, 1.196), (.140, 1.180), (.122, 1.170)], .007))): stroke(f'TunicFold{i}', g, f, fp(pts), w, LINENF, .0010, 14, 2, .04)
    for i, (pts, w) in enumerate((([(-.060, 1.206), (-.010, 1.190), (.050, 1.188)], .009), ([(.150, 1.202), (.100, 1.186), (.060, 1.178)], .008), ([(-.150, 1.190), (-.120, 1.180), (-.080, 1.178)], .006))): stroke(f'TunicFoldB{i}', g, f, bp(pts), w, LINENF, .0010, 14, 2, .04)
def quilt():
    """the padded piece over his left shoulder: a diamond of seams, a rolled edge all round"""
    CAVITY[0] = .4; g = Grid((-.31, -.21, 1.21), (.02, .20, 1.60), .0054); f = quiltf(g); r = region(g, FRONT_Q, BACK_Q); P = .052; ux, uz = .72, .69; gr = 0 * f
    U_ = lambda x, y: np.abs(x) + .022 * np.logaddexp(0, (.074 - np.abs(y + .010)) / .022)                          # how far round him: the seams run on over his side as diamonds
    for s in (1, -1): d = (U_(g.x, g.y) * ux + s * g.z * uz) / P; d = np.abs(d - np.round(d)) * P; gr = np.maximum(gr, .0036 * np.exp(-(d / .007)**2))
    out_ = (g.x - AH[0]) * AN[0] + (g.y - AH[1]) * AN[1] + (g.z - AH[2]) * AN[2]; sl_ = sleevetop(g, SHL, ELL); gr = gr * np.maximum(ss_(.004, -.004, out_), ss_(-.002, .004, sl_))
    shape('QuiltTop', g, I(.006, f + gr, -(f + .015), r, np.minimum(out_ - .014, -sl_ - .012)), QUILT, 4000, (blur(f, 5) + gr * .35, 1 + 0 * f)); n = 0; Vm, Qm = nets(g, f); Vm = np.asarray(Vm, float); ok = (sample(g, r, Vm) < .002) & (((Vm - AH) @ AN < .004) | (sample(g, sl_, Vm) > .002))
    for s in (1, -1):
        for c in isolines(Vm, Qm, U_(Vm[:, 0], Vm[:, 1]) * ux + s * Vm[:, 2] * uz, ok, np.arange(-60, 60) * P + 1e-6):
            L = float(np.linalg.norm(np.diff(c, axis=0), axis=1).sum())
            if L < .022: continue
            for _ in range(3): c[1:-1] = (c[:-2] + 2 * c[1:-1] + c[2:]) / 4
            m = max(3, int(L / .016)); stroke(f'Seam{n}', g, f, [c[int(round(i))] for i in np.linspace(0, len(c) - 1, m)], .0038, QUILTD, .0004, max(5, int(L / .0085)), 1, .8); n += 1
    e = lambda pts, side: [(x, reach(g, f, x, z, side) or side * .1, z) for x, z in pts]
    def top_(x, y): zz = np.linspace(1.60, 1.40, 80); v = sample(g, f, np.stack([0 * zz + x, 0 * zz + y, zz], 1)); return (x, y, float(zz[int(np.argmax(v < 0))]))
    loop = [top_(-.104, y) for y in (-.082, -.050, -.018, .014)] + e([(-.100, 1.505), (-.085, 1.465), (-.055, 1.407), (-.040, 1.368), (-.078, 1.319), (-.125, 1.280), (-.166, 1.263)], 1) + [(-.196, .04, 1.258), (-.200, -.04, 1.258)] + e([(-.166, 1.264), (-.125, 1.284), (-.080, 1.313), (-.038, 1.356), (-.055, 1.396), (-.085, 1.452), (-.100, 1.497)], -1)
    pipe('QuiltEdge', g, f, loop, .0075, PIPE, lift=-.0010)
    for i, side in enumerate((1, -1)): p = V3((-.047, reach(g, f, -.047, 1.357, side), 1.357)); band(f'Stud{i}', g, f, [p + V3((-.002, 0, .008)), p, p + V3((.002, 0, -.008))], .0080, .0030, STUD, False, 1, .006)
def sash():
    g = Grid((-.20, -.17, 1.00), (.20, .18, 1.19), .0050); f = trunk(g) - .0125; q = lambda z: (0, .010, z)
    for n, z0, z1, l, m in (('SashTop', 1.118, 1.153, .0030, TRIM), ('SashLow', 1.042, 1.076, .0040, TRIM)): loft(n, g, f - l, [q(z) for z in np.linspace(z0, z1, 3)], 36, m, .20, None, .012)
    fold = lambda s, a: .0034 * math.sin(2 * math.pi * (s / .034 + .42 * math.sin(a + .5) + .10 * math.sin(2 * a))) * min(1, s / .010, max(0, .066 - s) / .010)                     # a long cloth wound round him, its laps lying slightly over each other
    loft('Sash', g, f - .0070, [q(z) for z in np.linspace(1.063, 1.129, 9)], 40, OLIVE, .20, fold, .014)
    for i, pts in enumerate(([(.150, .02, 1.080), (.080, .13, 1.086), (.0, .13, 1.099), (-.090, .12, 1.114), (-.152, .03, 1.122)], [(.150, .04, 1.114), (.060, .13, 1.108), (-.040, .13, 1.098), (-.150, .03, 1.090)], [(.150, -.03, 1.116), (.080, -.10, 1.106), (-.02, -.10, 1.090), (-.130, -.07, 1.076)], [(.150, -.04, 1.092), (.07, -.10, 1.086), (-.05, -.10, 1.082)])): stroke(f'SashLine{i}', g, f - .0100, pts, .0036, OLIVED, .0006, 24, 2, .1)

def skirt():
    """linen to the middle of his thighs in three pieces, each lying over the next: a wide one in front that starts at the slit and goes round to his left side, a narrow one on his right, one behind. Open at both sides from the hip down: a leg that comes up takes its own piece along"""
    def base(a, k, lift):
        """a: degrees round him, 0 in front, + to his right; k: 0 at the sash, 1 at the hem"""
        A = math.radians(a); W = .150 + .074 * k**.90; yf = .118 + .022 * k; yb = -.110 - .054 * k**.45; c, d = (yf + yb) / 2, (yf - yb) / 2; sn, cs = math.sin(A), math.cos(A); p = 2 / 2.3; x = W * math.copysign(abs(sn)**p, sn); y = c + d * math.copysign(abs(cs)**p, cs)
        b = (a + 180) % 360 - 180; hem = np.interp(b, [-180, -120, -90, -60, -30, 0, 26, 27, 60, 90, 120, 180], [.838, .846, .846, .843, .818, .794, .780, .812, .834, .846, .846, .838]); w = math.sin(A * 7 + .9) * .60 + math.sin(A * 11 + 2.2) * .40; hem += .0045 * w; z = 1.052 + (hem - 1.052) * k; r = lift * float(.45 + .55 * ss_(.03, .25, k)) - .011 * float(ss_(.17, .02, k)) + .0115 * k**1.3 * w * (.45 + .55 * abs(sn)) ; return V3((x + sn * r, y + cs * r, z))
    def piece(name, a0, a1, na, l0, l1, edges, nt=9):
        """a0, a1: from and to, at the sash and at the hem; edges: which upright edges are brown"""
        S = np.linspace(0, 1, na); T_ = np.r_[np.linspace(0, .855, nt - 2), .857, 1.0]; e = .088 if edges[0] else (.10 if edges[1] else .03); S = np.r_[0, e, S[1:-1][(S[1:-1] > e * 1.4) & (S[1:-1] < 1 - e * 1.4)], 1 - e, 1]; na = len(S); th = .0036
        at = lambda s, t, o: base(a0[0] + (a0[1] - a0[0]) * t + ((a1[0] + (a1[1] - a1[0]) * t) - (a0[0] + (a0[1] - a0[0]) * t)) * s, t, (l0 if o else l0 - 2 * th) + (l1 - l0) * s)
        V = [at(s, t, o) for o in (1, 0) for s in S for t in T_]; A = lambda o, i, j: o * na * nt + i * nt + j; Q, M = [], []; j_ = nt - 2; trim = lambda i, j: j >= j_ or (edges[0] and i < 1) or (edges[1] and i >= na - 2)
        for i in range(na - 1):
            for j in range(nt - 1): Q.append((A(0, i, j), A(0, i, j+1), A(0, i+1, j+1), A(0, i+1, j))); M.append(1 if trim(i, j) else 0); Q.append((A(1, i, j), A(1, i+1, j), A(1, i+1, j+1), A(1, i, j+1))); M.append(1 if j >= j_ else 2)
            Q.append((A(0, i, nt-1), A(1, i, nt-1), A(1, i+1, nt-1), A(0, i+1, nt-1))); M.append(1)
        for i, d in ((0, 0), (na - 1, 1)):
            for j in range(nt - 1): Q.append((A(0, i, j), A(0, i, j+1), A(1, i, j+1), A(1, i, j))); M.append(1 if edges[d] or j >= j_ else 0)
        ob = fix(make(name, V, Q, LINEN)); me = ob.data; Qs = [tuple(p.vertices) for p in me.polygons]; VN = np.zeros((len(V), 3))
        for q_, p in zip(Qs, me.polygons):
            for v in q_[:4]: VN[v] += V3(p.normal) * p.area
        P_ = np.array(V); half = na * nt
        for o in (0, 1):                                                                                     # lit as cloth, not as a box: edges keep the normal of their side
            for i in range(na):
                for j in range(nt): a, b = P_[A(o, min(i+1, na-1), j)] - P_[A(o, max(i-1, 0), j)], P_[A(o, i, min(j+1, nt-1))] - P_[A(o, i, max(j-1, 0))]; k = unit(np.cross(a, b)); m = P_[A(o, i, j)] * V3((1, 1, 0)); VN[A(o, i, j)] = k if (k @ m > 0) == (o == 0) else -k
        bpy.data.objects.remove(ob)
        for m, (suffix, mt) in enumerate((('', LINEN), ('Trim', TRIM), ('In', LINENI))):
            q_ = [Q_ for Q_, x in zip(Qs, M) if x == m]
            if not q_: continue
            use = sorted({v for a in q_ for v in a}); no = {v: i for i, v in enumerate(use)}; o = make(name + suffix, [V[v] for v in use], [tuple(no[v] for v in a) for a in q_], mt); o.data.normals_split_custom_set_from_vertices([tuple(unit(VN[v])) for v in use])
    piece('SkirtFMain', (48, 24.5), (-91.5, -91.5), 30, .0120, .0014, (1, 0)); piece('SkirtFSide', (91.5, 91.5), (22, 15), 14, .0014, .0010, (0, 1)); piece('SkirtBack', (-89, -89), (-271, -271), 36, 0, 0, (0, 0))
    def crease(n, pts, w, lift):
        P = [base(a, k, lift + .0008) for a, k in pts]; T_ = np.linspace(0, len(P) - 1, 12); C_ = [P[min(int(t), len(P) - 2)] * (1 - (t - min(int(t), len(P) - 2))) + P[min(int(t), len(P) - 2) + 1] * (t - min(int(t), len(P) - 2)) for t in T_]; V, Q = [], []
        AK = [(np.interp(t, range(len(pts)), [p[0] for p in pts]), np.interp(t, range(len(pts)), [p[1] for p in pts])) for t in T_]
        for i, (a, k) in enumerate(AK): c = base(a, k, lift + .0010); h = base(a, k + .01, lift + .0010) - c; q = base(a + 1, k, lift + .0010) - c; nn = unit(np.cross(q, h)); nn = nn if nn @ (c * V3((1, 1, 0))) > 0 else -nn; d = base(*AK[min(i+1, 11)], lift) - base(*AK[max(i-1, 0)], lift); sd = unit(np.cross(nn, d)); wd = w / 2 * (.06 + .94 * math.sin(math.pi * i / 11)); V += [tuple(c - sd * wd), tuple(c + sd * wd)]
        for i in range(11): Q.append((2*i, 2*i+1, 2*i+3, 2*i+2))
        o = make(n, V, Q, LINENF); p = o.data.polygons[5]
        if V3(p.normal) @ (V3(p.center) * V3((1, 1, 0))) < 0: o.data.flip_normals()
    crease('SkirtFFold0', [(24, .10), (8, .32), (-14, .56), (-22, .62)], .014, .0100); crease('SkirtFFold1', [(-66, .05), (-62, .30), (-54, .52)], .010, .0062); crease('SkirtBackFold0', [(150, .24), (170, .10), (184, .04)], .010, 0); crease('SkirtBackFold1', [(-140, .06), (-150, .22), (-166, .30)], .010, 0)
# ---------------------------------------------------------------- legs
def shinf(g):
    zs = [.09, .12, .164, .20, .25, .295, .35, .40, .455, .50]; cx = smooth(g.z, zs, [.187, .1865, .184, .180, .174, .168, .164, .160, .156, .153]); cy = smooth(g.z, zs, [-.066, -.066, -.065, -.063, -.061, -.058, -.055, -.048, -.036, -.026]); r = smooth(g.z, zs, [.042, .0385, .0355, .0365, .0405, .0455, .0520, .0575, .0590, .056])
    x, y = g.x - cx, (g.y - cy) / 1.22; back = 1 + .05 * np.where(y < 0, 1, 0); return g.dist(np.hypot(x, y) / back - r)
LZ = [.447, .470, .500, .537, .572, .608, .660, .740, .820, .900, .955]
def leg_at(z0, a):
    """his trouser leg, a radians round from the front to the outside. Two folds hang over the band under his knee; their ridges go up and down round the leg in zigzag, sharp as in his picture"""
    f = lambda v: float(np.interp(z0, LZ, v)); cx, cy, r = f([.156, .155, .153, .150, .148, .144, .136, .123, .111, .098, .092]), f([-.036, -.031, -.024, -.014, -.010, -.006, -.004, 0, 0, 0, 0]), f([.055, .074, .0915, .1035, .0920, .1040, .1005, .1000, .0970, .0850, .066])
    k = float(ss_(.450, .505, z0) * ss_(.72, .62, z0)); t = tri(a * 2 + .4 + z0 * 14) * .70 + tri(a * 3 - .6) * .30; r += .0025 * math.sin(a * 3 + 1) * float(ss_(.62, .70, z0) * ss_(.95, .85, z0)) + k * (.003 * tri(a * 3 + 1.3)) + .0125 * float(ss_(.72, .60, z0)) * max(0, 1 - abs(z0 - .572) / .036) * max(0, math.cos(a - .25))**.7 + 0 * (0); return V3((cx + r * math.sin(a), cy + r * 1.07 * math.cos(a) * (1 - (.17 if math.cos(a) > 0 else .05) * float(ss_(.80, .87, z0))), z0 + .023 * k * t))       # leaner under the skirt, so a raised thigh stays under it
def legs():
    # two legs of even rings and a seat they go up into, so nothing in the crotch tears or throws a ragged shadow
    zs = [.447, .458, .470, .485, .500, .518, .537, .554, .572, .590, .608, .633, .66, .70, .74, .78, .82, .86, .90, .93, .955]; na = 36; V = [leg_at(z, a) for z in zs for a in np.linspace(0, 2 * math.pi, na, endpoint=False)]; Q = [(i * na + k, i * na + (k + 1) % na, (i + 1) * na + (k + 1) % na, (i + 1) * na + k) for i in range(len(zs) - 1) for k in range(na)]
    tr = oriented(make('TrousersR', V, Q, TROUS), leg_at(zs[10], 0) * V3((1, 0, 1)) + V3((0, -.01, 0))); before = {o for o in bpy.data.objects if o is not tr}
    tr.data.set_sharp_from_angle(angle=math.radians(27))
    for i, (w, pts) in enumerate(((.014, [(104, .584), (62, .566), (26, .574)]), (.014, [(98, .524), (50, .501), (5, .487), (-42, .500)]), (.012, [(-104, .580), (-62, .562), (-28, .570)]), (.011, [(-80, .752), (-44, .704), (-28, .655)]), (.008, [(88, .705), (56, .664), (38, .628)]), (.014, [(206, .594), (172, .570), (138, .582)]), (.014, [(222, .524), (180, .503), (138, .516)]), (.009, [(150, .860), (166, .800), (176, .735)]))):      # the folds he drew in the gathered cloth
        q = np.array(pts, float); t = np.linspace(0, 1, 17); u = np.linspace(0, 1, len(q)); fit = [np.polyfit(u, q[:, k], len(q) - 1 if len(q) < 4 else 3) for k in (0, 1)]; A, Z = np.radians(np.polyval(fit[0], t)), np.polyval(fit[1], t); C = [leg_at(z, a) for z, a in zip(Z, A)]; V = []
        for k in range(17):
            d = C[min(k + 1, 16)] - C[max(k - 1, 0)]; m_ = leg_at(Z[k], 0) * .5 + leg_at(Z[k], math.pi) * .5; o_ = unit((C[k] - m_) * V3((1, 1, 0))); s = unit(np.cross(o_, d)); h = w / 2 * (.04 + .96 * math.sin(math.pi * t[k])**.8)
            for e in (-1, 0, 1):
                p = C[k] + s * h * e; mz = leg_at(p[2], 0) * .5 + leg_at(p[2], math.pi) * .5; c_ = [leg_at(p[2], A[k] + b) for b in np.linspace(-.12, .12, 9)]; dr = p - mz; dr[2] = 0; dr = unit(dr); j = max(range(9), key=lambda j: unit((c_[j] - mz) * V3((1, 1, 0))) @ dr); V.append(tuple(c_[j] + dr * .0022))
        Q = [(3*k + e, 3*k + e + 1, 3*k + e + 4, 3*k + e + 3) for k in range(16) for e in (0, 1)]; ob = oriented(make(f'Fold{i}R', V, Q, mat('trouser_fold', '35201f')), leg_at(.60, 0) * V3((1, 0, 1)) + V3((0, -.01, 0)))
    def seat(z, a, k=1.0): W, yf, yb = (np.interp(z, [.84, .92, 1.0, 1.08], v) for v in ([.150, .154, .146, .138], [.104, .108, .106, .104], [-.110, -.112, -.102, -.090])); c, d = (yf + yb) / 2, (yf - yb) / 2; p = 2 / 2.3; s, q = math.sin(a), math.cos(a); return (k * W * math.copysign(abs(s)**p, s), c + (.35 + .65 * k) * d * math.copysign(abs(q)**p, q), z)
    rings = [(1.075, 1), (1.02, 1), (.97, 1), (.92, .99), (.885, .94), (.850, .78), (.826, .52), (.800, .26), (.791, .02)]; m = 36; V = [seat(z, a, k) for z, k in rings for a in np.linspace(0, 2 * math.pi, m, endpoint=False)]; Q = [(i * m + k, i * m + (k + 1) % m, (i + 1) * m + (k + 1) % m, (i + 1) * m + k) for i in range(len(rings) - 1) for k in range(m)]; se = oriented(make('Seat', V, Q, TROUS), (0, 0, 1.0)); before.add(se)
    g = Grid((.08, -.15, .28), (.25, .06, .50), .0050); s = shinf(g); C_ = lambda z: (float(np.interp(z, [.295, .35, .40, .455, .50], [.168, .164, .160, .156, .153])), float(np.interp(z, [.295, .35, .40, .455, .50], [-.058, -.055, -.048, -.036, -.026])), z)
    loft('ShinR', g, s - .001, [C_(z) for z in np.linspace(.290, .486, 14)], 26, WRAPB, .09, lambda d, a: .0026 * tri(d * 210 + 1.3 * math.sin(a * 2)))
    ring = lambda z, tx, ty, r=.075: [(C_(z)[0] + r * math.sin(t), C_(z)[1] + r * math.cos(t), z + tx * math.sin(t) + ty * math.cos(t)) for t in np.linspace(0, 2 * math.pi, 23)[:-1]]
    band('OliveAR', g, s, ring(.439, .002, -.010), .040, .0042, OLIVE, True, 0, .0025); band('OliveBR', g, s, ring(.376, -.007, -.013), .044, .0042, OLIVE, True, 0, .0025)
    for i, (z, tx, ty, a0, a1) in enumerate(((.408, .010, -.006, -.4, 2.2), (.343, -.008, .004, -1.0, 1.4), (.322, .010, .002, 0, 2.6), (.336, .009, -.004, 2.6, 5.2), (.310, -.006, .003, 3.4, 5.6))): stroke(f'ShinLine{i}R', g, s - .0016, [(C_(z)[0] + .075 * math.sin(t), C_(z)[1] + .075 * math.cos(t), z + tx * math.sin(t) + ty * math.cos(t)) for t in np.linspace(a0, a1, 9)], .0062, WRAPL, .0018, 16, 0, .06)
    foot()
    for o in set(bpy.data.objects) - before: mirror(o, o.name[:-1] + 'L')
FA = math.radians(17); FO = V3((.186, -.064, 0)); FD = V3((math.sin(FA), math.cos(FA), 0)); FS = V3((math.cos(FA), -math.sin(FA), 0)); FP = lambda t, a=0, z=0: tuple(FO + FD * t + FS * a + V3((0, 0, z)))       # t: towards the toes, a: towards the little toe
def footf(g):
    R = np.stack([FS, FD, V3((0, 0, 1))], 1).astype(F); f = U(.03, g.ball(FP(-.016, .004, .036), (.0315, .044, .038), False, R), g.cone(FP(-.004, 0, .115), FP(.004, -.002, .066), .035, .038), g.cone(FP(.010, .000, .070), FP(.105, -.004, .034), .034, .026), g.cone(FP(.0, .012, .032), FP(.110, .022, .023), .028, .021))
    f = U(.02, f, g.ball(FP(.128, .003, .025), (.057, .042, .025), False, R))
    for i, (a, t0, t1, r) in enumerate(((-.032, .150, .200, .0172), (-.0075, .154, .197, .0128), (.0125, .150, .189, .0120), (.0308, .143, .178, .0112), (.0470, .130, .163, .0106))): f = U(.0045, f, U(.003, g.cone(FP(t0, a * .96, .024), FP((t0 + t1) / 2, a, .0235), r, r * .94), g.cone(FP((t0 + t1) / 2, a, .0235), FP(t1, a, r * .97), r * .94, r * .96)))
    return I(.004, f, .0015 - g.z)
def foot():
    CAVITY[0] = .8; g = Grid((.10, -.145, -.004), (.325, .165, .31), .0040); f = footf(g); s = shinf(g); u = (g.x - FO[0]) * FD[0] + (g.y - FO[1]) * FD[1]; v = (g.x - FO[0]) * FS[0] + (g.y - FO[1]) * FS[1]; toe = u - .90 * g.z - .094; R = np.stack([FS, FD, V3((0, 0, 1))], 1).astype(F)
    shape('FootR', g, I(.003, f, np.maximum(g.z - .085, I(.0, .06 - u, u - -.004) * 0 - 1)), SKIN, 1700); heel = g.ball(tuple(V3(FP(-.070, 0, .021)) + V3((.004, -.006, 0))), (.0560, .056, .0440), False)                                                               # his toes and the whole back of his heel are bare
    leg_ = I(.012, s, .080 - g.z); e = U(.02, f, leg_) - .0036; w = I(.0015, e, toe, -heel, g.z - .300, .0005 - g.z); shape('WrapR', g, w, PALE, 1500, (blur(e, 3), 1 + 0 * w))
    ring = lambda z, tx, ty, r=.060: [(.178 + r * math.sin(t), -.062 + r * 1.15 * math.cos(t), z + tx * math.sin(t) + ty * math.cos(t)) for t in np.linspace(-1.9, 2 * math.pi - 1.9, 22)]
    for i, (z, tx, ty) in enumerate(((.272, .003, -.003), (.250, -.006, .003), (.230, .008, -.006), (.206, -.003, .004), (.176, .004, -.003), (.148, -.006, .006))): stroke(f'WrapLine{i}R', g, e, ring(z, tx, ty), .0028, PALEL, .0019, 22, 0, 1)
    for i, pts in enumerate(([FP(.030, -.050, .030), FP(.040, -.030, .080), FP(.020, .000, .110), FP(-.020, .034, .118)], [FP(.028, .052, .026), FP(.044, .034, .075), FP(.028, .000, .105), FP(-.010, -.036, .122)], [FP(.066, -.046, .018), FP(.074, -.026, .066), FP(.066, .010, .080), FP(.046, .044, .040), FP(.040, .048, .014)], [FP(.050, -.050, .014), FP(.088, -.020, .060), FP(.092, .012, .060), FP(.084, .050, .024)], [FP(.004, .046, .010), FP(-.002, .044, .050), FP(-.022, .036, .092)], [FP(.004, .046, .012), FP(.024, .044, .050), FP(.030, .030, .080)], [FP(-.010, -.040, .014), FP(.004, -.042, .055), FP(-.020, -.034, .095)])): stroke(f'FootLine{i}R', g, e, pts, .0028, PALEL, .0021, 15, 2, .6)
# ---------------------------------------------------------------- arms
def hand_axes2(D, S, m): d = unit(D); s = V3(S); s = unit(s - d * (s @ d)); n = np.cross(s, d); return d, s, n * m
def round_hand(g, w, d, s, back, k):
    """a lean hand in metres, nothing in it but round forms. back: out of the back of the hand"""
    P = lambda t, a=0, b=0: w + (d * t + s * a * 1.05 + back * b) * k; R = np.stack([s, back, d], 1).astype(F)
    f = g.ball(tuple(P(.050, .002, .000)), (.0390 * k, .0180 * k, .053 * k), False, R)
    f = U(.014 * k, f, g.cone(P(.0), P(.030), .0220 * k, .0215 * k), g.cone(P(.018, .018, -.006), P(.058, .032, -.008), .0165 * k, .0140 * k), g.cone(P(.020, -.018, -.004), P(.068, -.028, -.004), .0150 * k, .0125 * k))
    for a0, t0, a1, L, r in ((.0285, .0865, .0335, .0720, .0100), (.0098, .0895, .0110, .0755, .0103), (-.0090, .0870, -.0120, .0725, .0099), (-.0262, .0805, -.0340, .0620, .0090)):
        lean = (a1 - a0); q = [P(t0, a0, .002), P(t0 + L * .43, a0 + lean * .6, -.002), P(t0 + L * .75, a0 + lean * .95, -.009), P(t0 + L, a0 + lean, -.019)]; r *= k
        fin = U(.004, g.cone(q[0], q[1], r, r * .95), g.cone(q[1], q[2], r * .95, r * .88), g.cone(q[2], q[3], r * .88, r * .74)); f = U(.009 * k, f, g.cone(P(t0 - .034, a0 * .8, .002), q[0], r * 1.0, r * 1.06)); f = U(.0035 * k, f, fin); f = U(.007 * k, f, g.ball(tuple(P(t0 - .002, a0, .0062)), r * .80))
    q = [P(.026, .026, -.006), P(.060, .051, -.013), P(.087, .058, -.020), P(.108, .056, -.028)]; return U(.007 * k, f, U(.004, g.cone(q[0], q[1], .0140 * k, .0118 * k), g.cone(q[1], q[2], .0118 * k, .0105 * k), g.cone(q[2], q[3], .0105 * k, .0082 * k)))
HDR, HSR = V3((.205, .055, -.975)), V3((-.55, .83, .05))
def handmesh(n, el, wr, D, S, m):
    CAVITY[0] = .8; d, s, nn = hand_axes2(D, S, m); w = wr - unit(wr - el) * .004; lo = np.minimum(w, w + d * .22 + s * .09) - .055; hi = np.maximum(w, w + d * .22 + s * .09) + .055; hg = Grid(lo, hi, .0033)
    h = round_hand(hg, w, d, s, nn, HK); h = U(.016, h, hg.cone(P2(el, wr, .84), w + d * .010, .0300 if n == 'R' else .0345, .0255 if n == 'R' else .0290)); shape('Hand' + n, hg, blur(h, 1), SKIN, 3400)
def handR(): handmesh('R', ELR, WRR, HDR, HSR, 1 if np.cross(HSR, HDR)[0] > 0 else -1)
def handL(): handmesh('L', ELL, WRL, flip(HDR), flip(HSR), 1 if np.cross(flip(HSR), flip(HDR))[0] < 0 else -1)
def limb(g, a, b, prof, flat=1.0):
    """a round sleeve along a line: prof (t, radius)"""
    a, b = V3(a), V3(b); L = np.linalg.norm(b - a); d = (b - a) / L; s = (g.x - a[0]) * d[0] + (g.y - a[1]) * d[1] + (g.z - a[2]) * d[2]; q = np.sqrt(np.maximum((g.x - a[0])**2 + (g.y - a[1])**2 + (g.z - a[2])**2 - s * s, 0)); return q - smooth(s / L, [p[0] for p in prof], [p[1] for p in prof]), s
def sleevef(g, a, b):
    """the padded sleeve: an oval, deeper than it is wide"""
    a, b = V3(a), V3(b); d = b - a; return sweep(g, [a - d * .10, a + d * .15, a + d * .45, a + d * .80, b, b + d * .12], [.054, .0630, .0660, .0690, .0670, .064], 1.14)
def along(P): return (P[..., 0] - AH[0]) * AN[0] + (P[..., 1] - AH[1]) * AN[1] + (P[..., 2] - AH[2]) * AN[2]
def sleevetop(g, a, b):
    """the sleeve with the round of the shoulder: over the padding outside the arm hole, under it inside"""
    o = (g.x - AH[0]) * AN[0] + (g.y - AH[1]) * AN[1] + (g.z - AH[2]) * AN[2]; return U(.016, sleevef(g, a, b), g.ball(tuple(SHL + V3((.014, 0, .000))), (.056, .068, .066)) - .0125) - .0016 + .0060 * ss_(.004, -.006, o)
def sleeve():
    a, b, c = SHL, ELL, WRL; g = Grid(np.minimum(a, b) - .125, np.maximum(a, b) + .125, .0056); f = sleevetop(g, a, b); d = unit(b - a); L = float(np.linalg.norm(b - a)); u = V3((0, 1, 0)); u = unit(u - d * (u @ d)); v = np.cross(d, u); s1 = L - .004; N, H = 6, .098
    def groove(s, t): return -.0036 * max(math.exp(-((abs(k - round(k)) * H * .62) / .0075)**2) for k in (t / (2 * math.pi) * N + q * s / H for q in (1, -1)))
    loft('Sleeve', g, f, [a + d * x for x in np.linspace(-.052, s1, 28)], 48, QUILT, .12, lambda s, t: groove(s - .052, t), .012, f, lambda t: .010 * max(0, t * 4 - 3)); n = 0
    at = lambda t, s, r=.080: a + d * s + (u * math.cos(t) * 1.2 + v * math.sin(t)) * r
    fs = f
    for q in (1, -1):
        for i in range(N):
            S_ = np.linspace(-.075, s1 - .004, 60); C_ = [hug(g, fs, at((i - q * x / H) * 2 * math.pi / N, x), 0) for x in S_]; C_ = [c for c in C_ if (c - AH) @ AN > .001]; stroke(f'SleeveSeam{n}', g, fs, C_[::2] + [C_[-1]], .0040, QUILTD, .0005, 32, 0, 1); n += 1
    lp = lambda s, r, tx=0: [at(t, s + tx * math.sin(t), r) for t in np.linspace(0, 2 * math.pi, 23)[:-1]]; pipe('ElbowRoll', g, f, lp(s1 + .003, .085, .010), .0082, PIPE, lift=-.001, smooth=0)
    k = Grid((-.33, -.17, 1.28), (-.12, .13, 1.55), .0056); fk = U(.006, quiltf(k), sleevef(k, a, b)); m = unit(V3((-.43, 0, .90))); cc = V3((-.208, -.026, 1.412)); pipe('ArmHole', k, fk, [cc + m * math.cos(t) * .080 + V3((0, 1, 0)) * math.sin(t) * .094 for t in np.linspace(0, 2 * math.pi, 21)[:-1]], .0076, PIPE, lift=.0010, smooth=1)
def bracerf(g, a, b):
    a, b = V3(a), V3(b); d = b - a; return sweep(g, [a - d * .10, a + d * .02, a + d * .25, a + d * .60, a + d * .95, b + d * .06], [.0650, .0650, .0620, .0545, .0460, .0445], 1.15)
def bracer():
    a, b = ELL, WRL; g = Grid(np.minimum(a, b) - .10, np.maximum(a, b) + .10, .0054); f = bracerf(g, a, b); L = float(np.linalg.norm(b - a)); d = unit(b - a); u = V3((0, 1, 0)); u = unit(u - d * (u @ d)); v = np.cross(d, u); at = lambda t, s, r=.06: a + d * s + (u * math.cos(t) * 1.2 + v * math.sin(t)) * r
    loft('Bracer', g, f, [a + d * x for x in np.linspace(-.040, L * .955, 15)], 32, BRACER, .11, None, 0, f, lambda t: -.011 * t); loft('BracerIn', g, f + .009, [a + d * x for x in np.linspace(L * .70, L * .955, 3)], 20, WRAPL, .11, None, 0, None, lambda t: -.011).data.flip_normals()
    for i, s_ in enumerate((L * .905, L * .940)): pipe(f'Cuff{i}', g, f, [at(t, s_ + .003 - .011 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 21)[:-1]], .0066, PIPE, lift=-.001, smooth=0)
    rim = [hug(g, f + .0045, at(t, L * .938 - .011 * math.sin(t), .045), 0) for t in np.linspace(0, 2 * math.pi, 24, endpoint=False)]; c = sum(rim) / 24; ring_ = lambda k: [tuple(c + (p - c) * k) for p in rim]; plug = make('BracerPlug', [tuple(c)] + ring_(.5) + ring_(1.0), [(0, 1 + i, 1 + (i + 1) % 24) for i in range(24)] + [(1 + i, 25 + i, 25 + (i + 1) % 24, 1 + (i + 1) % 24) for i in range(24)], WRAPL)       # closes the cuff round his wrist
    if V3(plug.data.polygons[0].normal) @ d < 0: plug.data.flip_normals()
    for i, t in enumerate((-.62, 2.55)): stroke(f'BracerSeam{i}', g, f, [at(t, x) for x in np.linspace(.012, L * .885, 8)], .0036, QUILTD, .0009, 14, 0, .8)
    for i in range(7): x = .022 + .0295 * i; stroke(f'BracerTuck{i}', g, f, [at(t, x + .012 * abs((t - 1.35) / .9)**1.5 + .002 * (i % 2)) for t in np.linspace(.42 + .10 * (i % 2), 2.34, 9)], .0030, mat('bracer_line', '4c312c'), .0004, 18, 0, .22)
# ---------------------------------------------------------------- head: chin at 0, 1538 px a metre
CHINZ = 1.553; FX = lambda px: (336 - px) / 1538; FZ = lambda py: (500 - py) / 1538; SY = lambda px: (992 - px) / 1538
def skull(g):
    zs = [-.002, .004, .010, .018, .028, .040, .054, .070, .090, .112, .135, .160, .185, .208, .226, .238]
    wide = [.016, .0265, .0325, .0405, .0490, .0570, .0635, .0685, .0712, .0722, .0722, .0722, .0690, .0600, .0460, .019]
    front = [.080, .0935, .0985, .1000, .0990, .1000, .1030, .1040, .1035, .1005, .1060, .1055, .0955, .0755, .0480, .013]
    back = [.050, .0360, .0300, .0220, .0130, -.002, -.026, -.056, -.078, -.091, -.097, -.095, -.091, -.079, -.060, -.030]
    base = I(.010, profile_body(g, zs, wide, front, back, 2.45), g.z - .2375, -.0005 - g.z + .16 * np.clip(.060 - g.y, 0, .12)); f = U(.020, base, g.ball((.0440, .0680, .0880), (.0210, .0230, .0190), True)); f = U(.018, f, g.cone((.042, .050, .025), (.0555, .000, .057), .0115, .0115, True))
    f = cut(.014, f, g.ball((.0395, .1015, .1165), (.0230, .0190, .0122), True)); f = U(.012, f, g.cone((.010, .0960, .1380), (.050, .0770, .1420), .0100, .0085, True)); f = U(.003, f, g.ball((.0390, .0648, .1165), (.0225, .0222, .0200), True))
    f = U(.010, f, g.ball((0, .0905, .0150), (.0210, .0130, .0125))); lips = U(.005, g.cone((0, .0995, .0505), (.0260, .0850, .0440), .0105, .0045, True), g.cone((0, .0965, .0375), (.0215, .0850, .0400), .0118, .0060, True)); f = U(.006, f, lips); soft = f
    nose = U(.010, g.cone((0, .0900, .1260), (0, .1060, .0920), .0100, .0125), g.ball((0, .1085, .0785), (.0155, .0140, .0125)), g.ball((.0170, .0980, .0755), (.0100, .0130, .0100), True)); f = U(.009, f, nose); r = f
    return f, base, r
def strip(name, g, f, top, bot, mt, lift, nu=14, nv=3, m=0, look=None):
    """a painted patch between two lines drawn in his picture, laid on the face straight from the front: clean edges. m: 1 his right, -1 his left, 0 across the middle"""
    def fine(px):
        P = [V3(p) for p in px]
        for _ in range(2): P = [P[0]] + [q for a, b in zip(P, P[1:]) for q in (a * .75 + b * .25, a * .25 + b * .75)] + [P[-1]]
        return np.array(P)
    A, B = fine(top), fine(bot); u = (1 - np.cos(np.linspace(0, math.pi, nu))) / 2; at = lambda C: np.stack([np.interp(u, (C[:, 0] - C[0, 0]) / (C[-1, 0] - C[0, 0]), C[:, k]) for k in (0, 1)], 1); a, b = at(A), at(B); V = []
    for t in np.linspace(0, 1, nv + 1): V += [onto(g, f, x, z, m, lift) for x, z in a * (1 - t) + b * t]
    Q = [(i * nu + k, i * nu + k + 1, i * nu + nu + k + 1, i * nu + nu + k) for i in range(nv) for k in range(nu - 1)]; return lightpatch(name, g, f, V, Q, mt, look)
def upstrip(name, g, f, left, right, mt, lift, nu=12, nv=3, m=0, look=None):
    """the same for a tall patch: between two lines running down his face"""
    ys = np.linspace(left[0][1], left[-1][1], nu); a, b = (np.interp(ys, [p[1] for p in L], [p[0] for p in L]) for L in (left, right)); V = [onto(g, f, x0 * (1 - t) + x1 * t, y, m, lift) for y, x0, x1 in zip(ys, a, b) for t in np.linspace(0, 1, nv + 1)]; w = nv + 1
    return lightpatch(name, g, f, V, [(i * w + k, i * w + k + 1, i * w + w + k + 1, i * w + w + k) for i in range(nu - 1) for k in range(nv)], mt, look)
def onto(g, f, px, py, m, lift):
    x = FX(px) * (m or 1); z = FZ(py); y = np.linspace(.1245, .0305, 200); v = sample(g, f, np.stack([0 * y + x, y, 0 * y + z], 1)); k = int(np.argmax(v < 0)); q = y[k - 1] + (y[k] - y[k - 1]) * v[k - 1] / (v[k - 1] - v[k]) if k else .06; return V3((x, q + lift, z))
def lightpatch(name, g, f, V, Q, mt, look): ob = facing(make(name, [tuple(v) for v in V], Q, mt), g, f); L, h = look if look and look != 'front' else (g, f); ob.data.normals_split_custom_set_from_vertices([(0, .957, .29) if look == 'front' else tuple(slope(L, h, v)) for v in V]); return ob
def disc(name, g, f, c, rad, lo, hi, mt, lift, m, look=None, n=22, rings=3, dome=.0024):
    """a round patch (iris, pupil), cut off flat by the lids"""
    up_ = lambda q: lift + dome * (1 - (q / 12)**2); V = [onto(g, f, c[0], c[1], m, up_(0))]
    for r_ in range(1, rings + 1): V += [onto(g, f, c[0] + rad * r_ / rings * math.cos(t), min(max(c[1] + rad * r_ / rings * math.sin(t), lo), hi), m, up_(rad * r_ / rings)) for t in np.linspace(0, 2 * math.pi, n, endpoint=False)]
    Q = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)] + [(1 + q * n + i, 1 + (q + 1) * n + i, 1 + (q + 1) * n + (i + 1) % n, 1 + q * n + (i + 1) % n) for q in range(rings - 1) for i in range(n)]; return lightpatch(name, g, f, V, Q, mt, look)
JAW = [(.0026, .0633), (.0037, .0546), (.009, .0438), (.022, .0373), (.0438, .0286), (.0657, .0189), (.0936, .007), (.115, .004)]                       # the lower edge of his jaw, (y, z) off the profile: below it his face is dark
def jaw_light(P, N):
    s = P[:, 2] - np.interp(P[:, 1], *zip(*JAW)); on = ss_(-.022, .002, P[:, 1]) * ss_(.034, .014, s); lit = N.copy(); lit[:, 2] = np.maximum(lit[:, 2], -.12); lit /= np.linalg.norm(lit, axis=1, keepdims=True); dark = np.array((-.45, .10, -.88)) + 0 * N; w = np.clip(.5 - s / .030, 0, 1)[:, None]; n = lit * (1 - w) + dark * w; n = N * (1 - on[:, None]) + n * on[:, None]; n /= np.linalg.norm(n, axis=1, keepdims=True)
    # the cheeks run in to a narrower chin: their outer plane, from the cheekbone to the chin's corner, looks away and down
    x = np.abs(P[:, 0]); z = P[:, 2]; bx = np.interp(z, [.010, .018, .028, .0507, .0715, .093, .110], [.026, .0312, .0377, .0455, .0553, .0676, .080]); c = np.clip((x - bx) / .012 + .5, 0, 1) * ss_(.104, .080, z) * ss_(.016, .066, P[:, 1]); n = n + np.stack([np.sign(P[:, 0]) * .06, 0 * x - .06, 0 * x - .34], 1) * c[:, None]; return n / np.linalg.norm(n, axis=1, keepdims=True)
EAR = [(993, 352.7), (990.5, 330), (991, 309), (1004.7, 296), (1021, 291.5), (1038, 297.7), (1047, 312.7), (1045, 336), (1036, 356), (1021, 376), (1009.7, 391), (996, 388.5), (989.7, 382.7)]                       # his ear in the profile
BOWL = [(999, 352), (996, 340), (1001, 331), (998, 322), (1004, 308), (1016, 303), (1030, 308), (1035, 320), (1032, 336), (1022, 350), (1011, 362), (1001, 367)]
def head():
    CAVITY[0] = .30; g = Grid((-.100, -.110, -.012), (.100, .140, .250), .0029); f, base, r = skull(g); ax = g.ax; no = ss_(.034, .020, ax) * ss_(.052, .062, g.z) * ss_(.140, .120, g.z)
    calm = blur(base, 5) * (1 - no) + blur(r, 5) * no; obs = [shape('Head', g, f, SKIN, 5600, (calm, .92 - .10 * no))]; me = obs[0].data; nn = np.empty(len(me.loops) * 3); me.corner_normals.foreach_get('vector', nn); lv = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', lv); N = np.zeros((len(me.vertices), 3)); N[lv] = nn.reshape(-1, 3); P = np.array([tuple(v.co) for v in me.vertices]); me.normals_split_custom_set_from_vertices(jaw_light(P, N).tolist())
    e = Grid((.050, -.075, .055), (.124, .030, .150), .0017); yaw = math.radians(32); c = V3((.0800, -.0165, .1010)); ux, uy = V3((math.cos(yaw), math.sin(yaw), 0)), V3((-math.sin(yaw), math.cos(yaw), 0)); lx = (e.x - c[0]) * ux[0] + (e.y - c[1]) * ux[1]; ly = (e.x - c[0]) * uy[0] + (e.y - c[1]) * uy[1]
    yy, zz = np.linspace(-.05, .05, 101), np.linspace(.05, .155, 106); Y2, Z2 = np.meshgrid(yy, zz, indexing='ij'); flat = lambda pts: outline(Y2, Z2, [((SY(a) - c[1]) / uy[1], FZ(b)) for a, b in pts], 2)
    def at2(T): iy = np.clip((ly - yy[0]) / .001, 0, 99.99); iz = np.clip((e.z - zz[0]) / .001, 0, 104.99); a, b = iy.astype(int), iz.astype(int); p, q = iy - a, iz - b; return T[a, b] * (1 - p) * (1 - q) + T[a + 1, b] * p * (1 - q) + T[a, b + 1] * (1 - p) * q + T[a + 1, b + 1] * p * q
    d_e, d_b = at2(flat(EAR)), at2(flat(BOWL)); mid = -.002 - .10 * (ly + .0) + .0; ear = I(.0045, d_e, np.abs(lx - mid) - .0058); ear = cut(.0030, ear, I(.002, d_b, mid + .0002 - lx))
    a = shape('EarR', e, ear, SKIN, 760, (blur(ear, 1), 1 + 0 * ear))
    bl = V3([(SY(q) - c[1], FZ(z)) for q, z in BOWL]); bl = np.concatenate([bl * .75 + np.roll(bl, -1, 0) * .25, bl * .25 + np.roll(bl, -1, 0) * .75], 1).reshape(-1, 2); bm = bl.mean(0); V = []
    def inear(yw, z):
        s_ = np.linspace(.016, -.014, 120); Q_ = c + uy * (yw / uy[1]) + np.outer(s_, ux); Q_[:, 2] = z; v = sample(e, ear, Q_); k = int(np.argmax(v < 0)); return Q_[k] + ux * .0007
    V = [inear(*bm)] + [inear(*(bm + (b - bm) * t)) for t in (.34, .67, 1) for b in bl]; nb = len(bl); bowl = make('EarInR', [tuple(v) for v in V], [(0, 1 + i, 1 + (i + 1) % nb) for i in range(nb)] + [(1 + q * nb + i, 1 + q * nb + nb + i, 1 + q * nb + nb + (i + 1) % nb, 1 + q * nb + (i + 1) % nb) for q in (0, 1) for i in range(nb)], mat('ear_in', '5a332c'))
    if V3(bowl.data.polygons[0].normal) @ ux < 0: bowl.data.flip_normals()
    bowl.data.normals_split_custom_set_from_vertices([tuple(unit(ux + V3((0, .25, .1))))] * len(V))
    E2 = lambda X, Y: (SY(940 + X / 6) - c[1], FZ(270 + Y / 6)); lift_ = lambda yw, z, h: tuple(V3(inear(yw, z)) + ux * h)
    ro = [(395, 292), (420, 262), (455, 232), (500, 214), (540, 222), (568, 262), (582, 325), (572, 395), (540, 455), (505, 505)]; ri = [(395, 305), (425, 312), (455, 325), (480, 350), (494, 385), (497, 420), (496, 445), (494, 470), (492, 490), (490, 505)]
    ridge = make('EarRidgeR', [lift_(*E2(*q_), .0006) for q_ in ro + ri], [(i, i + 1, i + 11, i + 10) for i in range(9)], mat('ear_ridge', '87584a')); hol = [(372, 400), (398, 350), (440, 345), (480, 385), (488, 420), (478, 480), (440, 528), (400, 560), (374, 578), (392, 500), (384, 440)]; hm = np.mean(hol, 0)
    hole = make('EarHolR', [lift_(*E2(*hm), .0006)] + [lift_(*E2(*q_), .0006) for q_ in hol], [(0, 1 + i, 1 + (i + 1) % 11) for i in range(11)], mat('ear_hol', '764739'))
    for o in (ridge, hole):
        if V3(o.data.polygons[0].normal) @ ux < 0: o.data.flip_normals()
        o.data.normals_split_custom_set_from_vertices([tuple(unit(ux + V3((0, .25, .1))))] * len(o.data.vertices))
    for o in (a, bowl, ridge, hole): m = mirror(o, o.name[:-1] + 'L'); m.data = m.data.copy(); obs += [o, m]
    p = Grid((-.074, .028, .000), (.074, .127, .160), .0017); q, qb_, qr = skull(p); pn = ss_(.034, .020, p.ax) * ss_(.052, .062, p.z) * ss_(.140, .120, p.z); look = (p, blur(qb_, 8) * (1 - pn) + blur(qr, 8) * pn); own = (p, blur(q, 1)); look2 = (p, blur(qb_, 14)); M_ = lambda n, h: mat(n, h)
    for m, k in ((1, 'R'), (-1, 'L')):
        S = lambda n, t, b, mt, lift, nu=16, nv=2, lk=look: obs.append(strip(n + k, p, q, t, b, mt, lift, nu, nv, m, lk))
        S('LidEdge', [(249, 320), (256, 315), (275, 312), (300, 317), (306, 325)], [(249, 320), (254, 326.5), (263, 330.5), (276, 331.6), (290, 330.6), (300, 328), (306, 325)], M_('lid_shade', '5a342c'), .0006)
        S('White', [(251, 320), (256, 315), (264, 311.5), (276, 310), (290, 311.5), (299, 317), (304, 324)], [(251, 320), (256, 325), (264, 328.6), (276, 329.6), (290, 328.6), (298, 326.6), (304, 324)], mat('eye', 'dfd6cd'), .0011, 16, 4, own)
        obs.append(disc('Iris' + k, p, q, (278, 319), 12.0, 309.6, 329.2, mat('iris', '3e2318'), .0016, m, own)); obs.append(disc('Pupil' + k, p, q, (278, 318.6), 6.2, 309, 329, mat('pupil', '100a0a'), .0021, m, own, 16, 2)); obs.append(disc('Glint' + k, p, q, (273.4 if m > 0 else 282.6, 314.4), 1.9, 309, 329, mat('glint', 'ffffff'), .0027, m, own, 8, 1))
        S('Lash', [(246, 319), (253, 311.5), (263, 307), (276, 305.4), (290, 307.5), (300, 314), (307.5, 325)], [(246, 319), (256, 316), (264, 312), (276, 310.6), (290, 312), (299, 317.5), (307.5, 325)], mat('lash', '150e0e'), .0027)
        S('Crease', [(250, 309), (258, 303.5), (268, 301.0), (280, 301.4), (292, 304.5)], [(250, 309), (258, 305.0), (268, 302.6), (280, 302.8), (292, 304.5)], M_('lid_crease', '6e4338'), .0005, 12, 1)
        S('Socket', [(243, 300), (252, 291), (264, 291), (285, 295), (305, 300), (318, 301), (324, 306)], [(243, 300), (252, 306), (264, 304), (283, 304.5), (297, 312), (311, 325), (324, 306)], M_('socket', '774b3e'), .0009, 18, 3, look2)
        S('SocketIn', [(290, 303), (300, 301), (312, 301), (321, 304)], [(290, 303), (302, 310), (311, 317), (321, 304)], M_('socket_in', '5c342d'), .0022, 14, 3, look2)
        S('Brow', [(235.4, 297.7), (238, 289.5), (245.5, 278.5), (256.5, 268.0), (259.5, 268.6), (281, 275.2), (300, 281), (315.5, 284.2), (318.6, 285.4), (320.4, 297)], [(235.4, 297.7), (246, 293.6), (257, 291.4), (279, 297), (300, 302.4), (314.5, 304.6), (318.6, 303.6), (320.4, 297)], BROW, .0026, 28, 3)
        for a_, b_, w_ in (((313.6, 284.6), (317.0, 303.0), .9),):
            c_ = [(a_[0], a_[1]), (315.8, 290.5), (316.8, 297), b_]; V_ = [onto(p, q, x + o * (w_ * .5 if 0 < i < 3 else .15), y, m, .0033) for i, (x, y) in enumerate(c_) for o in (-1, 1)]; obs.append(lightpatch('BrowNick' + k, p, q, V_, [(2*i, 2*i+1, 2*i+3, 2*i+2) for i in range(3)], M_('brow_nick', '7a5246'), look))
    T = lambda n, t, b, mt, lift, nu=22, nv=2, lk=look: obs.append(strip(n, p, q, t, b, mt, lift, nu, nv, 0, lk)); mir = lambda L: L + [(672 - x, y) for x, y in L[::-1] if x != 336]
    for m, k, c_ in ((1, 'R', '8c5d4d'), (-1, 'L', '74483d')): obs.append(upstrip('NoseSide' + k, p, q, [(316, 302), (310, 312), (308.2, 322), (309.8, 332), (313.4, 343), (314.6, 353), (311.6, 361), (308.0, 367), (305.2, 372)], [(321.5, 302), (322.4, 312), (323.4, 322), (324, 332), (323.4, 343), (322.0, 353), (318.8, 361), (313.0, 367), (306.0, 372)], mat('nose_side_' + k.lower(), c_), .0010, 26, 4, m, look2))
    obs.append(upstrip('NoseLit', p, q, [(333, 312), (328.5, 320), (327.6, 340), (326.4, 360), (325.4, 372), (329, 378)], [(339, 312), (344.5, 320), (345, 340), (346, 360), (346.6, 372), (343, 378)], mat('nose_lit', 'a2725f'), .0007, 16, 4, 0, look))
    T('NoseShade', mir([(300.8, 385), (306, 386), (315, 387), (324, 388), (336, 390)]), mir([(300.8, 385), (304, 393), (313, 398), (324, 400.5), (336, 402.0)]), mat('nose_shade', '64392f'), .0018, 26, 5, 'front')
    for m, k in ((1, 'R'), (-1, 'L')):
        obs.append(strip('Nostril' + k, p, q, [(309.5, 391.5), (314, 389.2), (320, 390.2), (326, 394.5)], [(309.5, 391.5), (313, 395.0), (319, 396.8), (326, 394.5)], mat('nostril', '40201d'), .0030, 12, 2, m, 'front')); obs.append(strip('NoseWing' + k, p, q, [(299.6, 384), (300.2, 374), (304.5, 367), (309, 366)], [(299.6, 384), (301.8, 375), (305.5, 368.6), (309, 366)], mat('nose_line', '74473a'), .0006, 8, 1, m, look))
    LU, LL = mat('lip', '542b2a'), mat('lip_low', '7c463b')
    T('LipTop', mir([(289, 436.5), (296, 431.5), (305, 425.5), (314, 419.5), (324, 416), (336, 418.2)]), mir([(289, 436.5), (302, 434.8), (320, 434), (336, 435.6)]), LU, .0015, 26, 3, own)
    T('LipLow', mir([(294, 436.2), (302, 434.8), (320, 434), (336, 435.6)]), mir([(294, 436.2), (301, 442), (311, 447.6), (323, 450.8), (336, 451.5)]), LL, .0025, 24, 4, own)
    T('LipLit', mir([(306, 437.6), (314, 436.6), (324, 436.4), (336, 437.4)]), mir([(306, 437.6), (313, 441.5), (323, 444.2), (336, 445.2)]), mat('lip_lit', '935a4d'), .0029, 20, 2, own)
    T('Mouth', mir([(287.5, 437.2), (302, 434.0), (320, 433.0), (336, 434.6)]), mir([(287.5, 437.2), (302, 435.9), (320, 435.2), (336, 436.8)]), mat('mouth_line', '2c1413'), .0030, 26, 1)
    T('ChinShade', mir([(303.5, 444.5), (312, 448), (322, 450.6), (336, 451.2)]), mir([(303.5, 444.5), (308, 453), (320, 461.5), (336, 464.0)]), mat('chin_shade', '7b4f42'), .0004, 22, 2)
    T('ChinShade2', mir([(310, 447.6), (316, 449.4), (324, 450.8), (336, 451.2)]), mir([(310, 447.6), (315, 454), (324, 458.6), (336, 460.0)]), mat('chin_shade2', '693f35'), .0008, 20, 2)
    b_ = Grid((.050, .000, .090), (.100, .060, .150), .0024); qb, _, _ = skull(b_)
    for i, (z, a, b) in enumerate(((.1284, 959, 985), (.1239, 963.5, 982), (.1205, 967, 977))): st = stroke(f'Burn{i}R', b_, qb, [(.075, (992 - x) / 1538, z) for x in np.linspace(a, b, 5)], .0021 - .0003 * i, BROW, .0016, 8, 0, .55); sm = mirror(st, f'Burn{i}L'); sm.data = sm.data.copy(); obs += [st, sm]
    place(obs, 1.0, (0, 0, CHINZ))
# ---------------------------------------------------------------- hair
def braid(name, pts, r, V, Q, Vd, Qd, up=None, L=.0150):
    """one plait: a dark core and, on it, leaf shaped strands lying left and right in turn. pts: list of (point, outward); r(t): half width"""
    P = np.array([p for p, _ in pts]); N = np.array([n for _, n in pts]); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; at = lambda x: np.array([np.interp(x, s, P[:, k]) for k in range(3)]); nat = lambda x: unit([np.interp(x, s, N[:, k]) for k in range(3)])
    m = max(6, int(s[-1] / .020)); b = len(Vd)
    for i in range(m + 1):
        x = s[-1] * i / m; t = unit(at(min(x + .004, s[-1])) - at(max(x - .004, 0))); n = nat(x); w = np.cross(t, n); w = unit(w); n = np.cross(w, t); R = r(x / s[-1])
        for u, h in ((-.80, -.30), (-.60, .30), (.60, .30), (.80, -.30)): Vd.append(tuple(at(x) + w * u * R + n * h * R))
    for i in range(m): Qd += [(b + i*4 + k, b + i*4 + (k+1) % 4, b + i*4 + 4 + (k+1) % 4, b + i*4 + 4 + k) for k in range(4)]
    Qd += [(b + 3, b + 2, b + 1, b), (b + m*4, b + m*4 + 1, b + m*4 + 2, b + m*4 + 3)]
    x = .001; side = 1
    while x < s[-1] - .001:                                                                             # plump strands, laid left and right in turn, each running in to the middle
        t = unit(at(min(x + .004, s[-1])) - at(max(x - .004, 0))); n = nat(x); w = unit(np.cross(t, n)); n = np.cross(w, t); R = r(x / s[-1]); c = at(x) + w * side * R * .365 + n * R * .14; ax = unit(t * .92 - w * side * .39); cr = np.cross(n, ax); b = len(V); ln = R * .92; V.append(tuple(c - ax * ln - n * R * .20))
        for h, wd in ((-.62, .74), (-.05, 1.0), (.58, .80)):
            for q in (0, .52, math.pi / 2, math.pi - .52, math.pi): V.append(tuple(c + ax * ln * h + cr * math.cos(q) * R * .635 * wd + n * (math.sin(q) * R * .80 * wd - R * .18)))
        V.append(tuple(c + ax * ln - n * R * .06))
        for a in range(4): Q += [(b, b + 1 + a, b + 2 + a), (b + 1 + a, b + 6 + a, b + 7 + a, b + 2 + a), (b + 6 + a, b + 11 + a, b + 12 + a, b + 7 + a), (b + 11 + a, b + 16, b + 12 + a)]
        x += R * .56; side = -side
def rowpath(g, f, c, n=34, knob=.006):
    """a smooth curve through points, then laid on the skull"""
    P = [V3(p) for p in c]
    for _ in range(3):
        q = [P[0]]
        for a, b in zip(P, P[1:]): q += [a * .75 + b * .25, a * .25 + b * .75]
        P = q + [P[-1]]
    d = np.r_[0, np.cumsum([np.linalg.norm(b - a) for a, b in zip(P, P[1:])])]; A = np.array(P); out = []
    for t in np.linspace(0, d[-1], n): raw = V3([np.interp(t, d, A[:, k]) for k in range(3)]); w = float(ss_(.78, .97, t / d[-1])); k_ = t / d[-1]; h = hug(g, f, raw, .0024 + knob * math.exp(-((k_ - .075) / .065)**2)); out.append((h * (1 - w) + raw * w, unit(slope(g, f, h) * (1 - w) + unit(raw - V3((0, -.070, raw[2] + .004))) * w)))
    return out
ROWS = [[(0, .088, .2005), (0, .045, .235), (0, -.03, .242), (0, -.092, .195), (0, -.107, .135), (0, -.101, .070)], [(.0255, .085, .2005), (.033, .040, .230), (.0335, -.030, .232), (.031, -.086, .190), (.022, -.102, .130), (.009, -.099, .069)],
        [(.0490, .075, .1945), (.056, .030, .216), (.057, -.030, .215), (.051, -.078, .176), (.036, -.096, .124), (.015, -.094, .067)], [(.0615, .066, .1800), (.072, .015, .193), (.072, -.036, .187), (.063, -.070, .152), (.045, -.090, .110), (.019, -.089, .064)],
        [(.0695, .052, .1600), (.0770, .005, .1705), (.076, -.038, .158), (.069, -.062, .126), (.050, -.082, .094), (.020, -.084, .060)], [(.0735, .030, .1390), (.078, -.006, .1465), (.076, -.040, .130), (.068, -.056, .100), (.050, -.072, .076), (.017, -.079, .055)]]
def hair():
    g = Grid((-.100, -.125, .03), (.100, .130, .262), .0040); f, _, _ = skull(g); V, Q, Vd, Qd = [], [], [], []
    for i, c in enumerate(ROWS):
        R = (.0124, .0120, .0116, .0116, .0114, .0110)[i]; r = lambda t, R=R: R * float(np.interp(t, [0, .03, .07, .13, .22, .5, .72, 1], [.42, .86, 1.04, 1.08, 1, 1, .84, .46]))
        for m in ((1, -1) if i else (1,)): braid(f'Row{i}{m}', rowpath(g, f, [(x * m, y, z) for x, y, z in c], 40, (.0005, .0020, .0040, .0058, .0062, .0056)[i]), r, V, Q, Vd, Qd)
    tie = V3((0, -.092, .062)); ends = [(-.036, -.144, .018), (-.014, -.154, .024), (.010, -.153, .024), (.034, -.142, .016), (-.040, -.136, .000), (-.022, -.146, -.004), (.002, -.148, -.006), (.024, -.144, -.004), (.040, -.132, -.002), (-.028, -.122, -.020), (-.006, -.126, -.024), (.018, -.124, -.022)]
    for i, e in enumerate(ends):                                                                        # short thick ends, bound like cord and cut blunt
        e = V3(e); st = tie + V3((e[0] * .30, 0, (e[2] - .002) * .22)); mid = (st + e) / 2 + V3((e[0] * .16, -.005, .006)); T_ = np.linspace(0, 1, 15); P_ = [st * (1-t)**2 + mid * 2 * t * (1-t) + e * t * t for t in T_]
        o = tube(f'PonyEnd{i}', P_ + [P_[-1]], [.0104 * float(np.interp(t, [0, .3, 1], [.60, .90, 1])) * (1.08 if k % 2 else .90) for k, t in enumerate(T_)] + [.0070], HAIR, 7); o.data.set_sharp_from_angle(angle=math.radians(50))
    whole = fix(make('Whole', V, Q, HAIR)); vn = [tuple(v.normal) for v in whole.data.vertices]; fl = [tuple(p_.vertices) for p_ in whole.data.polygons]; bpy.data.objects.remove(whole)
    def part_(n, F_, m): u = sorted({i for q in F_ for i in q}); k = {v: i for i, v in enumerate(u)}; o = make(n, [V[i] for i in u], [tuple(k[i] for i in q) for q in F_], m); o.data.normals_split_custom_set_from_vertices([vn[i] for i in u]); return o
    lines = [q for q in fl if {(i % 17 - 1) % 5 for i in q if 0 < i % 17 < 16} in ({0, 1}, {3, 4})]; ls_ = set(lines); tops = [q for q in fl if q not in ls_]
    obs = [part_('Braids', tops, HAIR), part_('BraidLines', lines, HAIRD), make('BraidCore', Vd, Qd, HAIRD)] + [o for o in bpy.data.objects if o.name.startswith('PonyEnd')]
    fix(obs[2]); d = unit(V3((0, -.62, -.50))); u = V3((1, 0, 0)); v = np.cross(d, u)
    for k in (0, 1): obs.append(tube(f'Tie{k}', [tie + V3((0, .004, .004)) + d * .0085 * k + u * math.cos(t) * .0215 + v * math.sin(t) * .0190 for t in np.linspace(0, 2 * math.pi, 15)[:-1]], .0068, mat('tie', '4a4338'), 7, 0, True))
    place(obs, 1.0, (0, 0, CHINZ))
if __name__ == '__main__': finish('bali', dict(body=body, tunic=tunic, quilt=quilt, sash=sash, skirt=skirt, legs=legs, handR=handR, handL=handL, sleeve=sleeve, bracer=bracer, head=head, hair=hair))
