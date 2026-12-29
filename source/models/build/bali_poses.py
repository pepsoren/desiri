# Bali's clips; run inside rig.py
import json
from mathutils import Quaternion
FB = lambda s: ['hand' + s] + [f'fingers{s}{i}{k}' for i in range(1, 5) for k in 'abc'] + [f'thumb{s}{k}' for k in 'abc']
def frame(s): SH_, EL_, WR_, d_, s_, n_ = (np.array(v) for v in J[s]); return WR_ - (WR_ - EL_) / np.linalg.norm(WR_ - EL_) * .004, np.stack([d_, s_, n_], 1)
def handdump():
    out = {}
    for s, m in (('R', 1), ('L', -1)):
        w, A = frame(s); nm = FB(s); ix = [I[n] for n in nm]; k = np.nonzero(Wa[:, ix].sum(1) > .02)[0]; f = bhand(s); f(Va[k]); out['P' + s] = (Va[k] * (m, 1, 1) - w) @ A; out['W' + s] = Wa[k][:, ix]; out['X' + s] = 1 - Wa[k][:, ix].sum(1); out['F' + s] = f.finger
        out['H' + s] = np.array([(np.array((B[n][0][0] * m, B[n][0][1], B[n][0][2])) - w) @ A for n in nm]); out['E' + s] = np.array([(np.array((B[n][1][0] * m, B[n][1][1], B[n][1][2])) - w) @ A for n in nm]); inv = np.full(len(Va), -1); inv[k] = np.arange(len(k)); T = inv[Fa]; out['T' + s] = T[(T >= 0).all(1)]
    np.savez(os.path.join(src, 'hands.npz'), **out)
if os.environ.get('DUMP'): handdump(); print('RIG hands written'); sys.exit()
GR = json.load(open(os.path.join(here, 'bali_grips.json'))); LOG = []; FINE = 1; COST = {}
MIR = np.diag((-1., 1, 1)); TOP = {'R': C['HIP'], 'L': C['HIP']}; BALL = V((.223, .058, 0)); ANK_, KN_, HIP_ = V(C['AN']), V(C['KN']), V(C['HIP'])
def side(s, v): return V((v[0] * (1 if s == 'R' else -1), v[1], v[2]))
def local(n, R): L = rig.data.bones[n].matrix_local.to_3x3(); PB[n].rotation_quaternion = (L.inverted() @ R @ L).to_quaternion()          # R: a turn in the resting model's axes, on top of the parent's
def fingers(s, name):
    w, A = frame(s); A = (MIR @ A) if s == 'L' else A
    for f, jt in enumerate(GR[name]['joints']):
        for k, rv in zip('abc', jt): v = V(rv); R = Matrix.Rotation(v.length, 3, v) if v.length > 1e-6 else Matrix.Identity(3); local((f'fingers{s}{f + 1}' if f < 4 else 'thumb' + s) + k, Matrix((A @ np.array(R) @ A.T).tolist()))
def rest_shaft(s, name): c = GR[name]['shaft']; w, A = frame(s); p, u = w + A @ np.array((c[0], 0, c[1])), A @ np.array((c[2], 1, c[3])); return side(s, p), side(s, u).normalized()
def bent(n): return PB[n].matrix.to_3x3() @ rig.data.bones[n].matrix_local.to_3x3().inverted()
def limb2(S, T, a, b, pole): L = T - S; D = min(L.length, (a + b) * .998); L = L.normalized(); x = (a*a - b*b + D*D) / (2*D); y = math.sqrt(max(a*a - x*x, 0)); p = V(pole); p = (p - L * p.dot(L)).normalized(); return S + L * x + p * y, S + L * D
def swing(rel, f0, d0, s0, n0):
    """how a hand sits on its forearm, from a straight wrist: bent (to the palm +), sideways (to the thumb +), rolled from rest; degrees"""
    q = rel.to_quaternion(); v = V((q.x, q.y, q.z)); tw = 2 * math.atan2(v.dot(f0), q.w); tw = (tw + math.pi) % (2 * math.pi) - math.pi; on = f0.dot(rel @ d0); c = lambda x: math.degrees(math.atan2(x, on)); return c(f0.dot(rel @ n0)), c(-f0.dot(rel @ s0)), math.degrees(tw)          # against how far the hand goes on along the arm: folded back is 180, not 0
