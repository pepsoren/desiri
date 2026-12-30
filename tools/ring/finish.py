"""Contact shadow painted into the vertices, then everything out: look.glb (half the map), solid.bin."""
from kit import *; import kit, time, os
from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
def dirs(n, seed=0):
    i = np.arange(n) + .5; z = np.sqrt(1 - i / n); a = i * 2.39996323 + seed; r = np.sqrt(1 - z * z); return np.c_[r * np.cos(a), r * np.sin(a), z]
def shadow(Vs, Ns, T, rays=int(os.environ.get('RAYS', 48)), far=7., procs=3):
    if len(Vs) < 90000: return shadow1(Vs, Ns, T, rays, far)
    import multiprocessing as mp; ctx = mp.get_context('fork'); global _J; _J = (T, rays, far, np.array_split(Vs, procs), np.array_split(Ns, procs))
    scene(T)
    with ctx.Pool(procs) as p: return np.concatenate(p.map(_part, range(procs)))
def _part(i): T, rays, far, V, N = _J; return shadow1(V[i], N[i], T, rays, far)
_S = {}
def scene(T):
    """one ray scene per set of triangles, shared by every pass and by the forked helpers"""
    if id(T) not in _S:
        _S.clear(); sc = rs.EmbreeScene(); TriangleMesh(sc, T.astype(np.float32)); sc.run(np.zeros((1, 3), np.float32), np.array([[0, 1, 0]], np.float32), query='DISTANCE', dists=np.ones(1, np.float32)); _S[id(T)] = (sc, T)
    return _S[id(T)][0]
