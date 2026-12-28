"""Koshen's own arms, for his own eyes: the arm of koshen.py, muscle by muscle, at a finer grain, with joints for every claw: the stub of a finger
bends twice and the claw at its end once more. He has three fingers and a thumb; the fourth finger's bones are there and move nothing.
build/own_arms.sh koshen <checkout>      -> <checkout>/art/koshen_arms.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fingered import *
bpy.ops.wm.read_factory_settings(use_empty=True); CAVITY[0] = .32
SKIN = mat('skin', 'ecd6c6'); SKIND = mat('skin_dark', 'bf9190'); FOLD = mat('fold', 'cba69b'); CLAW = mat('claw', 'd3c7a8')
SH, EL, WR = V3((.350, .040, 1.335)), V3((.560, -.050, 1.090)), V3((.706, .180, .820)); D, S = V3((.035, .100, -.150)), V3((-.60, .78, .05))
STUB = ((.038, .146, .041), (-.030, .150, .041), (-.096, .128, .038))                       # index first: how far to the side, long, thick
FING, RAD = [], []
for o, l, r in STUB: e = .120 + l * .52; FING.append([V3(p) for p in ((.092, o * .95, .008), ((.092 + e) / 2 + .004, o * 1.05, .008), (e, o * 1.14, .004), (e + .080, o * 1.24, -.010))]); RAD.append((r, r * .98, r * .94, r * .6))
THUMB = [(.022, .070, -.010), (.076, .126, -.027), (.125, .166, -.046), (.190, .205, -.066)]
A = Arm(SH, EL, WR, D, S, 1.0, FING, RAD, THUMB, (.050, .046, .040, .024)); L = A.L; T_ = A.R3.T.astype(F); lead = lambda q: tuple(L(q))
def limb(g):
    """word for word the arm of koshen.py, to the wrist"""
    C = lambda a, b, ra, rb: g.cone(lead(a), lead(b), ra, rb)
    f = g.ball(lead((.372, .022, 1.352)), .140)
    bi = C((.425, .085, 1.245), (.520, .060, 1.120), .098, .080); tri = C((.420, -.060, 1.290), (.555, -.085, 1.130), .100, .080); f = U(.012, f, bi, tri); f = U(.03, f, g.ball(lead(EL + V3((.012, -.012, 0))), .082))
    fo = C((.590, -.030, 1.105), (.690, .085, .920), .086, .076); fi = C((.535, .045, 1.060), (.630, .140, .900), .084, .070); f = U(.012, f, fo, fi); f = U(.030, f, C((.655, .115, .915), WR, .086, .080))
    return U(.012, f, C((.500, -.060, 1.245), (.600, -.040, 1.120), .058, .040))
def hand(g, f):
    # box of koshen.py in the hand's own axes, a little hollow in the palm
    p = g.box((.085, -.004, 0), (.094, .128, .056), .050); p = I(.022, p, -g.ball((.092, .006, -.082), (.062, .058, .036))); f = U(.04, f, p)
    fs = []
    for P, r in zip(FING, RAD):
        q = U(.012, g.cone(P[0], P[1], r[0], r[1]), g.cone(P[1], P[2] + V3((.004, 0, 0)), r[1] * .985, r[2])); fs.append(U(.010, q, g.ball(tuple(P[1] * .5 + P[2] * .5 + V3((0, 0, -.012))), r[2] * .94)))
    a = fs[0]
    for q in fs[1:]: a = U(.005, a, q)
    f = U(.012, f, a)
    for P in FING: f = U(.022, f, g.ball(tuple(P[0] + V3((.026, 0, .030))), .026)); f = U(.012, f, g.ball(tuple(P[0] + V3((-.004, 0, -.036))), .026))
    t = U(.012, g.cone(THUMB[0], THUMB[1], .050, .046), g.cone(THUMB[1], THUMB[2], .046, .040)); return U(.020, f, t)
cut_at = lambda g, t, s: s * ((g.x - A.e_[0]) * A.up[0] + (g.y - A.e_[1]) * A.up[1] + (g.z - A.e_[2]) * A.up[2] - t)
e = A.e_; g = Grid((e[0] - .13, min(-.17, e[1] - .13), min(-.13, e[2] - .13)), (.260, max(.235, e[1] + .13), max(.115, e[2] + .13)), .0040); f = hand(g, limb(g))
box = [V3(x) for x in (A.e_, A.sh_)]; g2 = Grid(np.minimum(*box) - .20, np.maximum(*box) + .20, .0066); f2 = limb(g2)
A.take(shape('Arm', g, I(.001, f, cut_at(g, .040, 1)), SKIN, 11500)); A.take(shape('Upper', g2, I(.001, f2, cut_at(g2, .024, -1)), SKIN, 2600))
def st(gg, ff, n, pts, w, mt=FOLD, world=True): A.take(stroke(n, gg, ff, [lead(p) if world else p for p in pts], w * 1.9, mt, .0016, 26))
st(g2, f2, 'Mus1', [(.360, .185, 1.245), (.420, .180, 1.225), (.470, .150, 1.225), (.520, .10, 1.250)], .014); st(g2, f2, 'Mus2', [(.500, -.10, 1.330), (.545, -.05, 1.235), (.600, .01, 1.165)], .012)
st(g, f, 'Mus3', [(.480, .160, 1.105), (.530, .150, 1.065), (.600, .165, 1.005)], .013); st(g, f, 'Mus4', [(.655, -.05, 1.085), (.735, .06, .985), (.765, .14, .890)], .011)
for i, (P, o) in enumerate(zip(FING, (.068, .004, -.064))): st(g, f, f'Tendon{i}', [(.040, o * .75, .07), (.082, o * .92, .07), (.118, o * 1.0, .07)], .0060, FOLD, False)
for i, P in enumerate(FING): st(g, f, f'Joint{i}', [P[1] + V3((.002, -.020, .045)), P[1] + V3((.005, 0, .052)), P[1] + V3((.002, .020, .045))], .0040, FOLD, False)
def rigid(b):
    def of(P): w = np.zeros((len(P), len(A.BONES))); w[:, A.BI[b]] = 1; return w
    return of
down = T_ @ V3((0, .02, -1))
for i, (P, o, l) in enumerate(list(zip(FING, (.038, -.030, -.096), (.245, .258, .225))) + [(THUMB, .17, .205)]):
    b = V3(P[2]); thumb = i == 3; bone = 'thumbc' if thumb else f'fingers{i+1}c'; o_ = b - V3((.008, 0, 0)); out = unit(V3((.90, .18 if thumb else o * .9, .42)))
    pts = [o_ + (out * t * (1 - t * .50) + down * t * t * .66 - V3((0, 0, 1)) * t * t * .52 - (V3((0, 1, 0)) * t * t * .30 if thumb else 0)) * l for t in np.linspace(0, 1, 11)]
    A.take(tube(f'Claw{i}', pts, np.interp(np.linspace(0, 1, 11), np.linspace(0, 1, 8), [.0350, .0345, .0325, .0290, .0238, .0170, .0092, .0008]), CLAW, 16, 1), how=rigid(bone))
    A.take(lathe(f'Quick{i}', [(.026, .0), (.0385, .002), (.0400, .012), (.0350, .022), (.028, .023)], SKIND, along(o_ + out * .004, o_ + out), 20), how=rigid(bone))
A.FM.append(A.FM[2])
A.save('arms', os.path.join(HERE, '..', 'done', 'koshen_rigged.glb'), os.path.join(sys.argv[-1], 'koshen_arms.glb'))