def arm(s, wrist, Rd, pole):
    """the arm to a wrist, the hand turned by Rd; half of the roll is taken up by the forearm, or the wrist would be wrung"""
    SH, EL, WR, D_, S_, N_ = J[s]; d, sd = Rd @ side(s, D_), Rd @ side(s, S_); reach(s, wrist, pole, d, sd); rel = bent('forearm' + s).inverted() @ Rd; fx = swing(rel, (side(s, WR) - side(s, EL)).normalized(), side(s, D_), side(s, S_), side(s, N_))
    ax = (PB['hand' + s].head - PB['forearm' + s].head).normalized(); R = Matrix.Rotation(math.radians(fx[2]) * .5, 3, ax) @ bent('forearm' + s); L = rig.data.bones['forearm' + s].matrix_local.to_3x3(); PB['forearm' + s].matrix = Matrix.Translation(PB['forearm' + s].head) @ (R @ L).to_4x4(); upd(); L = rig.data.bones['hand' + s].matrix_local.to_3x3(); PB['hand' + s].matrix = Matrix.Translation(PB['hand' + s].head) @ (Rd @ L).to_4x4(); upd(); return fx
def grab(s, g, a, pole, grip='closed', thumb=1, tag='', way=None):
    """hand `s` round a shaft through g along a. thumb: 1 towards the point, -1 towards the butt. Round the shaft it turns, and the elbow swings, till the wrist sits easiest"""
    g, a = V(g), V(a).normalized(); c0, u0 = rest_shaft(s, grip); SH, EL, WR, D_, S_, N_ = J[s]; e, w = side(s, EL), side(s, WR); sh = side(s, SH); S = PB['upperarm' + s].head.copy(); la, lb = (EL - SH).length, (WR - EL).length; f0 = (w - e).normalized(); s0, n0, d0_ = side(s, S_), side(s, N_), side(s, D_); R0 = u0.rotation_difference(a * thumb).to_matrix(); r0 = basis(w - e, e - sh).inverted(); best = None; rk = bent('chest')
    for i in range(0, 72, FINE):
        Rd = Matrix.Rotation(math.radians(i * 5), 3, a) @ R0; T = g - Rd @ (c0 - w); D = (T - S).length; L = (T - S).normalized(); p0 = V(pole); p0 = (p0 - L * p0.dot(L)).normalized()
        for j in range(-5, 6, FINE):
            p = Quaternion(L, math.radians(j * 10)) @ p0; E, T2 = limb2(S, T, la, lb, p); Rf = basis(T2 - E, E - S) @ r0; fx = swing(Rf.inverted() @ Rd, f0, d0_, s0, n0); el = rk.inverted() @ (E - S); beh = max(0, -el.y - .10) / .08; inw = max(0, -(el.x if s == 'R' else -el.x) + .0) / .08
            c = ((fx[0] + 10) / 28)**2 + (max(0, abs(fx[0] + 8) - 38) / 8)**2 + ((fx[1] + 4) / 15)**2 + (max(0, abs(fx[1] + 4) - 20) / 5)**2 + (fx[2] / 60)**2 + (max(0, abs(fx[2]) - 75) / 12)**2 + (j / 3.5)**2 + (max(0, D - (la + lb) * .985) * 200)**2 + (max(0, .24 - D) / .04)**2 + inw**2 * .5
            if tag == 'overhead':                                                          # the forearm stays clear of the shaft too
                q = (E - T2).normalized(); c += sum((max(0, .066 - ((v := T2 + q * k - g) - a * v.dot(a)).length) / .006)**2 for k in (.05, .08, .11, .15, .20))
            if way is not None: c += 3 * (1 - (Rd @ side(s, D_)).dot(V(way).normalized()))
            if (tag, s) in PALM: c += 7 * (1 - (Rd @ -n0).dot(PALM[tag, s]))
            if best is None or c < best[0]: best = (c, Rd, T, p, D)
    c, Rd, T, p, D = best; fx = arm(s, T, Rd, p); fingers(s, grip); upd(); COST[s] = c; LOG.append('WRIST %-12s %s bent %4.0f side %4.0f roll %4.0f  reach %.2f of %.2f  cost %.1f' % (tag, s, *fx, D, la + lb, c)); return Rd
