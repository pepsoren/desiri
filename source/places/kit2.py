"""Sets for the loading pictures: one camera, one side. Uses the hill's own building code (work/hill/build), so stone, timber and roofs are the game's.
Here: y = 0 is the water (or the floor), x right, -z away from the camera. The hill's code wants plan heights: Y0 + y."""
import sys, os, types, time; sys.path.insert(0, '~/projects/hero-shooter/work/hill/build')
from houses import *; import houses, kit; from kit import *; from walls import C_, shade; from places import chain
import finish as fin
Y0 = OFF; DYED.pop('roof', None)
class Floor:                                                  # stands in for the hill's ground
    h = 0.
    def height(s, *a): return s.h
    def bare(s, *a): return s.h
    def within(s, *a): return True
FLOOR = Floor(); houses.P = FLOOR
OUT = {}
class part:
    """what is made inside is tipped and turned about `at` afterwards"""
    def __init__(s, at=(0, 0, 0), tip=0., roll=0., yaw=0., down=0.): s.at, s.R, s.d = np.array(at, float), axes(yaw, tip, roll), down
    def __enter__(s): s.old = bag.b; bag.b = {}; return s
    def __exit__(s, *e):
        new = bag.b; bag.b = s.old; bag.solid.clear()
        for (m, f), (V, N, C, F, n) in new.items():
            for v, nn, c, ff, o in zip(V, N, C, F, np.cumsum([0] + [len(v) for v in V])): bag.add(m, (v - s.at) @ s.R.T + s.at - V3(0, s.d, 0), nn @ s.R.T, c, ff - o, f, True)
def old_house(x, z, W, D, yaw, seed, deep=3.1, up=2.6, tip=0., roll=0., down=0.):
    """one of the hill's houses with its street `deep` metres under water"""
    FLOOR.h = Y0 - deep; r = rng('house', seed); h = types.SimpleNamespace(c=np.array([x, z], float), W=W, D=D, base=FLOOR.h, seed=seed, mode=0, open=[], R=rot(yaw)); h.mid = FLOOR.h + 3.0 + .25 * (seed % 2); h.top = h.mid + up
    with part((x, 0, z), tip, roll, 0, down): return house(h, seed, r)
rot = lambda g: np.array([[np.cos(np.radians(g)), -np.sin(np.radians(g))], [np.sin(np.radians(g)), np.cos(np.radians(g))]])
TAR = [lin('2b2a2c'), lin('35302e'), lin('26292d'), lin('3d3733')]; GREY = [lin('6b6459'), lin('5a564f'), lin('77695a'), lin('4f4a44')]
def boards(F, w, y0, y1, holes, r, pal, rise=0., step=.27):
    """upright boards on a wall, up into its gable, some short, some gone"""
    F.panel('wood', (G.Polygon([(0, y0), (w, y0), (w, y1), (w / 2, y1 + rise), (0, y1)])).difference(holes), C_['black'], -.03, .08); x = 0.
    while x < w - .05:
        b = min(r.uniform(.75, 1.25) * step, w - x); m = x + b / 2; top = y1 + rise * (1 - abs(2 * m / w - 1)) - .02; c = shade(pal[r.integers(len(pal))], r, .16)
        for g in shapely.get_parts(G.LineString([(m, y0 + (r.uniform(0, .5) if r.random() < .1 else 0)), (m, top)]).difference(holes.buffer(.04))):
            if g.length > .1 and r.random() > .015: a, e = g.bounds[1], g.bounds[3]; cbox('wood', F.p(m, (a + e) / 2, r.uniform(.0, .02)), (b / 2 - .008, (e - a) / 2, .025), frame(F.A) @ axes(0, r.normal() * .25), c, .012, .004, 0, r)
        x += b
def tin(L, W, D, eave, rise, r, over=.35):
    """a roof of old sheets, laid as they came"""
    for sd in (-1, 1):
        run = D / 2 + over; sl = rise / (D / 2); Ls = np.hypot(run, run * sl); dn = unit(L.V * sd - V3(0, sl, 0)); n = unit(np.cross(L.U, dn)); n = n if n[1] > 0 else -n; top = L(0, 0, eave + rise); w0 = W / 2 + .3; x = -w0
        cbox('wood', top + dn * Ls / 2, (w0 - .05, .04, Ls / 2 - .04), np.stack([L.U, n, np.cross(L.U, n)], 1), C_['timber3'] * .7, .01)
        while x < w0 - .1:
            b = min(r.uniform(.8, 1.2), w0 - x); s = 0.; pal = [lin('56605f'), lin('6b4636'), lin('4a5452'), lin('7a5140'), lin('66706c')]
            while s < Ls - .1:
                e = min(r.uniform(1.4, 2.2), Ls - s); B = np.stack([L.U, n, np.cross(L.U, n)], 1) @ axes(r.normal() * 1.2, 0, 0); c = shade(pal[r.integers(5)], r, .12); m = top + L.U * (x + b / 2) + dn * (s + e / 2) + n * (.07 + r.uniform(0, .03)); cbox('metal', m, (b / 2 + .04, .012, e / 2 + .06), B, c, .006)
                for q in np.arange(-b / 2 + .1, b / 2, .2): tube('metal', [m + B @ V3(q, .012, -e / 2 - .05), m + B @ V3(q, .012, e / 2 + .05)], .035, c, 5)
                s += e
            x += b
