# Lejen's poses; run inside rig.py. He looks harmless, both hands where you can see them; the third arm does the work.
def aim3(n, R): aim(n, R)
def reach3(wrist, pole, d, sd):
    u, f = PB['upperarm3'], PB['forearm3']; S = u.head.copy(); T = V(wrist); a, b = (E3_ - S3_).length, (W3_ - E3_).length; L = T - S; D = min(L.length, (a + b) * .995); L.normalize(); T = S + L * D; x = (a * a - b * b + D * D) / (2 * D); y = math.sqrt(max(a * a - x * x, 0)); p = V(pole); p = (p - L * p.dot(L)).normalized(); E = S + L * x + p * y
    r0 = basis(E3_ - S3_, W3_ - E3_); r1 = basis(W3_ - E3_, E3_ - S3_); aim('upperarm3', basis(E - S, T - E) @ r0.inverted()); aim('forearm3', basis(T - E, E - S) @ r1.inverted()); aim('hand3', basis(d, sd) @ basis(D3_, T3_).inverted())
import json; GRIP3 = json.load(open(os.path.join(here, '..', 'out', 'lejen_arms', 'grip_third.json')))
def gun3(grip, along_, up, pole=(.8, -.5, -.6)):
    """the pistol in the third hand: where its grip is, where it points, its top"""
    a = V(along_).normalized(); u = V(up); u = (u - a * u.dot(a)).normalized(); x = a.cross(u); g = V(grip); M = Matrix((x, a, u)).transposed(); reach3(g + M @ (V(GRIP3['t']) + V((.004, 0, 0))), pole, M @ V([r[0] for r in GRIP3['R']]), M @ V([r[1] for r in GRIP3['R']]))        # the hold found for his own eyes, build/lejen_grip.py
    R = Matrix((x, a, u)).transposed(); L = rig.data.bones['weapon'].matrix_local.to_3x3(); PB['weapon'].matrix = Matrix.Translation(g) @ (R @ SEAT.to_3x3().inverted() @ L).to_4x4(); upd()
    th = PB['thumb3']; h = th.head.copy(); q = (th.tail - th.head).rotation_difference(g + M @ V((-.027, .020, .012)) - h); th.matrix = Matrix.Translation(h) @ (q.to_matrix() @ th.matrix.to_3x3()).to_4x4(); upd()        # the thumb over the grip and down on its other side, as the designer holds his controller
def curl3(P, a, b, t=20): P['fingers3'] = (0, a, 0); P['tips3'] = (0, b, 0); P['thumb3'] = (0, t, 0)
LEAN = {'hips': (0, 5, 6), 'spine': (1, -4, 0), 'chest': (0, -3, 4), 'thighR': (2, -7, -8), 'shinR': (-3, 0, 0), 'thighL': (6, -8, 12), 'shinL': (-10, 0, 0), 'footL': (4, 3, 0), 'footR': (0, 2, 0)}
def st(b):
    def f():
        P = hang(); P.update(LEAN); P['chest'] = (b, -3, 4); P['neck'] = (0, 1, -2); P['head'] = (5 - b * .5, 3, -7); curl(P, 'R', 30, 36, -4); curl(P, 'L', 24, 30, 6); curl3(P, 10, 16, -4); P['upperarmL'] = (6, -24, 0); turn(P, (0, 0, -.012 - .003 * b))
        reach('R', (.232, .150, 1.150 + .002 * b), (1, -.45, -.1), (-.72, .16, -.60), (.10, .35, .60)); reach3((.372, .060, 1.030 + .004 * b), (1, -.6, .1), (-.30, .10, -.92), (-.10, .95, .10))
    return f
clip('idle', [(0, st(0)), (15, st(.8)), (30, st(1.6)), (45, st(.8)), (60, st(0))])
def tip():
    """one hand at his hat, the other under the poncho, and the third has already drawn"""
    P = hang(); P.update({'hips': (0, 0, -14), 'spine': (-2, 0, -5), 'chest': (-1, 0, -8), 'neck': (0, 2, 8), 'head': (8, 4, 14), 'thighL': (16, 0, 6), 'shinL': (-17, 0, 0), 'footL': (2, 0, 0), 'thighR': (-9, 0, -8), 'shinR': (-8, 0, 0), 'footR': (12, 0, 0)}); curl(P, 'R', 30, 40, 4); curl(P, 'L', 30, 36, 8); curl3(P, 66, 74, 30); P['upperarmL'] = (8, -26, 0); turn(P, (0, 0, -.022))
    reach('R', (.300, .300, 1.735), (1, -.2, -.55), (-.42, -.02, .55), (-.55, -.65, .10)); gun3((.255, .420, 1.235), (0, 1, .02), (0, 0, 1))
