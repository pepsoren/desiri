"""The creature's own bones, and what follows them: added to the healer's skeleton by rig.py, so both are one figure in the game.
Numbers are the ones buddy.py builds with (it stands on its own ground there); RIDE sets it on his left shoulder."""
import math, numpy as np
from mathutils import Vector as V, Matrix, Euler
HK = .80; HR = dict(c=(.0425, .1900, .3080), yaw=4, tilt=-7, roll=3); HL = dict(c=(-.0455, .1960, .2990), yaw=-5, tilt=-9, roll=-5)
ARM = dict(R=dict(sh=(.128, .062, .432), el=(.205, .020, .240), wr=(.176, .172, .062), d=(.02, .97, -.22), s=(-.97, .05, .2), k=1.0), L=dict(sh=(-.128, .062, .432), el=(-.246, .066, .282), wr=(-.098, .186, .188), d=(.22, .42, -.88), s=(.80, .42, .40), k=.92))
HIP, KNEE, ANK, TOE = (.092, -.205, .372), (.130, -.112, .205), (.122, -.270, .134), (.140, -.165, .030)
TOPY = [-.300, -.284, -.219, -.142, -.050, .040, .130, .194]; TOPZ = [.300, .348, .490, .555, .587, .587, .555, .510]
QY = [-.246, -.232, -.214, -.186, -.158, -.128, -.098, -.066, -.034, .000, .034, .066, .096, .122, .146, .166]
top = lambda y: float(np.interp(y, TOPY, TOPZ))
def place(at, pitch, yaw=0, roll=0):
    """its shoulders' middle at a point, its front lifted by pitch, turned to his left by yaw"""
    return Matrix.Translation(V(at)) @ Matrix.Rotation(math.radians(yaw), 4, 'Z') @ Matrix.Rotation(math.radians(pitch), 4, 'X') @ Matrix.Rotation(math.radians(roll), 4, 'Y') @ Matrix.Translation(-V((0, .060, .440)))
RIDE = place((-.315, .015, 1.600), 40, 16)
def head_rot(h): return np.array(Euler([math.radians(a) for a in (h['tilt'], h['roll'], -h['yaw'])]).to_matrix())
def at_head(h, q): return tuple(np.array(h['c']) + head_rot(h) @ (np.array(q) * HK))
def spread(d, s): d = V(d).normalized(); s = V(s); return d, (s - d * s.dot(d)).normalized()
B = {'b_hips': ((0, -.205, .40), (0, -.100, .44), 'chest'), 'b_spine': ((0, -.100, .44), (0, 0, .45), 'b_hips'), 'b_chest': ((0, 0, .45), (0, .100, .44), 'b_spine'), 'b_neck': ((0, .100, .44), (0, .165, .42), 'b_chest'), 'b_head': ((0, .165, .42), (0, .28, .42), 'b_neck')}
for s, h in (('R', HR), ('L', HL)): B['b_jaw' + s] = (at_head(h, (0, .012, .070)), at_head(h, (0, .100, .020)), 'b_head')
for s, a in ARM.items():
    d, sd = spread(a['d'], a['s']); w = V(a['wr']); k = a['k']; q = lambda t, b=0: tuple(w + (d * t + sd * b) * k)
    B['b_upper' + s] = (a['sh'], a['el'], 'b_chest'); B['b_fore' + s] = (a['el'], a['wr'], 'b_upper' + s); B['b_hand' + s] = (a['wr'], q(.082), 'b_fore' + s); B['b_fingers' + s] = (q(.082), q(.122), 'b_hand' + s); B['b_tips' + s] = (q(.122), q(.18), 'b_fingers' + s); B['b_thumb' + s] = (q(.030, .040), q(.098, .100), 'b_hand' + s)
for s, m in (('R', 1), ('L', -1)):
    f = lambda v: (v[0] * m, v[1], v[2]); B['b_thigh' + s] = (f(HIP), f(KNEE), 'b_hips'); B['b_shin' + s] = (f(KNEE), f(ANK), 'b_thigh' + s); B['b_foot' + s] = (f(ANK), f(TOE), 'b_shin' + s); B['b_toes' + s] = (f(TOE), f((TOE[0], TOE[1] + .06, .015)), 'b_foot' + s)
