"""python tour_path.py <file.json>    the way a camera walks through the whole map: out over the terrace, over the island, home through the metro, and up the alley. For tests/look/tour.gd"""
from layout import *; import sys, json
P.build(log=lambda *a: 0)
def bend(q, h):                                                    # round the cart, which stands in the middle
    q = np.array(q); m = np.hypot(*q); w = np.clip(1 - m / 11, 0, 1); q = q + V3(-4.6, 0) * w * w * (3 - 2 * w); return q, h
pts = [bend(q, h) for q, h in zip(RN.p[::-1], RN.h[::-1])] + [bend(q, h) for q, h in zip(RS.p, RS.h)]
pts += [(np.array(q), HOME) for q in smooth([(-72.4, .6), (-75.2, 1.4), (-76.6, -.6), (-74.8, -3.0), (-71.4, -4.8), (-68.4, -4.9), (-66.2, -4.0), (-64, -2.7)])]
pts += [(np.array(q), MID) for q in smooth([(-64, -2.7), (-60, -2.9), (-52, -4.6), (-42, -5.4), (-33, -5.8), (-27, -6.0), (-23.6, -4.4), (-23.0, -1.8)])]
q = np.array([a for a, _ in pts]); h = np.array([b for _, b in pts]); L = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]; keep = np.r_[True, np.diff(L) > 1e-6]; d = np.arange(0, L[-1], .25)
q = np.c_[[np.interp(d, L[keep], q[keep, i]) for i in (0, 1)]].T; h = np.interp(d, L[keep], h[keep])
y = []
for (a, b), g in zip(q, h): k = P.height(a, b, under=g + 1.2); y.append(g if k is None else k)
k = np.exp(-.5 * (np.arange(-8, 9) / 3.) ** 2); k /= k.sum(); f = lambda v: np.convolve(np.pad(v, 8, 'edge'), k, 'valid')
y = f(np.array(y)); q = np.c_[f(q[:, 0]), f(q[:, 1])]; print(len(d), 'points', round(d[-1]), 'm, height', y.min().round(1), y.max().round(1))
json.dump([[round(float(v), 3) for v in (a, c, b)] for (a, b), c in zip(q, y)], open(sys.argv[1], 'w'))
