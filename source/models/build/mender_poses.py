# The healer's clips with the creature on his shoulder; run inside rig.py, after its helpers.
from mathutils import Quaternion
bd = buddy; REST = {n: rig.data.bones[n].matrix_local.copy() for n in names}; RR = bd.RIDE.to_3x3()
def spin(n, axis, deg): L = REST[n].to_quaternion(); PB[n].rotation_quaternion = L.inverted() @ Quaternion(V(axis).normalized(), math.radians(deg)) @ L
def moved(n): return PB[n].matrix @ REST[n].inverted()                      # how far a bone has carried what hangs on it
def ik(n1, n2, n3, goal, pole, end):
    a0, b0, c0 = (REST[n].translation for n in (n1, n2, n3)); S = PB[n1].head.copy(); T = V(goal); a, b = (b0 - a0).length, (c0 - b0).length; L = T - S; far = L.length; D = max(min(far, (a + b) * .995), abs(a - b) * 1.02); L.normalize(); T = S + L * D
    if far > (a + b) * 1.0: print('SHORT', n3, round(far - a - b, 3))
    x = (a * a - b * b + D * D) / (2 * D); y = math.sqrt(max(a * a - x * x, 0)); p = V(pole); p = (p - L * p.dot(L)).normalized(); E = S + L * x + p * y
    aim(n1, basis(E - S, T - E) @ basis(b0 - a0, c0 - b0).inverted()); aim(n2, basis(T - E, E - S) @ basis(c0 - b0, b0 - a0).inverted()); aim(n3, end)
def paw(s, wrist, pole, d, back, on='chest', grip=(20, 25, 10)):
    """a front hand of the creature: wrist, elbow side, where the fingers point, which way the back of the hand looks (all in his standing pose, carried by the bone `on`)"""
    M = moved(on) if on else Matrix(); R = M.to_3x3(); q = bd.ARM[s]; d0, s0 = bd.spread(q['d'], q['s']); m = 1 if s == 'R' else -1; d0, s0 = RR @ d0, RR @ s0; b0 = d0.cross(s0) * m; ax = d0.cross(-b0)
    spin('b_fingers' + s, ax, grip[0]); spin('b_tips' + s, ax, grip[1]); spin('b_thumb' + s, d0 * m, grip[2])
    ik('b_upper' + s, 'b_fore' + s, 'b_hand' + s, M @ V(wrist), R @ V(pole), basis(R @ V(d), R @ V(back)) @ basis(d0, b0).inverted())
def foot(s, ankle, pole, d, up, on='hips', grip=25):
    M = moved(on); R = M.to_3x3(); m = 1 if s == 'R' else -1; d0, u0 = RR @ V((.018 * m, .105, -.104)), RR @ V((0, .7, .7)); f0 = RR @ V((0, 1, 0)); spin('b_toes' + s, f0.cross(RR @ V((0, 0, -1))), grip)
    ik('b_thigh' + s, 'b_shin' + s, 'b_foot' + s, M @ V(ankle), R @ V(pole), basis(R @ V(d), R @ V(up)) @ basis(d0, u0).inverted())
def ride(at, pitch, yaw=0, roll=0, on='chest'): PB['b_hips'].matrix = (moved(on) if on else Matrix()) @ bd.place(at, pitch, yaw, roll) @ bd.RIDE.inverted() @ REST['b_hips']; upd()
X_, Y_, Z_ = RR @ V((1, 0, 0)), RR @ V((0, 1, 0)), RR @ V((0, 0, 1))        # its own right, front and up while it rides
def own(n, x, y=0, z=0): L = REST[n].to_quaternion(); q = Quaternion(Z_, math.radians(z)) @ Quaternion(Y_, math.radians(y)) @ Quaternion(X_, math.radians(x)); PB[n].rotation_quaternion = L.inverted() @ q @ L
def quills(lay, fan=0, wave_=0, p=0):
    for i in range(16): own(f'b_quill{i}', lay + wave_ * math.sin(p + i * .5), fan * (1 if i % 2 else -1) * (.55 + .45 * math.sin(i * 1.9)), 0)
def jaws(r, l):
    for s, a in (('R', r), ('L', l)): own('b_jaw' + s, -a)
def hold_on(b=0, sway=0):
    """how it sits: its right arm behind his neck onto his far shoulder, its left hanging in front, a foot at each hip"""
    paw('R', (.120, -.065, 1.628), (0, -1, .25), (.50, .76, -.42), (.25, .32, .90), 'chest', (26, 30, 0))
    paw('L', (-.250, .285, 1.385 + .006 * b), (-1, .25, -.7), (.62, .10, -.72), (.25, .92, .25), 'chest', (24, 26, 5))
    foot('L', (-.215, -.075, 1.165), (-1, .4, .1), (.24, .74, -.60), (-.80, .35, .45), 'hips', 34)
    foot('R', (.020, -.170, 1.150), (-.2, -1, .1), (.84, .42, -.25), (.35, -.80, .40), 'hips', 34)
def save(f):
    for pb in PB: pb.keyframe_insert('rotation_quaternion', frame=f)
    for n in ('hips', 'b_hips'): PB[n].keyframe_insert('location', frame=f)