def spear(g, a, h):
    """the spear's place: its axis through g along a; h: how far up the shaft (from the grip point) g is"""
    a = V(a).normalized(); d = V((0, 1, 0)); d = d if abs(a.dot(d)) < .9 else V((1, 0, 0)); d = (d - a * d.dot(a)).normalized(); R = Matrix((d.cross(a), d, a)).transposed(); L = rig.data.bones['weapon'].matrix_local.to_3x3(); PB['weapon'].matrix = Matrix.Translation(V(g) - a * h) @ (R @ L).to_4x4(); upd()
def leg(s, ball, yaw=0, heel=0, pole=None, at=None):
    """ball of the foot on a spot, toes turned by yaw (outward +), heel up by so many degrees; at: the ankle in the air instead"""
    m = 1 if s == 'R' else -1; Rf = Matrix.Rotation(math.radians(-yaw * m), 3, 'Z') @ Matrix.Rotation(math.radians(-heel), 3, 'X'); b = V(ball) if ball else None; A = V(at) if at else b + Rf @ (side(s, ANK_) - side(s, BALL)); h, k, n_ = side(s, HIP_), side(s, KN_), side(s, ANK_); S = PB['thigh' + s].head.copy(); p = V(pole) if pole else Matrix.Rotation(math.radians(-yaw * m * .8), 3, 'Z') @ V((.16 * m, 1, .1)); E, T = limb2(S, A, (k - h).length, (n_ - k).length, p)
    r0 = basis(k - h, n_ - k); K0 = V((0, 1, 0)); f = lambda a_, b_: basis(a_, b_); q0 = basis(k - h, K0); q1 = basis(n_ - k, K0); t = T - S; fw = (p - t * (p.dot(t) / t.dot(t))).normalized(); aim('thigh' + s, basis(E - S, fw) @ q0.inverted()); aim('shin' + s, basis(T - E, fw) @ q1.inverted()); aim('foot' + s, Rf)
    if (A - S).length > (k - h).length + (n_ - k).length + .004: LOG.append('LEG %s too far by %.3f' % (s, (A - S).length - (k - h).length - (n_ - k).length))
def cloth(wind=(0, 0, 0), sway=0.0):
    """skirt over the thighs (as the game does it), the ponytail hanging"""
    into = bent('hips').inverted(); back = 0
    for s, m in (('R', 1), ('L', -1)):
        h = PB['coatF' + s].head; kn, an = PB['shin' + s].head, PB['foot' + s].head; h0, k0, a0 = (rig.data.bones[n + s].matrix_local.translation for n in ('coatF', 'shin', 'foot')); up_, dn, out = 0, 0, 0
        for q in (0, .5):
            was, now = k0.lerp(a0, q) - h0, into @ (kn.lerp(an, q) - h); by = math.atan2(now.y, -now.z) - math.atan2(was.y, -was.z); by = (by + math.pi) % (2 * math.pi) - math.pi; up_, dn = max(up_, by), min(dn, by); out = max(out, math.atan2(now.x * m, math.hypot(now.y, now.z)) - math.atan2(was.x * m, math.hypot(was.y, was.z)))
        w = into @ V(wind); up_ = min(max(up_, w.y * .5), 2.2); dn = max(min(dn, w.y * .5), -1.3); up_ += .10 * min(1, max(0, up_) / .35); dn -= .06 * min(1, max(0, -dn) / .35)
        for n, v in (('coatF', up_), ('coatB', dn)): local(n + s, Matrix.Rotation(v, 3, 'X') @ Matrix.Rotation(-min(out, .6) * m, 3, 'Y'))
        if s == 'L': back = dn
    hd_ = bent('head').inverted() @ (V((0, 0, -1)) + V(wind)); v = math.atan2(hd_.y, -hd_.z); local('tail1', Matrix.Rotation(max(-.9, min(.18, v * .7)), 3, 'X') @ Matrix.Rotation(-max(-.4, min(.4, hd_.x * .8)) - sway * .5, 3, 'Y')); upd()