def shack(x, z, W, D, yaw, seed, y0=-2., y1=2.6, rise=1.6, pal=TAR, metal=True, wins=((0, .5, .9, .9, 1.1),), tip=0., roll=0., down=0., pipe=True):
    """a house of boards. wins: (wall 0 front 1 back 2 left 3 right, how far along 0..1, height, wide, tall)"""
    r = rng('shack', seed); L = Loc((x, z), rot(yaw)); h = types.SimpleNamespace(W=W, D=D)
    with part((x, 0, z), tip, roll, 0, down):
        for i, (n, (F, w)) in enumerate(faces(h, L).items()):
            hol = []
            for k, a, y, ww, hh in wins:
                if k == i: window(F, w * a, Y0 + y, ww, hh, r, int(r.integers(0, 3))); hol.append(G.box(w * a - ww / 2, Y0 + y, w * a + ww / 2, Y0 + y + hh))
            boards(F, w, Y0 + y0, Y0 + y1, shapely.unary_union(hol) if hol else G.Polygon(), r, pal, rise if n in ('left', 'right') else 0.)
            for a in (.06, w - .06): bm(F.p(a, Y0 + y0, .03), F.p(a, Y0 + y1, .03), .18, .14, r, pal[0] * 1.25, up=F.N)
        (tin(L, W, D, Y0 + y1, rise, r) if metal else roof(L, W, D, Y0 + y1, rise, r, [C_[c] for c in ROOFS[seed % 3]], 1, .35))
        if pipe: p = L(W * .25, -D * .2, Y0 + y1 + rise * .55); tube('metal', [p, p + V3(0, 1.5, 0), p + V3(.05, 1.9, 0)], .13, C_['rust'], 9); lathe('metal', p + V3(.05, 2.0, 0), [(.26, 0), (.0, .16)], C_['iron'], None, 9)
    return L
def loft(mat, S, col, thick=0.):
    """a skin through rows of points (rows, columns, 3), seen from both sides"""
    S = np.asarray(S, float); a, b = S.shape[:2]; i, j = np.mgrid[:a - 1, :b - 1]; p = (i * b + j).ravel(); V = S.reshape(-1, 3); F = np.r_[np.c_[p, p + b, p + b + 1], np.c_[p, p + b + 1, p + 1]]; N = np.zeros_like(V); f = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); [np.add.at(N, F[:, k], f) for k in range(3)]; N /= np.linalg.norm(N, axis=1, keepdims=True).clip(1e-9)
    bag.add(mat, V + N * .012, N, col, F, False, True); bag.add(mat, V - N * .012, -N, np.asarray(col) * .8, F[:, ::-1], False, True)