key = save
def idle(p):
    def f():
        q = math.sin(p); r = math.sin(p - .9); P = hang(); P.update({'hips': (0, 2, 0), 'spine': (-1 - q * .6, 2, 0), 'chest': (-1 + q * .8, 1, 0), 'neck': (0, 5, 0), 'head': (4, 7 + .8 * r, -4), 'thighL': (3, 4, 4), 'shinL': (-5, -2, 0), 'footL': (2, -4, 0), 'thighR': (-1, -7, -6), 'shinR': (-3, 2, 0), 'footR': (4, 3, 0), 'upperarmR': (2, 24 + q, 0), 'forearmR': (12, 6, 6), 'fringeL': (0, -4 + q, 0), 'fringeR': (0, -5 + q, 0), 'tail2': (2 * r, 0, 0)}); curl(P, 'R', 16 + 3 * q, 22 + 3 * q, 4); curl(P, 'L', 12, 16, 0); turn(P, (0, 0, -.006 - .003 * q))
        ride((-.315, .015, 1.600 + .004 * r), 40, 16); own('b_neck', -14 + 1.5 * r); own('b_head', -20 + 2 * r, 5 * math.sin(p) , -14); own('b_chest', -4 - 1.5 * q); jaws(3 + 2.5 * r, 1 + r); quills(34, 3, 2.5, p * 1)
        reach('L', V((-.482, -.050, 1.560)), (-.7, .5, -1), (.30, -.22, .92), (.15, -.95, -.2)); hold_on(q)
    return f
def aimed(p=0, open_=0, back=0):
    P = hang(); P.update({'hips': (0, 0, -30), 'spine': (-3, 0, -8), 'chest': (-3, 0, -10), 'neck': (2, 3, 16), 'head': (2, 8, 28), 'thighL': (32, -8, 8), 'shinL': (-40, 0, 0), 'footL': (10, 6, 0), 'thighR': (-14, -14, -14), 'shinR': (-34, 0, 0), 'footR': (34, 8, 0), 'tail1': (-10, 0, 0), 'fringeF': (3, 0, 0)}); curl(P, 'L', -4, 6, -8); curl(P, 'R', 14, 18, 0); turn(P, (0, 0, -.125))
    reach('L', (-.285, .74 - back, 1.340), (-.7, 0, -.8), (.02, 1, .16), (.8, -.05, .6)); reach('R', (.55, -.26, .93), (.3, -1, .2), (.45, .20, -.85), (-.2, .9, .3))
    ride((-.345, .205 - back, 1.605), 36, 2, 0, None); own('b_neck', -14); own('b_head', -18 - open_ * .1, 0, -4); jaws(open_, open_ * .92); quills(8 - open_ * .5, 8 + open_ * .8)
    paw('R', (-.170, .350 - back, 1.400), (1, -.2, -.1), (-.40, .80, -.40), (.62, .45, .60), None, (42, 48, 30)); paw('L', (-.335, .455 - back, 1.395), (-1, -.2, -.1), (.40, .80, -.40), (-.62, .45, .60), None, (42, 48, 30))
    foot('L', (-.205, -.050, 1.180), (-1, .3, .2), (.24, .74, -.60), (-.80, .35, .45), 'hips', 34); foot('R', (.000, -.180, 1.180), (-.1, -1, .2), (.84, .42, -.25), (.35, -.80, .40), 'hips', 34)
clip('idle', [(i * 6, idle(2 * math.pi * i / 10)) for i in range(11)])
def run(p):
    def f():
        s, c = math.sin(p), math.cos(p); P = hang(); amp, bend, lean = 38, 70, -9
        for side, m in (('R', 1), ('L', -1)):
            t = s * m; lift = max(0, c * m); P['thigh' + side] = (amp * t + 7, 0, 0); P['shin' + side] = (-12 - bend * lift - 10 * max(0, -t), 0, 0); P['foot' + side] = (9 * t + 12 * lift, 0, 0)
        P['upperarmR'] = (-30 * s + 4, dr, 0); P['forearmR'] = (34 - 14 * s, fd, 10); curl(P, 'R', 34, 38, 8); curl(P, 'L', 16, 20, 0); j = math.sin(2 * p - .8)
        P.update({'hips': (0, 0, 7 * s), 'spine': (lean, 0, -4 * s), 'chest': (lean, 2 * c, -6 * s), 'neck': (2, 3, 0), 'head': (10, 5, 4 * s), 'fringeF': (-9 + 3 * j, 0, 0), 'fringeB': (-12 + 3 * j, 0, 0), 'fringeL': (-8 + 3 * j, 0, 0), 'fringeR': (-8 + 3 * j, 0, 0), 'tail1': (-24 + 5 * j, 0, 0), 'tail2': (-18 + 9 * j, 0, 0)}); turn(P, (0, 0, -.040 + .034 * abs(c)))
        ride((-.310, .000, 1.600 + .010 * j), 40 + 2 * j, 14); own('b_neck', -10 + 3 * j); own('b_head', -8 + 4 * j, 0, -10); own('b_chest', -4); jaws(7 + 4 * j, 4 + 3 * j); quills(40 + 4 * j, 3)
        reach('L', moved('chest') @ V((-.482, -.050, 1.560)), (-.7, .5, -1), (.30, -.22, .92), (.15, -.95, -.2)); hold_on(j)
    return f
clip('run', [(i * 2, run(2 * math.pi * i / 10)) for i in range(11)])
clip('ready', [(0, lambda: aimed(0, 6))]); clip('shoot', [(0, lambda: aimed(0, 6)), (3, lambda: aimed(0, 36, .035)), (8, lambda: aimed(0, 30, .02)), (16, lambda: aimed(0, 6))])
