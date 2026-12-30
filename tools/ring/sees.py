"""sees.py : why two places see each other. Follows a line of sight through the plan and prints how near it comes to what could stop it."""
from which import *; from layout import *
P.build(log=lambda *a: 0)
def line(a, b, n=400):
    a, b = V3(*a) + [0, 1.62, 0], V3(*b) + [0, 1.4, 0]; out = []
    for t in np.linspace(0, 1, n):
        q = a + (b - a) * t; h = P.height(q[0], q[2], under=q[1] + 6); out.append((q, q[1] - (h if h is not None else -9)))
    low = sorted((o for o in out if np.hypot(*(o[0] - a)[[0, 2]]) > 4 and np.hypot(*(o[0] - b)[[0, 2]]) > 4), key=lambda o: o[1])[:1]; mid = [o for o in out if abs(o[0][0]) < 8][::4]
    print('line', a.round(1), b.round(1)); [print('   x %.1f z %.1f y %.2f over what is there by %.2f' % (*o[0][[0, 2]], o[0][1], o[1])) for o in low + mid]
line((-53.8, 3.4, -29.8), (76.8, .4, -8.2)); line((-69.8, 0, 12.2), (61.8, 3.4, 26.2)); line((-59.8, 3.4, -23.8), (60.2, -2, -18.8))
