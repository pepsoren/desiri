"""The ground of a map, judged by the rules in PLACEMENT.md, part A. Needs numpy, scipy, shapely and embreex: tests/hill/ground.sh finds them.
  see    from every place one can get to, at eye height and at the top of a jump: no face from behind (unless the right side of another lies close after it, for the game does not draw backs), no hole, nothing touched that is not drawn, nothing drawn that is not touched
  floor  the drawn floor lies within 5 cm of the touched one, 8 cm on stairs
  step   two floors that meet: nothing, a slope, or a ledge of 0.6 m and more
  out    from every place one can land there is a way back on foot; no slot narrower than 1.6 m
Reads look.glb, solid.bin, fence.bin and plan.json. Writes every finding to --out (json) with its place."""
import numpy as np, json, struct, sys, os, time
import shapely, shapely.ops, shapely.geometry as G
from scipy import ndimage as nd; from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import breadth_first_order
from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
C = .25                                                       # metres of a cell
X0, X1, Z0, Z1, Y0, Y1 = -92., 2., -56., 52., -24., 24.       # crew 0's half and the seam; the other is it turned
SOFT = ('leaf', 'crewleaf', 'cloth')                                      # one goes through, and sees both sides
THIN = ('glow',)
JUMP, WALL = 1.30, 1.95                                       # what a jump, and a jump at a wall, get one up
turn = np.array([-1., 1, -1])


def glb(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = {5126: '<f4', 5121: 'u1', 5125: '<u4'}[a['componentType']]; k = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[a['type']]
        return np.frombuffer(B, t, a['count'] * k, v.get('byteOffset', 0)).reshape(-1, k)
    T, M, names = [], [], []
    for m in j['meshes']:
        p = m['primitives'][0]; mat = j['materials'][p['material']]['name']
        mat, _, side = mat.partition('@')
        if mat == 'caster' or side == 'e': continue      # what the east alone shows has the west's body
        if mat not in names: names.append(mat)
        t = acc(p['attributes']['POSITION'])[acc(p['indices']).ravel()].reshape(-1, 3, 3).astype(float); T.append(t); M.append(np.full(len(t), names.index(mat)))
    return np.concatenate(T), np.concatenate(M), names


class Shape:
    def __init__(s, T):
        s.T = T; n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); s.N = n / np.linalg.norm(n, axis=1).clip(1e-12)[:, None]; s.sc = rs.EmbreeScene(); TriangleMesh(s.sc, T.astype(np.float32))
    def cast(s, O, D, far=200.):
        i, t = [], []
        for a in range(0, len(O), 2000000):
            o, d = O[a:a + 2000000].astype(np.float32), D[a:a + 2000000].astype(np.float32); r = s.sc.run(o, d, output=1, dists=np.full(len(o), far, np.float32)); i.append(r['primID'].astype(int)); t.append(np.where(r['primID'] >= 0, r['tfar'], np.inf))
        return (np.concatenate(i), np.concatenate(t)) if i else (np.zeros(0, int), np.zeros(0))


def spans(sol, xs, zs):
    """every level of every column: arrays column, height, going down into solid (+1) or out of it (-1), normal's y. Reckoned triangle by triangle, so that two faces at one height both count"""
    T = sol.T; k = np.abs(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])[:, 1]) > 1e-9; T, N = T[k], sol.N[k]; lo, hi = T.min(1), T.max(1); a0, a1 = np.searchsorted(xs, lo[:, 0]), np.searchsorted(xs, hi[:, 0]); b0, b1 = np.searchsorted(zs, lo[:, 2]), np.searchsorted(zs, hi[:, 2]); n = (a1 - a0) * (b1 - b0); out = []
    todo = np.flatnonzero(n); part = np.cumsum(n[todo]) // 3000000
    for p in np.unique(part):
        t = todo[part == p]; m = n[t]; t = np.repeat(t, m); o = np.arange(len(t)) - np.repeat(np.cumsum(m) - m, m); w = b1[t] - b0[t]; i, j = a0[t] + o // w, b0[t] + o % w; x, z = xs[i], zs[j]; A, B, D = T[t, 0], T[t, 1], T[t, 2]
        e = lambda P, Q: (Q[:, 0] - P[:, 0]) * (z - P[:, 2]) - (Q[:, 2] - P[:, 2]) * (x - P[:, 0]); u, v, q = e(B, D), e(D, A), e(A, B); g = ((u >= 0) & (v >= 0) & (q >= 0)) | ((u <= 0) & (v <= 0) & (q <= 0)); s = (u + v + q)[g]; y = (u[g] * A[g, 1] + v[g] * B[g, 1] + q[g] * D[g, 1]) / np.where(s == 0, 1, s); ny = N[t[g], 1]; out.append(np.c_[i[g] * len(zs) + j[g], y, np.sign(ny), np.abs(ny)])
    return np.concatenate(out) if out else np.zeros((0, 4))


