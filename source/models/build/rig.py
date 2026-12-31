"""Joins a hero's parts into one skinned mesh with colours in the vertices, a skeleton and the clips idle, run and ready.
blender -b -P build/rig.py -- ines|morra|koshen|merjensy   (props without bones: ines_gun, morra_kite, morra_charge)"""
import sys, os, math, bpy, numpy as np
from mathutils import Vector, Matrix, Euler
here = os.path.dirname(os.path.abspath(__file__)); K = sys.argv[-1]; src = os.path.join(here, '..', 'out', K); V = Vector; OUT = K; SKINS = dict(merjensy_white='merjensy', ines_winter='ines', ines_gun_winter='ines_gun', sella_rain='sella', lejen_game='lejen'); K = SKINS.get(K, K); GAME = OUT == 'lejen_game'; src = os.path.join(here, '..', 'out', K) if GAME else src; TORN = K == 'korda_torn'; K = 'korda' if TORN else K; ALONE = K == 'mender'; CREATURE = K == 'mender_buddy'; K = 'mender' if K.startswith('mender') else K; src = os.path.join(here, '..', 'out', K) if K == 'mender' else src; sys.path.insert(0, here)
# lejen_game: thinner, no pistol on him, the weapon's bone in his third hand
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def fr(d, s): d = V(d).normalized(); s = V(s); s = (s - d * s.dot(d)).normalized(); return d, s, s.cross(d)
# ---------- each hero's joints, measured in their own build file ----------
C = dict(
 lejen=dict(hips=1.06, spine=1.16, chest=1.36, neck=1.635, head=1.71, hy=.01, SH=(.196, -.022, 1.577), EL=(.350, -.048, 1.337), WR=(.482, .034, 1.111), D=(.235, .070, -.968), S=(-.45, .88, .05), k=.64, HIP=(.088, .0, 1.035), KN=(.112, .012, .585), AN=(.134, -.022, .112), TOE=(.17, .13, .02), split=((1.08, 1.22), (1.28, 1.46)), leg=((.86, 1.03), (.50, .66), (.08, .17)), drop=18, fdrop=8),
 ines=dict(hips=1.00, spine=1.10, chest=1.30, neck=1.585, head=1.64, hy=.0, SH=(.166, -.02, 1.488), EL=(.324, -.0005, 1.277), WR=(.4984, .027, 1.0785), D=(.61, .072, -.86), S=(-.30, .95, 0), k=.64, HIP=(.085, .004, .95), KN=(.106, .003, .50), AN=(.124, -.028, .12), TOE=(.150, .11, .02), split=((1.02, 1.18), (1.24, 1.42)), flap=(.50, 1.02), leg=((.80, 1.0), (.42, .58), (.08, .16)), drop=20, fdrop=10),
 morra=dict(hips=.86, spine=.95, chest=1.08, neck=1.30, head=1.365, hy=.0, SH=(.17, -.03, 1.225), EL=(.430, -.01, 1.022), WR=(.636, 0, .828), D=(.098, .055, -.142), S=(-.38, .92, 0), k=.66, HIP=(.090, .01, .84), KN=(.130, .024, .50), AN=(.154, -.014, .12), TOE=(.19, .13, .02), split=((.90, 1.0), (1.03, 1.16)), leg=((.70, .86), (.43, .56), (.08, .16)), drop=26, fdrop=6),
 koshen=dict(hips=.78, spine=.88, chest=1.10, neck=1.36, head=1.40, hy=.18, SH=(.350, .040, 1.335), EL=(.560, -.050, 1.090), WR=(.706, .180, .820), D=(.035, .100, -.150), S=(-.60, .78, .05), k=.9, HIP=(.165, .0, .66), KN=(.190, .03, .40), AN=(.190, -.03, .13), TOE=(.23, .17, .03), split=((.80, .96), (1.0, 1.24)), leg=((.55, .74), (.32, .48), (.11, .19)), drop=12, fdrop=6),
 merjensy=dict(hips=1.15, spine=1.27, chest=1.36, neck=1.86, head=1.92, hy=.08, SH=(.2542, .0598, 1.729), EL=(.4972, .015, 1.3047), WR=(.7084, .1402, .9215), D=(.0636, .084, -.2206), S=(-.30, .95, 0), k=.86, HIP=(.1888, -.0037, 1.1439), KN=(.1869, .028, .6355), AN=(.185, -.0224, .1084), TOE=(.19, .20, .02), split=((1.2, 1.3), (1.3, 1.36)), leg=((1.2, 1.3), (.6, .66), (.08, .13)), drop=22, fdrop=8),
 reva=dict(hips=.97, spine=1.07, chest=1.22, neck=1.555, head=1.615, hy=.01, SH=(.208, -.012, 1.475), EL=(.392, -.035, 1.222), WR=(.505, .060, .985), D=(.244, .214, -.946), S=(-.35, .92, 0), k=.74, HIP=(.090, .0, .90), KN=(.128, .012, .52), AN=(.146, -.020, .11), TOE=(.185, .13, .02), split=((1.0, 1.12), (1.16, 1.34)), leg=((.76, .92), (.45, .59), (.07, .13)), drop=18, fdrop=6),
 azza=dict(hips=.98, spine=1.07, chest=1.24, neck=1.575, head=1.665, hy=.006, SH=(.166, -.012, 1.470), EL=(.335, -.035, 1.232), WR=(.440, .058, 1.012), D=(.1978, .2134, -.9567), S=(-.35, .92, 0), k=.64, HIP=(.086, 0, .90), KN=(.106, .010, .50), AN=(.116, -.018, .11), TOE=(.128, .11, .02), split=((1.0, 1.10), (1.16, 1.32)), leg=((.78, .94), (.45, .56), (.10, .15)), drop=22, fdrop=9),
 sella=dict(hips=.51, spine=.58, chest=.68, neck=.835, head=.915, hy=.004, SH=(.108, -.006, .792), EL=(.200, -.016, .640), WR=(.272, .040, .508), D=(.388, .273, -.868), S=(-.35, .92, 0), k=.385, HIP=(.066, 0, .48), KN=(.074, .006, .275), AN=(.083, -.012, .075), TOE=(.092, .08, .012), split=((.53, .63), (.66, .77)), leg=((.36, .47), (.23, .31), (.055, .10)), drop=26, fdrop=10),
 korda=dict(hips=.96, spine=1.07, chest=1.24, neck=1.545, head=1.615, hy=.006, SH=(.200, -.012, 1.475), EL=(.415, -.032, 1.270), WR=(.615, .045, 1.080), D=(.60, .22, -.77), S=(-.25, .95, .05), k=.74, HIP=(.094, 0, .88), KN=(.120, .010, .50), AN=(.134, -.018, .11), TOE=(.168, .13, .02), split=((1.0, 1.12), (1.16, 1.34)), leg=((.76, .92), (.42, .56), (.08, .15)), drop=32, fdrop=8),
 anka=dict(hips=1.00, spine=1.13, chest=1.27, neck=1.595, head=1.700, hy=-.020, SH=(.245, -.012, 1.560), EL=(.372, -.022, 1.292), WR=(.486, .048, 1.050), D=(.10, .10, -.99), S=(-.35, .93, .05), k=.80, HIP=(.112, 0, .94), KN=(.190, .010, .575), AN=(.232, -.022, .150), TOE=(.278, .165, .03), split=((1.10, 1.20), (1.19, 1.31)), leg=((.84, 1.00), (.51, .63), (.11, .19)), drop=14, fdrop=8),
 moda=dict(hips=.86, spine=.98, chest=1.22, neck=1.70, head=1.78, hy=.05, SH=(.440, -.035, 1.60), EL=(.680, -.025, 1.285), WR=(.940, .075, 1.045), D=(.60, .10, -.79), S=(-.36, 1, -.15), k=1.0, HIP=(.215, .0, .82), KN=(.245, .02, .485), AN=(.285, -.02, .15), TOE=(.31, .20, .03), split=((.86, 1.06), (1.10, 1.36)), leg=((.66, .84), (.40, .50), (.10, .16)), drop=22, fdrop=8,
  right=((.55, 0, 1.56), (.80, -.03, 1.20), (.952, .284, .811), (.28, .58, -.72), (-.2, .8, .55))),
 mender=dict(hips=.98, spine=1.08, chest=1.26, neck=1.585, head=1.665, hy=-.004, SH=(.220, -.005, 1.484), EL=(.408, -.022, 1.262), WR=(.556, .040, 1.058), D=(.18, .10, -.98), S=(-.30, .95, .04), k=.66, HIP=(.088, 0, .93), KN=(.128, .012, .54), AN=(.150, -.030, .110), TOE=(.178, .11, .02), split=((1.02, 1.14), (1.18, 1.34)), leg=((.80, .96), (.47, .61), (.07, .13)), drop=26, fdrop=10, thumb=(.064, .082),
  right=((.220, -.005, 1.484), (.418, -.022, 1.172), (.590, .040, .872), (.10, .10, -.99), (-.30, .95, .06))),
 bali=dict(hips=.98, spine=1.08, chest=1.24, neck=1.520, head=1.600, hy=-.012, SH=(.206, -.028, 1.408), EL=(.313, -.058, 1.186), WR=(.420, .026, .976), D=(.205, .055, -.975), S=(-.55, .83, .05), k=.68, HIP=(.094, 0, .93), KN=(.150, -.012, .54), AN=(.185, -.064, .105), TOE=(.226, .080, .02), split=((1.02, 1.16), (1.18, 1.34)), leg=((.80, .98), (.47, .61), (.07, .13)), drop=16, fdrop=4)).get(K)