def shadow1(Vs, Ns, T, rays=56, far=7., off=.03):
    """0 closed in .. 1 open, from what is within `far` metres"""
    sc = scene(T); D = dirs(rays); out = []
    for V, N in zip(np.array_split(Vs, max(1, len(Vs) // 60000)), np.array_split(Ns, max(1, len(Vs) // 60000))):
        h = np.where(np.abs(N[:, :1]) > .9, [[0, 1., 0]], [[1., 0, 0]]); u = np.cross(h, N); u /= np.linalg.norm(u, axis=1, keepdims=True).clip(1e-9); w = np.cross(N, u); d = (D[None, :, :1] * u[:, None] + D[None, :, 1:2] * w[:, None] + D[None, :, 2:] * N[:, None]).reshape(-1, 3).astype(np.float32); o = np.repeat(V + N * off, rays, 0).astype(np.float32)
        t = sc.run(o, d, query='DISTANCE', dists=np.full(len(o), far, np.float32)).reshape(-1, rays); hit = t < far * .999; out.append(1 - (hit * (1 - (t / far)) ** .6).mean(1))
    return np.concatenate(out)
def once(q):
    """leaves are drawn from both sides: one triangle each"""
    F = q[3]; _, i = np.unique(np.sort(F, 1), axis=0, return_index=True); return (*q[:3], F[i], q[4][i])
def smooth(V, N, F, most=38.):
    """soft ground takes its light from all the faces that meet in a point, the bigger the more: a hair of a triangle that tips another way is not seen. Edges sharper than `most` stay edges"""
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); n *= np.sign((n * N[F[:, 0]]).sum(1, keepdims=True)); u = n / np.linalg.norm(n, axis=1, keepdims=True).clip(1e-12)
    _, at = np.unique(V.round(3), axis=0, return_inverse=True); at = at.ravel(); c = at[F.ravel()]; f = np.repeat(np.arange(len(F)), 3); o = np.argsort(c, kind='stable'); c, f = c[o], f[o]; first = np.searchsorted(c, at); many = np.searchsorted(c, at, 'right') - first
    v = np.repeat(np.arange(len(V)), many); k = f[np.arange(len(v)) - np.repeat(np.cumsum(many) - many, many) + np.repeat(first, many)]; ok = (N[v] * u[k]).sum(1) > np.cos(np.radians(most)); M = np.zeros_like(N); np.add.at(M, v[ok], n[k[ok]]); l = np.linalg.norm(M, axis=1, keepdims=True)
    return np.where(l > 1e-9, M / l.clip(1e-12), N)
def finish(solid, path, fine=1.3, log=print, cast=None, west=None):
    """west: which of the shadow's triangles, given by their middles, belong to something that stands in the west only"""
    t0 = time.time(); M = {}
    for (mat, f), b in bag.b.items():
        V, N, C, F = (np.concatenate(x) for x in b[:4])
        if f: V, N, C, F = split(V, N, C, F, fine)
        if mat == 'soft': N = smooth(V, N, F)
        q = np.c_[V, N * .4].round(3); u, ix, inv = np.unique(np.c_[q, C.round(3)], axis=0, return_index=True, return_inverse=True); M.setdefault(mat, []).append((V[ix], N[ix], C[ix], inv.ravel()[F], np.full(len(F), f or mat not in ('stone', 'rock'))))
    G_ = {}
    M = {m: [once(q) if m.split('@')[0].endswith('leaf') else q for q in l] for m, l in M.items()}
    for mat, l in M.items():
        o = np.cumsum([0] + [len(q[0]) for q in l]); G_[mat] = [np.concatenate([q[k] for q in l]) for k in range(3)] + [np.concatenate([q[3] + a for q, a in zip(l, o)]), np.concatenate([q[4] for q in l])]
    tri = lambda no: np.concatenate([g[0][g[3]] for m, g in G_.items() if not any(m == q or q[0] == '@' and m.endswith(q) for q in no)])
    T = tri(('glow', '@e')); T2 = T * [-1, 1, -1]; near = T2[T2[:, :, 0].min(1) < 9]; occ = np.concatenate([T, near]); bare = tri(('glow', 'leaf', 'crewleaf', '@e')); occ_e = tri(('glow', '@w'))      # the leaves on a hedge would lie right on its own points; what stands in one half only is not shaded by what stands there in the other
    seen = 0; log('triangles', len(T), 'gather', round(time.time() - t0, 1)); out = {}
    base_ = occ
    for mat, (V, N, C, F, stay) in sorted(G_.items(), key=lambda q: q[0].endswith('@e')):
        occ = occ_e if mat.endswith('@e') else base_; a = shadow(V, N, occ if mat != 'hedge' else bare) if mat != 'glow' else np.ones(len(V)); C = np.c_[np.clip(C / 1.6, 0, 1), a]; maybe = np.flatnonzero(a[F].max(1) < (.12 if mat in ('stone', 'rock') else 0)); mid = np.max([shadow1(np.einsum('ijk,j->ik', V[F[maybe]], np.array(w_)), N[F[maybe, 0]], occ, max(20, int(os.environ.get('RAYS', 64))), off=.004) for w_ in ((.34, .33, .33), (.9, .05, .05), (.05, .9, .05), (.05, .05, .9), (.48, .48, .04), (.04, .48, .48), (.48, .04, .48))], 0) if len(maybe) else np.zeros(0); keep = np.ones(len(F), bool)      # all stay: a hidden one saves nothing, and through a crack one would see the back of the next
        lift = np.zeros(len(V)); np.maximum.at(lift, F[maybe].ravel(), np.repeat(mid * .8, 3)); C[:, 3] = np.maximum(C[:, 3], lift); F = F[keep]
        # a long beam has corners only at its buried ends: it takes the light of its middle
        e = np.max([np.linalg.norm(V[F[:, i]] - V[F[:, i - 1]], axis=1) for i in range(3)], axis=0); far_ = np.flatnonzero((e > 1.1) & (C[F, 3].min(1) < .45))
        if len(far_) and mat != 'glow': m2 = shadow(V[F[far_]].mean(1), N[F[far_, 0]], occ, 32) * .8; lift = np.zeros(len(V)); np.maximum.at(lift, F[far_].ravel(), np.repeat(m2, 3)); C[:, 3] = np.maximum(C[:, 3], lift)
        seen += len(F); c = V[F].mean(1); cell = (np.clip((c[:, 0] + 96) // 24, 0, 9) * 10 + np.clip((c[:, 2] + 66) // 33, 0, 9)).astype(int)
        for k in np.unique(cell): f = F[cell == k]; u, inv = np.unique(f, return_inverse=True); out[f'{mat}_{k}'] = (mat, V[u], N[u], C[u], inv.reshape(-1, 3))
    if cast is not None:
        n = np.cross(cast[:, 1] - cast[:, 0], cast[:, 2] - cast[:, 0]); k = np.linalg.norm(n, axis=1) > 1e-5; cast, n = cast[k], n[k]; n /= np.linalg.norm(n, axis=1, keepdims=True); c = cast.mean(1); cell = (np.clip((c[:, 0] + 96) // 32, 0, 9) * 10 + np.clip((c[:, 2] + 66) // 44, 0, 9)).astype(int); w = np.zeros(len(c), bool) if west is None else west(c); cell[w] = 1000
        for k in np.unique(cell): t = cast[cell == k]; V, inv = np.unique(t.reshape(-1, 3).round(3), axis=0, return_inverse=True); N = np.zeros_like(V); np.add.at(N, inv.ravel(), np.repeat(n[cell == k], 3, 0)); N /= np.linalg.norm(N, axis=1, keepdims=True).clip(1e-6); out[f'caster_{k}'] = ('caster@w' if k == 1000 else 'caster', V, N, np.ones((len(V), 4)), inv.reshape(-1, 3))
        log('casting', len(cast))
    log('kept', seen); write_glb(path, out); log('written', path, round(os.path.getsize(path) / 1e6, 1), 'MB', round(time.time() - t0, 1), 's'); return out
def finish_far(path):
    """the valley: shadow gathered over a wider reach, no copy turned round, one mesh per material and quarter"""
    M = {}
    for (mat, f), b in bag.b.items(): V, N, C, F = (np.concatenate(x) for x in b[:4]); V, N, C, F = split(V, N, C, F, 12) if f else (V, N, C, F); M.setdefault(mat, []).append((V, N, C, F))
    G_ = {}; 
    for mat, l in M.items(): o = np.cumsum([0] + [len(q[0]) for q in l]); G_[mat] = [np.concatenate([q[k] for q in l]) for k in range(3)] + [np.concatenate([q[3] + a for q, a in zip(l, o)])]
    T = np.concatenate([g[0][g[3]] for g in G_.values()]); out = {}
    for mat, (V, N, C, F) in G_.items():
        a = shadow1(V, N, T, 24, 30.); c = V[F].mean(1); cell = (c[:, 0] > 0) * 2 + (c[:, 2] > 0)
        for k in np.unique(cell): f = F[cell == k]; u, inv = np.unique(f, return_inverse=True); out[f'{mat}_{k}'] = (mat, V[u], N[u], np.c_[np.clip(C[u] / 1.6, 0, 1), a[u]], inv.reshape(-1, 3))
    write_glb(path, out); print('valley', len(T), 'triangles', round(os.path.getsize(path) / 1e6, 1), 'MB')