class Ground:
    def __init__(s, folder):
        T = np.fromfile(folder + '/solid.bin', '<f4').reshape(-1, 3, 3).astype(float); F = np.fromfile(folder + '/fence.bin', '<f4').reshape(-1, 3, 3); s.plan = json.load(open(folder + '/plan.json'))
        lines = [G.LineString([t[0][[0, 2]], t[1][[0, 2]]]) for t in F[::2]]; s.inside = shapely.unary_union(list(shapely.ops.polygonize(shapely.node(shapely.MultiLineString(lines)))))
        s.sol = Shape(T); s.xs = np.arange(X0 + C / 2 + .013, X1, C); s.zs = np.arange(Z0 + C / 2 + .017, Z1, C); s.nx, s.nz = len(s.xs), len(s.zs); X, Z = np.meshgrid(s.xs, s.zs, indexing='ij'); s.x, s.z = X.ravel(), Z.ravel()
        s.inn = shapely.contains_xy(s.inside, s.x, s.z)
        # air, in cells of 25 cm each way
        L = spans(s.sol, s.xs, s.zs); L = L[np.lexsort((-L[:, 1], L[:, 0]))]; ny = int((Y1 - Y0) / C); occ = np.zeros((s.nx * s.nz, ny + 1), np.int16); y = np.clip(np.ceil((L[:, 1] - Y0) / C - .5), 0, ny).astype(int); np.add.at(occ, (L[:, 0].astype(int), y), L[:, 2].astype(np.int16)); full = occ[:, ::-1].cumsum(1)[:, ::-1][:, 1:] > 0      # voxel v spans Y0 + v*C .. and is solid if more ways in than out lie above its middle
        full[~s.inn] = True; s.full = full.reshape(s.nx, s.nz, ny); s.ny = ny
        disc = np.zeros((3, 3, 1), bool); disc[:, 1] = disc[1] = True; wide = nd.binary_dilation(s.full, disc); s.free = ~wide
        body = s.free.copy()                                 # feet at v: free for 1.75 m up
        for k in range(1, 7): body[:, :, :-k] &= s.free[:, :, k:]
        s.body = body; lab, n = nd.label(body); sp = s.plan['spawns'][0]; at = s.vox(np.array([sp]) + [0, .3, 0])[0]; s.air = lab == lab[tuple(at)]; assert lab[tuple(at)], 'no room at the first spawn'
        # floors one can stand on and get to
        cs = np.r_[0, np.cumsum(L[:, 2])]; col = np.searchsorted(L[:, 0], L[:, 0]); under = cs[:-1] - cs[col]      # what lies inside another body is no floor
        c = L[(L[:, 2] > 0) & (L[:, 3] >= .12) & (under < .5)]; k = c[:, 0].astype(int); v = np.clip(np.ceil((c[:, 1] - Y0) / C - .5), 0, ny - 8).astype(int); air = s.air.reshape(-1, ny); ok = (air[k, v] | air[k, v + 1]) & ~full[k, v]; s.k, s.y, s.v, s.steep = k[ok], c[ok, 1], v[ok], c[ok, 3] < .70; s.p = np.c_[s.x[s.k], s.y, s.z[s.k]]
        s.wayout(); s.all = (s.p, s.back)
        for n in ('k', 'y', 'v', 'p', 'to', 'back'): setattr(s, n, getattr(s, n)[~s.steep])      # one slides off what is steep: only the ways down over it matter
    def vox(s, p): return np.c_[(p[:, 0] - X0) // C, (p[:, 2] - Z0) // C, (p[:, 1] - Y0) // C].astype(int)
    def wayout(s):
        """which floors lead back to the base on foot, and which can be walked to from it"""
        n = len(s.k); o = np.argsort(s.k, kind='stable'); st = np.searchsorted(s.k[o], np.arange(s.nx * s.nz + 1)); A, B = [], []; air = s.free.reshape(-1, s.ny); ix, iz = s.k // s.nz, s.k % s.nz; most = int(np.diff(st).max())
        for dx, dz in [(i, j) for i in (-1, 0, 1) for j in (-1, 0, 1) if i or j] + [(2, 0), (-2, 0), (0, 2), (0, -2), (3, 0), (-3, 0), (0, 3), (0, -3)]:      # two cells over a ledge that runs along the grid: the cell at its foot is too near for a body
            q = (ix + dx) * s.nz + iz + dz; good = (ix + dx >= 0) & (ix + dx < s.nx) & (iz + dz >= 0) & (iz + dz < s.nz)
            for m in range(most):
                a = np.flatnonzero(good & (s.steep if max(abs(dx), abs(dz)) == 3 else True)); a = a[st[q[a]] + m < st[q[a] + 1]]; b = o[st[q[a]] + m]; d = s.y[b] - s.y[a]; w = d <= np.where(s.steep[a], .02, np.where(s.steep[b], .3, WALL))
                a, b, d = a[w], b[w], d[w]; hi = np.maximum(s.v[a], s.v[b]) + 1; clear = np.ones(len(a), bool)      # the way over: a body's room above the higher of the two, in both columns
                for e in range(0, 6): h = np.minimum(hi + e, s.ny - 1); clear &= air[s.k[a], h] & air[s.k[b], h] & air[(ix[a] + int(dx / 2)) * s.nz + iz[a] + int(dz / 2), h]
                A.append(a[clear]); B.append(b[clear])
        a, b = np.concatenate(A), np.concatenate(B); s.a, s.b = a, b; g = coo_matrix((np.ones(len(a), np.int8), (a, b)), shape=(n, n)).tocsr(); sp = np.array(s.plan['spawns'][0]); home = np.argmin(np.linalg.norm(s.p - sp, axis=1)); s.to = np.zeros(n, bool); s.to[breadth_first_order(g, home, return_predecessors=False)] = True; s.back = np.zeros(n, bool); s.back[breadth_first_order(g.T.tocsr(), home, return_predecessors=False)] = True


def groups(P, near=1.0):
    """findings nearer than this to each other are one place"""
    if not len(P): return []
    from scipy.spatial import cKDTree; from scipy.sparse.csgraph import connected_components
    pr = cKDTree(P).query_pairs(near, output_type='ndarray'); n, l = connected_components(coo_matrix((np.ones(len(pr)), (pr[:, 0], pr[:, 1])), shape=(len(P),) * 2)); return [np.flatnonzero(l == i) for i in range(n)] if n < 5000 else [np.flatnonzero(l == i) for i in np.argsort(-np.bincount(l))[:5000]]


def out(g):
    """no traps, no slots"""
    p, bk = g.all; bad = ~bk; r = [dict(check='out', kind='trap', at=p[q].mean(0).round(2).tolist(), size=round(len(q) * C * C, 2)) for q in (np.flatnonzero(bad)[w] for w in groups(p[bad], .8))]; r = [q for q in r if q['size'] > .1]
    # slots: a body fits, a disc of 1.56 m does not. Judged on each floor's own height, from 0.4 to 1.7 m over it
    lev = g.v.reshape(-1); S = np.zeros((g.nx, g.nz, g.ny), bool); f = ~g.full
    hi = f.copy()
    for k in range(2, 7): hi[:, :, :-k] &= f[:, :, k:]
    todo = {}
    rad = .78; m = int(np.ceil(rad / C)); D = np.hypot(*np.mgrid[-m:m + 1, -m:m + 1] * C) <= rad
    for v in np.unique(lev):
        k = np.flatnonzero((lev == v) & g.to); 
        if not len(k): continue
        room = np.any([hi[:, :, min(max(v + q_, 0), g.ny - 1)] for q_ in range(-2, 3)], axis=0); room = nd.binary_opening(room, D); ok = room.reshape(-1)[g.k[k]]; todo[v] = k[~ok]
    k = np.concatenate(list(todo.values())) if todo else np.zeros(0, int)
    for w in groups(g.p[k], .6):
        if len(w) * C * C > .5: q = g.p[k[w]]; r.append(dict(check='out', kind='slot', at=q.mean(0).round(2).tolist(), size=round(len(w) * C * C, 2)))
    return r


def step(g):
    """2 to 60 cm between two floors that meet"""
    e = .04; q = g.p[g.to]; s = C / 5; O = np.concatenate([q + [a * s, 0, b * s] for a in range(-2, 3) for b in range(-2, 3)]); O[:, 1] += .35; o2 = []; found = []
    i, t = g.sol.cast(O, np.tile([0, -1., 0], (len(O), 1)), 1.2); ok = i >= 0; O, i, t = O[ok], i[ok], t[ok]; y = O[:, 1] - t; n = g.sol.N[i]; ok = n[:, 1] > .7; O, y, n = O[ok], y[ok], n[ok]
    for d in ((e, 0), (0, e)):
        P = np.c_[O[:, 0] + d[0], y + .65, O[:, 2] + d[1]]; j, u = g.sol.cast(P, np.tile([0, -1., 0], (len(P), 1)), 1.35); k = j >= 0; m = g.sol.N[j]; k &= m[:, 1] > .7; y2 = P[:, 1] - u; dh = np.where(k, y2 - y, 0); w = np.array([d[0], d[1]]); r1 = dh + (n[:, [0, 2]] @ w) / n[:, 1]; r2 = dh + (m[:, [0, 2]] @ w) / np.where(k, m[:, 1], 1); h = np.minimum(np.abs(r1), np.abs(r2)); b = k & (h > .02) & (h < .60); up = np.c_[np.where((dh > 0)[:, None], P[:, [0, 2]], O[:, [0, 2]]), np.maximum(y, y2) + .02][:, [0, 2, 1]]; a, v = g.sol.cast(np.r_[up[b], np.c_[np.where((dh > 0)[:, None], O[:, [0, 2]], P[:, [0, 2]]), np.minimum(y, y2) + .02][:, [0, 2, 1]][b]], np.tile([0, 1., 0], (2 * b.sum(), 1)), 1.1); b[np.flatnonzero(b)[(a.reshape(2, -1) >= 0).any(0)]] = False      # the boards of a railing: one over the other, no foot gets between
        found.append(np.c_[O[b, 0], np.maximum(y, y2)[b], O[b, 2], h[b]])
    f = np.concatenate(found); return [dict(check='step', kind='lip', at=f[w, :3].mean(0).round(2).tolist(), size=round(len(w) * s * s / e / 1.5, 2), high=round(float(np.median(f[w, 3])), 3)) for w in groups(f[:, :3], .4) if len(w) > 2]


def floor(g, d, stairs=()):
    q = g.p[g.to]; s = C / 3; O = np.concatenate([q + [a * s, 0, b * s] for a in (-1, 0, 1) for b in (-1, 0, 1)]); O[:, 1] += .30; dn = np.tile([0, -1., 0], (len(O), 1)); i, t = g.sol.cast(O, dn, 1.); ok = (i >= 0) & (g.sol.N[i, 1] > .7); O, t, dn = O[ok], t[ok], dn[ok]; j, u = d.hard.cast(O, dn, 3.); off = t - u; most = np.where(d.stair(np.c_[O[:, 0], O[:, 2]]), .10, .055); r = []
    for kind, b in (('floor over', off > most), ('floor under', off < -most)):
        P = np.c_[O[b, 0], O[b, 1] - t[b], O[b, 2]]; q = among(g, P); P = P[~q]; b[np.flatnonzero(b)[q]] = False; r += [dict(check='floor', kind=kind, at=P[w].mean(0).round(2).tolist(), size=round(len(w) * s * s, 2), high=round(float(np.median(np.abs(off[b][w]).clip(0, 9))), 3)) for w in groups(P, .5) if len(w) * s * s > .06]
    return r


_i = np.arange(40) + .5; _a = _i * 2.39996323; _z = 1 - _i / 20; BALL = np.c_[np.sqrt(1 - _z * _z) * np.cos(_a), _z, np.sqrt(1 - _z * _z) * np.sin(_a)]
def among(g, P, grow=.07):
    """which points lie in the room a prop takes up (plan.json: props). What is lower than half a metre has no body and one steps over it; what is higher is filled between its legs and behind it, so that nobody is caught there"""
    r = np.zeros(len(P), bool)
    for x, z, a, w, d, lo, hi, _ in g.plan.get('props', []):
        for e in (1, -1):
            q = P * [e, 1, e] - [x, 0, z]; k = np.radians(a); u, v = q[:, 0] * np.cos(k) + q[:, 2] * np.sin(k), q[:, 2] * np.cos(k) - q[:, 0] * np.sin(k); r |= (np.abs(u) < w + grow) & (np.abs(v) < d + grow) & (q[:, 1] > lo - .3) & (q[:, 1] < hi + .3)
    return r
def near(shape, P, far):
    """is any of the shape within this distance of each point? Felt for in 40 directions"""
    if not len(P): return np.zeros(0, bool)
    _, t = shape.cast(np.repeat(P, 40, 0), np.tile(BALL, (len(P), 1)), 1.); return (t.reshape(-1, 40) <= np.reshape(far, (-1, 1))).any(1)


class Drawn:
    def __init__(s, path, stairs):
        T, M, s.names = glb(path); T = np.r_[T, T * turn]; M = np.r_[M, M]; soft = np.isin(M, [i for i, n in enumerate(s.names) if n in SOFT]); s.hard = Shape(T[~soft]); s.M = M[~soft]; s.poly = shapely.unary_union([G.LineString([a[:2], b[:2]]).buffer(w / 2 + .3, cap_style='flat') for a, b, w in stairs]) if stairs else None
    def stair(s, p): return np.zeros(len(p), bool) if s.poly is None else shapely.contains_xy(s.poly, p) | shapely.contains_xy(s.poly, -p)


def s_reach(g, P):
    """5 cm (and a little for feeling about) where a body can come, 12 cm high up"""
    i, t = g.sol.cast(P + [0, .02, 0], np.tile([0, -1., 0], (len(P), 1)), 2.6); return np.where(i >= 0, .08, .13)


def judge(g, d, o, D):
    """what these rays meet, drawn (i, t) and touched (j, u), and which of them see a back or a hole"""
    i, t = d.hard.cast(o, D, 90.); j, u = g.sol.cast(o, D, 90.); n = d.hard.N[i]; hit = i >= 0; back = hit & ((n * D).sum(1) > .02); k = np.flatnonzero(back); i2, t2 = d.hard.cast(o[k] + D[k] * (t[k][:, None] + 1e-3), D[k], .25); back[k] = ~((i2 >= 0) & ((d.hard.N[i2] * D[k]).sum(1) < 0))
    cos = np.abs((g.sol.N[j] * D).sum(1)); gap = np.where(j >= 0, (np.where(hit, t, 1e3) - u) * cos, 0); hole = (j >= 0) & (gap > .07) & ~back; k = np.flatnonzero(hole); H = o[k] + D[k] * u[k][:, None]; hole[k] = ~near(d.hard, H, np.where(among(g, H), .4, s_reach(g, H))); return i, t, j, u, back, hole


def see(g, d, rays=220, seed=1):
    r = np.random.default_rng(seed); q = g.p[(g.k // g.nz % 2 == 0) & (g.k % g.nz % 2 == 0)]; i = np.arange(rays) + .5; z = 1 - 2 * i / rays; a = i * 2.39996323; h = np.sqrt(1 - z * z); B = np.c_[h * np.cos(a), z, h * np.sin(a)]; found = {}
    for up in (1.62, 2.95):
        O = q + [0, up, 0]; i0, t0 = g.sol.cast(q + [0, .2, 0], np.tile([0, 1., 0], (len(q), 1)), up + .1); O = O[i0 < 0]; w = np.arange(16) * np.pi / 8; i0, _ = g.sol.cast(np.repeat(O, 16, 0), np.tile(np.c_[np.cos(w), 0 * w, np.sin(w)], (len(O), 1)), .36); O = O[(i0 < 0).reshape(-1, 16).all(1)]      # a body is 0.8 wide: no eye comes nearer to a wall
        for part in np.array_split(np.arange(len(O)), max(1, len(O) // 6000)):
            y = r.uniform(0, 6.283, len(part)); c, s = np.cos(y), np.sin(y); D = np.stack([c[:, None] * B[:, 0] - s[:, None] * B[:, 2], np.tile(B[:, 1], (len(part), 1)), s[:, None] * B[:, 0] + c[:, None] * B[:, 2]], 2).reshape(-1, 3); o = np.repeat(O[part], rays, 0); i, t, j, u, back, hole = judge(g, d, o, D); hit = i >= 0; n = d.hard.N[i]
            for b in (back, hole):                            # a crack narrower than two dots of the screen is none: 8 rays close round it, half of them must agree
                k = np.flatnonzero(b)
                if not len(k): continue
                w = np.arange(8) * np.pi / 4; e = np.repeat(D[k], 8, 0); q1 = np.cross(e, np.where(np.abs(e[:, 1:2]) > .9, [[1., 0, 0]], [[0, 1., 0]])); q1 /= np.linalg.norm(q1, axis=1, keepdims=True); q2 = np.cross(e, q1); e = e + .0014 * (np.tile(np.cos(w), len(k))[:, None] * q1 + np.tile(np.sin(w), len(k))[:, None] * q2); e /= np.linalg.norm(e, axis=1, keepdims=True); r_ = judge(g, d, np.repeat(o[k], 8, 0), e); b[k] = (r_[4] | r_[5]).reshape(-1, 8).sum(1) >= 4
            for kind, b, dist in (('back', back, t), ('hole', hole, u)):
                if b.any(): found.setdefault(kind, []).append(np.c_[o[b] + D[b] * dist[b][:, None], o[b]])
            # drawn, near a floor, and nothing there to touch
            k = np.flatnonzero(hit & ~back & (t < u - .08) & (t < 12)); P = o[k] + D[k] * t[k][:, None]; nn = n[k]; w = np.array([x not in THIN for x in d.names])[d.M[i[k]]]; k, P, nn = k[w], P[w], nn[w]
            f, v = g.sol.cast(P + nn * .03, np.tile([0, -1., 0], (len(P), 1)), 2.2); w = (f >= 0) & (v > .5); k, P, nn = k[w], P[w], nn[w]
            if len(P):
                f2, v2 = g.sol.cast(P + nn * .001, nn, 60.); inside = (f2 >= 0) & ((g.sol.N[f2] * nn).sum(1) > 0); b = ~inside; b[b] = ~near(g.sol, P[b], .08); _, th = d.hard.cast(P - nn * .002, -nn, .3)
                b &= ~among(g, P); thin = th < .24; b[b] &= ~(thin[b] & near(g.sol, P[b], .24)); b &= ~((v[w] > 1.9) & thin); found.setdefault('ghost', []).append(np.c_[P[b], o[k][b]])      # over head height, or close to a wall, what is no thicker than a beam needs no body
    res = []
    for kind, l in found.items():
        f = np.concatenate(l); key = np.round(f[:, :3] / .25).astype(int); _, ix, cnt = np.unique(key, axis=0, return_index=True, return_counts=True); f = f[ix]
        for w in groups(f[:, :3], .6):
            if cnt[w].sum() < 2: continue                     # one ray among millions: a crack of millimetres
            b = w[cnt[w].argmax()]; res.append(dict(check='see', kind=kind, at=f[b, :3].round(3).tolist(), size=int(cnt[w].sum()), eye=f[b, 3:].round(3).tolist()))
    return res


if __name__ == '__main__':
    a = {k: v for k, v in (x[2:].split('=', 1) if '=' in x else (x[2:], '1') for x in sys.argv[1:] if x.startswith('--'))}; names = [x for x in sys.argv[1:] if not x.startswith('--')] or ['step', 'out', 'floor', 'see']; here = os.path.dirname(os.path.abspath(__file__)); folder = a.get('map', here + '/../../map/hill'); look = a.get('look', folder + '/look/look.glb'); t = time.time(); g = Ground(folder); stairs = g.plan.get('stairs', []); d = Drawn(look, stairs) if {'see', 'floor'} & set(names) else None; res = []; print('%d floor cells one can get to, %d on foot, %.0f s' % (len(g.k), g.to.sum(), time.time() - t))
    for n in names: r = {'step': lambda: step(g), 'out': lambda: out(g), 'floor': lambda: floor(g, d), 'see': lambda: see(g, d, int(a.get('rays', 220)))}[n](); res += r
    from collections import Counter; c = Counter((q['check'], q['kind']) for q in res); area = {k: round(sum(q['size'] for q in res if (q['check'], q['kind']) == k), 1) for k in c}
    for k in sorted(c): print('  FAIL  %-6s %-12s %5d places, %s in all' % (*k, c[k], area[k]))
    if 'show' in a:
        for q in sorted(res, key=lambda q: -q['size'])[:int(a['show'])]: print('   ', q)
    if 'out' in a: json.dump(res, open(a['out'], 'w'), indent=0)
    print('%.0f s' % (time.time() - t)); print('all fine' if not res else ''); sys.exit(bool(res))
