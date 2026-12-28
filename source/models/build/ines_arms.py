"""Ines's own arms, for her own eyes: the red sleeve, the turned cuff and the black glove of ines.py at a finer grain, with joints for every
finger.   build/own_arms.sh ines <checkout>      -> <checkout>/art/ines_arms.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fingered import *
bpy.ops.wm.read_factory_settings(use_empty=True)
H = Sheet(624, 537, 1345, 1247); SH, EL, WR = V3((.166, -.020, 1.488)), V3(H.p(335, 452, 1345)), V3(H.p(226, 574, 1328)); HD = V3(H.p(157, 690, 1300)) - WR; HS = (-.30, .95, 0); K = .64
RED = mat('coat', 'a02338'); REDD = mat('coat_dark', '84162a'); GLOVE = mat('gloves', '35373c'); SEAM = mat('seam', '24252b')
CURL = (6, 13, 11)
FING = [chain((.134, .0545, .005), .090, (.0725, .0475, .0365), CURL), chain((.141, .0170, .009), .016, (.0800, .0530, .0390), CURL), chain((.135, -.0205, .007), -.055, (.0745, .0490, .0370), CURL), chain((.120, -.0555, .000), -.140, (.0580, .0385, .0320), CURL)]
RAD = [(.0204, .0188, .0168, .0134), (.0208, .0192, .0170, .0136), (.0200, .0184, .0164, .0132), (.0178, .0164, .0146, .0118)]   # slim, in thin leather
THUMB = [(.022, .040, -.016), (.080, .084, -.036), (.130, .114, -.047), (.174, .130, -.055)]
A = Arm(SH, EL, WR, HD, HS, K, FING, RAD, THUMB, (.0285, .0212, .0190, .0150)); L, wm = A.L, A.wm
ax, u = unit(WR - EL), unit(EL - SH); LN = np.linalg.norm(WR - EL)
# ---------- the glove: ends well up inside the cuff
g = Grid((-.075, -.080, -.075), (.225, .105, .058), .0019); w = V3((0, 1, 0)); e_ = unit(A.e_)
f = U(.012, g.cone(tuple(e_ * .075), (0, 0, 0), .0290, .0240), g.cone(tuple(e_ * .05 + w * .006), (.010, .009, 0), .0215, .0200), g.cone(tuple(e_ * .05 - w * .006), (.010, -.009, 0), .0215, .0200))
f = A.hand(g, f, palm=.94, bone=False)
for t in (.018, .032, .044): f = f + .0011 * np.exp(-(((g.x + t - .004 * np.sin(g.y * 70)) / .0035)**2))          # soft leather gathers at the wrist
glove = shape('Glove', g, f, GLOVE, 10500)
FB = blur(f, 1); seams = []
for i, y in enumerate((.034, .004, -.026)):                      # the three darts down the back of a glove
    seams.append(stroke(f'Dart{i}', g, FB, [wm(p) for p in ((.030, y * .62, .045), (.060, y * .82, .042), (.092, y * 1.02, .040))], .0026, SEAM, .0007, 16, 1, .3))
# ---------- the sleeve in two grids, that meet above the elbow
def cloth(g, fine):
    C = lambda a, b, ra, rb: g.cone(tuple(L(a)), tuple(L(b)), ra, rb); B = lambda c, r: g.ball(tuple(L(c)), r)
    f = U(.03, C(SH, EL, .052, .039), C(EL, WR, .0405, .0300), B((.160, -.014, 1.486), (.056, .066, .058))); f = U(.02, f, C(EL + V3((-.02, -.012, -.012)), EL * .6 + WR * .4, .036, .033))
    x, y, z = (g.x - A.e_[0], g.y - A.e_[1], g.z - A.e_[2]); a_ = -e_; q = x * a_[0] + y * a_[1] + z * a_[2]; v = -A.up; p = x * v[0] + y * v[1] + z * v[2]      # along the forearm; along the upper arm
    f = f + .0045 * (np.exp(-((q - .004) / .009)**2) + .7 * np.exp(-((q + .026) / .008)**2))
    n1 = unit(np.cross(a_, (0, 0, 1))); n2 = np.cross(a_, n1); an = np.arctan2(x * n2[0] + y * n2[1] + z * n2[2], x * n1[0] + y * n1[1] + z * n1[2])
    if fine:                                                    # folds: pushed up behind the cuff, and drawn from the elbow
        for t, d, k, w_ in ((LN - .058, .0022, 1.7, .006), (LN - .078, .0020, -1.3, .007), (LN - .104, .0014, .8, .008), (.050, .0026, .9, .009), (.082, .0018, -.7, .009)): f = f + d * np.exp(-((q - t - .010 * np.sin(an + k)) / w_)**2) * (.55 + .45 * np.cos(an * 1.0 + k * 2))
    return I(.004, f, q - LN + .015)
cut_at = lambda g, t, s: s * ((g.x - A.e_[0]) * A.up[0] + (g.y - A.e_[1]) * A.up[1] + (g.z - A.e_[2]) * A.up[2] - t)
g1 = Grid((A.e_[0] - .075, -.105, -.095), (.004, .105, .095), .0030); f1 = cloth(g1, True); low = shape('SleeveLow', g1, I(.001, f1, cut_at(g1, .030, 1)), RED, 5200)
box = [V3(x) for x in (A.e_, A.sh_)]; g2 = Grid(np.minimum(*box) - .095, np.maximum(*box) + .095, .0045); f2 = cloth(g2, False); top = shape('SleeveTop', g2, I(.001, f2, cut_at(g2, .016, -1)), RED, 2200)
cuff = lathe('Cuff', [(.029, .056), (.043, .060), (.0485, .0565), (.0500, .052), (.0512, .030), (.0506, .010), (.0490, .0025), (.0465, -.0012), (.0430, -.0022), (.0385, -.0010), (.0350, .003), (.0335, .014), (.0330, .030)], REDD, along(L(WR - ax * .036), L(WR + ax * .030)), 40)
hem = lathe('Hem', [(.0504, .0122), (.0519, .0112), (.0517, .0090), (.0500, .0082)], RED, along(L(WR - ax * .036), L(WR + ax * .030)), 40)
def of_fore(P):
    w = np.zeros((len(P), len(A.BONES))); w[:, 1] = 1; return w
A.take(glove)
for o in seams: A.take(o)
for o in (low, top): A.take(o, how=A.sleeve)
for o in (cuff, hem): A.take(o, how=of_fore)
A.save('arms', os.path.join(HERE, '..', 'done', 'ines_rigged.glb'), os.path.join(sys.argv[-1], 'ines_arms.glb'))
