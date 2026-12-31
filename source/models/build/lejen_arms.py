"""Lejen's own three arms, for his own eyes: hands with joints in every finger. `third`: the ash-pale one with black fingers and tally marks. `own`: the ordinary right one in the jacket's sleeve (the left is its mirror).
Writes the parts in the arm's own frame L (d to the fingers, s to the thumb, n out of the back of the hand) to out/lejen_arms/<which>.npz; build/lejen_grip.py closes the hands and poses them.
Run: $B -b -t 1 --factory-startup -P build/lejen_arms.py -- third|own"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fingered import *
C_ = dict(ash='b4acae', ashd='857d86', soot='2b272d', sootl='3a353c', ink='35313b', skin='b28366', nail='c79a80', nailb='3d3840', jack='51433f', jackd='3b2f2d', leather='33282a', thread='bfb08a')
bpy.ops.wm.read_factory_settings(use_empty=True); M = {k: mat('lja_' + k, v) for k, v in C_.items()}
CURL = (7, 14, 13)
def make_arm(third):
    if third: SH, EL, WR, HD, HS, K = V3((.128, -.012, 1.347)), V3((.318, -.082, 1.115)), V3((.392, .030, .793)), (.09, .16, -.98), (-.42, .90, .10), .74
    else: SH, EL, WR, HD, HS, K = V3((.196, -.022, 1.577)), V3((.350, -.048, 1.337)), V3((.482, .034, 1.111)), (.235, .070, -.968), (-.45, .88, .05), .68
    t = .94 if third else 1.0
    FING = [chain((.134, .0560, .005), .080, (.0760, .0490, .0390), CURL), chain((.141, .0170, .009), .016, (.0850, .0560, .0410), CURL), chain((.135, -.0215, .007), -.050, (.0790, .0520, .0390), CURL), chain((.120, -.0570, .000), -.125, (.0610, .0410, .0340), CURL)]
    RAD = [tuple(r * t for r in q) for q in ((.0184, .0168, .0148, .0118), (.0190, .0172, .0152, .0120), (.0182, .0165, .0144, .0116), (.0162, .0146, .0126, .0104))]
    TH = [(.022, .038, -.016), (.080, .083, -.036), (.131, .114, -.047), (.172, .131, -.055)]
    return Arm(SH, EL, WR, unit(unit(HD) * .6 + unit(WR - EL) * .4), HS, K, FING, RAD, TH, tuple(r * t for r in (.0262, .0200, .0172, .0136)))
def limb(A, third, extra=0.0):
    e_, s_ = V3(A.e_), V3(A.sh_); far = e_ * .68; top = s_ + unit(s_ - e_) * .02
    r = (.0505, .0475, .0375, .0365, .0425, .0245) if third else (.0560, .0520, .0440, .0430, .0420, .0290)
    def f(g):
        C = lambda a, b, ra, rb: g.cone(tuple(a), tuple(b), ra + extra, rb + extra); u = unit(e_ - s_)
        h = U(.018, C(top, s_ * .5 + e_ * .5, r[0], r[1]), C(s_ * .55 + e_ * .45, e_, r[1], r[2]), C(e_, far, r[3], r[4]), C(far, V3((0, 0, 0)), r[4], r[5]))
        if third: q = unit(np.cross(e_, (0, 0, 1))); h = U(.014, h, g.ball(tuple(e_ + V3((0, 0, .006))), (.030, .027, .028))); h = U(.014, h, C(e_ * .92 + q * .010, e_ * .55 + q * .006, .030, .024))
        return h
    return f
if __name__ == '__main__':
    third = sys.argv[-1] == 'third'; A = make_arm(third); K = A.K; e_, s_ = V3(A.e_), V3(A.sh_); ax = unit(-e_)
    CAVITY[0] = .6; g = Grid((-.110, -.080, -.075), (.265, .115, .065), .0019); fore = limb(A, third)(g); f = A.hand(g, fore, palm=.95); box = [e_, s_, V3((0, 0, 0))]; g2 = Grid(np.minimum.reduce(box) - .095, np.maximum.reduce(box) + .095, .0044)
    x, y, z = g.x / K, g.y / K, g.z / K
    if third:
        T0, T1 = V3(A.THUMB[1]), V3(A.THUMB[3]); tu = unit(T1 - T0); along_t = (x - T0[0]) * tu[0] + (y - T0[1]) * tu[1] + (z - T0[2]) * tu[2]; off = np.sqrt(np.maximum((x - T0[0])**2 + (y - T0[1])**2 + (z - T0[2])**2 - along_t**2, 0))
        wob = .0045 * np.sin(y * 150 + z * 60) + .003 * np.sin(y * 330 + 1); fingers = (.137 + wob) - x; thumb = np.maximum((.012 + .004 * np.sin(z * 260)) - along_t, off - .034); clean = np.minimum(fingers, thumb) * K          # below 0: black from powder
        A.take(shape('Hand', g, I(.0003, f, -clean, -(g.x + .085)), M['ash'], 6500)); A.take(shape('Black', g, I(.0003, f - .0002, clean), M['soot'], 8500))
        for q in A.nails(g, f, M['nailb'], 90): A.take(q)
        fa = limb(A, True)(g2); fa_ = I(.001, fa, g2.x + .082); A.take(shape('Arm', g2, fa_, M['ash'], 3600, (blur(fa, 2), .8 + 0 * fa)))
        o1 = V3((0, 0, 1)); o1 = unit(o1 - ax * (o1 @ ax)); o2 = np.cross(ax, o1); LN = np.linalg.norm(e_); inn = unit(o1 * .80 + o2 * .60 * np.sign(o2[1]))                                   # tally marks: on the side of the forearm that faces him
        in2 = np.cross(ax, inn)
        for r in range(5):
            c = e_ * (1 - (.24 + .115 * r))
            for i in range(4): p = c + inn * .06 + in2 * (i - 1.5) * .0078; A.take(stroke(f'T{r}{i}', g2, fa, [p - ax * .0125, p + ax * .0125], .0034, M['ink'], .0010, 6, 0, .7))
            if r < 4: p = c + inn * .06; A.take(stroke(f'X{r}', g2, fa, [p - in2 * .0185 + ax * .010, p + in2 * .0185 - ax * .010], .0034, M['ink'], .0013, 9, 0, .7))
        e3 = unit(np.cross(ax, (0, 1, 0))); e4 = np.cross(ax, e3); wr_ = [-ax * (.060 - .040 * k / 34) + (e3 * math.cos(k / 34 * 4.4 * math.pi) + e4 * math.sin(k / 34 * 4.4 * math.pi)) * .040 for k in range(35)]
        A.take(band('Wrap', g, f, wr_, .017, .0036, M['leather'], False, 0, .0008), how=A.sleeve)
    else:
        A.take(shape('Hand', g, I(.0005, f, -(g.x + .070)), M['skin'], 11500))
        for q in A.nails(g, f, M['nail'], 100): A.take(q)
        cuff = -ax * .046; fs = limb(A, False, .0075)(g2); t2 = g2.x * ax[0] + g2.y * ax[1] + g2.z * ax[2]; rr = np.sqrt(np.maximum(g2.x**2 + g2.y**2 + g2.z**2 - t2**2, 0))
        fold = .0022 * np.sin((t2 + .32) * 120 + 2 * np.arctan2(g2.z, g2.y)) * np.exp(-((t2 + np.linalg.norm(e_)) / .07)**2); fs = fs - fold
        A.take(shape('Sleeve', g2, I(.002, fs, t2 + .085, -(fs + .010)), M['jack'], 3600), how=A.sleeve)
        g3 = Grid((-.135, -.075, -.075), (-.020, .075, .075), .0026); t3 = g3.x * ax[0] + g3.y * ax[1] + g3.z * ax[2]; fc = g3.cone(tuple(-ax * .12), tuple(-ax * .03), .0530, .0480)
        A.take(shape('Cuff', g3, I(.0025, fc, t3 + .040, -(t3 + .098), -(fc + .0085)), M['jackd'], 2200), how=A.sleeve)
        e3 = unit(np.cross(ax, (0, 1, 0))); e4 = np.cross(ax, e3)
        for q, n in ((-.049, 22), (-.089, 23)):
            for i in range(n): a = [-ax * -q + (e3 * math.cos(k) + e4 * math.sin(k)) * .06 for k in (2 * math.pi * (i - .30) / n, 2 * math.pi * i / n, 2 * math.pi * (i + .30) / n)]; A.take(stroke(f'S{q}{i}', g3, fc, a, .0030, M['thread'], .0008, 4, 0, .7), how=A.sleeve)
    to = os.path.join(HERE, '..', 'out', 'lejen_arms'); os.makedirs(to, exist_ok=True); P, N, T, C, W = [], [], [], [], []; b = 0
    for p, n, t, c, w, *_ in A.parts: P.append((p - A.WR) @ A.R3); N.append(n @ A.R3); T.append(t + b); b += len(p); C.append(c); W.append(w)
    np.savez(os.path.join(to, sys.argv[-1] + '.npz'), P=np.concatenate(P), N=np.concatenate(N), T=np.concatenate(T), C=np.concatenate(C), W=np.concatenate(W), FM=np.array(A.FM), TM=np.array(A.TM), RAD=np.array(A.RAD) * K, TRAD=np.array(A.TRAD) * K, e=e_, s=s_, K=K, det=np.linalg.det(A.R3))
    print('ARMS', sys.argv[-1], sum(len(t) for t in T), 'triangles')
