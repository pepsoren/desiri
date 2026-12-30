"""What a camera meets, without the game: python tools/ring/holes.py shot <out.jpg> x,y,z,yaw,pitch [...]   (z of the feet, as the walk tool writes it)
Rock is grey; the BACK of a face is red and open air magenta: both show at once where a skin does not close. `sweep` goes over the whole map at eye height and lists where that happens."""
from which import *; import pickle, numpy as np
from finish import scene
SKIP = ('leaf', 'cloth', 'crew', 'water', 'glow', 'mud'); COL = dict(rock=(.72, .70, .66), hewn=(.86, .80, .68), sand=(.62, .58, .46), dirt=(.5, .45, .36), concrete=(.55, .58, .60), road=(.4, .42, .42), wood=(.5, .36, .22), meadow=(.4, .5, .3), leaf=(.25, .42, .2), leaf2=(.35, .5, .25), void=(.1, .1, .1), metal=(.4, .45, .5))
def load(skip=()):
    B = pickle.load(open(HERE + '/out/bag.pkl', 'rb')); T, M, K = [], [], []
    for (m, f), (V, N, C, F, n) in B.items():
        k = m.split('@')[0]
        if k in skip: continue
        t = np.concatenate(V)[np.concatenate(F)].astype(np.float32); w = m.endswith('@w'); e = m.endswith('@e')
        for s in ([1, 1, 1],) * (not e) + ([-1, 1, -1],) * (not w): T.append(t * np.float32(s)); M += [m] * len(t); K.append(np.full(len(t), k in SKIP))
    return np.concatenate(T), np.array(M), np.concatenate(K)
def rays(yaw, pitch, w, h, fov):
    y, p = np.radians([yaw, pitch]); f = np.array([-np.sin(y) * np.cos(p), np.sin(p), -np.cos(y) * np.cos(p)]); r = np.array([np.cos(y), 0, -np.sin(y)]); u = np.cross(r, f); t = np.tan(np.radians(fov) / 2); X, Y = np.meshgrid((np.arange(w) + .5) / w * 2 - 1, 1 - (np.arange(h) + .5) / h * 2); D = f + X[..., None] * r * t * w / h + Y[..., None] * u * t; return (D / np.linalg.norm(D, axis=-1, keepdims=True)).reshape(-1, 3).astype(np.float32)
def look(T, M, K, p, yaw, pitch, w=960, h=540, fov=70):
    D = rays(yaw, pitch, w, h, fov); o = np.tile(np.float32(p), (len(D), 1)); q = scene(T).run(o, D, output=1); g = q['geomID'] >= 0; i = np.where(g, q['primID'], 0); n = np.cross(T[i, 1] - T[i, 0], T[i, 2] - T[i, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True).clip(1e-12); s = (n * D).sum(1); back = g & (s > 0) & ~K[i]
    C = np.array([COL.get(m.split('@')[0], (.6, .6, .6)) for m in M[i]]) * (.35 + .65 * np.clip(abs(s) * .5 + (n @ [.3, .8, .5]) * .5, 0, 1))[:, None]; C[back] = (1, .05, .05); C[~g] = (1, .2, 1); return (np.clip(C, 0, 1) * 255).astype(np.uint8).reshape(h, w, 3), q['tfar'].reshape(h, w), back.reshape(h, w), ~g.reshape(h, w)
if __name__ == '__main__':
    from PIL import Image
    T, M, K = load()
    if sys.argv[1] == 'shot':
        I = []
        for a in sys.argv[3:]: x, y, z, yaw, pitch = map(float, a.split(',')); I.append(look(T, M, K, (x, y + 1.62, z), yaw, pitch)[0])
        while len(I) % 2 and len(I) > 1: I.append(I[0] * 0)
        n = 2 if len(I) > 1 else 1; Image.fromarray(np.concatenate([np.concatenate(I[k:k + n], 1) for k in range(0, len(I), n)])).save(sys.argv[2], quality=88)