CAPE_ = [(0, -.125, 1.50), (0, -.255, 1.10), (0, -.345, .66), (0, -.395, .20)]
EXTRA = {'korda': {'reelR': ((.176, -.292, 1.615), (.176, -.392, 1.615), 'chest'), 'reelL': ((-.176, -.292, 1.615), (-.176, -.392, 1.615), 'chest')}, 'azza': {'cape1': (CAPE_[0], CAPE_[1], 'chest'), 'cape2': (CAPE_[1], CAPE_[2], 'cape1'), 'cape3': (CAPE_[2], CAPE_[3], 'cape2'), 'plait': ((.086, .158, 1.42), (.084, .150, 1.02), 'chest')}, 'reva': {'cloth1': ((.120, .134, 1.075), (.150, .176, .86), 'hips'), 'cloth2': ((.150, .176, .86), (.172, .155, .58), 'cloth1')}, 'moda': {'barrels': ((1.10, .60, .43), (1.127, .656, .36), 'forearmR')}, 'ines': {'tail1': ((0, -.13, 1.755), (0, -.150, 1.62), 'head'), 'tail2': ((0, -.150, 1.62), (0, -.166, 1.48), 'tail1')}, 'koshen': {'sign': ((0, -.24, 1.10), (0, -.33, 1.50), 'chest')}, 'morra': {}, 'merjensy': {}}.get(K, {})
if K == 'mender':
    import mender_bones as buddy
    EXTRA = {'hat': ((0, .008, 1.850), (0, .008, 1.95), 'head'), **{'fringe' + n: ((x * .268, .008 + y * .268, 1.842), (x * .268, .008 + y * .268, 1.745), 'hat') for n, x, y in (('F', 0, 1), ('B', 0, -1), ('R', 1, 0), ('L', -1, 0))}, 'tail1': ((-.170, .030, .985), (-.206, .028, .80), 'hips'), 'tail2': ((-.206, .028, .80), (-.222, .006, .56), 'tail1'), **({} if ALONE else buddy.BONES)}
    if CREATURE: C = None
if TORN:
    from korda_whips import WHIPS, curve
    for n_, (p_, P_) in WHIPS.items():
        q_ = curve(P_, 5)
        for i in range(4): EXTRA[f'{n_}{i + 1}'] = (tuple(q_[i]), tuple(q_[i + 1]), p_ if i == 0 else f'{n_}{i}')
def whipw(n):
    C_ = curve(WHIPS[n][1], 121)
    def f(P):
        W = zero(P); t = np.argmin(np.linalg.norm(P[:, None] - C_[None], axis=2), 1) / 120 * 4 - .5
        for i in range(4): W[:, I[f'{n}{i + 1}']] = np.clip(1 - np.abs(np.clip(t, 0, 3) - i), 0, 1)
        return W
    return f
if K == 'morra':
    for s, m in (('R', 1), ('L', -1)): EXTRA.update({f'cloth1{s}': ((m * .12, -.21, 1.26), (m * .19, -.27, 1.03), 'chest'), f'cloth2{s}': ((m * .19, -.27, 1.03), (m * .30, -.37, .76), f'cloth1{s}'), f'cloth3{s}': ((m * .30, -.37, .76), (m * .40, -.58, .40), f'cloth2{s}')})
if K == 'merjensy':
    for t, x in (('a', .7402), ('b', .4748), ('c', -.7364)): EXTRA[f'lamp_{t}'] = ((x, -.0617, 1.938), (x, -.0617, 1.70), 'chest')
rig = None; names = ['root']; B = {}
if C:
    D_, S_, N_ = fr(C['D'], C['S']); N_ = N_ if N_.x > 0 else -N_; SH, EL, WR, k = V(C['SH']), V(C['EL']), V(C['WR']), C['k']; J = {q: (SH, EL, WR, D_, S_, N_) for q in 'RL'}
    if 'right' in C: a_, b_, c_, d_, e_ = C['right']; J['R'] = (V(a_), V(b_), V(c_)) + fr(d_, e_)
    hd = lambda t, s=0, n=0, q='R': J[q][2] + (J[q][3] * t + J[q][4] * s + J[q][5] * n) * k
    c = lambda y, z: (0, y, C[z]); h = C['hy']
    B = {'hips': (c(0, 'hips'), c(0, 'spine'), None), 'spine': (c(0, 'spine'), c(0, 'chest'), 'hips'), 'chest': (c(0, 'chest'), c(h * .5, 'neck'), 'spine'), 'neck': (c(h * .5, 'neck'), c(h, 'head'), 'chest'), 'head': (c(h, 'head'), (0, h + .02, C['head'] + .2), 'neck')}
    for s, m in (('R', 1), ('L', -1)):
        f = lambda v: V((v[0] * m, v[1], v[2])); SH, EL, WR = J[s][:3]; hd_ = hd; hq = lambda t, a=0, n=0, s=s: hd(t, a, n, s)
        B['shoulder' + s] = (f((SH.x * .35, SH.y, SH.z + .04)), f(SH), 'chest'); B['upperarm' + s] = (f(SH), f(EL), 'shoulder' + s); B['forearm' + s] = (f(EL), f(WR), 'upperarm' + s); B['hand' + s] = (f(WR), f(hq(.13)), 'forearm' + s)
        B['fingers' + s] = (f(hq(.13)), f(hq(.215)), 'hand' + s); B['tips' + s] = (f(hq(.215)), f(hq(.31)), 'fingers' + s); B['thumb' + s] = (f(hq(.075, .10, -.026)), f(hq(.20, .14, -.056)), 'hand' + s)
        B['thigh' + s] = (f(C['HIP']), f(C['KN']), 'hips'); B['shin' + s] = (f(C['KN']), f(C['AN']), 'thigh' + s); B['foot' + s] = (f(C['AN']), f(C['TOE']), 'shin' + s)
        if K == 'azza': B['coatF' + s] = (f((.10, .09, 1.02)), f((.18, .20, .40)), 'hips'); B['coatB' + s] = (f((.10, -.10, 1.02)), f((.18, -.22, .40)), 'hips')
        if K == 'korda': B['coatF' + s] = (f((.12, .11, 1.02)), f((.21, .20, .56)), 'hips'); B['coatB' + s] = (f((.12, -.12, 1.02)), f((.21, -.22, .56)), 'hips')
        if K == 'sella': B['coatF' + s] = (f((.075, .075, .57)), f((.13, .12, .31)), 'hips'); B['coatB' + s] = (f((.075, -.075, .57)), f((.13, -.13, .31)), 'hips')
        if K == 'anka': B['coatF' + s] = (f((.055, .135, 1.09)), f((.065, .165, .48)), 'hips'); B['coatB' + s] = (f((.055, -.125, 1.09)), f((.065, -.165, .48)), 'hips'); B['plate' + s] = (f((.165, .010, 1.12)), f((.235, .010, .88)), 'hips')
        if K == 'ines': B['coatF' + s] = (f((.11, .11, 1.02)), f((.24, .13, .25)), 'hips'); B['coatB' + s] = (f((.11, -.08, 1.02)), f((.20, -.24, .40)), 'hips')
    if K == 'bali': exec(compile(open(os.path.join(here, 'bali_rig.py')).read(), 'bali_rig', 'exec'))
    B.update(EXTRA); B['weapon'] = (hd(.10, 0, -.045), hd(.10, 0, -.045) + V((0, .1, 0)), 'handR')
    if K == 'bali': B['weapon'] = bali_seat()
    if K == 'lejen': exec(compile(open(os.path.join(here, 'lejen_rig.py')).read(), 'lejen_rig', 'exec'))
    arm = bpy.data.armatures.new('Rig'); rig = bpy.data.objects.new('Rig', arm); bpy.context.collection.objects.link(rig); bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
    for n, (a, t, p) in B.items(): e = arm.edit_bones.new(n); e.head, e.tail = a, t; e.parent = arm.edit_bones[p] if p else None
    bpy.ops.object.mode_set(mode='OBJECT'); names = list(B)
