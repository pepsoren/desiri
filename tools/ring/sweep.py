"""python tools/ring/sweep.py [places] [seed]    looks round from many places a person can stand (and some a jump higher) for faces seen from behind and thin slits of open air; prints where, worst first. MAP=<key>. Run build.py (or build.py shapes) before it"""
import os; os.environ.update(OMP_NUM_THREADS='1', OPENBLAS_NUM_THREADS='1')
import sys, numpy as np, time
A_ = sys.argv[1:]; from holes import *; from layout import *; import multiprocessing as mp
from scipy.ndimage import binary_opening, label
W, H_, FOV = 320, 240, 90
def places(n, seed):
    r = np.random.default_rng(seed); F = [(f, c) for f, c in P.faces if c and f.area > .02]; a = np.array([f.area for f, _ in F]); out = []
    while len(out) < n:
        f, c = F[r.choice(len(F), p=a / a.sum())]; q = np.array([f.representative_point().coords[0]]); hs = [float(k[1](q)[0]) for k in c]; tops = [(h, min([float(k[0](q)[0]) for k in c if k[0] is not None and float(k[0](q)[0]) > h + .1], default=99)) for h in hs]; tops = [(h, over_) for h, over_ in tops if h < 5.2 and over_ - h > 2.1]
        if tops: h, over_ = tops[r.integers(len(tops))]; out.append((q[0, 0], min(h + 1.62 + (1.3 if r.random() < .2 else 0), over_ - .3), q[0, 1], 1 if r.random() < .5 else -1, r.uniform(0, 90)))
    if hasattr(globals().get('PASS'), 'cum'): out += [(*V3(PASS.pt(d)[0], float(np.interp(d, PASS.cum, PASS.h)) + 1.62, PASS.pt(d)[1]), 1, 20.) for d in np.arange(1.5, PASS.cum[-1] - 1, 3.)]
    return out
def one(p):
    x, y, z, s, yaw = p; o = np.array([x * s, y, z * s]); out = []
    for k in range(4):
        for pitch in (-4, 40):
            im, t, back, sky = look(T, M, K, o, yaw + 90 * k, pitch, W, H_, FOV); thin = sky & ~binary_opening(np.pad(sky, 4, 'edge'), np.ones((5, 5)))[4:-4, 4:-4]
            if not (back | thin).any(): continue
            D = rays(yaw + 90 * k, pitch, W, H_, FOV).reshape(H_, W, 3)
            for bad, kind in ((back, 'back'), (thin, 'air')):
                L, n = label(bad, np.ones((3, 3)))
                for i in range(1, n + 1):
                    m = L == i; a = int(m.sum())
                    if a < 5: continue
                    v, u = np.argwhere(m)[a // 2]; d = t[v, u] if kind == 'back' else np.min(t[max(v - 5, 0):v + 6, max(u - 5, 0):u + 6]); q = o + D[v, u] * min(d, 200); what = '' if kind == 'air' else M[scene(T).run(np.float32([o]), np.float32([D[v, u]]), output=1)['primID'][0]]
                    out.append((a, kind, what, q, d, ','.join(str(round(float(v), 2)) for v in (o[0], y - 1.62, o[2], yaw + 90 * k, pitch))))
    return out
if __name__ == '__main__':
    t0 = time.time(); P.build(log=lambda *a: 0); T, M, K = load(('metal', 'glow', 'leaf', 'crewleaf', 'cloth', 'crew', 'wood')); scene(T); n = int(A_[0]) if A_ else 60; pts = places(n, int(A_[1]) if len(A_) > 1 else 1); by = {}
    with mp.get_context('fork').Pool(3) as p: R = [q for l in p.imap_unordered(one, pts, 2) for q in l]
    for a, kind, what, q, d, cam in R:
        c = q if q[0] < 0 else q * [-1, 1, -1]; key = tuple((c / 1.6).round().astype(int)); e = by.setdefault(key, [0, 0, 0, None]); e[0] += a; e[1] += 1
        if a > e[2]: e[2:] = [a, (kind, what, q.round(1).tolist(), f'{d:.1f} m', cam)]
    L = sorted(by.values(), key=lambda e: -e[0]); print(len(pts), 'places,', len(L), 'spots', round(time.time() - t0), 's'); [print(e[0], 'px in', e[1], 'views', *e[3]) for e in L[:30]]
