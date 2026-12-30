"""python walk_views.py [every metres]    places to look from on foot: along both cart ways, both directions, and the lanes. For light.gd --free"""
from which import *; from layout import *
P.build(log=lambda *a: 0); step = float(sys.argv[1]) if len(sys.argv) > 1 else 9; out = []
def eye(q, d, name): h = P.height(*q, under=name); return f'{q[0]:.2f},{h + 1.62:.2f},{q[1]:.2f},{np.degrees(np.arctan2(-d[0], -d[1])):.0f},1'
which = sys.argv[2] if len(sys.argv) > 2 else 'RN+'
if which[:2] in ('RN', 'RS'):
    f = dict(zip(('RN', 'RS'), INFO['ways']))[which[:2]]
    for s in np.arange(3, f.cum[-1] - 3, step):
        q = f.pt(s); d = unit(f.pt(min(s + 6, f.cum[-1])) - q); o = V3(-d[1], d[0]) * 1.6
        out.append(eye(q + o, d if which[2] == '+' else -unit(q - f.pt(max(s - 6, 0))), np.interp(s, f.cum, f.h) + .6))
else:
    for x, y, u, a in [(-26, -8, 9, 200), (-26, 6, 9, -20), (-34.6, 3, 2, 80), (-44, -2, 9, 80), (-44, -7.4, 9, 90), (-50, -4, 9, 200), (-56, 1, 9, 180), (-14, -13, 0, 230), (-14, 12, 0, 20), (-36, -4, 9, 90), (-52, 25, 9, -50), (-51, 34, 1, 0), (-50, -41, 9, 90), (-65, -34, 9, 180)]: h = P.height(x, y, under=u); h is None or out.append(f'{x},{h + 1.62:.2f},{y},{a},2')
print(';'.join(out))