if CREATURE:        # its own skeleton, standing on its own ground
    B = {n: (a, t, None if p == 'chest' else p) for n, (a, t, p) in buddy.B.items()}; arm = bpy.data.armatures.new('Rig'); rig = bpy.data.objects.new('Rig', arm); bpy.context.collection.objects.link(rig); bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
    for n, (a, t, p) in B.items(): e = arm.edit_bones.new(n); e.head, e.tail = a, t; e.parent = arm.edit_bones[p] if p else None
    bpy.ops.object.mode_set(mode='OBJECT'); names = list(B)
I = {n: i for i, n in enumerate(names)}; zero = lambda P: np.zeros((len(P), len(names)))
# ---------- what follows which bone ----------
def rigid(n): return lambda P: np.eye(len(names))[[I[n]] * len(P)]
def trunk(P):
    W = zero(P); x, y, z = P.T; (a, b), (c_, d) = C['split']; c = ss(c_, d, z); sp = ss(a, b, z) * (1 - c); lo = 1 - c - sp; fl = np.zeros(len(P))
    if 'flap' in C:
        fl = (1 - ss(*C['flap'], z)) * lo; r = ss(-.07, .07, x); q = ss(-.09, .09, y)
        for n, w in (('coatFR', r * q), ('coatFL', (1 - r) * q), ('coatBR', r * (1 - q)), ('coatBL', (1 - r) * (1 - q))): W[:, I[n]] = fl * w
    W[:, I['chest']] = c; W[:, I['spine']] = sp; W[:, I['hips']] = lo - fl; return W
def coatw(P):       # the shoulder of the coat bends exactly as the sleeve in it does
    W = trunk(P); X = np.abs(P[:, 0]); o = np.maximum(ss(.060, .165, X) * ss(1.20, 1.44, P[:, 2]), ss(.185, .215, X) * ss(1.19, 1.24, P[:, 2]))[:, None]
    A = np.where((P[:, 0] > 0)[:, None], armw('R', .13)(P), armw('L', .13)(P)); return W * (1 - o) + A * o
def neckw(P):       # everything above the underside of the jaw turns with the head, chin and all; only the neck below it bends
    c, q = dict(ines=((0, 0, (1247 - 228) / 624), 1.0), morra=((0, .012, 1.352), 1.17))[K]; y, z = (P[:, 1] - c[1]) / q, (P[:, 2] - c[2]) / q
    W = zero(P); hh = ss(-.018, -.006, z - .47 * (.090 - y)); a = C['neck']; n = ss(a - .05, a + .01, P[:, 2]) * (1 - hh); W[:, I['head']] = hh; W[:, I['neck']] = n; W[:, I['chest']] = 1 - hh - n; return W
def molehead(P):
    W = zero(P); y, z = P[:, 1], P[:, 2]; hh = ss(.16, .38, y + .35 * (z - 1.42)); n = ss(.02, .20, y + .35 * (z - 1.42)) * (1 - hh); W[:, I['head']] = hh; W[:, I['neck']] = n * .8; W[:, I['chest']] = 1 - hh - n * .8; return W
def moleskin(P):
    k = ss(1.06, 1.26, P[:, 2])[:, None]; return molehead(P) * k + trunk(P) * (1 - k)
def cape(P):
    W = zero(P); x, y, z = P.T; up = ss(1.30, 1.42, z) * .5; o = ss(.17, .36, np.abs(x)) * .62 * (1 - up); W[:, I['neck']] = up; W[:, I['upperarmR']] = o * (x > 0); W[:, I['upperarmL']] = o * (x < 0); W[:, I['chest']] = 1 - up - o; return W
def cloth(s):
    def f(P): W = zero(P); z = P[:, 2]; a = ss(1.10, .98, -z * -1) if False else 1 - ss(.96, 1.12, z); b = 1 - ss(.66, .86, z); W[:, I['cloth1' + s]] = 1 - a; W[:, I['cloth2' + s]] = a * (1 - b); W[:, I['cloth3' + s]] = a * b; return W
    return f
def stripw(P): W = zero(P); z = P[:, 2]; a = ss(1.075, 1.0, -z * -1) if False else 1 - ss(.98, 1.07, z); b = 1 - ss(.76, .92, z); W[:, I['hips']] = 1 - a; W[:, I['cloth1']] = a * (1 - b); W[:, I['cloth2']] = a * b; return W
def hosew(P):       # from the drum over to the gun: how far along the bend of it a point is
    q = np.array([(.30, -.72, 1.98), (.52, -.66, 2.06), (.78, -.48, 1.96), (.94, -.22, 1.65), (.98, .02, 1.28)]); d = [0]
    for a, b in zip(q, q[1:]): d.append(d[-1] + np.linalg.norm(b - a))
    T = np.linspace(0, d[-1], 60); C_ = np.stack([np.interp(T, d, q[:, i]) for i in range(3)], 1); t = T[np.argmin(np.linalg.norm(P[:, None] - C_[None], axis=2), 1)] / d[-1]
    W = zero(P); a, b = ss(.05, .62, t), ss(.45, 1, t); W[:, I['chest']] = 1 - a; W[:, I['upperarmR']] = a * (1 - b); W[:, I['forearmR']] = a * b; return W
def azskirt(P):
    W = zero(P); x, y, z = P.T; fl = 1 - ss(.78, 1.01, z); r = ss(-.07, .07, x); q = ss(-.09, .09, y); W[:, I['hips']] = 1 - fl
    for n, w in (('coatFR', r * q), ('coatFL', (1 - r) * q), ('coatBR', r * (1 - q)), ('coatBL', (1 - r) * (1 - q))): W[:, I[n]] = fl * w
    return W
def secoat(P):
    W = trunk(P); x, y, z = P.T; fl = 1 - ss(.40, .56, z); r = ss(-.05, .05, x); q = ss(-.07, .07, y); W = W * (1 - fl)[:, None]
    for n, w in (('coatFR', r * q), ('coatFL', (1 - r) * q), ('coatBR', r * (1 - q)), ('coatBL', (1 - r) * (1 - q))): W[:, I[n]] += fl * w
    return W
def kocoat(P):
    W = trunk(P); x, y, z = P.T; fl = 1 - ss(.70, 1.04, z); r = ss(-.09, .09, x); q = ss(-.10, .10, y); W = W * (1 - fl)[:, None]
    for n, w in (('coatFR', r * q), ('coatFL', (1 - r) * q), ('coatBR', r * (1 - q)), ('coatBL', (1 - r) * (1 - q))): W[:, I[n]] += fl * w
    return W
def kocape(P): W = zero(P); x = P[:, 0]; o = ss(.12, .30, np.abs(x)) * .62; W[:, I['upperarmR']] = o * (x > 0); W[:, I['upperarmL']] = o * (x <= 0); W[:, I['chest']] = 1 - o; return W
def kohood(P): W = zero(P); h = ss(1.555, 1.645, P[:, 2] + .25 * np.clip(P[:, 1], 0, .2)); n = ss(1.49, 1.56, P[:, 2]) * (1 - h); W[:, I['head']] = h; W[:, I['neck']] = n; W[:, I['chest']] = 1 - h - n; return W
def seneck(P): W = zero(P); n = ss(.80, .86, P[:, 2]); h = ss(.88, .935, P[:, 2] + .25 * np.clip(P[:, 1], 0, .2)); W[:, I['head']] = h; W[:, I['neck']] = n * (1 - h); W[:, I['chest']] = (1 - n) * (1 - h); return W
def azcape(P): W = zero(P); z = P[:, 2]; a, b, c = 1 - ss(1.28, 1.52, z), 1 - ss(.94, 1.24, z), 1 - ss(.50, .82, z); W[:, I['chest']] = 1 - a; W[:, I['cape1']] = a * (1 - b); W[:, I['cape2']] = a * b * (1 - c); W[:, I['cape3']] = a * b * c; return W
def azplait(P): W = zero(P); z = P[:, 2]; a, b = 1 - ss(1.58, 1.72, z), 1 - ss(1.22, 1.46, z); W[:, I['head']] = 1 - a; W[:, I['chest']] = a * (1 - b); W[:, I['plait']] = a * b; return W
def azunder(P): W = trunk(P); n = ss(1.58, 1.66, P[:, 2])[:, None]; N = zero(P); N[:, I['neck']] = 1; return W * (1 - n) + N * n
def ankneck(P): W = zero(P); h = ss(1.675, 1.725, P[:, 2] + .30 * np.clip(P[:, 1], -.05, .1)); n = ss(1.575, 1.635, P[:, 2]) * (1 - h); W[:, I['head']] = h; W[:, I['neck']] = n; W[:, I['chest']] = 1 - h - n; return W
def panels(P):
    W = zero(P); x, y, z = P.T; fl = 1 - ss(1.02, 1.10, z); r = ss(-.09, .09, x); f_ = y > 0; W[:, I['hips']] = 1 - fl
    for n, w in (('coatFR', r * f_), ('coatFL', (1 - r) * f_), ('coatBR', r * ~f_), ('coatBL', (1 - r) * ~f_)): W[:, I[n]] = fl * w
    return W
