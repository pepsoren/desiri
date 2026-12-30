"""Soft simple shapes into buckets of triangles. Game axes: x along the map, y up, z across (= the plan's y). Colours are linear."""
import sys, os, numpy as np, json, struct, shapely, shapely.geometry as G, shapely.affinity as A
from shapely import constrained_delaunay_triangles as cdt
V3 = lambda *a: np.array(a, float)
OFF = 0.                                                      # plan height = game height here
unit = lambda a: a / max(np.linalg.norm(a), 1e-9)
def lin(h):
    c = np.array([int(h[i:i+2], 16) for i in (0, 2, 4)]) / 255; return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def rng(*k): return np.random.default_rng([abs(int(round(float(v) * 100))) if not isinstance(v, str) else sum(map(ord, v)) for v in k])
def _who():
    """the script line outside this file that asked for a shape: for looking up who made a bad face (SRC=1)"""
    f = sys._getframe(2)
    while f.f_back and f.f_code.co_filename == __file__: f = f.f_back
    g = f
    while g.f_back and g.f_code.co_name in ('bm', 'post', 'box_body', 'round_body', 'stone', 'back', 'base_floor', '<listcomp>', '<lambda>', 'panel', 'rope', 'sheet'): g = g.f_back
    return f'{g.f_code.co_name}:{g.f_lineno}' + ('' if g is f else '/' + f.f_code.co_name)
SRC = bool(os.environ.get('SRC'))
class Bag:
    """Triangles by material; `solid` is what you can touch."""
    def __init__(s): s.b = {}; s.solid = []; s.lamps = []; s.once = []; s.lamps_once = []; s.shade = []; s.on = False; s.src = [[], [], [], []]
    def add(s, mat, V, N, C, F, fine=True, sure=False):
        kind = mat
        if mat in DYED: to, base = DYED[mat]; g = np.broadcast_to(C, np.shape(V)) @ LUM; C = (.5 * g / (BASE_[base] @ LUM))[:, None] * np.ones(3); mat = to
        mat = SIDE.get(mat, mat)
        if not sure and kind not in ('leaf', 'cloth') and len(F):           # no face inside out, whatever made it
            V, N, F = np.asarray(V, float), np.asarray(N, float), np.array(F); w = (np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]) * N[F].sum(1)).sum(1) < 0; F[w] = F[w][:, ::-1]
        C = np.broadcast_to(C, V.shape); b = s.b.setdefault((mat, fine), [[], [], [], [], 0]); b[0].append(np.asarray(V, float)); b[1].append(np.asarray(N, float)); b[2].append(C); b[3].append(np.asarray(F) + b[4]); b[4] += len(V)
        if SRC and len(F): s.src[0].append(np.asarray(V, np.float32)[np.asarray(F)]); s.src[1].append((_who() + ' ' + mat, len(F)))
        if s.on and mat != 'plain': s.shade.append(np.asarray(V, float)[np.asarray(F)].reshape(-1, 3))      # throws a shadow though nobody can touch it
    def hull(s, P):
        from scipy.spatial import ConvexHull
        P = np.asarray(P, float); h = ConvexHull(P, qhull_options='QJ'); T = P[h.simplices]; n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); f = (n * h.equations[:, :3]).sum(1) < 0; T[f] = T[f][:, ::-1]; s.solid.append(T.reshape(-1, 3))
        if SRC: s.src[2].append(np.float32(T)); s.src[3].append((_who(), len(T)))
bag = Bag()
# ---- what is painted another colour on each half of the map: grey here, map/hill/look.gd (HALVES) dyes it. A name with @w or @e at its end is there in the west or the east only
SIDE, DYED = {}, {}
class dyed:
    """with dyed('leaf', 'crewleaf', 'red'): what is added as leaf goes out as crewleaf, its colour turned to grey, red being 0.5"""
    def __init__(s, mat, to, base): s.k, s.v = mat, (to, base)
    def __enter__(s): s.old = DYED.get(s.k); DYED[s.k] = s.v
    def __exit__(s, *_): DYED.pop(s.k) if s.old is None else DYED.__setitem__(s.k, s.old)