# ---------- how near the fingers are to the shaft, on the posed mesh ----------
def measure(tag):
    dg = bpy.context.evaluated_depsgraph_get(); dg.update(); ev = ob.evaluated_get(dg); P = np.empty(len(ev.data.vertices) * 3); ev.data.vertices.foreach_get('co', P); P = P.reshape(-1, 3); Mw = PB['weapon'].matrix @ rig.data.bones['weapon'].matrix_local.inverted() ; o = np.array(PB['weapon'].matrix.translation); a = np.array(WA); out = {}
    q = P - o; z = q @ a; d = np.linalg.norm(q - z[:, None] * a, axis=1) - .020; on = (z > -.80) & (z < .72); rest_ = on & (np.arange(len(P)) >= 0)
    for s in 'RL':
        r = [];
        for b in [f'fingers{s}{i}c' for i in range(1, 5)] + [f'thumb{s}c']: k = Wa[:, I[b]] > .9; r.append(round(float(d[k].min()) * 1000, 1))
        k = Wa[:, [I[n] for n in FB(s)]].sum(1) > .5; out[s] = dict(fingers_thumb_mm=r, palm_mm=round(float(d[Wa[:, I['hand' + s]] > .97].min()) * 1000, 1), inside=int((d[k & on] < 0).sum())); rest_ &= ~k
    hit = np.nonzero(rest_ & (d < 0))[0]
    if len(hit): LOG.append('TOUCH %s %s' % (tag, [(round(float(z[i]), 2), round(float(d[i]) * 1000, 1), [k for k in I if I[k] == int(Wa[i].argmax())][0]) for i in hit]))
    LOG.append('GRIP %-12s R %s  L %s  anything else in the shaft: %d' % (tag, out['R'], out['L'], int((d[rest_] < 0).sum()))); out['body'] = float(np.clip(.012 - d[rest_], 0, None).sum()) * 1000; return out
WA = (0, 0, 1)
PALM = {('thrust', 'L'): V((.45, .15, .88)).normalized()}                                  # where a palm must look: under the shaft, it carries
EASE = {} if os.environ.get('TUNE') else dict(overhead=(.028, .035, .073, -.011, .015, .027, -.088), grip_throw=(.066, .042, .082, .029, .0, .041, 0), idle=(.000, .041, .126, -.025, .036, .001, 0), crouch=(.123, .023, -.120, -.016, -.007, .021, 0), grip_lead=(.045, -.056, -.097, -.008, .007, .040, .015), grip_vault=(.030, .060, .115, -.010, .100, -.010, -.100), thrust=(.000, -.016, -.100, .015, -.045, .090, .000), jump=(-.049, -.017, -.050, .048, .045, .041, -.017)); EASE['ready'] = EASE['grip_rear'] = EASE.get('grip_lead')          # where his wrists sit easiest, found by TUNE: the shaft's place, its direction, the left hand along it
def hold_spear(tag, g, a, hr, hl=None, pr=(.7, -.8, -.5), pl=(-.7, -.2, -.8), gr='closed', gl='loose', tr=1, tl=1, wr=None, wl=None):
    """right hand at g, hr up the shaft; the left at hl (None: it does something else)"""
    global WA
    a = V(a).normalized(); g = V(g); o_ = EASE.get(tag)
    if o_: g = g + V(o_[:3]); a = (a + V(o_[3:6])).normalized(); hl = hl + o_[6] if hl is not None else None
    WA = tuple(a); grab('R', g, a, pr, gr, tr, tag, wr)
    if hl is not None: grab('L', g + a * (hl - hr), a, pl, gl, tl, tag, wl)
    spear(g, a, hr)
    if tag not in SEEN: SEEN.add(tag); measure(tag)
SEEN = set()
def free(s, wrist, d, sd, pole, how, tag=''):
    SH, EL, WR, D_, S_, N_ = J[s]; E, T = limb2(PB['upperarm' + s].head.copy(), V(wrist), (EL - SH).length, (WR - EL).length, pole); d = V(d).normalized() * .35 + (T - E).normalized() * .65; Rd = basis(d, sd) @ basis(side(s, D_), side(s, S_)).inverted(); fx = arm(s, wrist, Rd, pole); fingers(s, how); upd()
    if tag not in SEEN or not tag: LOG.append('WRIST %-12s %s bent %4.0f side %4.0f roll %4.0f (free)' % (tag, s, *fx))