def mix(**q):
    def f(P): W = zero(P); [W.__setitem__((slice(None), I[n]), v) for n, v in q.items()]; return W
    return f
def azpaul(s): return lambda P: rigid('upperarm' + s)(P) * .55 + rigid('chest')(P) * .45
def tailw(P): W = zero(P); z = P[:, 2]; b = 1 - ss(1.56, 1.67, z); a = 1 - ss(1.72, 1.77, z); W[:, I['head']] = 1 - a; W[:, I['tail1']] = a * (1 - b); W[:, I['tail2']] = a * b; return W
def legw(P):
    W = zero(P); x, y, z = P.T; r = ss(-.04, .04, x); (a, b), (c_, d), (e, f) = C['leg']; up = ss(a, b, z); kn = ss(c_, d, z); an = ss(e, f, z); W[:, I['hips']] = up
    for s, w in (('R', r), ('L', 1 - r)): W[:, I['thigh' + s]] = (1 - up) * kn * w; W[:, I['shin' + s]] = (1 - up) * (1 - kn) * an * w; W[:, I['foot' + s]] = (1 - up) * (1 - kn) * (1 - an) * w
    W /= W.sum(1, keepdims=True); return W
def armw(s, soft=0.0, claw=None):
    m = 1 if s == 'R' else -1
    def f(P):
        P = P * np.array((m, 1, 1)); W = zero(P); sh, el, wr, d, sd = (np.array(v) for v in J[s][:5])
        def at(p, a, b, w): n = a / np.linalg.norm(a) + b / np.linalg.norm(b); n /= np.linalg.norm(n); return ss(-w, w, (P - p) @ n)
        e = at(el, el - sh, wr - el, .06 if soft == 0 else .09); h = at(wr, wr - el, d, .05 * k); t = (P - wr) @ d / k; q = (P - wr) @ sd / k
        th = ss(*C.get('thumb', (.090, .125)), q) * ss(.050, .095, t); f1 = ss(.115, .155, t) * (1 - th); f2 = ss(.200, .235, t) * (1 - th); f1 = f1 - f2; r = e * h; u = 1 - e; b = np.zeros(len(P))
        if soft: b = (1 - ss(-soft, soft * .7, (P - sh) @ ((el - sh) / np.linalg.norm(el - sh)) + .35 * (P[:, 0] - sh[0]))) * u
        W[:, I['chest']] = b; W[:, I['upperarm' + s]] = u - b; W[:, I['forearm' + s]] = e * (1 - h); W[:, I['thumb' + s]] = r * th; W[:, I['fingers' + s]] = r * f1; W[:, I['tips' + s]] = r * f2; W[:, I['hand' + s]] = r * (1 - th - f1 - f2); return W
    return f
def menneck(P): W = zero(P); n = ss(1.585, 1.64, P[:, 2]); h = ss(1.63, 1.70, P[:, 2]) * .5; t = trunk(P) * (1 - n)[:, None]; t[:, I['neck']] += n * (1 - h); t[:, I['head']] += n * h; return t
def fringew(P):
    W = zero(P); x, y, z = P.T; d = ss(1.842, 1.80, z); y = y - .008; r = np.maximum(np.hypot(x, y), 1e-6); a = np.stack([np.clip(v / r, 0, 1)**2 for v in (y, -y, x, -x)], 1); W[:, I['hat']] = 1 - d
    for i, n in enumerate('FBRL'): W[:, I['fringe' + n]] = d * a[:, i]
    return W
def tailcloth(P): W = zero(P); z = P[:, 2]; a, b = 1 - ss(.90, .985, z), 1 - ss(.72, .84, z); W[:, I['hips']] = 1 - a; W[:, I['tail1']] = a * (1 - b); W[:, I['tail2']] = a * b; return W
def who(part, n):
    base = n.split('.')[0]; s = 'L' if base.endswith('L') else 'R'
    if K == 'bali': return bali_who(part, base, s)
    if K == 'lejen': return lejen_who(part, base, s)
    if K == 'mender':
        if part.startswith('buddy/'): return buddy.follow(part[6:], base, I, len(names))
        if part == 'wraps' and base.startswith('Cap'): return mix(**{'upperarm' + s: .4, 'shoulder' + s: .2, 'chest': .4})
        if part == 'head': return (lambda P: (lambda h: rigid('head')(P) * h + rigid('neck')(P) * (1 - h))(ss(1.60, 1.675, P[:, 2])[:, None])) if base == 'NeckSkin' else rigid('head')
        return {'body': menneck, 'wraps': trunk, 'tail': tailcloth, 'legs': legw, 'shoes': rigid('foot' + s), 'armR': armw('R', .10), 'armL': armw('L', .10), 'hat': rigid('hat'), 'fringe': fringew}[part]
    if not C: return lambda P: np.ones((len(P), 1))
    if K == 'ines':
        if part == 'hair': return tailw if base.startswith('Tail') or base == 'Tie' else rigid('head')
        return {'head': neckw if base == 'Head' else rigid('head'), 'coat': coatw, 'collar': rigid('chest'), 'sleeves': armw(s, .13), 'hands': armw(s), 'legs': legw}[part]
    if K == 'morra': return {'head': neckw if base == 'Head' else rigid('head'), 'hair': rigid('head'), 'scarf': cape, 'tails': cloth(s), 'body': trunk, 'hands': armw(s), 'legs': legw}[part]
    if K == 'koshen':
        if part == 'arms' and (base.startswith('Claw') or base.startswith('Quick')): return rigid(('thumb' if base[-2] == '3' else 'fingers') + s)
        if part == 'legs' and base.startswith(('Foot', 'Toe')): return rigid('foot' + s)
        return {'body': moleskin if base in ('Skin',) or base.startswith('Ring') else rigid('head'), 'wear': moleskin, 'harness': moleskin, 'arms': armw(s, .13), 'legs': legw, 'sign': rigid('sign')}[part]
    if K == 'reva': return {'head': rigid('head'), 'body': rigid('chest') if base == 'Cowl' else trunk, 'strip': stripw, 'hands': armw(s, .07), 'legs': legw}[part]
    if K == 'sella': return {'head': seneck if base == 'Head' else rigid('head'), 'coat': rigid('chest') if base == 'Neckskin' else secoat, 'hood': rigid('chest'), 'arms': rigid('upperarm' + s) if base.startswith(('SleeveCoral', 'Shred')) else armw(s, .05), 'legs': legw}[part]
    if part == 'whips': return whipw(base[:5])
    if K == 'korda': return {'body': trunk if base == 'Shirt' else kocoat, 'cloak': kocoat, 'sleeves': kocape if base.startswith('Cape') else armw(s, .10), 'hands': armw(s, .10), 'legs': rigid('foot' + s) if base[:4] in ('Sole', 'Heel') else legw,
        'machine': rigid('reel' + s) if base[:4] in ('Disc', 'Pack', 'RimR', 'RimL', 'HubR', 'HubL', 'Halo', 'Slit', 'Fire') else rigid('chest'), 'straps': trunk, 'head': rigid('head'), 'hood': kohood}[part]
    if K == 'azza': return {'body': azunder if base == 'Under' else rigid('hips') if base in ('Belt', 'Core', 'CoreHot') else trunk, 'scarf': rigid('chest'), 'pauls': azpaul(s), 'hands': armw(s, .10), 'legs': rigid(('shin' if base[:4] in ('Grea', 'Shin', 'Knee') else 'foot') + s) if base != 'Trousers' else legw, 'skirt': azskirt, 'cape': azcape, 'head': rigid('head'), 'plait': azplait}[part]
    if K == 'anka':
        if part in ('cuirass', 'core', 'gorget', 'straps'): return rigid('chest')
        if part == 'legs':
            if base.startswith('KneeTop'): return mix(**{'thigh' + s: .72, 'shin' + s: .28})
            if base.startswith('KneeLow'): return rigid('shin' + s)
            if base.startswith('Knee'): return mix(**{'thigh' + s: .45, 'shin' + s: .55})
            return legw if base.startswith(('Trousers', 'LegStrap')) else rigid(('shin' if base.startswith(('Greave', 'GRivet', 'GWorn')) else 'foot') + s)
        if part == 'armR': return rigid('forearmR') if base.startswith(('Bracer', 'Vambrace', 'VRivet')) else mix(upperarmR=.5, forearmR=.5) if base.startswith(('ElbowR', 'ElbowDisc', 'ElbowLip')) else armw('R', .10)
        if part == 'gauntlet': return rigid('handR') if base.startswith('Back') else rigid('fingersR' if base[7] == '0' else 'tipsR') if base.startswith('Finger') else mix(forearmR=.5, handR=.5) if base == 'WristR' else armw('R')
        if part == 'head': return ankneck if base.startswith('Neck') else rigid('head')
        return {'body': trunk, 'belt': rigid('hips'), 'tassets': rigid('plate' + s), 'cloth': panels, 'pauldron': azpaul('R'), 'boulder': mix(upperarmL=.65, chest=.35), 'armL': armw('L', .10), 'handL': armw('L'), 'hair': rigid('head')}[part]
    if K == 'moda':
        if part == 'body': return trunk
        if part == 'lid': return rigid('spine')
        if part == 'drum': return rigid('chest')
        if part == 'hose': return hosew
        if part == 'gunarm': return rigid('upperarmR' if base in ('ShoulderBall', 'Upper', 'UpperRing') else 'forearmR')
        if part == 'barrels': return rigid('barrels')
        if part == 'hands': return armw('L', .16)
        if part == 'helm': return rigid('head')
        return legw if base == 'Shorts' else rigid(('foot' if base.startswith('Foot') else 'thigh' if base.startswith('Thigh') else 'shin') + s)
    if part == 'lamp': return rigid('chest' if base.endswith('Hook') else 'lamp_' + base.split('_')[1])     # the hooks stay when a lamp is taken
    if part == 'cabinet': return rigid('hips' if base.startswith('Hip') else 'spine' if base == 'Spring' else 'chest')
    if part in ('rack', 'head'): return rigid('head' if part == 'head' and base != 'Stem' else 'chest')
    if part == 'arms': return armw(s) if base.startswith('Hand') else rigid(('forearm' if any(q in base for q in ('Elbow', 'Fore', 'Cuff', 'StreakF')) else 'upperarm') + s)
    return rigid(('foot' if any(q in base for q in ('Ankle', 'Foot')) else 'shin' if any(q in base for q in ('Knee', 'Shin', 'StreakS')) else 'thigh') + s)