def boat(x, z, yaw, seed, l=4.6, w=1.5, h=.62, y=-.18, roll=0., tip=0., oars=True, pal=None):
    """an open rowing boat, laid of lapped boards; its bow along +x before it is turned"""
    r = rng('boat', seed); pal = pal or [lin('4e4a42'), lin('5d5547'), lin('3e4644')]
    with part((0, 0, 0), tip, roll):
        t = np.linspace(-1, 1, 15); half = w / 2 * np.clip(1 - np.abs(t) ** 2.6 * np.where(t > 0, 1., .42), 0, 1); rim = h + .26 * np.clip(t, 0, 1) ** 2 + .08 * np.clip(-t, 0, 1) ** 2; keel = .32 * np.clip(t - .55, 0, 1) ** 1.5; n = 5; a = np.linspace(0, 1, n + 1)
        P = lambda u: np.stack([np.stack([t * l / 2, keel + (rim - keel) * u ** 1.5, sg * half * u ** .55], 1) for sg in (1,)], 0)[0]
        for sg in (-1, 1):
            for k in range(n):
                q0, q1 = P(a[k]), P(min(a[k + 1] + .02, 1)); out = V3(0, 0, sg * .014 * (k % 2 + 1)); s = V3(1, 1, sg); loft('wood', np.stack([q0 * s + out * 1.3, q1 * s + out]), shade(pal[r.integers(len(pal))], r, .10))
            top = P(1.) * V3(1, 1, sg); [bm(p, q, .09, .06, r, pal[0] * 1.3) for p, q in zip(top, top[1:])]
        q = P(1.); bm(V3(l / 2 - .05, keel[-1] - .05, 0), V3(l / 2 + .05, rim[-1] + .16, 0), .09, .12, r, pal[0]); cbox('wood', V3(-l / 2 + .02, h * .55, 0), (.03, h * .5, half[0] * .9), None, pal[1], .01)
        for u in (-.5, .02, .5): i = int((u + 1) * 7); cbox('wood', V3(t[i] * l / 2, h * .66, 0), (.13, .025, half[i] * .93), None, shade(pal[1], r) * 1.2, .01)
        cbox('wood', V3(-.1, .13, 0), (l * .36, .02, w * .28), None, pal[1] * .8, .01)
        if oars: [(bm(V3(-l * .3, h * .75, s_ * .2), V3(l * .2, h * .8, s_ * .32), .05, .05, r, C_['timber2']), cbox('wood', V3(l * .27, h * .81, s_ * .34), (.3, .015, .08), None, C_['timber2'], .01)) for s_ in (-1, 1)]
    k = bag.b; return None
def put(f, x, y, z, yaw=0., tip=0., roll=0.):
    """what f() makes round 0, set down at x y z"""
    old = bag.b; bag.b = {}; f(); new = bag.b; bag.b = old; R = axes(yaw, tip, roll)
    for (m, fi), (V, N, C, F, n) in new.items():
        for v, nn, c, ff, o in zip(V, N, C, F, np.cumsum([0] + [len(v) for v in V])): bag.add(m, v @ R.T + V3(x, y, z), nn @ R.T, c, ff - o, fi, True)
def write(path, rays=32, fine=1.0, far=7.):
    """like the hill's finish(), but one piece, not turned round"""
    t0 = time.time(); M = {}
    for (mat, f), b in bag.b.items():
        V, N, C, F = (np.concatenate(q) for q in b[:4]); V, N, C, F = split(V, N, C, F, fine) if f else (V, N, C, F); M.setdefault(mat, []).append((V, N, C, F))
    H = {m: [np.concatenate([q[k] for q in l]) for k in range(3)] + [np.concatenate([q[3] + o for q, o in zip(l, np.cumsum([0] + [len(q[0]) for q in l]))])] for m, l in M.items()}
    T = np.concatenate([g[0][g[3]] for m, g in H.items() if m != 'glow']); out = {}
    for mat, (V, N, C, F) in H.items():
        a = np.ones(len(V)) if mat == 'glow' else fin.shadow(V, N, T, rays, far, procs=2)
        e = np.max([np.linalg.norm(V[F[:, i]] - V[F[:, i - 1]], axis=1) for i in range(3)], axis=0); k = np.flatnonzero((e > 1.1) & (a[F].min(1) < .45))
        if len(k) and mat != 'glow': np.maximum.at(a, F[k].ravel(), np.repeat(fin.shadow1(V[F[k]].mean(1), N[F[k, 0]], T, 24) * .8, 3))
        out[mat] = (mat, V, N, np.c_[np.clip(C / 1.6, 0, 1), a], F)
    write_glb(path, out); print(path, len(T), 'triangles', round(os.path.getsize(path) / 1e6, 1), 'MB', round(time.time() - t0, 1), 's')

AIR = dict(fog_shape=(10, .015, 110, .95), mist_shape=(1.6, .35, 24, 0), fog_near_col='213f48', fog_far_col='7fa9a1', sky_top_col='24505a', mist_col='4f7f7d')
def scene(name, **k):
    """the set and how it is looked at: out/<name>.glb and .json, for tests/look/place.gd"""
    d = os.path.dirname(os.path.abspath(__file__)) + '/out/' + name; json.dump(dict(dict(sun=(-40, 200, 0), energy=2.3, colour='ffdcb0', haze=(.86, .72, .52, .4), air=AIR), **k), open(d + '.json', 'w'), default=float); write(d + '.glb', int(os.environ.get('RAYS', 20)), k.get('fine', 1.0))
