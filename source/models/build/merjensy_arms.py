"""Merjensy's own arms, for his own eyes: the pipes, wheels and cuffs of merjensy.py at a finer grain, and the hand with a hinge in every joint.
build/own_arms.sh merjensy <checkout>      -> <checkout>/art/merjensy_arms.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fingered import *
bpy.ops.wm.read_factory_settings(use_empty=True)
H = Sheet(535, 541, 1345, 1280)
CREAM = mat('cream', 'f2dfbc'); RUSTD = mat('rust_dark', '614232'); PIPE = mat('pipe', '74503c'); PIPEL = mat('pipe_light', '98613f'); IRON = mat('iron', '4b4c4a'); IRONL = mat('iron_light', '7a7a74')
SH, EL, WR = V3(H.p(405, 355, 1313)), V3(H.p(275, 582, 1337)), V3(H.p(162, 787, 1270)); D = V3(H.p(128, 905, 1225)) - WR; K = .79; q_ = .86 / K
CURL = (5, 11, 11); FING, RAD = [], []
for o, l, r, a in ((.070, .150, .0265, .050), (.024, .172, .0275, .012), (-.023, .162, .0265, -.012), (-.068, .130, .0235, -.050)):
    l *= q_; r *= q_ * .60; FING.append(chain((.138 * q_ - .004, o * q_, .006), a, (l * .45, l * .31, l * .24), CURL)); RAD.append((r, r * .95, r * .88, r * .74))
THUMB = [V3(p) for p in ((.024, .050, -.016), (.082, .100, -.030), (.145, .143, -.048), (.206, .152, -.060))]
A = Arm(SH, EL, WR, D, (-.30, .95, .0), K, FING, RAD, THUMB, (.0290, .0215, .0185, .0148)); L, wm = A.L, A.wm
def rigid(b):
    def of(P): w = np.zeros((len(P), len(A.BONES))); w[:, A.BI[b]] = 1; return w
    return of
# ---------- the hand
g = Grid((-.050, -.090, -.085), (.300, .150, .060), .0019); f = A.hand(g, g.cone((-.030, 0, 0), (.010, 0, 0), .0215, .0225), palm=.86, bone=False)
def groove(P, i, r, w_=.0016):                                  # a turned edge either side of every hinge
    p, t = V3(wm(P[i])), unit(P[i + 1] - P[i - 1]); dt = (g.x - p[0]) * t[0] + (g.y - p[1]) * t[1] + (g.z - p[2]) * t[2]; near = np.sqrt((g.x - p[0])**2 + (g.y - p[1])**2 + (g.z - p[2])**2) < r * K * 2.0
    return near * .0012 * (np.exp(-((dt - r * K * .82) / w_)**2) + np.exp(-((dt + r * K * .82) / w_)**2))
for P, r in list(zip(FING, RAD)) + [(THUMB, A.TRAD)]:
    for i in (1, 2): f = f + groove(P, i, r[i])
A.take(shape('Hand', g, f, PIPE, 11000))
for n, (P, r, nm) in enumerate([(P, r, f'fingers{i+1}') for i, (P, r) in enumerate(zip(FING, RAD))] + [(THUMB, A.TRAD, 'thumb')]):
    for i in (1, 2):                                            # hinges: a pin through every joint, that shows at both sides
        p = V3(wm(P[i])); t = unit(P[i + 1] - P[i - 1]); ax = unit(np.cross(A.back(P, i - 1), t)); w = r[i] * K * 1.10; R = r[i] * K * .60
        A.take(lathe(f'Pin{n}{i}', [(0, -w - .0006), (R * .72, -w - .0006), (R, -w + .0008), (R, w - .0008), (R * .72, w + .0006), (0, w + .0006)], IRONL, along(p, p + ax), 14), how=rigid(nm + 'ab'[i - 1]))
for i, P in enumerate(FING):                                    # and the bolts of the knuckles, on the back of the hand
    p = V3(wm(P[0] + V3((-.020, 0, .0)))); z = max(float(sample(g, f, np.array([[p[0], p[1], h]], F))[0]) < 0 and h or -1 for h in np.linspace(.0, .05, 60)); p[2] = z
    A.take(lathe(f'Bolt{i}', [(.0088, -.002), (.0088, .0012), (.0066, .0026), (0, .0030)], RUSTD, along(p, p + V3((-.12, 0, 1))), 6), how=rigid('hand'))
# ---------- the pipes, word for word merjensy.py, rounder
up, lo = along(SH, EL), along(EL, WR); L1, L2 = math.dist(SH, EL), math.dist(EL, WR); MARKS = [(.4, .12, .46, .010), (2.3, .28, .62, .009), (3.9, .10, .38, .011), (5.2, .50, .88, .008), (1.3, .66, .90, .008)]
def T(o, b): A.take(o, frame=False, how=rigid(b))
import fingered; fingered.lin_of = lin                          # these come straight from here, not back from a file
T(lathe('Ball', [(.052 * math.sin(t), -.052 * math.cos(t)) for t in np.linspace(0, math.pi, 14)], RUSTD, Matrix.Translation(Vector(SH)), 22), 'upperarm')
T(lathe('Upper', [(0, .02), (.036, .03), (.037, .06), (.030, .12), (.025, L1 * .55), (.024, L1 - .07), (.030, L1 - .035), (.022, L1 - .01), (0, L1)], PIPE, up, 26), 'upperarm')
T(lathe('Fore', [(0, 0), (.022, .01), (.033, .045), (.034, .075), (.027, L2 * .45), (.0225, L2 - .05), (.0245, L2 - .046), (.0245, L2 - .036), (.021, L2 - .034), (.021, L2), (0, L2)], PIPE, lo, 26), 'forearm')
def streaks(name, a, b, r, bone):
    M = along(a, b); L_ = math.dist(a, b); V, Q = [], []
    for ang, t0, t1, w in MARKS:
        b0 = len(V); m = 12
        for i in range(m):
            t = t0 + (t1 - t0) * i / (m - 1); ww = w * (.25 + .75 * math.sin(math.pi * min(max(i / (m - 1), .06), .94))) * (1 + .3 * math.sin(i * 1.4 + ang)); R = float(np.interp(t, [0, .15, .3, .5, 1], r)) + .0010
            for k in (-1, 0, 1): q = ang + k * ww / R; V.append(tuple(M @ Vector((R * math.sin(q), -R * math.cos(q), t * L_))))
        for i in range(m - 1):
            for k in (0, 1): p = b0 + i * 3 + k; Q.append((p, p + 1, p + 4, p + 3))
    T(make(name, V, Q, PIPEL), bone)
streaks('StreakU', SH, EL, [.039, .032, .030, .0262, .0262], 'upperarm'); streaks('StreakF', EL, WR, [.0355, .0355, .0325, .0285, .0225], 'forearm')
ax = unit(np.cross(EL - SH, (0, 1, 0))); M = along(EL, EL + ax); r = w = .040
T(lathe('Hub', [(0, -w * .9), (r * .62, -w * .9), (r * .62, w * .9), (0, w * .9)], IRON, M, 20), 'forearm')
for i, s in enumerate((1, -1)):
    T(lathe(f'Wheel{i}', [(r * .50, s * w * .42), (r * .96, s * w * .42), (r * 1.04, s * w * .55), (r * 1.04, s * w * .88), (r * .96, s * w), (r * .60, s * w), (r * .55, s * w * .9)][::s], CREAM, M, 28), 'forearm'); T(lathe(f'WheelPin{i}', [(0, s * w * .97), (r * .40, s * w * .95), (r * .46, s * w * .86)][::s], IRONL, M, 16), 'forearm')
T(lathe('Cuff', [(.024, -.034), (.037, -.032), (.0392, -.026), (.0385, -.016), (.0375, .004), (.0335, .010), (.0300, .0085), (.0285, -.004)], CREAM, along(WR, WR + WR - EL), 30), 'forearm')
A.save('arms', os.path.join(HERE, '..', 'done', 'merjensy_rigged.glb'), os.path.join(sys.argv[-1], 'merjensy_arms.glb'))