# ---------- join ----------
def thin(o, part):
    n = len(o.data.polygons); r = {'face': .75, 'arm3': .85, 'handR': .9, 'handL': .9, 'holster': .5, 'poncho': .55, 'hat': .60, 'jacket': .55, 'legs': .60, 'cowl': .55}.get(part, .7)
    if n < 300: return
    o.data = o.data.copy(); bpy.context.view_layer.objects.active = o; m = o.modifiers.new('d', 'DECIMATE'); m.ratio = r; bpy.ops.object.modifier_apply(modifier='d')
Vs, Ns, Fs, Cs, Ws, Gs, mats = [], [], [], [], [], [], ['paint']; b0 = 0; glow = {}
for part in ([] if CREATURE else sorted(f[:-4] for f in os.listdir(src) if f.endswith('.glb'))) + (['buddy/' + f[:-4] for f in sorted(os.listdir(src + '/../buddy')) if f.endswith('.glb')] if K == 'mender' and not ALONE else []):
    if GAME and part == 'iron': continue       # in the game the pistol is a thing of its own
    old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(src, ('../' if '/' in part else '') + part + '.glb'))
    for o in [o for o in bpy.data.objects if o not in old]:
        if o.type != 'MESH' or not len(o.data.polygons): continue
        if GAME: thin(o, part)
        me = o.data; M = o.matrix_world; flip = M.determinant() < 0; me.calc_loop_triangles(); P = np.array([M @ v.co for v in me.vertices]); N3 = M.to_3x3().inverted().transposed(); lv = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', lv)
        nl = np.array([(N3 @ q.vector).normalized() for q in me.corner_normals]); nv = np.zeros_like(P); np.add.at(nv, lv, nl); nv /= np.maximum(np.linalg.norm(nv, axis=1, keepdims=True), 1e-9)
        T = np.array([t.vertices for t in me.loop_triangles]); T = T[:, ::-1] if flip else T; mt = me.materials[0]; bs = next(x for x in mt.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); inp = bs.inputs['Base Color']; col = np.array(inp.default_value); g = mt.name.split('.')[0]
        if inp.is_linked:                                       # colour times the painted light and dark
            for nd in mt.node_tree.nodes:
                if nd.type == 'MIX':
                    for q in nd.inputs:
                        if q.type == 'RGBA' and not q.is_linked and tuple(q.default_value)[:3] != (.5, .5, .5): col = np.array(q.default_value)
        tint = np.ones((len(P), 4))
        if me.color_attributes:
            a = me.color_attributes[0]; q = np.empty(len(a.data) * 4); a.data.foreach_get('color', q); q = q.reshape(-1, 4)
            if a.domain == 'CORNER': tint[lv] = q
            else: tint = q
            tint[:, 3] = 1
        gi = 0
        if g.startswith('glow'):
            if g not in mats: mats.append(g); glow[g] = col
            gi = mats.index(g)
        w_ = who(part, o.name)(P)
        if '/' in part and not CREATURE: q_ = np.array(buddy.RIDE); P = P @ q_[:3, :3].T + q_[:3, 3]; nv = nv @ q_[:3, :3].T
        Vs.append(P); Ns.append(nv); Fs.append(T + b0); b0 += len(P); Cs.append(np.tile(col, (len(P), 1)) * tint); Gs.append(np.full(len(T), gi)); Ws.append(w_); bpy.data.objects.remove(o)
Va, Na, Fa, Ca, Wa, Ga = (np.concatenate(x) for x in (Vs, Ns, Fs, Cs, Ws, Gs))
if K == 'ines_gun': Va = Va * .88        # 1.76 m: the butt then sits in her shoulder with both hands on it
me = bpy.data.meshes.new(K); me.from_pydata(Va.tolist(), [], Fa.tolist()); ob = bpy.data.objects.new(K, me); bpy.context.collection.objects.link(ob)
for g in mats:
    m = bpy.data.materials.new('x'); m.name = g; m.use_nodes = True; bs = m.node_tree.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value = 1; bs.inputs['Base Color'].default_value = (1, 1, 1, 1) if g == 'paint' else glow[g].tolist()
    if g == 'paint': a = m.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Color'; m.node_tree.links.new(a.outputs['Color'], bs.inputs['Base Color'])
    me.materials.append(m)
me.polygons.foreach_set('material_index', Ga.astype(np.int32)); me.polygons.foreach_set('use_smooth', np.ones(len(Fa), bool)); ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', Ca.ravel()); me.normals_split_custom_set_from_vertices(Na.tolist())
opts = dict(export_format='GLB', export_yup=True, export_vertex_color='ACTIVE')
print('RIG', K, 'tris', len(Fa), 'verts', len(Va), 'bones', len(B), 'colours', len(np.unique(Ca.round(3), axis=0)), 'surfaces', mats)
if not C and not CREATURE: bpy.ops.export_scene.gltf(filepath=os.path.join(src, '..', OUT + '_done.glb'), export_animations=False, **opts); sys.exit()
bad = np.abs(Wa.sum(1) - 1) > .01; print('weights off:', int(bad.sum()))
for i, n in enumerate(names):
    vg = ob.vertex_groups.new(name=n)
    for j in np.nonzero(Wa[:, i] > .004)[0]: vg.add([int(j)], float(Wa[j, i]), 'REPLACE')
ob.parent = rig; ob.modifiers.new('a', 'ARMATURE').object = rig
# ---------- poses ----------
PB = rig.pose.bones; upd = lambda: bpy.context.view_layer.update()
def turn(P, move=(0, 0, 0)):
    """world-axis turns in degrees about each bone's head, parents first"""
    for pb in PB: pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    for n, r in P.items(): R = Euler([math.radians(a) for a in r]).to_quaternion(); L = rig.data.bones[n].matrix_local.to_quaternion(); PB[n].rotation_quaternion = L.inverted() @ R @ L
    PB['hips'].location = rig.data.bones['hips'].matrix_local.to_3x3().inverted() @ V(move); upd()
def basis(a, b): a = V(a).normalized(); b = V(b); b = (b - a * b.dot(a)).normalized(); return Matrix((a, b, a.cross(b))).transposed()
def aim(n, R): L = rig.data.bones[n].matrix_local; PB[n].matrix = Matrix.Translation(PB[n].head) @ (R @ L.to_3x3()).to_4x4(); upd()
def reach(s, wrist, pole, d, sd):
    """bend the arm so the wrist lands on a point, elbow towards `pole`; the hand points along d, thumb towards sd"""
    SH, EL, WR, D_, S_ = J[s][:5]; m = 1 if s == 'R' else -1; mv = lambda v: V((v[0] * m, v[1], v[2])); u, f = PB['upperarm' + s], PB['forearm' + s]; S = u.head.copy(); T = V(wrist); a, b = (EL - SH).length, (WR - EL).length; L = T - S; D = min(L.length, (a + b) * .995); L.normalize(); T = S + L * D
    x = (a * a - b * b + D * D) / (2 * D); y = math.sqrt(max(a * a - x * x, 0)); p = V(pole); p = (p - L * p.dot(L)).normalized(); E = S + L * x + p * y
    r0 = basis(mv(EL - SH), mv(WR - EL)); r1 = basis(mv(WR - EL), mv(EL - SH)); aim('upperarm' + s, basis(E - S, T - E) @ r0.inverted()); aim('forearm' + s, basis(T - E, E - S) @ r1.inverted()); aim('hand' + s, basis(d, sd) @ basis(mv(D_), mv(S_)).inverted())