from walls import noise, crag
def fold(x, y, seed, o=4): return 1 - np.abs(noise(x, y, seed, o)) / 1.4
def land(f, x0, x1, z0, z1, s, mat, col, jit=.0):
    """a piece of ground y = f(x, z); col(x, y, z, up) -> colours"""
    X, Z = np.meshgrid(np.arange(x0, x1 + s * .5, s), np.arange(z0, z1 + s * .5, s)); 
    if jit: q = np.random.default_rng(5); X = X + q.uniform(-jit, jit, X.shape) * s; Z = Z + q.uniform(-jit, jit, Z.shape) * s
    H = f(X, Z); e = s * .5; N = np.stack([-(f(X + e, Z) - f(X - e, Z)) / (2 * e), np.ones_like(X), -(f(X, Z + e) - f(X, Z - e)) / (2 * e)], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True); a, b = X.shape; i, j = np.mgrid[:a - 1, :b - 1]; p = (i * b + j).ravel()
    bag.add(mat, np.stack([X, H, Z], -1).reshape(-1, 3), N.reshape(-1, 3), col(X, H, Z, N[..., 1]).reshape(-1, 3), np.r_[np.c_[p, p + b, p + b + 1], np.c_[p, p + b + 1, p + 1]], False)
def mixc(a, b, t): return a + (b - a) * np.clip(t, 0, 1)[..., None]
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def person(x, y, z, yaw, col, r, h=1.75, hood=False, arms=.4, lean=0., pack=False, skin='6b5a4c'):
    """somebody, small in the picture: coat, legs, head. Looks along +x before he is turned"""
    k = h / 1.75; c = lin(col) if isinstance(col, str) else col
    def f():
        for s in (-1, 1): bm(V3(.05 * s, 0, .1 * s), V3(0, .8, .09 * s), .15, .16, r, lin('2b2826')); cbox('wood', V3(.05 * s + .05, .05, .1 * s), (.14, .05, .06), None, lin('221d1a'), .02)
        lathe('soft', V3(0, 0, 0), [(.30, .14 if hood else .55), (.25, .75), (.20, 1.05), (.25, 1.32), (.15, 1.48), (.07, 1.52)], c, axes(0, 0, 0) * [.85, 1, 1.15], 12)
        for s in (-1, 1): tube('soft', [V3(0, 1.38, .22 * s), V3(.08, 1.1, .30 * s), V3(arms, 1.0, .2 * s)], [.085, .075, .06], c * .92, 7); ball('soft', V3(arms + .04, 1.0, .19 * s), .055, lin(skin), 1, .02, (8, 5))
        ball('soft', V3(.03, 1.63, 0), 1, c * 1.05 if hood else lin(skin), 2, .02, (10, 7), (.12, .15, .115))
        if hood: ball('soft', V3(-.02, 1.62, 0), 1, c * 1.1, 3, .03, (10, 7), (.17, .19, .16)); ball('plain', V3(.1, 1.61, 0), 1, lin('b9b4a6'), 4, .0, (8, 6), (.075, .11, .085))
        else: ball('soft', V3(-.02, 1.67, 0), 1, lin('2a2421'), 5, .05, (9, 6), (.125, .13, .125))
        if pack: ball('soft', V3(-.26, 1.18, 0), 1, lin('5b4c3a'), 6, .06, (9, 6), (.16, .27, .2))
    old = bag.b; bag.b = {}; f(); new = bag.b; bag.b = old; R = axes(yaw, -lean)
    for (m, fi), (V, N, C, F, n) in new.items():
        for v, nn, cc, ff, o in zip(V, N, C, F, np.cumsum([0] + [len(v) for v in V])): bag.add(m, (v * k) @ R.T + V3(x, y, z), nn @ R.T, cc, ff - o, fi, True)
def wheel(rad, r, col=None):
    c = C_['timber2'] if col is None else col; tube('wood', [V3(np.cos(a) * rad, np.sin(a) * rad, 0) for a in np.linspace(0, 2 * np.pi, 19)[:-1]], .045, c, 6, True, (0, 0, 1)); [bm(V3(0, 0, 0), V3(np.cos(a) * rad, np.sin(a) * rad, 0), .05, .05, r, c) for a in np.arange(8) * np.pi / 4]; tube('wood', [V3(0, 0, -.1), V3(0, 0, .1)], .1, c, 9)
def bags(a, b, n, r, high=2, col='7a6f58'):
    """sandbags in a row from a to b, laid like bricks"""
    a, b = np.asarray(a, float), np.asarray(b, float); d = (b - a) / n; w = np.linalg.norm(d); R = frame(d)
    for k in range(high):
        for i in range(n - k % 2): ball('soft', a + d * (i + .5 + .5 * (k % 2)) + V3(0, .13 + .23 * k, 0) + r.normal(0, .02, 3), 1, shade(lin(col), r, .14), r.integers(99), .06, (10, 6), (w * .54, .145, .22), False, R)
