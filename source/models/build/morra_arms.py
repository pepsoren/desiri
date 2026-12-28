"""Morra's own arms, for her own eyes: the gathered sleeve, the wide gauntlet and the glove of morra.py at a finer grain, with joints for
every finger.   build/own_arms.sh morra <checkout>      -> <checkout>/art/morra_arms.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fingered import *
import fingered; fingered.lin_of = lin                          # nothing here comes back from a file
bpy.ops.wm.read_factory_settings(use_empty=True)
SLEEVE = mat('sleeve', '7c2a32'); SLEEVED = mat('sleeve_dark', '5a1822'); GLOVE = mat('glove', '3c3a43'); SOLE = mat('sole', '1f1d23'); SEAM = mat('glove_seam', '2a2930')
SH, EL, WR = V3((.17, -.03, 1.225)), V3((.430, -.01, 1.022)), V3((.636, 0, .828)); D, S = V3((.098, .055, -.142)), (-.38, .92, 0); K = .655
CURL = (6, 13, 11)
FING = [chain((.134, .0550, .005), .085, (.0730, .0480, .0370), CURL), chain((.141, .0170, .009), .016, (.0800, .0530, .0395), CURL), chain((.135, -.0215, .007), -.055, (.0745, .0490, .0375), CURL), chain((.120, -.0580, .000), -.140, (.0580, .0390, .0325), CURL)]
RAD = [(.0222, .0206, .0186, .0152), (.0226, .0210, .0188, .0154), (.0218, .0202, .0182, .0150), (.0196, .0182, .0164, .0136)]   # old, thick leather
THUMB = [(.022, .042, -.016), (.080, .087, -.036), (.131, .117, -.047), (.175, .134, -.055)]
A = Arm(SH, EL, WR, D, S, K, FING, RAD, THUMB, (.0300, .0232, .0208, .0168)); L, wm = A.L, A.wm; ax = unit(WR - EL)
# ---------- the glove
g = Grid((-.060, -.085, -.080), (.235, .115, .062), .0019); e_ = unit(A.e_)
f = A.hand(g, g.cone(tuple(e_ * .050), (.004, 0, 0), .0310, .0265), palm=1.0, bone=False)
for t in (.010, .024, .038): f = f + .0011 * np.exp(-(((g.x + t - .004 * np.sin(g.y * 70)) / .0035)**2))
glove = shape('Glove', g, f, GLOVE, 10500); FB = blur(f, 1); seams = []
for i, y in enumerate((.036, .004, -.028)): seams.append(stroke(f'Dart{i}', g, FB, [wm(p) for p in ((.030, y * .62, .047), (.060, y * .82, .044), (.094, y * 1.02, .042))], .0028, SEAM, .0008, 16, 1, .3))
def wrist(P):
    w = np.zeros((len(P), len(A.BONES))); _, h = A.limb(P); w[:, 2] = h; w[:, 1] = 1 - h; return w
W_ = along(WR, WR + ax)
gaunt = lathe('Gauntlet', [(.0310, .012), (.0372, .010), (.0378, -.006), (.0430, -.030), (.0500, -.058), (.0575, -.086), (.0650, -.108), (.0664, -.1165), (.0650, -.1200), (.0615, -.1190), (.0540, -.090), (.0450, -.060), (.0375, -.036), (.0330, -.020)], GLOVE, W_, 44)
rim = lathe('Rim', [(.0655, -.1060), (.0682, -.1070), (.0692, -.1110), (.0686, -.1175), (.0655, -.1212), (.0620, -.1205), (.0610, -.1165)], SOLE, W_, 44)
A.take(glove)
for o in seams: A.take(o)
for o in (gaunt, rim): A.take(o, frame=False, how=wrist)
# ---------- the sleeve: ribbed, gathered twice, and its end well inside the gauntlet
def cloth(g):
    q = (g.x - EL[0]) * ax[0] + (g.y - EL[1]) * ax[1] + (g.z - EL[2]) * ax[2]; an = np.arctan2(g.y, (g.x - EL[0]) * -ax[2] + (g.z - EL[2]) * ax[0])
    f = U(.03, g.cone(SH, EL, .070, .060), g.cone(EL, WR, .054, .034)); f = f - .0024 * np.sin(an * 11) * (1 / (1 + np.exp((q + .03) / .006)))
    for c, w, h in ((-.004, .020, .010), (.052, .022, .007), (-.062, .030, .006)): f = f - h * np.exp(-((q - c) / w)**4)
    for c in (-.030, .026, .080): f = f + .0085 * np.exp(-((q - c - .003 * np.sin(an * 2 + c * 90)) / .0060)**2)
    f = f + .0012 * np.sin(an * 9 + q * 60) * np.exp(-((q - .022) / .055)**2)      # the pleats of what is gathered
    return I(.005, f, q - .165), q
g1 = Grid((.33, -.115, .855), (.60, .115, 1.13), .0030); f1, q1 = cloth(g1); low = shape('SleeveLow', g1, I(.001, f1, -q1 - .045), SLEEVE, 7000)
g2 = Grid((.09, -.13, .96), (.47, .115, 1.32), .0046); f2, q2 = cloth(g2); top = shape('SleeveTop', g2, I(.001, f2, q2 + .038), SLEEVE, 3400)
for o in (low, top): A.take(o, frame=False, how=A.sleeve)
A.save('arms', os.path.join(HERE, '..', 'done', 'morra_rigged.glb'), os.path.join(sys.argv[-1], 'morra_arms.glb'))