clip('tip', [(0, tip)])
def fold():
    P = hang(); P.update({'hips': (0, 0, -10), 'spine': (1, 0, -4), 'chest': (2, 0, -6), 'neck': (0, 2, 6), 'head': (6, 3, 12), 'thighL': (12, 0, 6), 'shinL': (-13, 0, 0), 'thighR': (-6, 0, -8), 'shinR': (-6, 0, 0), 'footR': (9, 0, 0)}); curl(P, 'R', 24, 30, 0); curl(P, 'L', 24, 30, 0); curl3(P, 66, 74, 30); turn(P, (0, 0, -.015))
    reach('L', (.075, .235, 1.330), (-1, .3, -.7), (.86, -.10, .12), (.05, .10, 1)); reach('R', (-.080, .285, 1.375), (1, .3, -.7), (-.86, -.12, .10), (.05, .10, 1)); gun3((.330, .420, 1.260), (0, 1, .02), (0, 0, 1))
clip('fold', [(0, fold)])
def ready():
    P = hang(); P.update({'hips': (0, 0, -22), 'spine': (-3, 0, -5), 'chest': (-3, 0, -9), 'neck': (0, 2, 12), 'head': (7, 2, 22), 'thighL': (22, 0, 6), 'shinL': (-24, 0, 0), 'footL': (2, 0, 0), 'thighR': (-12, 0, -9), 'shinR': (-14, 0, 0), 'footR': (16, 0, 0)}); curl(P, 'R', 22, 26, 0); curl(P, 'L', 30, 36, 8); curl3(P, 66, 74, 30); P['upperarmR'] = (-22, 22, 0); P['upperarmL'] = (10, -22, 0); turn(P, (0, 0, -.045)); gun3((.215, .520, 1.385), (0, 1, 0), (0, 0, 1))
clip('ready', [(0, ready)])
def srun(p):
    def f():
        s, c = math.sin(p), math.cos(p); P = hang(); amp, bend, lean = 38, 70, -10
        for side, m in (('R', 1), ('L', -1)): t = s * m; lift = max(0, c * m); P['thigh' + side] = (amp * t + 7, 0, 0); P['shin' + side] = (-12 - bend * lift - 10 * max(0, -t), 0, 0); P['foot' + side] = (9 * t + 12 * lift, 0, 0); P['upperarm' + side] = (-28 * t + 4, 16 * m, 0); P['forearm' + side] = (34 - 14 * t, 8 * m, 10 * m); curl(P, side, 40, 44, 14)
        P['hips'] = (0, 0, 8 * s); P['spine'] = (lean, 0, -5 * s); P['chest'] = (lean * .8, 2 * c, -8 * s); P['head'] = (-lean * 1.3, 0, 6 * s); P['ponB'] = (-26 + 5 * math.sin(2 * p), 0, 0); P['ponF'] = (6 + 14 * max(0, -s), 0, 0); curl3(P, 66, 74, 30); dz = -.040 + .034 * abs(c); turn(P, (0, 0, dz)); gun3((.300 + .012 * s, .230 + .030 * c, 1.150 + dz), (.02, 1, -.22), (0, 0, 1), (.9, -.8, -.2))
    return f
clip('run', [(i * 2, srun(2 * math.pi * i / 10)) for i in range(11)])

# what he sees himself, a mock for the picture tool eyes.gd: his eye at (0, .10, 1.80), looking along y
EYE = V((0, .10, 1.80))
def own(s, grip, along_, up, pole, k=.70):
    """an ordinary hand of his round a pistol grip, as gun3 does it"""
    a = V(along_).normalized(); u = V(up); u = (u - a * u.dot(a)).normalized(); x = a.cross(u) * (1 if s == 'R' else -1); g = V(grip); d = (a * .93 - u * .36).normalized(); reach(s, g - d * .100 * k + x * .034 * k - u * .032, pole, d, u * .93 + a * .36)
def e(x, y, z): return EYE + V((x, y, z))
FT = (0, 1, .0)
def base_():
    P = hang(); curl3(P, 66, 74, 30); curl(P, 'R', 72, 84, -18); curl(P, 'L', 72, 84, -18); return P
def fp_one(): turn(base_()); gun3(e(.150, .42, -.200), (-.012, 1, .025), (0, 0, 1), (.8, -.2, -.8))
def fp_load():
    P = base_(); curl(P, 'R', 26, 34, 10); curl(P, 'L', 30, 40, 24); turn(P); gun3(e(.165, .37, -.190), (-.16, 1, .20), (-.35, 0, 1), (.8, -.2, -.8))
    reach('L', e(.022, .425, -.205), (-1, 0, -.7), (.74, .60, .16), (.1, .2, 1)); reach('R', e(.235, .30, -.330), (1, -.1, -.6), (-.35, .75, .55), (-.6, .1, .7))
def fp_all():
    turn(base_()); gun3(e(.035, .45, -.215), (-.003, 1, .035), (0, 0, 1), (.8, -.2, -.8)); own('R', e(.275, .43, -.205), (-.015, 1, .02), (.10, 0, 1), (1, -.2, -.7)); own('L', e(-.235, .43, -.205), (.015, 1, .02), (-.10, 0, 1), (-1, -.2, -.7))
for n_, f_ in (('fp_one', fp_one), ('fp_load', fp_load), ('fp_all', fp_all)): clip(n_, [(0, f_)])