def heap(x, y, z, rad, n, r, size=.4, pal=('stone', 'stone2', 'dark'), up=.6, mat='stone'):
    for _ in range(n): q, a = rad * np.sqrt(r.random()), r.uniform(0, 6.28); s = size * r.uniform(.4, 1.2); cbox(mat, V3(x + np.cos(a) * q, y + up * (1 - q / rad) * r.random() + s * .3, z + np.sin(a) * q), (s, s * r.uniform(.35, .7), s * r.uniform(.5, .85)), axes(r.uniform(0, 360), r.normal() * 16, r.normal() * 16), shade(C_[pal[r.integers(len(pal))]], r), min(.07, s * .16), s * .24, .25 * r.random(), r)
def hut(W, D, h, r, door_at=0., door=(.95, 1.75), wins=(), pal=None, thick=.3, flat=None, bare=()):
    """a stone room at 0, its floor at y 0, its door in the front (+z)"""
    pal = pal or SP; L = Loc((0, 0), rot(180))
    for i, (n, (F, w)) in enumerate(faces(types.SimpleNamespace(W=W, D=D), L).items()):
        if n in bare: continue
        hol = []; 
        if n == 'front' and door: x = w / 2 - door_at; o = low_arch(door[0], door[1], .18, x, Y0); hol.append(o); globals()['door_'](F, x, Y0, door[0], door[1], .18, r, int(r.integers(0, 3)))
        for k, a, y, ww, hh in wins:
            if k == i: window(F, w * a, Y0 + y, ww, hh, r, int(r.choice([0, 0, 1, 2]))); hol.append(G.box(w * a - ww / 2, Y0 + y, w * a + ww / 2, Y0 + y + hh))
        ho = shapely.unary_union(hol) if hol else G.Polygon(); F.panel('stone', G.box(0, Y0, w, Y0 + h).difference(ho), C_['seam'], 0, thick); stones(F, 0, w, Y0, Y0 + h, ho.buffer(.02) if hol else None, r, pal, .36, (.4, .9))
    if flat is not None: cbox('wood', V3(0, h + .06, 0), (W / 2 + .15, .08, D / 2 + .15), None, C_['timber3'], .02); cbox('soft', V3(0, h + .17, 0), (W / 2 + .1, .06, D / 2 + .1), None, C_[flat], .03)
    return L
door_ = houses.door
def ladder(a, b, r, w=.42):
    a, b = np.asarray(a, float), np.asarray(b, float); s = unit(np.cross(b - a, V3(0, 1, 0)) if abs(unit(b - a)[1]) < .97 else V3(1, 0, 0)) * w / 2; [bm(a + s * q, b + s * q, .06, .07, r) for q in (-1, 1)]; n = int(np.linalg.norm(b - a) / .33); [bm(a + (b - a) * k / n - s * 1.1, a + (b - a) * k / n + s * 1.1, .045, .045, r) for k in range(1, n)]
_land = land
def land(f, x0, x1, z0, z1, s, mat, col, jit=.0, flat=False):
    """flat: every triangle has its own face, as cut rock has"""
    if not flat: return _land(f, x0, x1, z0, z1, s, mat, col, jit)
    X, Z = np.meshgrid(np.arange(x0, x1 + s * .5, s), np.arange(z0, z1 + s * .5, s)); q = np.random.default_rng(5); X = X + q.uniform(-jit, jit, X.shape) * s; Z = Z + q.uniform(-jit, jit, Z.shape) * s; P = np.stack([X, f(X, Z), Z], -1); a, b = X.shape; i, j = np.mgrid[:a - 1, :b - 1]; p = (i * b + j).ravel(); F = np.r_[np.c_[p, p + b, p + b + 1], np.c_[p, p + b + 1, p + 1]]; V = P.reshape(-1, 3)[F]; n = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True).clip(1e-9); n *= np.where(n[:, 1:2] < 0, -1, 1); m = V.mean(1); c = col(m[:, 0], m[:, 1], m[:, 2], n[:, 1])
    bag.add(mat, V.reshape(-1, 3), np.repeat(n, 3, 0), np.repeat(c, 3, 0), np.arange(len(V) * 3).reshape(-1, 3), False)
