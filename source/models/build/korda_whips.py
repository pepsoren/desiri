"""The tape that has torn loose on Korda's far side: where each strip runs while the arms are in the model's own pose, and the bone it starts from."""
WHIPS = dict(
    whipA=('forearmR', [(.560, .050, 1.120), (.720, .130, 1.080), (.930, .170, 1.200), (1.080, .080, 1.440), (1.040, -.060, 1.700), (.860, -.080, 1.830), (.700, .020, 1.760)]),
    whipB=('forearmL', [(-.520, .040, 1.170), (-.680, .150, 1.080), (-.860, .230, .980), (-1.000, .220, .820), (-1.080, .060, .900), (-1.060, -.060, 1.120), (-.900, .000, 1.220)]),
    whipC=('chest', [(.240, -.300, 1.740), (.360, -.420, 1.900), (.560, -.540, 2.010), (.800, -.520, 1.940), (.930, -.400, 1.740), (.880, -.260, 1.560)]),
    whipD=('chest', [(-.230, -.320, 1.480), (-.400, -.480, 1.260), (-.620, -.520, .960), (-.660, -.300, .660), (-.460, .020, .470), (-.140, .280, .420), (.200, .360, .500)]))
def curve(P, n):
    import numpy as np
    P = [np.array(p, float) for p in P]
    for _ in range(3): P = [P[0]] + [v for a, b in zip(P, P[1:]) for v in (a * .75 + b * .25, a * .25 + b * .75)] + [P[-1]]
    d = np.r_[0, np.cumsum([np.linalg.norm(b - a) for a, b in zip(P, P[1:])])]; A = np.array(P); return np.stack([np.interp(np.linspace(0, d[-1], n), d, A[:, k]) for k in range(3)], 1)