LUM = np.array([.30, .59, .11]); BASE_ = {}      # filled by walls.py: its colours
# ---- a box with soft edges: 24 points, face normals, so the edges shade round
_c = np.array([(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)
def _box():
    ix = lambda c, a: int(c * 3 + a); F = []; cid = {tuple(c): i for i, c in enumerate(_c)}
    def quad(q, n):
        p = [(_c[i // 3] * (1 + .0) - .1 * _c[i // 3] * (np.arange(3) != i % 3)) for i in q]; m = np.cross(p[1] - p[0], p[2] - p[0]); q = q if m @ n > 0 else q[::-1]; F.extend([(q[0], q[1], q[2]), (q[0], q[2], q[3])] if len(q) == 4 else [tuple(q)])
    for a in range(3):
        o = [b for b in range(3) if b != a]
        for sg in (-1, 1):
            q = []
            for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)): c = [0, 0, 0]; c[a] = sg; c[o[0]] = u; c[o[1]] = v; q.append(ix(cid[tuple(c)], a))
            n = np.zeros(3); n[a] = sg; quad(q, n)
        for u in (-1, 1):                                     # the edge along axis a
            for v in (-1, 1):
                q = []
                for w, ax in ((-1, o[0]), (-1, o[1]), (1, o[1]), (1, o[0])): c = [0, 0, 0]; c[a] = w; c[o[0]] = u; c[o[1]] = v; q.append(ix(cid[tuple(c)], ax))
                n = np.zeros(3); n[o[0]] = u; n[o[1]] = v; quad(q, n)
    for i, c in enumerate(_c): quad([ix(i, 0), ix(i, 1), ix(i, 2)], c)
    return np.array(F)
BF = _box(); BA = np.tile(np.eye(3), (8, 1)); BC = np.repeat(_c, 3, 0)
def cbox(mat, c, h, R=None, col=(.2, .2, .2), bevel=.05, rough=0., taper=0., r=None, solid=False, soft=.0):
    """c centre, h half sizes, R columns = its axes. rough: corners wander this far. taper: top smaller."""
    h = np.maximum(np.asarray(h, float), .004); R = np.eye(3) if R is None else R; b = min(bevel, h.min() * .75); C = _c * h
    if taper: C[:, [0, 2]] *= (1 - taper * (C[:, 1:2] / h[1] + 1) / 2)
    if rough: r = r or rng(*c); C = C + r.uniform(-rough, rough, C.shape)
    P = np.repeat(C, 3, 0) - BC * b * (1 - BA); N = BC * BA; T = P[BF]; 
    if rough or taper:                                        # normals of the bent faces
        N = np.zeros_like(P); 
        for f in range(0, 0): pass
        N = _facen(P)
    if soft: N = N * (1 - soft) + soft * P / np.linalg.norm(P / h, axis=1, keepdims=True).clip(1e-6) / h
    N /= np.linalg.norm(N, axis=1, keepdims=True); W = P @ R.T + c; bag.add(mat, W, N @ R.T, col, BF if np.linalg.det(R) > 0 else BF[:, ::-1], False, True)
    if solid: bag.hull(W if b >= .05 else C @ R.T + c)      # a well rounded one is touched as it is drawn
_FQ = [[i for i in range(24) if i % 3 == a and BC[i][a] == sg] for a in range(3) for sg in (-1, 1)]
def _facen(P):
    N = np.zeros_like(P)
    for k, q in enumerate(_FQ):
        a, b, c, d = P[q]; n = np.cross(d - a, c - b); a_ = k // 3 if False else k // 2; n *= np.sign(n[a_]) * (1 if k % 2 else -1) or 1; N[q] = n / max(np.linalg.norm(n), 1e-9)
    return N
def axes(yaw=0., pitch=0., roll=0.):
    """x axis turned by yaw degrees in the plan (x to z), then tipped"""
    y, p, q = np.radians([yaw, pitch, roll]); Y = np.array([[np.cos(y), 0, -np.sin(y)], [0, 1, 0], [np.sin(y), 0, np.cos(y)]]); P = np.array([[np.cos(p), -np.sin(p), 0], [np.sin(p), np.cos(p), 0], [0, 0, 1]]); Q = np.array([[1, 0, 0], [0, np.cos(q), -np.sin(q)], [0, np.sin(q), np.cos(q)]]); return Y @ P @ Q
def frame(x, up=(0, 1, 0)):
    """axes with x along the given line and y as near up as can be"""
    x = unit(np.asarray(x, float)); up = np.asarray(up, float); up = (1., 0, 0) if abs(x @ up) > .995 else up; z = unit(np.cross(x, up)); return np.stack([x, np.cross(z, x), z], 1)
def beam(mat, a, b, w, d, col, bevel=.04, rough=0., up=(0, 1, 0), solid=False, r=None):
    """a squared timber from a to b: w wide, d deep"""
    a, b = np.asarray(a, float), np.asarray(b, float); cbox(mat, (a + b) / 2, (np.linalg.norm(b - a) / 2, d / 2, w / 2), frame(b - a, up), col, bevel, rough, 0, r, solid)
def lathe(mat, c, prof, col, R=None, n=14, a0=0., a1=360., solid=False):
    """prof [(radius, height)...] turned round the y axis at c; sharp where the profile turns hard"""
    R = np.eye(3) if R is None else R; pr = np.array(prof, float); full = a1 - a0 >= 360; a = np.radians(np.linspace(a0, a1, n + 1)); 
    for (r0, h0), (r1, h1) in zip(pr[:-1], pr[1:]):
        if abs(r0 - r1) + abs(h0 - h1) < 1e-6: continue
        nr, nh = h1 - h0, r0 - r1; l = np.hypot(nr, nh); nr /= l; nh /= l; s, k = np.cos(a), np.sin(a)
        V = np.r_[np.c_[r0 * s, np.full(n + 1, h0), r0 * k], np.c_[r1 * s, np.full(n + 1, h1), r1 * k]]; N = np.tile(np.c_[nr * s, np.full(n + 1, nh), nr * k], (2, 1)); i = np.arange(n); F = np.r_[np.c_[i, i + n + 1, i + n + 2], np.c_[i, i + n + 2, i + 1]]
        bag.add(mat, V @ R.T + c, N @ R.T, col, F, False)
    if solid: a = a[:-1:max(1, n // 8)]; bag.hull(np.concatenate([np.c_[r_ * np.cos(a), np.full(len(a), h_), r_ * np.sin(a)] for r_, h_ in (pr[pr[:, 1].argmin()] * [1, 1], pr[pr[:, 0].argmax()], pr[pr[:, 1].argmax()])]) @ R.T + c + np.random.default_rng(1).normal(0, 1e-4, (3 * len(a), 3)))
def tube(mat, pts, rad, col, n=8, closed=False, up=(0, 1, 0), flat=1., caps=True):
    P = np.asarray(pts, float); m = len(P); rad = np.broadcast_to(rad, m); T = np.roll(P, -1, 0) - np.roll(P, 1, 0) if closed else np.gradient(P, axis=0); a = np.arange(n + 1) * 2 * np.pi / n; V, N = [], []; z = None
    for i in range(m):
        t = unit(T[i]); z = unit(np.cross(t, up) if z is None and abs(t @ np.asarray(up, float)) < .98 else (np.cross(t, (1, 0, .2)) if z is None else z - t * (z @ t))); y = np.cross(z, t); q = np.outer(np.cos(a), z) + np.outer(np.sin(a), y) * flat; V.append(P[i] + q * rad[i]); N.append(q)
    V, N = np.concatenate(V), np.concatenate(N); N /= np.linalg.norm(N, axis=1, keepdims=True); F = []
    for i in range(m if closed else m - 1):
        k = (i + 1) % m; j = np.arange(n); a_, b_ = i * (n + 1) + j, k * (n + 1) + j; F += [np.c_[a_, a_ + 1, b_ + 1], np.c_[a_, b_ + 1, b_]]
    F = np.concatenate(F); t = V[F[0]]; F = F if np.cross(t[1] - t[0], t[2] - t[0]) @ N[F[0][0]] > 0 else F[:, ::-1]; bag.add(mat, V, N, col, F, False)
    if caps and not closed:
        for i, sg in ((0, -1), (m - 1, 1)):
            q = V[i * (n + 1):i * (n + 1) + n]; t = unit(T[i]) * sg; F = np.array([(0, j, j + 1) for j in range(1, n - 1)]); F = F if np.cross(q[1] - q[0], q[2] - q[0]) @ t > 0 else F[:, ::-1]; bag.add(mat, q, np.tile(t, (n, 1)), col, F, False)
def ball(mat, c, rad, col, seed=0, bump=.10, n=(14, 8), squash=(1, 1, 1), solid=False, R=None):
    """a big soft lump"""
    r = np.random.default_rng(seed); k = r.normal(0, 1, (5, 3)) * 1.7; ph = r.uniform(0, 6.3, 5); a = np.linspace(0, 2 * np.pi, n[0] + 1); e = np.linspace(-np.pi / 2, np.pi / 2, n[1] + 1); D = np.stack([np.outer(np.cos(e), np.cos(a)), np.outer(np.sin(e), np.ones_like(a)), np.outer(np.cos(e), np.sin(a))], -1)
    q = 1 + bump * np.sin(D @ k.T + ph).sum(-1) / 2; S = D * q[..., None] * np.asarray(squash) * rad; dU = np.gradient(S, axis=1); dU[:, 0] = dU[:, -1] = S[:, 1] - S[:, -2]; dV = np.gradient(S, axis=0); N = np.cross(dV, dU); bad = np.linalg.norm(N, axis=-1) < 1e-9; N[bad] = D[bad]; N /= np.linalg.norm(N, axis=-1, keepdims=True); N *= np.sign((N * D).sum(-1, keepdims=True))
    if R is not None: S = S @ R.T; N = N @ R.T
    w = n[0] + 1; i, j = np.mgrid[:n[1], :n[0]]; p = (i * w + j).ravel(); F = np.r_[np.c_[p, p + w, p + w + 1], np.c_[p, p + w + 1, p + 1]]; bag.add(mat, S.reshape(-1, 3) + c, N.reshape(-1, 3), col, F, False)
    if solid: bag.hull(S[::2, ::2].reshape(-1, 3) + c)
def tri2(poly):
    out = []
    for g in getattr(poly, 'geoms', [poly]):
        if g.geom_type != 'Polygon' or g.area < 1e-5: continue
        out += [np.array(t.exterior.coords)[:3] for t in cdt(g).geoms]
    return np.array(out).reshape(-1, 3, 2) if out else np.zeros((0, 3, 2))
def grid(poly, s):
    """the same cut along the lines of an even grid"""
    if poly.is_empty: return poly
    a, b, c, d = poly.bounds; x, y = np.arange(np.floor(a / s), np.ceil(c / s)) * s, np.arange(np.floor(b / s), np.ceil(d / s)) * s; X, Y = (q.ravel() for q in np.meshgrid(x, y)); q = shapely.get_parts(shapely.intersection(shapely.box(X, Y, X + s, Y + s), poly)); return G.MultiPolygon([k for k in q if k.geom_type == 'Polygon' and k.area > 1e-7])
def sheet(mat, poly, f, n, col, solid=False):
    """a flat cut-out: f maps (k,2) to (k,3), n its normal"""
    T = tri2(grid(poly, .6) if mat.startswith('plaster') else poly)
    if not len(T): return
    V = f(T.reshape(-1, 2)); t = V[:3]; F = np.arange(len(V)).reshape(-1, 3); c = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]) @ n < 0; F[c] = F[c][:, ::-1]; bag.add(mat, V, np.tile(n, (len(V), 1)), col, F)
    if solid: bag.solid.append(V[F].reshape(-1, 3))
def slab(mat, poly, O, U, W, N, t, col, side=None, back=False, solid=False, edge=.0):
    """a cut-out with thickness t, its face at O looking along N, the thickness behind it"""
    O, U, W, N = (np.asarray(q, float) for q in (O, U, W, N)); sheet(mat, poly, lambda p: O + p[:, :1] * U + p[:, 1:] * W, N, col, solid)
    if back: sheet(mat, poly, lambda p: O - N * t + p[:, :1] * U + p[:, 1:] * W, -N, col, solid)
    for g in getattr(poly, 'geoms', [poly]):
        g = G.polygon.orient(g)
        for ring in (g.exterior, *g.interiors):
            p = np.array(ring.coords); a, b = p[:-1], p[1:]; d = b - a; l = np.hypot(*d.T); k = l > 1e-5; a, b, d = a[k], b[k], d[k] / l[k][:, None]; n = d[:, 1:] * U - d[:, :1] * W
            q = lambda z, s: O + z[:, :1] * U + z[:, 1:] * W - N * s; V = np.stack([q(a, 0), q(b, 0), q(b, t), q(a, t)], 1).reshape(-1, 3); i = np.arange(len(a)) * 4; F = np.r_[np.c_[i, i + 1, i + 2], np.c_[i, i + 2, i + 3]]; nn = np.repeat(n, 4, 0)
            c = (np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]) * nn[F[:, 0]]).sum(1) < 0; F[c] = F[c][:, ::-1]; bag.add(mat, V, nn, col if side is None else side, F)
            if solid: bag.solid.append(V[F].reshape(-1, 3))
def arch2(w, h, n=10, x=0., y=0.):
    """an opening with a round head: w wide, h to the crown"""
    r = w / 2; a = np.linspace(0, np.pi, n + 1); return G.Polygon([(x + r, y), *zip(x + r * np.cos(a), y + max(h - r, 0) + r * np.sin(a)), (x - r, y)])
def split(V, N, C, F, most):
    """cut long edges in half until none is longer than `most`; neighbours agree, so nothing opens"""
    for _ in range(9):
        E = np.sort(np.stack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]], 1).reshape(-1, 2), 1); L = np.linalg.norm(V[E[:, 0]] - V[E[:, 1]], axis=1).round(5); cut = (L > most)
        if not cut.any(): break
        key, inv = np.unique(E[cut], axis=0, return_inverse=True); inv = inv.ravel(); mid = np.full(len(E), -1); mid[cut] = inv + len(V); V = np.r_[V, V[key].mean(1)]; n = N[key].sum(1); N = np.r_[N, n / np.linalg.norm(n, axis=1, keepdims=True).clip(1e-9)]; C = np.r_[C, C[key].mean(1)]; m = mid.reshape(-1, 3); k = (m >= 0).sum(1); out = [F[k == 0]]
        f, q = F[k == 3], m[k == 3]; out += [np.c_[f[:, 0], q[:, 0], q[:, 2]], np.c_[q[:, 0], f[:, 1], q[:, 1]], np.c_[q[:, 2], q[:, 1], f[:, 2]], q]
        for i in range(3):
            j, l = (i + 1) % 3, (i + 2) % 3; s = (k == 1) & (m[:, i] >= 0); f, q = F[s], m[s][:, i]; out += [np.c_[f[:, i], q, f[:, l]], np.c_[q, f[:, j], f[:, l]]]
            s = (k == 2) & (m[:, i] < 0); f, a, b = F[s], m[s][:, j], m[s][:, l]; out += [np.c_[a, f[:, l], b], np.c_[f[:, i], f[:, j], a], np.c_[f[:, i], a, b]]
        F = np.concatenate(out)
    return V, N, C, F