def tuft(x, y, z, s, r, n=7, col='moss2'):
    for _ in range(n):
        a = r.uniform(0, 6.28); d = V3(np.cos(a), 0, np.sin(a)); w = V3(-d[2], 0, d[0]) * .035 * s ** .5; b = V3(x, y, z) + d * r.uniform(0, .12) * s; h = s * r.uniform(.5, 1.1); c = shade(C_[col], r, .2); L_ = [b, b + d * h * .22 + V3(0, h * .6, 0), b + d * h * r.uniform(.4, .8) + V3(0, h * .9, 0)]; loft('leaf', [[q - w * k, q + w * k] for q, k in zip(L_, (1, .8, .1))], c)
def slabs(P0, x, z, w, l, y, tilt, r, pal, rough=.05, th=.17):
    """a road slab gone to pieces: x across, z along, in its own frame P0(u, v) -> world, B axes"""
    n = int(r.choice([1, 2, 2, 3])); cuts = np.sort(np.r_[0, r.uniform(.25, .75, n - 1), 1]) * l
    for a, b in zip(cuts, cuts[1:]):
        if b - a > .2: p, B = P0(x, z + (a + b) / 2 - l / 2); cbox('stone', p + V3(0, y + r.normal() * .035, 0), ((b - a) / 2 - .02, th, w / 2 - .02), B @ axes(r.normal() * 1.2, r.normal() * tilt, r.normal() * tilt), shade(pal[r.integers(len(pal))], r, .08), .05, rough, 0, r)
def bluff(g, u0, u1, y0, y1, su, sy, at, col, mat='rock', jit=.3, seed=5):
    """a steep rock wall in cut faces. at(u) -> foot (x, z) and the way in (dx, dz); g(u, y): how far in the wall stands at that height"""
    U, Y = np.meshgrid(np.arange(u0, u1 + su * .5, su), np.arange(y0, y1 + sy * .5, sy)); q = np.random.default_rng(seed); U = U + q.uniform(-jit, jit, U.shape) * su; Y = Y + q.uniform(-jit, jit, Y.shape) * sy; fx, fz, dx, dz = at(U); D = g(U, Y); P = np.stack([fx + dx * D, Y, fz + dz * D], -1); a, b = U.shape; i, j = np.mgrid[:a - 1, :b - 1]; p = (i * b + j).ravel(); F = np.r_[np.c_[p, p + b, p + b + 1], np.c_[p, p + b + 1, p + 1]]; V = P.reshape(-1, 3)[F]; out = np.stack([-dx, 0 * dx, -dz], -1).reshape(-1, 3)[F].mean(1) + V3(0, .4, 0); n = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True).clip(1e-9); n *= np.where((n * out).sum(1, keepdims=True) < 0, -1, 1); m = V.mean(1); bag.add(mat, V.reshape(-1, 3), np.repeat(n, 3, 0), np.repeat(col(m[:, 0], m[:, 1], m[:, 2], n[:, 1]), 3, 0), np.arange(len(V) * 3).reshape(-1, 3), False)
def bags(a, b, n, r, high=2, col='7a6f58'):
    """sandbags in a row from a to b, laid like bricks"""
    a, b = np.asarray(a, float), np.asarray(b, float); d = (b - a) / n; w = np.linalg.norm(d); R = frame(d)
    for k in range(high):
        for i in range(n - k % 2): cbox('soft', a + d * (i + .5 + .5 * (k % 2)) + V3(0, .10 + .175 * k, 0) + r.normal(0, .015, 3), (w * .53, .115, .2), R @ axes(r.normal() * 5, r.normal() * 4, r.normal() * 4), shade(lin(col), r, .13), .085, .02, 0, r, soft=.35)
def shard(c, w, h, t, B, r, col, mat='stone', jag=.22):
    """a piece of broken slab standing on its edge, its rim as it broke"""
    n = 5; top = [(x * w / 2, h * (1 - jag * r.random() * (1 if abs(x) < .9 else 1.6))) for x in np.linspace(1, -1, n)]; e = w * .5; p = G.Polygon([(-e * r.uniform(.9, 1.05), 0), (e * r.uniform(.9, 1.05), 0), (e * r.uniform(.94, 1.06), h * .45), *top, (-e * r.uniform(.94, 1.06), h * .5)]); sheet_ = B @ V3(0, 0, 1); slab(mat, p, np.asarray(c, float) + sheet_ * t / 2, B @ V3(1, 0, 0), B @ V3(0, 1, 0), sheet_, t, col, side=np.asarray(col) * 1.25, back=True)
    for _ in range(3): q = B @ V3(r.uniform(-.4, .4) * w, h * r.uniform(.8, .95), 0) + c; tube('metal', [q, q + B @ V3(r.normal() * .06, .18, .02), q + B @ V3(r.normal() * .2, .32, r.normal() * .12)], .013, C_['rust'], 4)
