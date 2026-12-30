"""python tools/ring/seen.py    after build.py. What one sees against what one touches, from everywhere one can stand:
holes (touched but not drawn), ghosts (drawn but not touched, where a body or a shot could be) and anything that hangs in the air with nothing holding it."""
from which import *; from layout import *; import pickle
from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
BOTH = ('leaf', 'cloth', 'crew'); TURN = np.float32([-1, 1, -1])
def scene(T): s = rs.EmbreeScene(); TriangleMesh(s, T.astype(np.float32)); return s
def cast(s, o, d, far=200.): r = s.run(o.astype(np.float32), d.astype(np.float32), dists=np.full(len(o), far, np.float32), output=1); return r['primID'], np.where(r['primID'] >= 0, r['tfar'], far)
def load():
    b = pickle.load(open(HERE + '/out/bag.pkl', 'rb')); T, part, name = [], [], []
    for (mat, _), (V, N, C, F, _n) in b.items():
        k = 0
        for v, f in zip(V, F):
            t = np.asarray(v, np.float32)[np.asarray(f) - k]; k += len(v)
            if len(t): T.append(t); part.append(np.full(len(t), len(name))); name.append(mat)
    return np.concatenate(T), np.concatenate(part), name
def groups(P_, W, size=1.6):
    """places close together, the most often seen first"""
    if not len(P_): return []
    k, inv, n = np.unique((P_ / size).round().astype(int), axis=0, return_inverse=True, return_counts=True); inv = inv.ravel(); return [(n[i], P_[inv == i].mean(0).round(1).tolist(), sorted({W[j] for j in np.flatnonzero(inv == i)[:40]})) for i in np.argsort(-n)]
def look(T, part, name, eyes=700, rays=1600, n_holes=40):
    X = np.fromfile(GAME + 'solid.bin', '<f4').reshape(-1, 3, 3); A_ = np.r_[T, T[:, ::-1] * TURN] if False else np.r_[T, T * TURN]; N = np.cross(A_[:, 1] - A_[:, 0], A_[:, 2] - A_[:, 0]); thin = np.array([m in BOTH for m in name])[part]; thin = np.r_[thin, thin]; S, V = scene(X), scene(A_)
    r = np.random.default_rng(5); g = LAND.intersection(HALF); x0, y0, x1, y1 = g.bounds; E = []
    while len(E) < eyes:
        q = np.array([r.uniform(x0, x1), r.uniform(y0, y1)])
        if not g.contains(G.Point(q)): continue
        for u in (1.0, 5, 60):
            h = P.height(*q, under=u)
            if h is None or h > 4.2 or any(abs(h + 1.6 - e[1]) < .5 and e[0] == q[0] for e in E): continue
            p_, t_ = cast(S, np.array([[q[0], h + .1, q[1]]]), np.array([[0, 1., 0]])); top = t_[0]
            if p_[0] >= 0 and np.cross(*(X[p_[0]][1:] - X[p_[0]][0]))[1] > 0: continue      # inside something
            if cast(S, np.tile([q[0], h + 1.6, q[1]], (8, 1)), np.c_[np.cos(np.arange(8) * .785), np.zeros(8), np.sin(np.arange(8) * .785)])[1].min() < .32: continue      # no head fits there
            if top > 1.75: E.append((q[0], h + 1.6, q[1]))
    E = np.array(E); i = np.arange(rays) + .5; y = 1 - 1.62 * i / rays; a = i * 2.39996; D = np.c_[np.sqrt(np.clip(1 - y * y, 0, 1)) * np.cos(a), y, np.sqrt(np.clip(1 - y * y, 0, 1)) * np.sin(a)]
    o = np.repeat(E, rays, 0); d = np.tile(D, (len(E), 1)); ps, ts = cast(S, o, d); XN = np.cross(X[:, 1] - X[:, 0], X[:, 2] - X[:, 0]); XN /= np.linalg.norm(XN, axis=1, keepdims=True); tv = np.zeros(len(o)); live = np.arange(len(o)); who = np.full(len(o), -1); back = N
    for _ in range(12):
        p, t = cast(V, o[live] + d[live] * tv[live, None], d[live]); tv[live] += t; hit = p >= 0; who[live[hit]] = p[hit]; bad = hit & ((back[p] * d[live]).sum(1) > 0) & ~thin[p]; who[live[~hit]] = -1; live = live[bad]; tv[live] += .002
        if not len(live): break
    tv = np.minimum(tv, 200); slant = np.maximum(.10, .004 * ts); at = o + d * ts[:, None]; hole = (ts < 60) & (tv > ts + slant + np.where(at[:, 1] > 3.2, .34, .16)); W = np.array(name)[part]; W = np.r_[W, W]
    print(f'{len(E)} places to stand, {len(o)} looks'); print(f'HOLES {hole.mean() * 100:.3f} % of looks'); gap = np.minimum(tv - ts, 99); turn = np.where(at[:, 0] > 0, -1, 1); n_ = XN[ps]
    for q in groups(np.c_[at * np.c_[turn, np.ones(len(turn)), turn]][hole], (np.array(['wall', 'top', 'under'])[np.where(n_[:, 1] > .5, 1, np.where(n_[:, 1] < -.5, 2, 0))][hole]).astype(object))[:n_holes]: w = np.linalg.norm(at * np.c_[turn, np.ones(len(turn)), turn] - q[1], axis=1) < 1; w &= hole; tg = [c[k]['tag'] + '/' + c[k]['side'] for f, col in P.faces if f.distance(G.Point(q[1][0], q[1][2])) < .4 for c in col for k in (2,)]; print('  ', *q, 'gap', round(float(np.median(gap[w])), 2) if w.any() else '', sorted(set(tg))[:5])
    see = o + d * tv[:, None]; first = (who >= 0) & (tv < ts - .16) & (tv < 60); foot = np.array([P.height(*(q[[0, 2]] if q[0] < 0 else -q[[0, 2]]), under=q[1] + .3) if f else 0 for q, f in zip(see, first)], dtype=float); first &= (see[:, 1] < np.nan_to_num(foot, nan=99) + 2.6) & (see[:, 1] > np.nan_to_num(foot, nan=99) + .55)
    print(f'GHOSTS {first.mean() * 100:.3f} % of looks'); [print('  ', *q) for q in groups((see * np.where(see[:, :1] > 0, TURN, 1))[first], W[who[first]])[:25]]
