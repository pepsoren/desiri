"""Sella's own arms, for her own eyes: the sleeves of sella.py (far too big, turned cuffs, the tear with her coral in it, the patch) word for word but
at a finer grain, and her small hands with joints for every finger. The upper arm goes further back than on the model, so that a child's short arm never
ends in sight.   build/own_arms.sh sella <checkout>      -> <checkout>/art/sella_arms.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fingered import *
bpy.ops.wm.read_factory_settings(use_empty=True)
text = open(os.path.join(HERE, 'sella.py')).read(); sleeves = 'def arms():' + text.split('def arms():')[1].split('\ndef legs')[0]
def changed(t, *pairs):
    for a, b in pairs: assert t.count(a) == 1, a; t = t.replace(a, b)
    return t
sleeves = '\n'.join(l for l in sleeves.split('\n') if not l.startswith('    g2 = Grid('))         # her hands are made anew below
sleeves = changed(sleeves, ("(.36, .125, .87), .0048)", "(.36, .125, .87), .0034)"), ("sl, COAT, 2600)", "sl, COAT, 6400)"), ("cu, CUFF, 1500)", "cu, CUFF, 3400)"), ("P.max(0) + .03), .0040)", "P.max(0) + .03), .0028)"), ("mat('coral', 'ffffff'), 1500)", "mat('coral', 'ffffff'), 2800)"))
exec(text.split('EARZ =')[0]); flat_ = lambda segs: [q for a in segs for q in a]; exec(sleeves)
FAR = EL + unit(SH - EL) * .280; HD = V3(HD); K = .385                                  # where her upper arm starts for her own eyes
CURL = (7, 13, 12)
FING = [chain((.134, .0610, .005), .095, (.0690, .0445, .0370), CURL), chain((.141, .0200, .009), .020, (.0770, .0505, .0395), CURL), chain((.135, -.0215, .007), -.055, (.0715, .0465, .0375), CURL), chain((.120, -.0600, .000), -.145, (.0560, .0370, .0320), CURL)]
RAD = [(.0220, .0206, .0184, .0152), (.0224, .0210, .0188, .0154), (.0218, .0204, .0182, .0150), (.0198, .0184, .0166, .0138)]     # a child's: short, soft, round at the ends
THUMB = [(.022, .042, -.016), (.080, .088, -.036), (.127, .120, -.047), (.168, .138, -.055)]
A = Arm(FAR, EL, WR, HD, HS, K, FING, RAD, THUMB, (.0305, .0236, .0212, .0170)); L, wm = A.L, A.wm; LN = np.linalg.norm(WR - EL); e_ = unit(A.e_)
arms()
# ---------- her hands
g = Grid((-.110, -.050, -.046), (.136, .066, .034), .00112); fore = U(.010, g.cone(tuple(e_ * LN * .64), tuple(e_ * .004), .0185, .0152), g.cone(tuple(e_ * .020 + V3((0, .004, 0))), (.004, .006, 0), .0132, .0130), g.cone(tuple(e_ * .020 - V3((0, .004, 0))), (.004, -.006, 0), .0132, .0130))
f = A.hand(g, fore, palm=1.04, bone=False); hand_ = shape('Hand', g, f, SKIN, 10500); nails = A.nails(g, f, mat('nail', 'e9dad4'), 110)
A.take(hand_)
for o in nails: A.take(o)
# ---------- and what she wears
def stiff(P): w = np.zeros((len(P), len(A.BONES))); w[:, 0] = 1; return w
bpy.context.view_layer.update()
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o is not hand_ and o not in nails]:
    n = o.name
    if n in ('SleeveL', 'CuffL'): continue
    left = n.startswith(('Patch', 'Stitch'))
    if left: o.matrix_world = Matrix.Diagonal((-1, 1, 1, 1)) @ o.matrix_world; bpy.context.view_layer.update()
    A.take(o, frame=False, how=stiff if n.startswith(('SleeveCoral', 'Shred')) else A.sleeve, only=None if n in ('SleeveR', 'CuffR') else 'L' if left else 'R'); print('ARMS took', n, len(o.data.polygons))
A.save('arms', os.path.join(HERE, '..', 'done', 'sella_rigged.glb'), os.path.join(sys.argv[-1], 'sella_arms.glb'), past=.32, root=True)
