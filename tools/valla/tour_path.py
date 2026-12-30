"""python tour_path.py <file.json>   (MAP=valla)  the way a camera walks through half of Valla: out of the camp over the bridge, the garden, the middle, home through the gorge, down the burrow and out through the rooms in the rock. For tests/look/tour.gd"""
import sys, json, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.append(os.path.dirname(os.path.abspath(__file__)) + '/../ring')
from layout import *
P.build(log=lambda *a: 0)
def bend(q): q = np.array(q, float); m = np.hypot(*q); w = np.clip(1 - m / 11, 0, 1); return q + V3(-4.8, 0) * w * w * (3 - 2 * w)      # round the cart, which stands in the middle
w = lambda f, a, b: [(tuple(f.pt(s)), float(np.interp(s, f.cum, f.h))) for s in np.arange(a, b, .5 if b > a else -.5)]
pts = w(over, over.cum[-1] - .5, .5) + w(under, .5, under.cum[-1] - 2)
B = [(x, y, h) for x, y, h in BURROW_]; N = [(x, y, h) for x, y, h in NORTH_][::-1]
if np.hypot(*(np.array(B[0][:2]) - pts[-1][0])) > np.hypot(*(np.array(B[-1][:2]) - pts[-1][0])): B = B[::-1]
N = [n for n in N if n[1] < -23.5 and n[0] < -29.5]
B = B + [(-48.2, -13.5, B[-1][2]), (-47.1, -17, B[-1][2]), (-47.0, -21, B[-1][2]), (-47.9, -23.2, B[-1][2])]                              # between the pillar and the cliff
print('burrow', B, 'north', N, 'end', pts[-1])
pts += [((x, y), h) for x, y, h in B] + [((x, y), h) for x, y, h in N] + [((-27.5, -25.2), 0.), ((-26.4, -23.5), 0.), ((-26.1, -21.2), 0.), ((-23.6, -18.8), 0.), ((-19, -14.5), 0.), ((-12.5, -9), 0.)]
q = np.array([bend(a) for a, _ in pts]); h = np.array([b for _, b in pts])
s = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]; keep = np.r_[True, np.diff(s) > 1e-6]; d = np.arange(0, s[-1], .25)
q = np.c_[[np.interp(d, s[keep], q[keep, i]) for i in (0, 1)]].T; h = np.interp(d, s[keep], h[keep])
def soft(v, r): k = np.exp(-.5 * (np.arange(-3 * r, 3 * r + 1) / r) ** 2); return np.convolve(np.pad(v, 3 * r, 'edge'), k / k.sum(), 'valid')
q = np.c_[soft(q[:, 0], 6), soft(q[:, 1], 6)]; y = []
for (a, b), g in zip(q, h): k = P.height(a, b, under=g + 1.2); y.append(g if k is None else k)
y = soft(np.array(y, float), 4); print(len(d), 'points', round(d[-1]), 'm, height', y.min().round(1), y.max().round(1))
json.dump([[round(float(v), 3) for v in (a, c, b)] for (a, b), c in zip(q, y)], open(sys.argv[1], 'w'))
