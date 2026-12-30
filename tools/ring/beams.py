"""Where light really falls through the dust: feet of sunbeams that nothing stands in the way of, with shade beside them, on both halves.
python tools/ring/beams.py [how many]; MAP=<key>. Prints the list for SHAFTS in map/<key>/look.gd; needs solid.bin of a build."""
from which import *; from layout import *; import re, export; from finish import scene
def main():
    n_ = int(sys.argv[1]) if len(sys.argv) > 1 else 12; P.build(log=lambda *a: 0); root = os.path.dirname(os.path.abspath(__file__)) + f'/../../map/{INFO["key"]}/'; s = open(root + 'look.gd').read()
    p, y = np.radians([float(v) for v in re.search(r'SUN_TURN := Vector3\(([-\d.]+), ([-\d.]+)', s).groups()]); sun = np.float32([np.sin(y) * np.cos(p), -np.sin(p), np.cos(y) * np.cos(p)])
    T = np.fromfile(root + 'solid.bin', np.float32).reshape(-1, 3, 3); sc = scene(T); r = np.random.default_rng(3); out = []
    x0, z0, w, h = INFO['box']; a = np.arange(8) * np.pi / 4; u = np.cross(sun, [0, 1, 0]); u /= np.linalg.norm(u); v = np.cross(u, sun)
    def lit(c, rad): o = np.float32([c + u * np.cos(q) * rad + v * np.sin(q) * rad for q in a] if rad else [c]) + sun * .3; o += sun * ((c[1] + .1 - o[:, 1]) / sun[1]).clip(0)[:, None]; t = sc.run(o, np.tile(sun, (len(o), 1)), output=1)['tfar']; return (np.minimum(t, 60) > 16.5).mean(), (t > 60).mean()
    for _ in range(5000):
        q = V3(r.uniform(x0, x0 + w), r.uniform(z0, z0 + h)); e = -1 if q[0] > 0 else 1; g = P.height(*(q * e), under=8)
        if g is None or g > 5.5: continue
        wide = r.uniform(1.8, 3.2); c = np.array([q[0], g + .1, q[1]]); free = min(lit(c, wide * .5)[0], lit(c, 0)[0], lit(c, wide * .28)[0])
        if free < 1: continue
        shade = 1 - lit(c, wide * .5 + 1.6)[0]; far = lit(c, 0)[1]
        out.append((shade + .3 * far, q[0], g, q[1], wide))
    out.sort(reverse=True); keep = []
    for k in out:
        if k[0] > .7 and all(np.hypot(k[1] - m[1], k[3] - m[3]) > 13 for m in keep) and sum((k[1] > 0) == (m[1] > 0) for m in keep) < n_ / 2: keep.append(k)
        if len(keep) == n_: break
    print(len(out), 'clear;', ', '.join(f'Vector4({k[1]:.1f}, {k[2]:.1f}, {k[3]:.1f}, {k[4]:.1f})' for k in keep)); print([round(k[0], 2) for k in keep])
if __name__ == '__main__': main()