def link(y): return 'b_hips' if y < -.13 else 'b_spine' if y < -.02 else 'b_chest' if y < .115 else 'b_neck'
for i, y in enumerate(QY): dy = (top(y + .02) - top(y - .02)) / .04; n = V((0, -dy, 1)).normalized(); r = V((.004, y, top(y))); B[f'b_quill{i}'] = (tuple(r - n * .012), tuple(r + n * .08), link(y))
BONES = {n: (tuple(RIDE @ V(a)), tuple(RIDE @ V(t)), p) for n, (a, t, p) in B.items()}
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def follow(part, base, I, count):
    """which bones a piece of it follows; points in its own standing place"""
    zero = lambda P: np.zeros((len(P), count)); arr = np.array
    def rigid(n):
        def f(P): W = zero(P); W[:, I[n]] = 1; return W
        return f
    def bend(P, p, a, b, w): a, b = arr(a), arr(b); n = a / np.linalg.norm(a) + b / np.linalg.norm(b); n /= np.linalg.norm(n); return ss(-w, w, (P - arr(p)) @ n)
    def trunk(P): W = zero(P); y = P[:, 1]; a, b, c = ss(-.16, -.05, y), ss(-.05, .05, y), ss(.10, .165, y); W[:, I['b_hips']] = 1 - a; W[:, I['b_spine']] = a * (1 - b); W[:, I['b_chest']] = b * (1 - c); W[:, I['b_neck']] = c; return W
    if part == 'body': return trunk
    if part == 'quills': return rigid('b_quill' + ''.join(c for c in base if c.isdigit()))
    if part == 'heads' and base != 'Heads': return rigid('b_head')
    if part == 'teeth': n = base[5] if base.startswith('Tooth') else base[6]; return rigid('b_head' if base[6:7] == 'U' else 'b_jaw' + n)
    if part == 'heads':
        def f(P):
            W = zero(P); hd = ss(.095, .175, P[:, 1]); r = ss(-.007, .004, P[:, 0]); tot = np.zeros(len(P))
            for s, h, w in (('R', HR, r), ('L', HL, 1 - r)):
                q = (P - arr(h['c'])) @ head_rot(h) / HK; x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]; line = .0478 - .22 * np.clip(x - .016, 0, .1); cut = ss(.0012, -.0012, z - line); soft = ss(.088, .030, z); e = ss(.0365, .052, x); j = (cut * (1 - e) + soft * e) * ss(-.005, .045, y) * w * hd; W[:, I['b_jaw' + s]] = j; tot += j
            W[:, I['b_head']] = hd - tot; W[:, I['b_neck']] = 1 - hd; return W
        return f
    if part in ('armR', 'armL'):
        s = part[-1]; a = ARM[s]; k = a['k']; d, sd = (arr(v) for v in spread(a['d'], a['s'])); sh, el, wr = arr(a['sh']), arr(a['el']), arr(a['wr'])
        if base.startswith('Nail'): return rigid(('b_thumb' if base[-1] == '4' else 'b_tips') + s)
        def f(P):
            W = zero(P); e = bend(P, el, el - sh, wr - el, .035); h = bend(P, wr, wr - el, d, .026) * ss(.4, .8, (P - el) @ (wr - el) / ((wr - el) @ (wr - el))); t = (P - wr) @ d / k; q = (P - wr) @ sd / k; th = ss(.044, .058, q) * ss(.100, .070, t); f1 = ss(.070, .094, t) * (1 - th); f2 = ss(.112, .132, t) * (1 - th); f1 = f1 - f2; r = e * h
            u = 1 - e; b = (1 - ss(-.05, .035, (P - sh) @ (el - sh) / np.linalg.norm(el - sh))) * u * .8; W[:, I['b_chest']] = b; W[:, I['b_upper' + s]] = u - b; W[:, I['b_fore' + s]] = e * (1 - h); W[:, I['b_thumb' + s]] = r * th; W[:, I['b_fingers' + s]] = r * f1; W[:, I['b_tips' + s]] = r * f2; W[:, I['b_hand' + s]] = r * (1 - th - f1 - f2); return W
        return f
    s = 'L' if base.startswith(('LegL', 'NailFL')) else 'R'; m = 1 if s == 'R' else -1
    if base.startswith('Nail'): return rigid('b_toes' + s)
    def f(P):
        P = P * arr((m, 1, 1)); W = zero(P); hp, kn, an, to = (arr(v) for v in (HIP, KNEE, ANK, TOE)); e = bend(P, kn, kn - hp, an - kn, .045) * ss(.33, .27, P[:, 2]); h = bend(P, an, an - kn, to - an, .030) * ss(.20, .15, P[:, 2]); t = ss(-.022, .022, P[:, 1] - to[1]) * ss(.09, .07, P[:, 2]); h = np.maximum(h, t)
        b = ss(.36, .47, P[:, 2]) * .6; W[:, I['b_hips']] = b * (1 - e); W[:, I['b_thigh' + s]] = (1 - e) * (1 - b); W[:, I['b_shin' + s]] = e * (1 - h); W[:, I['b_foot' + s]] = e * h * (1 - t); W[:, I['b_toes' + s]] = e * h * t; return W
    return f
