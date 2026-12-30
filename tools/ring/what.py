"""python what.py <view of light.gd> u,v ...    what is drawn at these places of a picture (0-1 from the top left): material, where, and what the plan has there"""
from seen import *; import re
P.build(log=lambda *a: 0)
FREE = ',' in sys.argv[1]
s = open(GAME + '../../tests/look/light.gd').read(); s = s[s.index(f'"{os.environ.get("MAP", "ring")}": {{'):]; m = None if FREE else re.search(rf'"{sys.argv[1]}": \[Vector3\(([^)]*)\), Vector3\(([^)]*)\), ([\d.]+)', s); a, b = (None, None) if FREE else (np.array([float(q) for q in m[i].split(',')]) for i in (1, 2)); f = np.tan(np.radians(float(m[3]) / 2)) if m else 0
if FREE: q = [float(v) for v in sys.argv[1].split(',')]; a = np.array(q[:3]); y_, p_ = np.radians(q[3]), np.radians(q[4]); b = a + [-np.sin(y_) * np.cos(p_), np.sin(p_), -np.cos(y_) * np.cos(p_)]; f = np.tan(np.radians(36))
z = (b - a) / np.linalg.norm(b - a); x = np.cross(z, [0, 1, 0]); x /= np.linalg.norm(x); y = np.cross(x, z); T, part, name = load(); n = len(T); V = scene(np.r_[T, T * TURN])
for w in sys.argv[2:]:
    u, v = (float(q) for q in w.split(',')); d = z + x * (2 * u - 1) * f * 16 / 9 + y * (1 - 2 * v) * f; d /= np.linalg.norm(d); p, t = cast(V, a[None], d[None]); q = a + d * t[0]
    if p[0] < 0: print(w, 'sky'); continue
    h = q if p[0] < n else q * TURN; near = sorted((round(float(G.LineString(k['p']).distance(G.Point(h[0], h[2]))), 2), k['op']['side'], k['op']['tag'], k['hi'].round(1).tolist()) for k in P.walls if len(k['p']) > 1 and np.hypot(*(k['p'][1] - k['p'][0])) > 1e-3)[:2]; print(w, name[part[p[0] % n]], h.round(1).tolist(), f'{t[0]:.1f} m', near, 'front %.1f' % min(G.Point(h[0], h[2]).distance(G.LineString([k['o'] - k['t'] * k['w'] / 2, k['o'] + k['t'] * k['w'] / 2])) for k in FRONTS) if 'FRONTS' in globals() else '')