def spine(P, hips=(0, 0, 0), low=(0, 0, 0), up_=(0, 0, 0), neck=(0, 0, 0), head=(0, 0, 0), **q): P.update(hips=hips, spine=low, chest=up_, neck=neck, head=head, **q); return P
def tab(tag, up, ahead, lean, turned, rh, sr, lh, sl, er, el, right, high, feet=None, soles=None, lift=0, wind=(0, 0, 0), gl='closed', tr=1, heel=(0, 0), yaw=(40, 6), look=1.0, seen=None):
    """one row of work/kits/BALI-MOVES.md. rh, lh, er, el: hands and elbows from the right hip (right, up, back); sr, sl: where on the shaft, from the butt; feet: ahead, height of right and left; soles: in the air, from his origin (right, up, ahead)"""
    q = -turned; P_ = spine({}, (-lean * .55, 0, q * .5), (-lean * .25, 0, q * .25), (-lean * .20, 0, q * .25), (lean * .40, 0, -q * .40 * look), (lean * .60, 0, -q * .60 * look)); mv = (0, ahead, up - .930 + lift); turn(P_, mv); H = V((.094, ahead, up + lift)); at = lambda v: H + V((v[0], -v[2], v[1]))
    for s, m, h_ in (('R', 1, rh), ('L', -1, lh)):                                          # the shoulder goes along when the arm alone is too short
        if s == 'L' and sl is None: continue
        for d_ in (0, 5, 10, 15, 20, 25):
            P_['shoulder' + s] = (-d_ * .2, 0, d_ * m); turn(P_, mv)
            if (PB['upperarm' + s].head - at(h_)).length < .535: break
    for s, m, i in (('R', 1, 0), ('L', -1, 1)):
        if soles: x, z, y = soles[i]; n_ = V((x + .02 * m, y - .02, z + lift + .09)); h_ = PB['thigh' + s].head; n_ = h_ + (n_ - h_) * min(1, .805 / (n_ - h_).length); leg(s, None, 4, heel[i], (.12 * m, 1, .15), n_)
        else: y, z = feet[i]; leg(s, (.150 * m, y + .06, z), yaw[i], heel[i])
    r, e = math.radians(right), math.radians(high); a = V((math.sin(r) * math.cos(e), math.cos(r) * math.cos(e), math.sin(e))); S = lambda s: PB['upperarm' + s].head
    pr = at(er) - S('R'); g = at(rh)
    if sl is not None: hold_spear(tag, g, a, sr - .85, sl - .85, pr, at(el) - S('L'), 'closed', gl, tr)
    else: hold_spear(tag, g, a, sr - .85, None, pr, tr=tr); free('L', at(lh), *seen[:2], at(el) - S('L'), seen[2], tag)
    cloth(wind)
GUARD = dict(up=.86, ahead=0, lean=8, turned=42, rh=(.11, .10, 0), sr=.30, lh=(.05, .15, -.55), sl=.86, er=(.11, .31, .25), el=(-.09, .31, -.31), right=-6, high=5, feet=((-.30, 0), (.28, 0)), yaw=(48, 6))
def stand_(b):
    def f():
        q = math.sin(b); turn(spine({}, (0, 0, -12), (-1 - .6 * q, 0, -1), (-1 + 1.0 * q, 0, -3), (0, 0, 5), (1, 0, 9)), (.005, -.01, -.022 - .004 * q)); leg('L', (-.150, .115, 0), 10); leg('R', (.185, -.020, 0), 28)
        hold_spear('idle', (.330, .170, 1.085), (.03, .02, 1), .361, None, (.8, -.6, -.4)); free('L', (-.300, -.005 + .004 * q, .925 + .004 * q), (.10, .22, -.97), (.45, .88, .10), (-.8, -.7, 0), 'ease', 'idle'); cloth(sway=.02 * q)
    return f