def hang(T, part, name):
    X = np.fromfile(GAME + 'solid.bin', '<f4').reshape(-1, 3, 3); n = len(name); A_ = np.r_[X, T]; own = np.r_[np.full(len(X), n), part]; s = scene(A_); link = []
    a, b = T[:, [0, 1, 2]].reshape(-1, 3), T[:, [1, 2, 0]].reshape(-1, 3); me = np.repeat(part, 3); L = np.linalg.norm(b - a, axis=1); k = L > 1e-3; a, b, me, L = a[k], b[k], me[k], L[k]; d = (b - a) / L[:, None]
    m = T.mean(1); u = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); l = np.linalg.norm(u, axis=1); k = l > 1e-9; u = u[k] / l[k, None]; jobs = [(a - d * .04, d, me, L + .08), (m[k] - u * .06, u, part[k], np.full(k.sum(), .14))]
    for V in (0, 1, 2): jobs.append((T[k][:, V] - u * .06, u, part[k], np.full(k.sum(), .14)))
    for o, d, me, L in jobs:
        o = o.copy(); L = L.copy(); live = np.arange(len(o))
        for _ in range(8):
            p, t = cast(s, o[live], d[live], 999.); ok = (p >= 0) & (t <= L[live]); q = live[ok]; w = own[p[ok]]; link.append(np.c_[me[q], w][w != me[q]]); o[q] += d[q] * (t[ok] + 1e-3)[:, None]; L[q] -= t[ok] + 1e-3; live = q
            if not len(live): break
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    E = np.concatenate(link); c = connected_components(coo_matrix((np.ones(len(E)), (E[:, 0], E[:, 1])), shape=(n + 1, n + 1)), directed=False)[1]; free = np.flatnonzero(c[:n] != c[n]); F = {}
    free = [i for i in free if name[i] != 'leaf']                                     # leaves hang from one another by eye
    for i in free: F.setdefault(c[i], []).append(i)
    print(f'IN THE AIR {len(free)} parts in {len(F)} groups, of {n}'); o = np.argsort(part, kind='stable'); st = np.searchsorted(part[o], np.arange(n + 1)); rows = [(max(np.ptp(T[o[st[i]:st[i + 1]]].reshape(-1, 3), axis=0).max() for i in l), T[np.concatenate([o[st[i]:st[i + 1]] for i in l])].reshape(-1, 3).mean(0).round(1).tolist(), sorted({name[i] for i in l}), len(l)) for l in F.values()]; [print('  ', round(float(q[0]), 2), *q[1:]) for q in sorted(rows, key=lambda q: -q[0])[:25]]
    from collections import Counter; print('  ', Counter(w for q in rows for w in q[2]).most_common())
if __name__ == '__main__':
    P.build(log=lambda *a: 0); T, part, name = load()
    if 'look' in sys.argv or len(sys.argv) < 2: look(T, part, name)
    if 'air' in sys.argv or len(sys.argv) < 2: hang(T, part, name)
