"""Draws what dump.gd wrote, without a graphics card: see.py <dump> <folder> <name> [cols] [WxH]
One strip per move, one row per camera. Flat two-tone colours, a floor of half-metre squares."""
import sys, json, os, numpy as np
from PIL import Image, ImageDraw
from concurrent.futures import ProcessPoolExecutor
SUN = np.array([.45, .72, .53]); SUN /= np.linalg.norm(SUN)
def read(path):
    meshes, pics = {}, []; f = open(path, 'rb')
    while True:
        l = f.readline()
        if not l: break
        d = json.loads(l); b = [f.read(int(n)) for n in d['sizes']]
        if 'mesh' in d:
            n = int(d['verts']); v = np.frombuffer(b[0], np.float32).reshape(-1, 3); no = np.frombuffer(b[1], np.float32).reshape(-1, 3); ix = np.frombuffer(b[2], np.int32).reshape(-1, 3)
            c = np.tile(np.array(d['color'], np.float32), (n, 1))
            if b[3]: c = c * np.frombuffer(b[3], np.float32).reshape(-1, 3)
            bo = np.frombuffer(b[4], np.int32).reshape(n, -1) if b[4] else None; we = np.frombuffer(b[5], np.float32).reshape(n, -1) if b[5] else None
            meshes.setdefault(int(d['mesh']), []).append((v, no, ix, c, bo, we, d['glow']))
        else: pics.append((d, b))
    return meshes, pics
def world(meshes, d, b):
    P, N, C, T, G = [], [], [], [], []; base = 0
    for (n, how), raw in zip(d['items'], b):
        M = np.frombuffer(raw, np.float32).reshape(-1, 4, 3)
        for v, no, ix, c, bo, we, glow in meshes[int(n)]:
            sets = []
            if how == 'skin' and bo is not None:
                A = np.einsum('ij,ijkl->ikl', we, M[bo]); p = np.einsum('ij,ijk->ik', v, A[:, :3]) + A[:, 3]; sets = [(p, np.einsum('ij,ijk->ik', no, A[:, :3]))]
            else: sets = [(v @ m[:3] + m[3], no @ m[:3]) for m in M]
            for p, q in sets: P.append(p); N.append(q); C.append(c); T.append(ix + base); G.append(np.full(len(p), glow)); base += len(p)
    if not P: # nothing of them is shown: one crumb far below the floor
        P, N, C, T, G = [np.full((3, 3), -99, np.float32)], [np.ones((3, 3), np.float32)], [np.zeros((3, 3), np.float32)], [np.array([[0, 1, 2]], np.int32)], [np.full(3, False)]
    return tuple(np.concatenate(x) for x in (P, N, C, T, G))