def run_(p):
    def f():
        s, c = math.sin(p), math.cos(p); P = spine({}, (-7, 0, 9 * s), (-6, 0, -6 * s), (-5, 1.5 * c, -10 * s), (4, 0, 3 * s), (9, 0, 4 * s)); dz = -.055 + .036 * abs(c); turn(P, (0, 0, dz))
        for sd, m in (('R', 1), ('L', -1)):
            t = s * m; lift = max(0, c * m); y = .40 * t; z = .105 + .26 * lift + (.10 * max(0, -t))**1 + .03 * max(0, t); leg(sd, None, 6, 18 * t * -1 + 40 * lift * (1 if t < .5 else .3) + 24 * max(0, -t), (.05 * m, 1, .25), (.115 * m, y - .06, z))
        hold_spear('run', (.310, .040 - .13 * s, .960 + dz + .02 * abs(s)), (.02, 1, .10 + .05 * c), 0, None, (.7, -.9, -.1)); free('L', (-.270 + .05 * max(0, s), .10 + .25 * s, 1.02 + .10 * abs(s) + dz), (.30, .55 + .3 * s, -.30 + .75 * max(0, s)), (.3, .2, .9), (-.7, -.9, -.2), 'fist', 'run'); cloth((0, -.55, 0), .06 * math.sin(2 * p))
    return f
def guard(tag, left):
    def f():
        q = dict(GUARD, gl='loose')
        if not left: q.update(sl=None, lh=(-.30, .30, -.38), el=(-.42, .10, -.10), seen=((.10, .92, .38), (.45, -.25, .80), 'open'))
        tab(tag, **q)
    return f
def thrust(): tab('thrust', .76, .31, 21, 1, (-.06, .15, -.34), .14, (-.07, .17, -.50), .31, (.12, .20, -.07), (-.17, .27, -.21), -3, 8, ((-.34, 0), (.46, 0)), heel=(44, 0), yaw=(26, 4), wind=(0, -.35, 0))
def over(): tab('overhead', .93, 0, 12, 34, (.21, .62, .10), .70, (.14, .25, -.34), 1.28, (.17, .30, .18), (-.03, .52, -.29), -9, -40, None, ((.10, .45, -.52), (-.10, .36, -.30)), .40, (0, .1, .7), heel=(70, 55), look=.9)
def planted():
    turn(spine({}, (-3, 0, 0), (-3, 0, 0), (-3, 0, 0), (2, 0, 0), (5, 0, 0)), (0, -.03, -.030)); leg('L', (-.215, .055, 0), 18); leg('R', (.215, .055, 0), 18); hold_spear('planted', (-.063, .239, 1.310), (-.067, -.031, 1), .464, .310, (.8, -.4, -.6), (-.8, -.4, -.6), 'closed', 'closed'); cloth()
def vault(): tab('grip_vault', .90, .02, 22, 0, (.08, .09, -.36), 1.02, (.08, .52, -.35), 1.45, (.20, .23, -.09), (-.13, .28, -.26), 180, 88, None, ((.12, .10, -.45), (-.10, .45, .15)), .10, (0, -.35, 0), heel=(50, 10))
def throw(): tab('grip_throw', .84, -.10, -8, 60, (.21, .76, .32), 1.14, (-.19, .58, -.52), None, (.12, .59, .06), (-.30, .36, -.30), -4, 6, ((-.30, 0), (.36, .08)), tr=-1, yaw=(60, 6), seen=((.05, .95, .25), (.55, -.15, .80), 'open'))
def fist_(): bare('fist', .84, .13, 15, -34, (-.07, .58, -.75), (-.19, .54, -.25), (.05, .44, -.48), (-.36, .28, -.14), ((-.24, 0), (.30, 0)), ((-.05, 1, .02), (-.97, 0, .25), 'fist'), ((.15, .55, .80), (.80, -.40, .15), 'fist'), heel=(46, 0), yaw=(16, 6))
def open_(): bare('open_guard', .87, 0, 8, 30, (.03, .51, -.24), (-.19, .49, -.42), (.18, .27, -.07), (-.37, .26, -.26), ((-.28, 0), (.24, 0)), ((-.18, .50, .84), (-.62, -.55, .20), 'fist'), ((.08, .42, .90), (.86, -.30, .05), 'open'), heel=(14, 0), yaw=(42, 8))
def jump(): tab('jump', 1.04, 0, 52, 2, (-.03, -.07, -.52), .19, (-.04, -.05, -.67), .35, (.09, .06, -.29), (-.17, .10, -.46), -4, 8, None, ((.10, .45, .15), (-.10, .40, -.75)), .10, (0, -.5, 0), heel=(20, 70))
def bare(tag, up, ahead, lean, turned, rf, lf, er, el, feet, r, l, heel=(0, 0), yaw=(40, 6)):
    q = -turned; turn(spine({}, (-lean * .55, 0, q * .5), (-lean * .25, 0, q * .25), (-lean * .20, 0, q * .25), (lean * .40, 0, -q * .40), (lean * .60, 0, -q * .60)), (0, ahead, up - .930)); H = V((.094, ahead, up)); at = lambda v: H + V((v[0], -v[2], v[1]))
    for s, m, i in (('R', 1, 0), ('L', -1, 1)): leg(s, (.150 * m, feet[i][0] + .06, feet[i][1]), yaw[i], heel[i])
    spear((.6, 0, .85), (0, 0, 1), 0); free('R', at(rf), r[0], r[1], at(er) - PB['upperarmR'].head, r[2], tag); free('L', at(lf), l[0], l[1], at(el) - PB['upperarmL'].head, l[2], tag); cloth()