def write_glb(path, meshes):
    """name -> (material, V, N, C rgba 0..1.6 / 0..1, F)"""
    buf = bytearray(); views, acc, ms, nodes, names = [], [], [], [], []
    def add(a, target, typ, comp, mm=False):
        while len(buf) % 4: buf.append(0)
        views.append(dict(buffer=0, byteOffset=len(buf), byteLength=a.nbytes, target=target)); d = dict(bufferView=len(views) - 1, componentType=comp, count=a.size if typ == 'SCALAR' else len(a), type=typ)
        if mm: d['min'] = a.min(0).tolist(); d['max'] = a.max(0).tolist()
        if comp == 5121: d['normalized'] = True
        acc.append(d); buf.extend(a.tobytes()); return len(acc) - 1
    for name, (mat, V, N, C, F) in meshes.items():
        if mat not in names: names.append(mat)
        at = dict(POSITION=add(V.astype('<f4'), 34962, 'VEC3', 5126, True), NORMAL=add(N.astype('<f4'), 34962, 'VEC3', 5126), COLOR_0=add(np.clip(np.round(C * 255), 0, 255).astype(np.uint8), 34962, 'VEC4', 5121))
        ms.append(dict(name=name, primitives=[dict(attributes=at, indices=add(F.astype('<u4').ravel(), 34963, 'SCALAR', 5125), material=names.index(mat))])); nodes.append(dict(name=name, mesh=len(ms) - 1))
    while len(buf) % 4: buf.append(0)
    j = dict(asset=dict(version='2.0'), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=ms, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))], materials=[dict(name=n, pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], roughnessFactor=1, metallicFactor=0)) for n in names])
    js = json.dumps(j).encode(); js += b' ' * (-len(js) % 4)
    with open(path, 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(buf))); f.write(struct.pack('<II', len(js), 0x4E4F534A) + js); f.write(struct.pack('<II', len(buf), 0x004E4942) + bytes(buf))
