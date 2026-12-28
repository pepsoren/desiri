"""Reva's own arms, for his own eyes: the arms of reva.py (gone black, breaking up into his skin half way up, purple veins, claws) at a finer grain
and with joints for every finger.   build/own_arms.sh reva <checkout>      -> <checkout>/art/reva_arms.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fingered import *
bpy.ops.wm.read_factory_settings(use_empty=True)
SH, EL, WR = V3((.208, -.012, 1.475)), V3((.392, -.035, 1.222)), V3((.505, .060, .985)); HD = unit(V3((.10, .10, -.99)) * .5 + unit(WR - EL) * .5); HS = (-.35, .92, 0); K = .74
CURL = (6, 13, 12)
FING = [chain((.134, .0575, .005), .100, (.0730, .0475, .0360), CURL), chain((.141, .0175, .009), .020, (.0810, .0540, .0385), CURL), chain((.135, -.0215, .007), -.060, (.0755, .0495, .0370), CURL), chain((.120, -.0580, .000), -.150, (.0590, .0395, .0320), CURL)]
RAD = [(.0196, .0180, .0156, .0122), (.0202, .0184, .0160, .0124), (.0194, .0176, .0152, .0120), (.0170, .0154, .0134, .0106)]     # lean: he is all sinew
THUMB = [(.022, .040, -.016), (.082, .086, -.036), (.133, .118, -.047), (.178, .135, -.055)]
A = Arm(SH, EL, WR, HD, HS, K, FING, RAD, THUMB, (.0280, .0204, .0180, .0138)); L, wm = A.L, A.wm
ax, u = unit(WR - EL), unit(EL - SH); L0, LN = np.linalg.norm(EL - SH), np.linalg.norm(WR - EL)
def limb(g):
    """the arm of reva.py to the wrist, word for word but for the grid it stands in"""
    C = lambda a, b, ra, rb: g.cone(tuple(L(a)), tuple(L(b)), ra, rb); B = lambda c, r: g.ball(tuple(L(c)), r)
    f = U(.02, C(SH, EL, .058, .043), B(SH + u * .035 + V3((.012, 0, .012)), .070), C(SH + u * .10 + V3((-.004, .020, 0)), SH + u * .22 + V3((0, .016, 0)), .044, .034), C(SH + u * .09 + V3((.004, -.024, 0)), SH + u * .22 + V3((.004, -.014, 0)), .042, .034))
    return U(.012, f, C(EL, WR, .043, .0265), C(EL + ax * .03 + V3((.010, .008, 0)), EL + ax * .16, .045, .031), C(EL + ax * .04 + V3((-.004, -.018, 0)), EL + ax * .18, .036, .026), B(EL + V3((.014, -.026, 0)), .030))
g = Grid((-.335, -.120, -.098), (.292, .130, .075), .0021); f = A.hand(g, limb(g), claws=.062)
cut_at = lambda g, t, s: s * ((g.x - A.e_[0]) * A.up[0] + (g.y - A.e_[1]) * A.up[1] + (g.z - A.e_[2]) * A.up[2] - t)
box = [V3(x) for x in (A.e_, A.sh_)]; g2 = Grid(np.minimum(*box) - .095, np.maximum(*box) + .095, .0042); f2 = limb(g2)
arm = shape('Arm', g, I(.001, f, cut_at(g, .030, 1)), mat('arm', 'ffffff'), 12500); top = shape('Upper', g2, I(.001, f2, cut_at(g2, .018, -1)), mat('arm', 'ffffff'), 2600)
# ---------- paint: skin, breaking up, black; on the hand a little lighter on the back than in the palm, the claws darkest
a1, a2 = unit(np.cross(u, (0, 1, 0))), None; a2 = np.cross(u, a1); b1 = unit(np.cross(ax, (0, 1, 0))); b2 = np.cross(ax, b1)
def paint(o):
    me = o.data; H = np.array([v.co for v in me.vertices]); Q = WR + H @ A.R3.T; q = (Q - SH) @ u; an = np.arctan2((Q - SH) @ a2, (Q - SH) @ a1); low = np.clip(((Q - EL) @ unit(u + ax)) / .02 + 1, 0, 1)
    edge = L0 * .47 + .030 * np.sin(3 * an + .7) + .020 * np.sin(5 * an + 2.1) + .012 * np.sin(9 * an); t = np.maximum(np.clip((q - edge) / .050, 0, 1), low); keys = [linear(x) for x in ('dba47e', 'a8705f', '5a3547', '332940')]
    col = np.stack([np.interp(t, [0, .30, .62, 1], [c[i] for c in keys]) for i in range(3)], 1); N = np.array([v.normal for v in me.vertices]); tip = np.zeros(len(H))
    for P, r in list(zip(A.FM, RAD)) + [(A.TM, A.TRAD)]: d_ = unit(P[3] - P[2]); near = np.linalg.norm(H - P[3] - np.outer(np.clip((H - P[3]) @ d_, 0, .05), d_), axis=1); tip = np.maximum(tip, ss(-.002, .006, (H - P[3]) @ d_) * ss(.020, .012, near))
    inner = ss(.1, -.7, N[:, 2]) * ss(.02, .06, H[:, 0]); col = col * (1 - .22 * inner[:, None]); col = col * (1 - tip[:, None]) + linear('17121d') * tip[:, None]
    ca = me.color_attributes['Color']; old = np.empty(len(ca.data) * 4); ca.data.foreach_get('color', old); old = old.reshape(-1, 4); old[:, :3] *= col; ca.data.foreach_set('color', old.ravel())
paint(arm); paint(top)
# ---------- veins, along those of the model, and down the back of every finger
VEIN = mat('glow_vein', 'a64dff', True); FB, FB2 = blur(f, 2), blur(f2, 1)
def on(s_, a):
    c, x, y = (SH + u * s_, a1, a2) if s_ < L0 else (EL + ax * (s_ - L0), b1, b2); a = math.radians(a); return L(c + (x * math.cos(a) + y * math.sin(a)) * .062)
end = L0 + LN; side = lambda v: math.degrees(math.atan2(float(V3(v) @ b2), float(V3(v) @ b1))); IN = side(A.s * .8 - A.n * .6); print('ARMS the thumb is at', side(A.s), 'the palm at', side(-A.n), 'between', IN)
V = [([(.135, 20), (.20, 34), (.27, 12), (.335, 30), (.41, 8), (.48, 24), (end - .01, 12)], .0085), ([(.165, 100), (.22, 84), (.29, 104), (.36, 82), (.43, 98), (end - .01, 74)], .0075), ([(.150, -62), (.215, -44), (.285, -66), (.35, -46), (.43, -60), (end - .01, -40)], .0075), ([(.175, 176), (.25, 158), (.32, 178), (.40, 160), (.49, 172)], .0065),
    ([(.27, 12), (.31, -10), (.355, -28), (.38, -50)], .0052), ([(.335, 30), (.375, 52), (.405, 78)], .0052), ([(.41, 8), (.445, -16), (.475, -44)], .0048), ([(.20, 34), (.228, 58), (.26, 88)], .0048), ([(L0 - .03, IN - 14), (L0 + .05, IN + 12), (L0 + .11, IN - 6), (L0 + .18, IN + 10), (end - .01, IN - 2)], .0080), ([(L0 + .05, IN + 12), (L0 + .09, IN + 34), (L0 + .125, IN + 46)], .0050), ([(L0 + .11, IN - 6), (L0 + .15, IN - 26), (L0 + .19, IN - 34)], .0050), ([(.20, 34), (.17, 48), (.140, 46)], .0045), ([(.215, -44), (.18, -30), (.150, -22)], .0045)]
veins = []
for i, (p, w) in enumerate(V):
    D_ = [q for q in np.linspace(p[0][0], p[-1][0], 15)]; A_ = np.interp(D_, [q[0] for q in p], [q[1] for q in p]) if p[-1][0] > p[0][0] else np.interp(D_[::-1], [q[0] for q in p[::-1]], [q[1] for q in p[::-1]])[::-1]
    lo = [(s_, a) for s_, a in zip(D_, A_) if s_ > L0 - .052]; hi = [(s_, a) for s_, a in zip(D_, A_) if s_ < L0 + .012]     # the elbow is where the two grids meet
    if len(lo) > 2: veins.append(stroke(f'Vein{i}', g, FB, [on(*q) for q in lo], w, VEIN, .0011, 34 if i < 4 else 14, 1, .15 if len(lo) == 15 or i > 3 else .55))
    if len(hi) > 2: veins.append(stroke(f'VeinUp{i}', g2, FB2, [on(*q) for q in hi], w, VEIN, .0014, 16, 1, .15 if len(hi) == 15 or i > 3 else .55))
for i, P in enumerate(FING):
    b = [A.back(P, k) for k in range(3)]; w = .0050 - .0006 * (i == 3)
    pts = [V3((-.052 / K, P[0][1] * .10, .045)), V3((-.005, P[0][1] * .26, .042)), V3((.055, P[0][1] * .60, .040)), P[0] + V3((-.020, .008 - .004 * i, .036)), P[0] * .72 + P[1] * .28 + b[0] * .030 - V3((0, .004, 0)), P[0] * .25 + P[1] * .75 + b[0] * .028 + V3((0, .002, 0)), P[1] * .50 + P[2] * .50 + b[1] * .024, P[2] * .75 + P[3] * .25 + b[2] * .020]
    veins.append(stroke(f'VeinF{i}', g, FB, [wm(p) for p in pts], w, VEIN, .0010, 34, 1, .10))
b = [A.back(A.THUMB, k) for k in range(3)]; T_ = A.THUMB; veins.append(stroke('VeinT', g, FB, [wm(p) for p in (V3((-.010, .020, .036)), V3((.030, .044, .024)), T_[1] * .5 + T_[0] * .5 + b[0] * .034, T_[1] + b[1] * .026, T_[1] * .4 + T_[2] * .6 + b[1] * .024, T_[2] * .7 + T_[3] * .3 + b[2] * .020)], .0046, VEIN, .0010, 26, 1, .10))
for o in (arm, top): A.take(o)
for o in veins: A.take(o, glow=True)
A.save('arms', os.path.join(HERE, '..', 'done', 'reva_rigged.glb'), os.path.join(sys.argv[-1], 'reva_arms.glb'))