def deep():
    turn(spine({}, (-22, 0, 0), (-8, 0, 0), (-6, 0, 0), (10, 0, 0), (18, 0, 0)), (0, -.13, -.420)); leg('L', (-.205, .10, 0), 24, 10); leg('R', (.205, .10, 0), 24, 10); hold_spear('crouch', (.350, .300, .690), (-.05, 1, .06), 0, None, (.8, -.5, .3)); free('L', (-.300, .260, .760), (.10, .60, -.75), (.60, .5, .4), (-.9, -.2, .3), 'ease', 'crouch'); cloth()
if os.environ.get('TUNE'):          # where do the hands sit easiest? tries places round the ones above
    import itertools, random; FINE = 2; random.seed(3); what = os.environ['TUNE']; SEEN.add(what); hs0 = hold_spear; best = None; key0 = dict(thrust=thrust, overhead=over, grip_vault=vault, grip_throw=throw, planted=planted, grip_lead=guard('grip_lead', True), jump=jump, crouch=deep, idle=stand_(0))[what]; off = [0] * 8
    def hold_spear(tag, g, a, hr, hl=None, *q, **k): g = V(g) + V(off[:3]); a = V(a) + V(off[3:6]); return hs0(tag, g, a, hr, None if hl is None else hl + off[6], *q, **k)
    ex = globals(); t0 = __import__('time').time(); cur = [0] * 8; free0 = free; free = lambda *a, **k: None
    while __import__('time').time() - t0 < 35:
        r = .09 if best is None else max(.02, .09 * (1 - (__import__('time').time() - t0) / 35)); off = [c + random.uniform(-r, r) for c in cur] if best else [0] * 8; off[6] = max(float(os.environ.get("CLOSE", -.12)), min(.12, off[6])); COST.clear(); key0(); c = sum(COST.values()) + min(20, measure(what)['body'] * .15) + float(os.environ.get("STAY", 160)) * sum(v * v for v in off[:3]) + 90 * sum(v * v for v in off[3:6]) + 8 * off[6]**2
        if best is None or c < best: best, cur = c, off; print('RIG tune %s %.2f %s %s' % (what, c, {k: round(v, 1) for k, v in COST.items()}, [round(v, 3) for v in off[:7]]))
    sys.exit()
clips_ = dict(idle=[(i * 6, stand_(2 * math.pi * i / 10)) for i in range(11)], run=[(i * 2, run_(2 * math.pi * i / 10)) for i in range(11)], ready=[(0, guard('ready', True))], grip_rear=[(0, guard('grip_rear', False))], grip_lead=[(0, guard('grip_lead', True))], grip_vault=[(0, vault)], grip_throw=[(0, throw)], fist=[(0, fist_)], open_guard=[(0, open_)], thrust=[(0, thrust)], overhead=[(0, over)], planted=[(0, planted)], jump=[(0, jump)], crouch=[(0, deep)])
for n_, k_ in clips_.items(): clip(n_, k_)
open(os.path.join(src, '..', 'bali-poses.log'), 'w').write('\n'.join(LOG) + '\n'); print('RIG clips', len(clips_))