def tunnel(mid, rad, z0, z1, sz, na, col, floor=None, mat='rock', jit=.3, seed=3):
    """a cave seen from inside, in cut faces. mid(z) -> x, y; rad(a, z); floor(x, z): nothing lies lower"""
    zs = np.arange(z0, z1, -sz); Z, A_ = np.meshgrid(zs, np.linspace(0, 2 * np.pi, na + 1), indexing='ij'); q = np.random.default_rng(seed); J = q.uniform(-jit, jit, A_.shape) * 2 * np.pi / na; J[:, -1] = J[:, 0]; Z = Z + 0; dz = q.uniform(-jit, jit, A_.shape) * sz; dz[:, -1] = dz[:, 0]; dz[[0, -1]] = 0; A2 = A_ + J; R_ = rad(np.mod(A2, 2 * np.pi), Z); R_[:, -1] = R_[:, 0]; mx, my = mid(Z); X, Y = mx + np.cos(A2) * R_, my + np.sin(A2) * R_
    if floor is not None: Y = np.maximum(Y, floor(X, Z + dz))
    P = np.stack([X, Y, Z + dz], -1); a, b = Z.shape; i, j = np.mgrid[:a - 1, :b - 1]; p = (i * b + j).ravel(); F = np.r_[np.c_[p, p + b, p + b + 1], np.c_[p, p + b + 1, p + 1]]; V = P.reshape(-1, 3)[F]; m = V.mean(1); c = np.stack([*mid(m[:, 2]), m[:, 2]], 1); c[:, 1] += 1.; n = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); l = np.linalg.norm(n, axis=1, keepdims=True); k = l[:, 0] > 1e-6; V, m, c, n = V[k], m[k], c[k], n[k] / l[k]; n *= np.where((n * (c - m)).sum(1, keepdims=True) < 0, -1, 1); bag.add(mat, V.reshape(-1, 3), np.repeat(n, 3, 0), np.repeat(col(m[:, 0], m[:, 1], m[:, 2], n[:, 1]), 3, 0), np.arange(len(V) * 3).reshape(-1, 3), False)
def mush(x, y, z, h, w, r, lean=.12, col='c9c2b4', yaw=None):
    """one of the bone-white ones: h high, its cap w across, pink and faintly lit underneath"""
    a = r.uniform(0, 6.28) if yaw is None else yaw; d = V3(np.cos(a), 0, np.sin(a)) * lean * h; b = V3(x, y, z); t = b + d + V3(0, h, 0); s = w * r.uniform(.10, .14); tube('soft', [b - V3(0, .05, 0), b + d * .15 + V3(0, h * .4, 0), t - V3(0, .02, 0)], [s * 1.5, s, s * 1.1], shade(lin(col), r, .06) * .85, 9)
    R = axes(np.degrees(a), r.normal() * 7 - 60 * lean, r.normal() * 7); k = r.uniform(.8, 1.3); lathe('soft', t, [(q * w / 2, e * w * .3 * k) for q, e in ((0, 1), (.35, .93), (.66, .68), (.88, .32), (1, 0), (.97, -.12))], shade(lin(col), r, .06), R, 16); lathe('glowpink', t, [(.97 * w / 2, -.12 * w * .3 * k), (.12 * w, -.02 * w)], V3(1, 1, 1), R, 16)
def cluster(x, y, z, n, size, r, spread=.5, **k):
    for i in range(n): a, q = r.uniform(0, 6.28), spread * np.sqrt(r.random()); s = size * r.uniform(.35, 1.) * (1.25 - .7 * q / spread); mush(x + np.cos(a) * q, y(x + np.cos(a) * q, z + np.sin(a) * q) if callable(y) else y, z + np.sin(a) * q, s, s * r.uniform(.5, .85), r, r.uniform(.05, .3), yaw=a, **k)
def pipe(P, rad, r, col=None, n=12, joints=3.):
    P = np.asarray(P, float); c = C_['rust'] if col is None else col; tube('metal', P, rad, c, n)
    for a, b in zip(P, P[1:]):
        l = np.linalg.norm(b - a); m = int(l / joints)
        for i in range(m): p = a + (b - a) * (i + .5) / m; d = unit(b - a) * .07; tube('metal', [p - d, p + d], rad * 1.18, c * .8, n)