def key(f):
    for pb in PB: pb.keyframe_insert('rotation_quaternion', frame=f)
    PB['hips'].keyframe_insert('location', frame=f)
dr, fd = (C['drop'], C['fdrop']) if C else (0, 0)
def hang(): 
    P = {}
    for s, m in (('R', 1), ('L', -1)): P.update({'upperarm' + s: (4, dr * m, 0), 'forearm' + s: (14, fd * m, 8 * m), 'fingers' + s: (0, 20 * m, 0), 'tips' + s: (0, 26 * m, 0), 'thumb' + s: (0, 8 * m, 0)})
    return P
def curl(P, s, a, b, t=20): m = 1 if s == 'R' else -1; P['fingers' + s] = (0, a * m, 0); P['tips' + s] = (0, b * m, 0); P['thumb' + s] = (0, t * m, 0)
def hold(grip, along_, up, left=.30, pr=None, pl=None):
    """both hands on the rifle: grip point, barrel direction, its top"""
    a = V(along_).normalized(); u = V(up); u = (u - a * u.dot(a)).normalized(); x = a.cross(u); g = V(grip)     # x: the rifle's right side
    d = (a * .80 - u * .60).normalized(); side = (u * .80 + a * .60); w = g - d * .085 * 1 + x * .040 - u * .005; reach('R', w, V(pr) if pr else x * .8 - u + V((0, -.3, 0)), d, side)
    g2 = g + a * left - u * .035; d2 = (a * .35 + x * .80 + u * .35); reach('L', g2 - d2.normalized() * .055 - u * .035, V(pl) if pl else -x - u * .9, d2, a)
    R = Matrix((x, a, u)).transposed(); L = rig.data.bones['weapon'].matrix_local.to_3x3(); PB['weapon'].matrix = Matrix.Translation(g) @ (R @ L).to_4x4(); upd()
def hold2(grip, along_, up, fore=.398):
    """both hands on Morra's weapon: the right round its pistol grip, the left palm up under the wooden hold"""
    a = V(along_).normalized(); u = V(up); u = (u - a * u.dot(a)).normalized(); x = a.cross(u); g = V(grip)
    d = (a * .93 - u * .20 - x * .22).normalized(); w = g - d * .078 + x * .030 - u * .028 - a * .012; reach('R', w, x * .55 - u + V((0, -.45, 0)), d, u * .95 + a * .25)
    d2 = (a * .55 + x * .62 + u * .30).normalized(); w2 = g + a * fore - d2 * .070 - u * .030 - x * .004; reach('L', w2, -x * .8 - u * .9, d2, a * .8 - x * .5)
    R = Matrix((x, a, u)).transposed(); L = rig.data.bones['weapon'].matrix_local.to_3x3(); PB['weapon'].matrix = Matrix.Translation(g) @ (R @ L).to_4x4(); upd()
def staff(grip, along_, fwd, pole):
    """the staff in the right fist: grip point, the way its head points, the way the fingers go round it"""
    a = V(along_).normalized(); d = V(fwd); d = (d - a * d.dot(a)).normalized(); x = d.cross(a); g = V(grip); reach('R', g - d * .062 + x * .030, V(pole), d, a)
    R = Matrix((x, d, a)).transposed(); L = rig.data.bones['weapon'].matrix_local.to_3x3(); PB['weapon'].matrix = Matrix.Translation(g) @ (R @ L).to_4x4(); upd()
def hammer(grip, along_, fwd, low=.42, pr=(.9, -.5, -.6), pl=(-.9, -.3, -.6), face=None):
    """the hammer in both fists: where the upper one holds, the way the head points, the way the knuckles go; the left `low` further down"""
    a = V(along_).normalized(); d = V(fwd); d = (d - a * d.dot(a)).normalized(); x = d.cross(a); g = V(grip); reach('R', g - d * .072 + x * .034, V(pr), d, a)
    g2 = g - a * low; d2 = (d * .85 + x * .55); d2 = (d2 - a * d2.dot(a)).normalized(); x2 = d2.cross(a); reach('L', g2 - d2 * .080 - x2 * .040, V(pl), d2, a)
    R = Matrix((x, d, a)).transposed(); L = rig.data.bones['weapon'].matrix_local.to_3x3(); PB['weapon'].matrix = Matrix.Translation(g) @ (R @ L).to_4x4(); upd()
def capes(P, lean, w): P['cape1'] = (-lean * .5 + w * .4, w * .3, 0); P['cape2'] = (-lean * .6 + w * .7, w * .4, 0); P['cape3'] = (-lean * .4 + w, w * .3, 0)
clips = {}
def clip(name, keys):
    rig.animation_data_create(); a = bpy.data.actions.new(name); a.use_fake_user = True; rig.animation_data.action = a
    for f, fn in keys:
        fn(); key(f)
        for q in ('rotation_quaternion', 'location'): PB['weapon'].keyframe_insert(q, frame=f)
def lamps(P, p, amp, lean=0):
    if K == 'merjensy':
        for i, t in enumerate('abc'): P['lamp_' + t] = (lean + amp * math.sin(p + i * 1.1), amp * .7 * math.cos(p * 1 + i), 0)
    if K == 'morra':
        for s, m in (('R', 1), ('L', -1)): P['cloth1' + s] = (-amp * .3 - lean, amp * .25 * math.sin(p + m) , 0); P['cloth2' + s] = (-lean * .8 + amp * .5 * math.sin(p + 1 + m * .4), amp * .4 * math.cos(p) * m, 0); P['cloth3' + s] = (-lean * .5 + amp * .8 * math.sin(p + m * .4), 0, amp * .5 * math.sin(p))
    if K == 'ines': P['tail1'] = (-lean * .6 + amp * .4 * math.sin(p), amp * .4 * math.cos(p / 1), 0); P['tail2'] = (-lean * .4 + amp * .7 * math.sin(p - .8), amp * .5 * math.cos(p - .8), 0)
def wave(P, p, a=1.0):
    for j, n_ in enumerate(WHIPS):
        for i in range(4): P[f'{n_}{i + 1}'] = (a * (4 + 3 * i) * math.sin(p + j * 1.7 - i * .8), a * (3 + 2 * i) * math.cos(p + j * 2.3 - i * .7), a * (3 + 2 * i) * math.sin(p * 1 + j - i * .9))
def torn(p):
    def f():
        q = math.sin(p); P = hang(); P.update({'hips': (0, 0, 6), 'spine': (4, 0, 2), 'chest': (6 + .8 * q, 0, 4), 'neck': (-3, 9, -2), 'head': (-5, 16 + 1.5 * q, -6), 'thighL': (6, 6, 8), 'shinL': (-8, -2, 0), 'footL': (2, -3, 0), 'thighR': (-3, -7, -10), 'shinR': (-5, 2, 0), 'footR': (8, 4, 0), 'coatFL': (4, 4, 0), 'coatFR': (2, -4, 0), 'coatBR': (-5, -4, 0), 'coatBL': (-5, 4, 0)})
        wave(P, p); curl(P, 'R', -8, -4, -12); curl(P, 'L', -8, -2, -12); P['reelR'] = P['reelL'] = (0, 0, 0); turn(P, (0, 0, -.018 + .006 * q)); reach('R', (.46, .13, .98 + .012 * q), (.6, -.8, 0), (.42, .30, -.84), (.10, .90, .35)); reach('L', (-.46, .15, 1.00 + .012 * q), (-.6, -.8, 0), (-.42, .32, -.82), (-.10, .90, .35))
    return f