def draw(w, cam, W, H, mark=''):
    P, N, C, T, G = w; a = np.array(cam['at']).reshape(4, 3); R, o = a[:3], a[3]; f = H / 2 / np.tan(np.radians(cam['fov']) / 2)
    q = (P - o) @ R.T; z = -q[:, 2]; ok = z > .06; zz = np.maximum(z, .06); sx = W / 2 + q[:, 0] / zz * f; sy = H / 2 - q[:, 1] / zz * f
    # floor
    yy, xx = np.mgrid[0:H, 0:W]; ray = np.stack([(xx - W / 2 + .5) / f, -(yy - H / 2 + .5) / f, -np.ones((H, W))], -1) @ R; t = np.where(ray[..., 1] < -1e-4, -o[1] / np.minimum(ray[..., 1], -1e-4), 1e9)
    g = np.abs(np.mod(np.stack([o[0] + ray[..., 0] * t, o[2] + ray[..., 2] * t], -1) * 2, 1) - .5).max(-1); far = np.clip(t / 26, 0, 1)[..., None]
    img = np.where((t < 1e8)[..., None], np.where((g > .47)[..., None], [.36, .5, .5], [.2, .3, .3]) * (1 - far) + np.array([.14, .29, .3]) * far, [.14, .29, .3]); depth = np.where(t < 1e8, t, 1e9)
    # shadow blob: the points of the figure pressed onto the floor along the light
    s = P - SUN * (P[:, 1:2] / SUN[1]); s = s[P[:, 1] > 0]; k = (s - o) @ R.T; kz = -k[:, 2]; m = kz > .1; ix = (W / 2 + k[m, 0] / kz[m] * f).astype(int); iy = (H / 2 - k[m, 1] / kz[m] * f).astype(int); m = (ix >= 0) & (ix < W - 1) & (iy >= 0) & (iy < H - 1)
    sh = np.zeros((H, W), bool); sh[iy[m], ix[m]] = True; sh[iy[m], ix[m] + 1] = True; img[sh & (t < 1e8)] *= .55
    good = ok[T].all(1); T = T[good]; X, Y = sx[T], sy[T]; ar = ((X[:, 1] - X[:, 0]) * (Y[:, 2] - Y[:, 0]) - (X[:, 2] - X[:, 0]) * (Y[:, 1] - Y[:, 0])) / 2
    on = (X.max(1) > 0) & (X.min(1) < W) & (Y.max(1) > 0) & (Y.min(1) < H); T, ar = T[on], np.abs(ar[on]); n = np.clip(np.ceil(ar * 2.6), 1, 5000).astype(int); r = np.repeat(np.arange(len(T)), n)
    i = np.arange(len(r)); u = np.mod(i * .7548776662, 1); v = np.mod(i * .5698402910, 1); fl = u + v > 1; u[fl], v[fl] = 1 - u[fl], 1 - v[fl]; B = np.stack([1 - u - v, u, v], 1)
    F = T[r]; px = (sx[F] * B).sum(1); py = (sy[F] * B).sum(1); pz = (z[F] * B).sum(1); nn = np.einsum('ijk,ij->ik', N[F], B); co = np.einsum('ijk,ij->ik', C[F], B); gl = G[F[:, 0]]
    ix, iy = px.astype(int), py.astype(int); m = (ix >= 0) & (ix < W) & (iy >= 0) & (iy < H) & (px >= 0) & (py >= 0); ix, iy, pz, nn, co, gl = ix[m], iy[m], pz[m], nn[m], co[m], gl[m]
    nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-6); lit = nn @ SUN > .12; col = np.where(gl[:, None], co * 1.3, np.where(lit[:, None], co * 1.05, co * [.42, .44, .60])) ** (1 / 1.6)
    od = np.argsort(-pz, kind='stable'); iy, ix, pz, col = iy[od], ix[od], pz[od], col[od]; hid = pz > depth[iy, ix] + .03; iy, ix, col = iy[~hid], ix[~hid], col[~hid]; img[iy, ix] = col
    im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8))
    if mark: ImageDraw.Draw(im).text((4, 3), mark, fill=(255, 255, 255))
    return np.asarray(im)
def strip(job):
    path, folder, name, move, ids, cols, W, H = job; meshes, pics = read(path); rows = []; names = list(pics[ids[0]][0]['cameras'])
    cells = {c: [] for c in names}
    for i in ids:
        w = world(meshes, *pics[i])
        for c in names: cells[c].append(draw(w, pics[i][0]['cameras'][c], W, H, pics[i][0]['mark']))
    n = (len(ids) + cols - 1) // cols; blank = np.zeros((H, W, 3), np.uint8); out = []
    for r in range(n):
        for c in names: q = cells[c][r * cols:(r + 1) * cols]; out.append(np.concatenate(q + [blank] * (cols - len(q)), 1))
    p = os.path.join(folder, f'{name}-{move}.jpg'); Image.fromarray(np.concatenate(out, 0)).save(p, quality=88); return p
if __name__ == '__main__':
    path, folder, name = sys.argv[1:4]; cols = int(sys.argv[4]) if len(sys.argv) > 4 else 8; W, H = map(int, (sys.argv[5] if len(sys.argv) > 5 else '230x290').split('x')); os.makedirs(folder, exist_ok=True)
    _, pics = read(path); moves = {}
    for i, (d, _b) in enumerate(pics): moves.setdefault(d['picture'], []).append(i)
    with ProcessPoolExecutor(2) as ex:
        for p in ex.map(strip, [(path, folder, name, m, ids, cols, W, H) for m, ids in moves.items()]): pass
    print('strips:', ' '.join(moves))