def line(P, y=0.): return np.array([[*p, y] if len(p) == 2 else p for p in P], float)
def washing(a, b, r, n=6, sag=.35):
    a, b = np.asarray(a, float), np.asarray(b, float); rope(a, b, sag, .014); d = unit((b - a) * [1, 0, 1]); L_ = np.linalg.norm(b - a); cs = [lin(q) for q in ('8b8474', '6f5a50', '5d6a6b', '9a9382', '6b6a52', '5f4a4c')]
    for i in range(n): u = (i + .6) / (n + .3); p = a + (b - a) * u - V3(0, 4 * sag * u * (1 - u), 0); w, h = min(r.uniform(.35, .8), L_ / n * .85), r.uniform(.45, 1.0); loft('cloth', [[p + d * (k - 1.5) / 3 * w - V3(0, h * j / 3, 0) + V3(d[2], 0, -d[0]) * (.05 * np.sin(k * 1.7 + j) * j / 2) for k in range(4)] for j in range(4)], shade(cs[r.integers(6)], r, .1))
def barrel(x, y, z, r, s=1., col=None): lathe('wood', V3(x, y, z), [(0, 0), (.26 * s, 0), (.33 * s, .42 * s), (.27 * s, .85 * s), (.24 * s, .85 * s), (.24 * s, .78 * s), (0, .78 * s)], shade(C_['timber2'] if col is None else col, r), None, 12); [lathe('metal', V3(x, y + k * s, z), [(.30 * s, 0), (.318 * s, .03), (.318 * s, .07), (.30 * s, .1)], C_['iron'], None, 12) for k in (.12, .6)]
def jar(x, y, z, r, s=1., col='7a5340'): lathe('soft', V3(x, y, z), [(0, 0), (.12 * s, 0), (.24 * s, .25 * s), (.25 * s, .42 * s), (.13 * s, .62 * s), (.10 * s, .70 * s), (.14 * s, .76 * s), (.10 * s, .76 * s), (.08 * s, .66 * s)], shade(lin(col), r, .14), None, 13)
def curtain(a, b, h, r, col, fold=7, part_=0.):
    """hangs from the line a-b"""
    a, b = np.asarray(a, float), np.asarray(b, float); d = unit(b - a); n = V3(d[2], 0, -d[0]); w = np.linalg.norm(b - a) * (1 - part_); loft('cloth', [[a + d * w * u + n * .06 * np.sin(u * fold * 6.28) - V3(0, h * v, 0) for u in np.linspace(0, 1, fold * 4)] for v in np.linspace(0, 1, 4)], col)
def along(d):
    X = unit(np.asarray(d, float)); Z = unit(np.cross(X, V3(0, 1, 0))); return np.stack([X, np.cross(Z, X), Z], 1)
def hang(a, b, sag, r, w=.55):
    """a hanging walkway of planks and rope"""
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, 22)[:, None]; P = a + (b - a) * t - V3(0, 4 * sag, 0) * t * (1 - t); s = unit(np.cross(b - a, V3(0, 1, 0))) * w
    for q in (-1, 1): tube('wood', P + s * q, .035, C_['rope'], 5); tube('wood', P + s * q * 1.15 + V3(0, 1, 0), .03, C_['rope'], 5); [tube('cloth', [P[i] + s * q, P[min(i + 1, 21)] + s * q * 1.15 + V3(0, 1, 0)], .012, C_['rope'], 4) for i in range(22)]
    for u in np.arange(.01, 1, .32 / np.linalg.norm(b - a)): r.random() > .05 and cbox('wood', a + (b - a) * u - V3(0, 4 * sag * u * (1 - u) - .04, 0), (.14, .03, w + .06), along((b - a) * [1, 0, 1]), wood(r) * .9, .01, .003, 0, r)
    return lambda u: a + (b - a) * u - V3(0, 4 * sag * u * (1 - u) - .06, 0)
def pine(x, y, z, h, r, col='2f4238'):
    tube('wood', [V3(x, y - .5, z), V3(x + r.normal() * .1, y + h, z + r.normal() * .1)], [h * .022, h * .004], C_['timber3'] * .8, 7); n = int(5 + h / 3)
    for i in range(n): u = i / n; R_ = h * .2 * (1 - u) ** .8 + .15; lathe('leaf', V3(x + r.normal() * .08, y + h * (.2 + .78 * u), z + r.normal() * .08), [(R_, -h * .05), (R_ * .62, h * .03), (0, h * .13)], shade(lin(col), r, .16), axes(r.uniform(0, 360), r.normal() * 5, r.normal() * 5), 9)
def barebox(W, D, L): return faces(types.SimpleNamespace(W=W, D=D), L)