def stand(b):
    def f():
        P = hang(); P.update({'spine': (-2 - b, 0, 0), 'chest': (-2 + b, 0, 0), 'head': (3, 0, 0)}); p = b * 2; lamps(P, b * 1.9, 3); 
        if K == 'reva': curl(P, 'R', 58, 62, 26); P['cloth1'] = (2 * b - 2, b, 0)
        if K == 'ines': P['chest'] = (-2 + b, 0, -8); P['head'] = (3, 0, 8); curl(P, 'R', 56, 60, 30); curl(P, 'L', 58, 62, 34)
        if K == 'koshen':
            for s, m in (('R', 1), ('L', -1)): P['forearm' + s] = (18 + b, 4 * m, 6 * m); P['head'] = (-2 + b, 0, 0)
        if K == 'sella': P['head'] = (4, 5, 6 + b); curl(P, 'R', 22, 26, 8); curl(P, 'L', 26, 30, 8)
        if K == 'azza': capes(P, 0, 1.2 * b); curl(P, 'R', 64, 70, 30); curl(P, 'L', 16, 20, 6); P['head'] = (3, 0, 6)
        if K == 'korda': P['head'] = (6, -7, 10 + b); P['reelR'] = P['reelL'] = (0, 0, 0); curl(P, 'R', 10 + 4 * b, 14 + 5 * b, -2); curl(P, 'L', 30, 34, 12)
        if K == 'anka': P['head'] = (3, 0, 5); curl(P, 'R', 66, 74, 30); curl(P, 'L', 60, 68, 28)
        turn(P, (0, 0, -.005 * b))
        if K == 'anka': hammer((.185, .285, 1.265 - .003 * b), (.52, .06, .85), (-.35, .92, .15))
        if K == 'korda': reach('R', (.345, .335, 1.265 + .008 * b), (.9, -.5, -.6), (.10, .35, .95), (-.75, -.45, .20))
        if K == 'azza': staff((.405, .235, 1.225 - .003 * b), (.03, .02, 1), (-.25, 1, 0), (.8, -.6, -.4))
        if K == 'ines': hold((.165, .270, 1.055 - .003 * b), (-.52, .10, .85), (.84, .12, .5), .30, (.9, -.5, -.35), (-.9, -.1, -.75))
    return f
if CREATURE:
    clips = {}; exec("def clip0(): \n    for pb in PB: pb.rotation_mode = 'QUATERNION'; pb.keyframe_insert('rotation_quaternion', frame=0)"); rig.animation_data_create(); rig.animation_data.action = bpy.data.actions.new('stand'); clip0()
    bpy.ops.export_scene.gltf(filepath=os.path.join(src, '..', OUT + '_rigged.glb'), export_animation_mode='ACTIONS', export_all_influences=False, **opts); sys.exit()
if K == 'lejen':
    exec(compile(open(os.path.join(here, 'lejen_poses.py')).read(), 'lejen_poses', 'exec')); bpy.ops.export_scene.gltf(filepath=os.path.join(src, '..', OUT + '_rigged.glb'), export_animation_mode='ACTIONS', export_all_influences=False, **opts); sys.exit()
if K == 'bali':
    exec(compile(open(os.path.join(here, 'bali_poses.py')).read(), 'bali_poses', 'exec')); bpy.ops.export_scene.gltf(filepath=os.path.join(src, '..', OUT + '_rigged.glb'), export_animation_mode='ACTIONS', export_all_influences=False, **opts); sys.exit()
if K == 'mender' and not ALONE:
    exec(compile(open(os.path.join(here, 'mender_poses.py')).read(), 'mender_poses', 'exec')); bpy.ops.export_scene.gltf(filepath=os.path.join(src, '..', OUT + '_rigged.glb'), export_animation_mode='ACTIONS', export_all_influences=False, **opts); sys.exit()
clip('idle', [(i * 6, torn(2 * math.pi * i / 10)) for i in range(11)] if TORN else [(0, stand(0)), (15, stand(.8)), (30, stand(1.6)), (45, stand(.8)), (60, stand(0))])
A = dict(ines=(36, 66, -8), morra=(38, 70, -10), koshen=(30, 48, -6), merjensy=(27, 52, -7), reva=(42, 78, -14), azza=(34, 60, -7), sella=(44, 74, -9), moda=(24, 40, -5), anka=(28, 50, -7), korda=(38, 68, -9), mender=(38, 70, -9))[K]
def stride(p):
    def f():
        s, c = math.sin(p), math.cos(p); P = hang(); amp, bend, lean = A
        for side, m in (('R', 1), ('L', -1)):
            t = s * m; lift = max(0, c * m); P['thigh' + side] = (amp * t + 7, 0, 0); P['shin' + side] = (-12 - bend * lift - 10 * max(0, -t), 0, 0); P['foot' + side] = (9 * t + 12 * lift, 0, 0); P['upperarm' + side] = (-30 * t + 4, dr * m, 0); P['forearm' + side] = (34 - 14 * t, fd * m, 10 * m); curl(P, side, 40, 44, 14)
            if K == 'ines': P['coatF' + side] = (max(0, amp * t + 7) * .85 + 4, -5 * m, 0); P['coatB' + side] = (min(0, amp * t - 6) * .75 - 14, -4 * m, 0)
        P['hips'] = (0, 0, 8 * s); P['spine'] = (lean, 0, -5 * s); P['chest'] = (lean, 2 * c, -8 * s); P['head'] = (-lean * 1.4, 0, 6 * s); lamps(P, 2 * p, 7, 14 if K == 'morra' else 9)
        if K == 'koshen': P['upperarmR'] = (-24 * s + 10, 8, 0); P['upperarmL'] = (24 * s + 10, -8, 0); curl(P, 'R', 14, 0, 4); curl(P, 'L', 14, 0, 4)
        if K == 'ines': P['chest'] = (lean, 1.5 * c, -10 - 4 * s); curl(P, 'R', 56, 60, 30); curl(P, 'L', 58, 62, 34)
        if K in ('azza', 'sella', 'korda'):
            for side, m in (('R', 1), ('L', -1)): t = s * m; P['coatF' + side] = (max(0, amp * t + 7) * .8 + 4, -3 * m, 0); P['coatB' + side] = (min(0, amp * t - 6) * .7 - 12, -3 * m, 0)
            if K == 'azza': capes(P, 34, 4 * math.sin(2 * p)); P['plait'] = (-14 + 4 * math.sin(2 * p), 0, 0); curl(P, 'R', 64, 70, 30)
        if TORN: wave(P, 2 * p, .7); P['spine'] = (-5, 0, -5 * s); P['chest'] = (-4, 0, -8 * s); P['neck'] = (0, 6, 0); P['head'] = (6, 12, 6 * s); curl(P, 'R', -6, 0, -10); curl(P, 'L', -6, 0, -10)
        if K == 'anka':
            curl(P, 'R', 66, 74, 30); curl(P, 'L', 60, 68, 28)
            for side, m in (('R', 1), ('L', -1)): t = s * m; P['coatF' + side] = (max(0, amp * t + 7) * .8 + 4, -3 * m, 0); P['coatB' + side] = (min(0, amp * t - 6) * .7 - 12, -3 * m, 0); P['plate' + side] = (max(0, amp * t) * .5, -4 * m, 0)
        dz = -.040 + .034 * abs(c); turn(P, (0, 0, dz))
        if K == 'anka': hammer((.19 + .02 * s, .29, 1.24 + dz), (.60, .10, .80), (-.35, .92, .10))
        if K == 'azza': staff((.40 + .01 * s, .22 + .03 * s, 1.16 + dz), (.10, .42, .90), (-.25, 1, -.3), (.8, -.7, -.3))
        if K == 'ines': hold((.165 + .015 * s, .290, 1.07 + dz + .012 * c), (-.58, .14, .80 + .03 * c), (.80, .12, .57), .30, (.9, -.5, -.35), (-.9, -.1, -.75))
    return f
