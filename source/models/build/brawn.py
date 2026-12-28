"""The bare, heavy arm of sunday.py, muscle by muscle, with the hand of fingered.py at its end: Sunday's, and Moda's left one."""
from fingered import *
import bmesh
def brawn(move, skin, nail, only=None):
    bpy.ops.wm.read_factory_settings(use_empty=True); m_ = V3(move)
    SH, EL, WR = V3((.385, -.055, 1.60)) + m_, V3((.625, -.045, 1.285)) + m_, V3((.885, .055, 1.045)) + m_; CURL = (6, 13, 12)
    FING = [chain((.136, .0770, .004), .070, (.0800, .0530, .0400), CURL), chain((.144, .0260, .008), .014, (.0900, .0600, .0440), CURL), chain((.138, -.0265, .006), -.045, (.0840, .0550, .0410), CURL), chain((.122, -.0760, .000), -.120, (.0660, .0430, .0350), CURL)]
    RAD = [(.0262, .0244, .0218, .0178), (.0268, .0248, .0222, .0180), (.0260, .0240, .0214, .0174), (.0232, .0214, .0190, .0156)]
    THUMB = [(.022, .052, -.018), (.086, .104, -.040), (.142, .142, -.052), (.192, .164, -.060)]
    A = Arm(SH, EL, WR, (.60, .10, -.79), (-.36, 1, -.15), 1.0, FING, RAD, THUMB, (.0400, .0290, .0256, .0206)); L = A.L
    ua, fa = EL - SH, WR - EL; L1 = np.linalg.norm(ua); u, v = unit(ua), unit(fa); back = V3((0, -1, 0)); front = -back
    out = np.cross(u, (0, 1, 0)); out = out if out[2] > 0 else -out; fo = np.cross(v, (0, 1, 0)); fo = fo if fo[2] > 0 else -fo
    def P(o, d, t, *off): return tuple(L(o + d * t + sum((w * V3(a) for a, w in off), np.zeros(3))))
    def limb(g):
        """word for word the arm of sunday.py, to the wrist"""
        f = g.cone(P(SH, u, -.06), P(SH, u, L1), .120, .100)
        delt = U(.010, g.cone(P(SH, u, -.02, (out, .030)), P(SH, u, .185, (out, .066)), .135, .050), g.cone(P(SH, u, -.02, (back, .085), (out, .015)), P(SH, u, .17, (back, .055), (out, .060)), .105, .042), g.cone(P(SH, u, -.02, (front, .080), (out, .015)), P(SH, u, .17, (front, .055), (out, .058)), .108, .042))
        bic = g.cone(P(SH, u, .12, (front, .062), (out, -.050)), P(SH, u, L1 - .035, (front, .066), (out, -.030)), .108, .070)
        tri = U(.008, g.cone(P(SH, u, .08, (back, .075), (out, .005)), P(SH, u, L1 - .08, (back, .072), (out, .040)), .100, .050), g.cone(P(SH, u, .10, (back, .045), (out, -.075)), P(SH, u, L1 - .07, (back, .045), (out, -.055)), .092, .058))
        brachialis = g.cone(P(SH, u, .20, (out, .055), (front, .01)), P(SH, u, L1 + .02, (out, .050), (front, .02)), .062, .050)
        f = U(.02, f, tri); f = U(.010, f, brachialis); f = U(.007, f, bic); f = U(.007, f, delt)
        core = g.cone(P(EL, v, -.03), P(WR, v, .012), .112, .066)
        brach = g.cone(P(EL, v, -.045, (fo, .052), (front, .035)), P(EL, v, .235, (fo, .020), (front, .040)), .102, .050)
        ext = g.cone(P(EL, v, .02, (back, .052), (fo, .045)), P(EL, v, .25, (back, .032), (fo, .022)), .090, .044)
        flex = g.cone(P(EL, v, .02, (fo, -.055), (front, .020)), P(EL, v, .25, (fo, -.026), (front, .010)), .104, .052)
        flex2 = g.cone(P(EL, v, .035, (fo, -.045), (back, .050)), P(EL, v, .22, (fo, -.018), (back, .025)), .078, .040)
        f = U(.022, f, U(.008, core, brach, ext, flex, flex2)); return U(.010, f, g.ball(P(EL, v, -.02, (back, .098), (fo, .01)), .034))
    cut_at = lambda g, t, s: s * ((g.x - A.e_[0]) * A.up[0] + (g.y - A.e_[1]) * A.up[1] + (g.z - A.e_[2]) * A.up[2] - t)
    e = A.e_; g = Grid((e[0] - .15, min(-.155, e[1] - .15), min(-.13, e[2] - .15)), (.345, max(.215, e[1] + .15), max(.105, e[2] + .15)), .0034); f = limb(g)
    f = I(.03, f, g.x - .050); f = A.hand(g, f, palm=1.18, bone=True)
    box = [V3(x) for x in (A.e_, A.sh_)]; g2 = Grid(np.minimum(*box) - .19, np.maximum(*box) + .19, .0064); f2 = limb(g2); mt = mat('skin_', skin)
    A.take(shape('Arm', g, I(.001, f, cut_at(g, .040, 1)), mt, 12500), only=only); A.take(shape('Upper', g2, I(.001, f2, cut_at(g2, .024, -1)), mt, 2600), only=only)
    for o in A.nails(g, f, mat('nail_', nail), 110): A.take(o, only=only)
    return A
