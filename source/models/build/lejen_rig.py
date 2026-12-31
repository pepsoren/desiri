# Lejen's own bones and what follows them; run inside rig.py. The third arm: upperarm3, forearm3, hand3, fingers3, tips3, thumb3. ponF, ponB: the hanging halves of the poncho. The pistol lies on 'weapon', which rests in the holster.
from mathutils import Matrix as Mx_
S3_, E3_, W3_ = V((.128, -.012, 1.347)), V((.318, -.082, 1.115)), V((.392, .030, .7929)); D3_, T3_, N3_ = fr((.09, .16, -.98), (-.42, .90, .10)); K3 = 1.34; h3 = lambda t, a=0, n=0: W3_ + (D3_ * t + T3_ * a + (N3_ if N3_.x > 0 else -N3_) * n) * K3
B['upperarm3'] = (S3_, E3_, 'chest'); B['forearm3'] = (E3_, W3_, 'upperarm3'); B['hand3'] = (W3_, h3(.0865), 'forearm3'); B['fingers3'] = (h3(.0865), h3(.120), 'hand3'); B['tips3'] = (h3(.120), h3(.160), 'fingers3'); B['thumb3'] = (h3(.026, .026, -.006), h3(.087, .058, -.020), 'hand3')
B['ponF'] = (V((-.10, .13, 1.18)), V((-.10, .17, .80)), 'spine'); B['ponB'] = (V((.0, -.15, 1.18)), V((.0, -.20, .72)), 'spine')
SEAT = Mx_.Translation((.2085, -.066, .990)) @ Mx_.Rotation(math.radians(-3.5), 4, 'Y') @ Mx_.Rotation(math.radians(-97), 4, 'X'); B['weapon'] = (SEAT.translation.copy(), SEAT.translation + V((0, .1, 0)), 'thighR')
if GAME:        # as build/lejen_grip.py found it: the pistol's place in the hand as the model stands
    import json; g3_ = json.load(open(os.path.join(here, '..', 'out', 'lejen_arms', 'grip_third.json'))); R3_ = Matrix((D3_, T3_, N3_)).transposed() @ Matrix(g3_['R']).transposed(); p3_ = W3_ - R3_ @ V(g3_['t']); B.pop('weapon'); B['weapon'] = (p3_, p3_ + V((0, .1, 0)), 'hand3')
def lj_trunk(P):
    W = trunk(P); x, y, z = P.T; n = ss(1.585, 1.66, z)[:, None]; h = ss(1.67, 1.73, z)[:, None]; return W * (1 - n) + rigid('neck')(P) * n * (1 - h) + rigid('head')(P) * n * h
def lj_arm3(P):
    s_, e_, w_, d, t_ = (np.array(v) for v in (S3_, E3_, W3_, D3_, T3_)); W = zero(P); u, f = (e_ - s_) / np.linalg.norm(e_ - s_), (w_ - e_) / np.linalg.norm(w_ - e_); n1, n2 = u + f, f + d; n1 /= np.linalg.norm(n1); n2 /= np.linalg.norm(n2)
    e = ss(-.055, .055, (P - e_) @ n1); h = ss(-.030, .030, (P - w_) @ n2); q = (P - w_) @ d / K3; a = (P - w_) @ t_ / K3; th = ss(.030, .046, a + .25 * (q - .06)) * ss(.030, .050, q) * ss(.112, .100, q - .3 * (a - .04)); f1 = ss(.078, .096, q) * (1 - th); f2 = ss(.112, .128, q) * (1 - th); hnd = e * h
    W[:, I['upperarm3']] = 1 - e; W[:, I['forearm3']] = e * (1 - h); W[:, I['thumb3']] = hnd * th; W[:, I['fingers3']] = hnd * (f1 - f2); W[:, I['tips3']] = hnd * f2; W[:, I['hand3']] = hnd * (1 - th - f1); return W
def lj_stub(P):
    s_, e_ = np.array(S3_), np.array(E3_); u = (e_ - s_) / np.linalg.norm(e_ - s_); t = ss(.045, .125, (P - s_) @ u)[:, None]; return lj_trunk(P) * (1 - t) + rigid('upperarm3')(P) * t
def lj_poncho(P):
    """over his left arm it goes with the arm, below that it hangs"""
    x, y, z = P.T; W = lj_trunk(P); lo = 1 - ss(.86, 1.24, z); f = ss(-.05, .05, y); W *= (1 - lo)[:, None]; W[:, I['ponF']] += lo * f; W[:, I['ponB']] += lo * (1 - f)
    X = -x; az = np.interp(X, [.10, .196, .35, .482], [1.60, 1.577, 1.337, 1.111]); o = ss(.13, .27, X) * (1 - ss(.06, .34, az - z)) ; o = np.maximum(o, ss(.30, .40, X) * (1 - ss(.10, .40, az - z))) ; e = ss(.31, .42, X); A = zero(P); A[:, I['upperarmL']] = 1 - e * .85; A[:, I['forearmL']] = e * .85; o = (o * .94)[:, None]; return W * (1 - o) + A * o
def lj_flap(P): x, y, z = P.T; o = ss(.14, .25, x) * ss(1.45, 1.58, z) * .45; W = lj_trunk(P) * (1 - o)[:, None]; W[:, I['upperarmR']] += o; return W
def lj_jacket(P): return lj_trunk(P)
def lejen_who(part, base, s):
    if part in ('hat', 'face', 'hair'): return rigid('head')
    if part == 'poncho': return lj_poncho
    if part == 'cowl': return lj_flap if base.startswith('Thrown') else mix(chest=.8, neck=.2)
    if part == 'hole': return lj_stub
    if part == 'arm3': return lj_arm3
    if part in ('sleeveR', 'handR'): return armw('R', .10)
    if part in ('sleeveL', 'handL'): return armw('L', .10)
    if part == 'legs': return rigid('foot' + s) if base.startswith(('Sole', 'Heel')) else legw
    if part == 'iron': return rigid('weapon')
    if part == 'holster': return mix(thighR=.85, hips=.15) if base != 'ThighStrap' else rigid('thighR')
    return lj_trunk
