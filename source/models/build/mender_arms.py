"""The healer's own arms, for his own eyes: strips of cloth wound round a dark sleeve, bare fingers, a strap round the wrist and one through the palm.
Both are as long as his long right one, or the left would end in sight.   build/own_arms.sh mender <checkout>      -> <checkout>/art/mender_arms.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fingered import *
bpy.ops.wm.read_factory_settings(use_empty=True)
SH, EL, WR = V3((.220, -.005, 1.484)), V3((.408, -.022, 1.190)), V3((.560, .040, .925)); HD = unit(V3((.10, .10, -.99)) * .5 + unit(WR - EL) * .5); HS = (-.30, .95, .06); K = .70
CURL = (7, 14, 13)
FING = [chain((.134, .0560, .005), .090, (.0760, .0490, .0390), CURL), chain((.141, .0170, .009), .018, (.0850, .0560, .0410), CURL), chain((.135, -.0215, .007), -.055, (.0790, .0520, .0390), CURL), chain((.120, -.0570, .000), -.140, (.0610, .0410, .0340), CURL)]
RAD = [(.0184, .0170, .0148, .0116), (.0190, .0174, .0152, .0118), (.0182, .0166, .0144, .0114), (.0162, .0146, .0126, .0102)]     # long, lean, round
THUMB = [(.022, .038, -.016), (.080, .083, -.036), (.131, .114, -.047), (.176, .131, -.055)]
A = Arm(SH, EL, WR, HD, HS, K, FING, RAD, THUMB, (.0262, .0194, .0170, .0132)); L, wm = A.L, A.wm; e_, s_ = V3(A.e_), V3(A.sh_); ax = unit(-e_); LN = np.linalg.norm(e_)
SKIN = mat('skin', 'd0957a'); UNDER = mat('under', '20212b'); NAVY = mat('cloth_navy', '3a4156'); SLATE = mat('cloth_slate', '4b4f63'); PLUM = mat('cloth_plum', '584d5e'); UMBER = mat('cloth_umber', '65535a'); CLOTHS = [NAVY, SLATE, PLUM, NAVY, SLATE, UMBER]
def limb(g):
    C = lambda a, b, ra, rb: g.cone(tuple(a), tuple(b), ra, rb); far = e_ * .72
    return U(.016, C(s_, s_ * .55 + e_ * .45, .052, .044), C(s_ * .6 + e_ * .4, e_, .045, .036), C(e_, far, .036, .0400), C(far, V3((0, 0, 0)), .040, .0240))
g = Grid((-.300, -.085, -.080), (.262, .120, .070), .0020); fore = limb(g); f = A.hand(g, fore, palm=.96)
o = shape('Hand', g, I(.001, f, -(g.x + .052)), SKIN, 11500); A.take(o)                                                             # bare from just behind the strap
nails = A.nails(g, f, mat('nail', 'e2b9a2'), 110)
for q in nails: A.take(q)
box = [V3(x) for x in (e_, s_, (0, 0, 0))]; g2 = Grid(np.minimum.reduce(box) - .085, np.maximum.reduce(box) + .085, .0042); f2 = limb(g2)
A.take(shape('Under', g2, I(.001, f2 - .0004, g2.x + .040), UNDER, 3600), how=A.sleeve)
def wrap(name, g, f, a, b, t, r, w, mt, tilt=(0, 0), th=.0042, lift=.0, n=20):
    a, b = V3(a), V3(b); d = unit(b - a); u = unit(np.cross(d, (0, 1, 0))); v = np.cross(d, u); c = a + (b - a) * t
    return band(name, g, f, [c + u * math.cos(k) * r + v * math.sin(k) * r + d * (tilt[0] * math.cos(k) + tilt[1] * math.sin(k)) for k in np.linspace(0, 2 * np.pi, n, endpoint=False)], w, th, mt, True, 1, lift)
R = np.random.RandomState(4); q = 0
for a, b, ts in ((s_, e_, (.20, .34, .48, .62, .76, .90)), (e_, V3((0, 0, 0)), (.03, .14, .25, .36, .47, .58, .69, .80, .905))):
    for t in ts:
        o = wrap(f'Arm{q}', g2, f2, a, b, t, .045, .040 * (1 + (R.rand() - .5) * .28), CLOTHS[(q * 5 + 4) % 6], ((R.rand() - .5) * .020 + (.011 if q % 2 else -.011), (R.rand() - .5) * .018), .0040, .0006 + .0016 * (q % 2)); A.take(o, how=A.sleeve); q += 1
kk = K / .66; hd, hs, hn = V3((1, 0, 0)), V3((0, 1, 0)), V3((0, 0, 1))
turn_ = lambda r, x: [tuple(x(a) * hd + (hs * math.cos(a) * r[0] + hn * math.sin(a) * r[1])) for a in np.linspace(0, 2 * np.pi, 18, endpoint=False)]
A.take(band('Wrist', g, f, turn_((.032, .028), lambda a: -.016 + .006 * math.cos(a)), .036, .0034, NAVY, True, 1, .0008), how=A.sleeve)
A.take(band('Wrist2', g, f, turn_((.032, .028), lambda a: -.042 - .007 * math.cos(a)), .030, .0036, SLATE, True, 1, .0016), how=A.sleeve)
A.take(band('Palm', g, f, turn_((.050, .032), lambda a: (.046 - .024 * math.cos(a)) * kk), .022, .0030, SLATE, True, 1, .0010))
for sd in 'L': pass
A.save('arms', os.path.join(HERE, '..', 'done', 'mender_rigged.glb'), os.path.join(sys.argv[-1], 'mender_arms.glb'), past=.30, root=True, same=True)