clip('run', [(i * 1.5 if False else i * 2, stride(2 * math.pi * i / 10)) for i in range(11)])
def ready():
    P = hang(); L = {'thighL': (22, 0, 5), 'shinL': (-24, 0, 0), 'footL': (2, 0, 0), 'thighR': (-12, 0, -8), 'shinR': (-14, 0, 0), 'footR': (16, 0, 0)}; P.update(L); lamps(P, 1, 4, 2); z = -.045
    if K == 'ines': P.update({'hips': (0, 0, -18), 'spine': (-5, 0, -7), 'chest': (-7, 0, -9), 'neck': (-2, 4, 10), 'head': (0, 8, 22), 'coatFL': (18, 4, 0), 'coatBR': (-14, 0, 0)}); curl(P, 'R', 56, 60, 30); curl(P, 'L', 58, 62, 34); turn(P, (0, 0, z)); hold((.100, .490, 1.400), (0, 1, 0), (0, 0, 1), .13); return
    if K == 'morra': P.update({'hips': (0, 0, -16), 'spine': (-4, 0, -6), 'chest': (-5, 0, -8), 'neck': (-2, 0, 8), 'head': (3, 0, 22)}); curl(P, 'R', 62, 66, 26); curl(P, 'L', 48, 52, 24); turn(P, (0, 0, z)); hold2((.115, .250, 1.115), (0, 1, 0), (0, 0, 1)); return
    if K == 'koshen': P.update({'hips': (-4, 0, -12), 'spine': (-8, 0, -4), 'chest': (-6, 0, -8), 'neck': (6, 0, 8), 'head': (10, 0, 14), 'thighL': (26, 0, 8), 'shinL': (-34, 0, 0), 'footL': (8, 0, 0)}); curl(P, 'R', -10, 0, -6); curl(P, 'L', -10, 0, -6); turn(P, (0, 0, -.07)); reach('R', (.55, .50, 1.18), (.9, -.4, -.2), (.05, .80, .45), (-.75, -.2, .5)); reach('L', (-.42, .66, .98), (-.9, -.3, -.2), (.10, .95, .10), (.75, -.1, .6)); return
    if K == 'reva': P.update({'hips': (-6, 0, -24), 'spine': (-8, 0, -6), 'chest': (-8, 0, -14), 'neck': (6, 0, 14), 'head': (10, 0, 26), 'thighL': (34, 0, 8), 'shinL': (-44, 0, 0), 'footL': (10, 0, 0), 'thighR': (-14, 0, -10), 'shinR': (-34, 0, 0), 'footR': (34, 0, 0), 'cloth1': (-8, 0, 0), 'cloth2': (-10, 0, 0)}); curl(P, 'R', 62, 66, 26); curl(P, 'L', 18, 22, 6); turn(P, (0, 0, -.09)); reach('R', (.44, .02, 1.16), (.9, -.6, -.2), (.30, .62, -.72), (.42, .60, .70)); reach('L', (-.36, .42, 1.24), (-.9, -.3, -.5), (.35, .80, .30), (.5, -.2, .8)); return
    if K == 'sella': P.update({'hips': (-4, 0, -20), 'spine': (4, 0, -8), 'chest': (6, 0, -18), 'neck': (0, 0, 16), 'head': (0, -8, 24), 'thighL': (30, 0, 8), 'shinL': (-38, 0, 0), 'footL': (8, 0, 0), 'coatFL': (22, 4, 0), 'coatBR': (-12, 0, 0)}); curl(P, 'R', 8, 12, 2); curl(P, 'L', 8, 12, 0); turn(P, (0, 0, -.035)); reach('R', (.32, -.04, .98), (.9, -.7, -.2), (.10, -.30, .95), (-.9, .1, .1)); reach('L', (-.22, .24, .74), (-.9, -.3, -.5), (.10, .9, .25), (.5, -.1, .8)); return
    if K == 'azza': P.update({'hips': (0, 0, -24), 'spine': (-4, 0, -6), 'chest': (-4, 0, -14), 'neck': (0, 0, 16), 'head': (4, 0, 26)}); capes(P, 14, 3); P['coatFL'] = (20, 4, 0); P['coatBR'] = (-14, 0, 0); curl(P, 'R', 64, 70, 30); curl(P, 'L', 6, 16, -4); turn(P, (0, 0, -.045)); staff((.30, .52, 1.34), (-.10, .86, .50), (-.75, .30, -.5), (.9, -.4, -.6)); reach('L', (-.44, .14, 1.10), (-.9, -.6, -.2), (-.35, .75, .10), (.6, .2, .75)); return
    if TORN: P.update({'hips': (-6, 0, -18), 'spine': (-2, 0, -4), 'chest': (0, 0, -8), 'neck': (0, 5, 8), 'head': (2, 12, 16), 'coatFL': (18, 4, 0), 'coatBR': (-12, 0, 0)}); wave(P, 1.0); curl(P, 'R', -8, -2, -12); curl(P, 'L', -8, -2, -12); turn(P, (0, 0, -.045)); reach('R', (.42, .54, 1.34), (.9, -.4, .2), (.10, .95, .35), (-.60, -.10, .75)); reach('L', (-.50, .38, 1.10), (-.9, -.4, .3), (-.40, .85, .10), (.45, .20, .85)); return
    if K == 'korda': P.update({'hips': (-3, 0, -16), 'spine': (-6, 0, -4), 'chest': (-5, 0, -8), 'neck': (2, 0, 8), 'head': (6, 6, 18), 'coatFL': (18, 4, 0), 'coatBR': (-12, 0, 0)}); curl(P, 'R', 8, 14, -4); curl(P, 'L', 12, 20, -2); turn(P, (0, 0, -.055)); reach('R', (.30, .50, 1.36), (.9, -.4, -.5), (-.05, .95, .30), (-.80, .05, .55)); reach('L', (-.30, .40, 1.20), (-.9, -.3, -.6), (.10, .90, .20), (.80, -.05, .55)); return
    if K == 'anka': P.update({'hips': (0, 0, -22), 'spine': (-4, 0, -6), 'chest': (-5, 0, -12), 'neck': (0, 0, 14), 'head': (4, 0, 24), 'coatFL': (18, 0, 0), 'coatBR': (-12, 0, 0), 'plateL': (12, 0, 0)}); curl(P, 'R', 66, 74, 30); curl(P, 'L', 60, 68, 28); turn(P, (0, 0, -.05)); hammer((.24, .34, 1.30), (.55, -.10, .83), (-.45, .88, .2)); return
    if K == 'moda': P.update({'hips': (0, 0, -10), 'spine': (-3, 0, -3), 'chest': (-2, 0, -4), 'neck': (0, 0, 6), 'head': (2, 0, 10)}); curl(P, 'L', 30, 34, 12); turn(P, (0, 0, -.05)); reach('R', (.66, .52, 1.12), (.6, -.6, -.8), (0, 1, .02), (-.1, -.02, 1)); reach('L', (-.72, .42, 1.12), (-.9, -.5, -.3), (.2, .85, -.4), (.6, .3, .6)); return
    P.update({'hips': (0, 0, -10), 'spine': (-3, 0, -4), 'chest': (-4, 0, -8), 'head': (7, 0, 20)}); curl(P, 'R', 12, 14, 6); curl(P, 'L', 26, 30, 10); turn(P, (0, 0, -.05)); reach('R', (.34, .74, 1.62), (.8, -.2, -.8), (-.10, 1, .25), (-.6, 0, .8)); reach('L', (-.48, .40, 1.20), (-.8, -.5, -.3), (.1, .8, -.5), (.6, .3, .6))
clip('ready', [(0, ready)])
def splash():
    P = hang()
    if K == 'reva': P.update({'hips': (-10, 0, -10), 'spine': (-10, 0, -4), 'chest': (-8, 6, -10), 'neck': (8, 0, 8), 'head': (14, 4, 14), 'thighL': (48, 0, 10), 'shinL': (-66, 0, 0), 'footL': (18, 0, 0), 'thighR': (-22, 0, -14), 'shinR': (-30, 0, 0), 'footR': (38, 0, 0), 'cloth1': (-30, 20, 0), 'cloth2': (-30, 20, 0)}); curl(P, 'R', 62, 66, 26); curl(P, 'L', 10, 26, -4); turn(P, (0, .10, -.20)); reach('R', (.60, .30, 1.42), (.6, -.7, -.5), (.72, .30, .62), (-.58, .25, .78)); reach('L', (-.30, .74, 1.12), (-.9, -.3, -.4), (.10, .90, .35), (.90, 0, .2))
    elif K == 'sella': P.update({'hips': (-2, 0, -5), 'spine': (-3, 0, 0), 'chest': (-4, 0, -4), 'neck': (-3, 3, 0), 'head': (-9, 9, 4), 'thighR': (3, 0, -3), 'thighL': (-6, 0, 4), 'shinL': (-14, 0, 0), 'footL': (-22, 0, 0), 'coatFL': (4, 0, 0)}); curl(P, 'R', 4, 10, -10); curl(P, 'L', 16, 20, 4); turn(P, (0, .01, 0)); reach('R', (.135, .215, .690), (.9, -.3, -.8), (-.86, .42, .20), (.35, .92, .10)); reach('L', (-.262, .075, .505), (-.9, -.5, .1), (-.16, .30, -.92), (.4, .9, .1))
    else: P.update({'hips': (-3, 0, -12), 'spine': (-5, 0, -4), 'chest': (-4, 0, -8), 'neck': (2, 0, 8), 'head': (4, 0, 14), 'thighL': (22, 0, 10), 'shinL': (-26, 0, 0), 'footL': (4, 0, 0), 'thighR': (-14, 0, -10), 'shinR': (-10, 0, 0), 'footR': (20, 0, 0)}); curl(P, 'L', 72, 78, 30); turn(P, (0, 0, -.05)); reach('R', (.58, .60, 1.18), (.7, -.6, -.6), (-.12, 1, -.02), (-.1, -.02, 1)); reach('L', (-.80, .30, 1.02), (-.9, -.5, .1), (.25, .55, -.8), (.5, .7, .3))
if K in ('reva', 'sella', 'moda'): clip('splash', [(0, splash)])
bpy.ops.export_scene.gltf(filepath=os.path.join(src, '..', OUT + '_rigged.glb'), export_animation_mode='ACTIONS', export_all_influences=False, **opts)
