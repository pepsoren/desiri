"""The warriors of Demba in Valla, each on his spear, still as a stone (the designer's easter egg, 30 December): Bali's body and clothes (rig.py with bali_rig.py and
bali_poses.py), other heads (demba_heads.py), one frozen pose each.   blender -b -P build/demba.py -- <pose> <head> <skin> <out.glb>
Metres; x: his right, y: ahead of him, z: up; 0 is where his spear goes into the ground (sitting: the edge he sits on, under his knees)."""
import sys, os, math; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); POSE, HEAD, TONE, DEST = sys.argv[sys.argv.index('--') + 1:][:4]
parts = os.path.join(HERE, '..', 'out', 'demba', 'as_' + os.path.basename(DEST)[:-4]); os.makedirs(parts, exist_ok=True)
for f in os.listdir(parts): os.unlink(os.path.join(parts, f))
for n in ('body', 'bracer', 'handL', 'handR', 'legs', 'quilt', 'sash', 'skirt', 'sleeve', 'tunic'): os.symlink(os.path.abspath(os.path.join(HERE, '../out/bali', n + '.glb')), os.path.join(parts, n + '.glb'))
for n in ('head', 'hair'): os.symlink(os.path.abspath(os.path.join(HERE, '../out/demba', HEAD, n + '.glb')), os.path.join(parts, n + '.glb'))
sys.argv = ['rig', 'bali']; code = open(os.path.join(HERE, 'rig.py')).read(); __file__ = os.path.join(HERE, 'rig.py'); first = "src = os.path.join(here, '..', 'out', K); V = Vector"; assert code.count(first) == 1
code = code.replace(first, 'src = PARTS; V = Vector'); cut_ = code.index("if K == 'bali':\n    exec("); PARTS = parts; exec(compile(code[:cut_], 'rig', 'exec'))
more = open(os.path.join(HERE, 'bali_poses.py')).read(); exec(compile(more[:more.index('clips_ = dict(')], 'poses', 'exec')); SEEN.update(['a', 'b', 'c'])
sys.path.insert(0, os.path.join(HERE, '../../env/build')); from glb import write_glb
IN = .15                                                                          # so deep the blade is in the ground
def foot_on(s, spot, sole, toes, pole, off=.0, along_=.45, under=None):
    """a foot against the shaft: spot on its axis, sole: the way the sole looks, toes: the way they point; along_: 0 the heel, 1 the ball lies on it"""
    n = V(sole).normalized(); t = V(toes); t = (t - n * t.dot(n)).normalized(); m = 1 if s == 'R' else -1; an, bl = side(s, ANK_), side(s, BALL); rt = t.cross(-n)          # his right
    Rf = Matrix((rt, t, -n)).transposed(); under = V((an.x * .5 + bl.x * .5, an.y - .01 + (bl.y - an.y + .01) * along_, 0)) if under is None else under; A = V(spot) - n * (.020 + off) + Rf @ (an - under)
    h, k, n_ = side(s, HIP_), side(s, KN_), an; S = PB['thigh' + s].head.copy(); E, T = limb2(S, A, (k - h).length, (n_ - k).length, V(pole)); q0 = basis(k - h, V((0, 1, 0))); q1 = basis(n_ - k, V((0, 1, 0))); d = T - S; p = V(pole); fw = (p - d * (p.dot(d) / d.dot(d))).normalized()
    aim('thigh' + s, basis(E - S, fw) @ q0.inverted()); aim('shin' + s, basis(T - E, fw) @ q1.inverted()); aim('foot' + s, Rf); print('FOOT', s, 'reach %.3f of %.3f' % ((A - S).length, (k - h).length + (n_ - k).length), 'ankle', [round(v, 3) for v in A]); return Rf
def hook(s, spot, sole, toes, pole, front=.068, high=.098):
    """a foot hooked round the far side of the shaft, the shaft in the bend of the ankle: it pulls while the lower foot pushes, that is what holds him up (the designer)"""
    n = V(sole).normalized(); t = V(toes); t = (t - n * t.dot(n)).normalized(); an, bl = side(s, ANK_), side(s, BALL); print('ANK', [round(v, 3) for v in an]); w = .020; under = V((an.x * .6 + bl.x * .4, an.y + front, high)); return foot_on(s, V(spot) + n * (.020 + w), sole, toes, pole, 0, 0, under)
def shaft_at(a): return lambda s_: V(a).normalized() * s_
def one():
    """one foot on the spear, the other leg laid across its knee, a hand high on the shaft, the other raised before him: the designer's first picture"""
    a = V((.405, .03, .914)).normalized(); on = shaft_at(a); P = spine({}, (-2, 3, 0), (-1, 2, 0), (0, 4, -4), (4, -5, 4), (8, -5, 12)); P['shoulderR'] = (0, 0, 14); turn(P, (.052, -.045, .385))
    foot_on('R', on(.47), (.62, .10, -.78), (.16, 1, .10), (.25, 1, .1))
    kn = PB['shinR'].head.copy(); S = PB['thighL'].head.copy(); A = kn + V((-.015, .115, .075)); h, k, n_ = side('L', HIP_), side('L', KN_), side('L', ANK_); E, T = limb2(S, A, (k - h).length, (n_ - k).length, V((-1, .75, .12))); d = T - S; p = V((-1, .75, .12)); fw = (p - d * (p.dot(d) / d.dot(d))).normalized(); aim('thighL', basis(E - S, fw) @ basis(k - h, V((0, 1, 0))).inverted()); aim('shinL', basis(T - E, fw) @ basis(n_ - k, V((0, 1, 0))).inverted()); sh = (T - E).normalized(); up_ = V((0, .35, 1)); up_ = (up_ - sh * up_.dot(sh)).normalized(); aim('footL', bent('shinL') @ Matrix.Rotation(math.radians(-16), 3, 'X')); print('KNEE', [round(v, 2) for v in E], 'ankle', [round(v, 2) for v in T])
    hand_ = 1.765; grab('R', on(hand_), a, (.3, -.8, -.6), 'closed', 1, 'one'); 
    c = PB['upperarmL'].head; free('L', c + V((-.20, .24, .13)), (.05, .10, 1), (.30, -.95, .05), (-.8, -.1, -.75), 'open', 'one'); cloth((0, -.05, 0)); spear(on(hand_), -a, hs(hand_))
def hs(s_): return 1.30 - IN - s_          # how far that spot of the shaft lies from its grip, towards the point
def two():
    """both feet on the spear, the body laid out to the side of it: the designer's second picture"""
    a = V((.50, -.02, .866)).normalized(); on = shaft_at(a); tilt = 50; P = spine({}, (0, -tilt, 0), (0, -2, 0), (2, -2, -6), (0, 14, 4), (0, 22, 14)); turn(P, (-.205, .0, .115)); hp = PB['hips'].head; print('HIPS', [round(v, 2) for v in hp])
    hook('R', on(1.36), (.93, .20, -.26), (-.12, 1, .16), (.1, .75, .75)); foot_on('L', on(.50), (.80, .12, -.55), (.20, 1, .15), (-.25, 1, .55));
    c = PB['upperarmR'].head; free('R', c + V((.37, -.14, -.16)), (.9, -.1, -.55), (.1, 1, .1), (.2, -.8, .4), 'fist', 'two'); c = PB['upperarmL'].head; free('L', c + V((-.27, .14, .33)), (.05, .10, 1), (.45, -.90, .05), (-.9, -.1, -.35), 'open', 'two'); cloth((-.12, 0, -.1)); spear(on(1.2), -a, hs(1.2))
def three():
    """close behind the shaft: one foot across it low down, the other hooked round it at knee height, both hands on it before his chest: the designer's third picture"""
    a = V((.10, .05, .99)).normalized(); on = shaft_at(a); turn(spine({}, (-6, -3, 0), (3, 1, -9), (4, 2, -13), (3, 0, 10), (7, 0, 12)), (-.100, -.238, .405))
    foot_on('R', on(.465), (.30, .55, -.78), (1, .10, .20), (.05, 1, .1), 0, .12); hook('L', on(.99), (.90, .16, -.40), (.02, 1, -.12), (-.95, .85, .45))
    grab('R', on(1.80), a, (.75, -.35, -.8), 'closed', 1, 'three'); grab('L', on(1.60), a, (-.8, -.25, -.8), 'closed', 1, 'three'); cloth(); spear(on(1.80), -a, hs(1.80))
def sit():
    """on the edge, his legs hanging over it, his back against a tree, the spear upright in the crook of his arm"""
    turn(spine({}, (9, 0, 0), (2, 0, 0), (-4, 0, 0), (-4, 0, 3), (-13, 0, 5)), (0, -.40, -.930 + .125))
    for s, m, y, z, o in (('R', 1, .115, -.40, 0), ('L', -1, .075, -.385, 0)): leg(s, None, 8, -24, (.10 * m, 1, .55), (.155 * m, y, z))
    g = V((.330, -.17, .62)); a = V((.06, -.10, 1)).normalized(); grab('R', g, a, (.8, -.6, -.5), 'closed', 1, 'sit'); t = PB['shinL'].head; h_ = PB['thighL'].head; w = h_.lerp(t, .74) + V((-.01, .0, .110)); free('L', w - V((0, .06, -.02)), (.12, 1, -.22), (.95, -.1, .2), (-.9, -.5, .2), 'ease', 'sit'); cloth(); spear(g, a, .62 - .85 + .02)
hold_fix = None
dict(one=one, two=two, three=three, sit=sit)[POSE](); upd()
for l in LOG: print(l)
dg = bpy.context.evaluated_depsgraph_get(); dg.update(); ev = ob.evaluated_get(dg).data; ev.calc_loop_triangles(); P = np.empty(len(ev.vertices) * 3); ev.vertices.foreach_get('co', P); P = P.reshape(-1, 3); lv = np.empty(len(ev.loops), int); ev.loops.foreach_get('vertex_index', lv); nl = np.array([q.vector[:] for q in ev.corner_normals]); N = np.zeros_like(P); np.add.at(N, lv, nl); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); F_ = Fa; col = Ca[:, :3].copy()
def sun(c):          # as build/bali_sun.py, and his own skin
    s = np.clip(c, 0, 1)**(1 / 2.2); r, g, b = s.T; ramp = lambda x, a, z: np.clip((x - a) / (z - a), 0, 1); q = np.maximum(r, .01); skin = ramp(r, .30, .42) * (1 - ramp(g / q, .74, .80)) * ramp(g / q, .52, .60) * (1 - ramp(b / q, .64, .72)); linen = ramp(r, .5, .62) * ramp(g / q, .82, .87) * (1 - ramp(b / q, .95, 1.0)); return c * (1 + skin[:, None] * (np.array([.68, .78, .68]) * T_ - 1)) * (1 + linen[:, None] * (np.array([.96, 1., .90]) - 1))
T_ = np.array(dict(warm=(1, 1, 1), deep=(.62, .58, .60), dark=(.40, .37, .40))[TONE])
body = np.concatenate([np.full(len(p_), i) for i, p_ in enumerate(Vs)]); col = sun(col)
W_ = PB['weapon'].matrix.copy(); sp = [[], [], [], [], 0]; old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, '../done/bali_spear.glb') if os.path.exists(os.path.join(HERE, '../done/bali_spear.glb')) else os.path.join(HERE, '../out/bali_spear_done.glb'))
for o in [o for o in bpy.data.objects if o not in old and o.type == 'MESH']:
    me = o.data; me.calc_loop_triangles(); M = W_ @ rig.data.bones['weapon'].matrix_local.inverted().to_3x3().to_4x4() if False else None; Q = np.array([v.co[:] for v in me.vertices]) @ np.array(o.matrix_world.to_3x3()).T + np.array(o.matrix_world.translation); L = np.array(rig.data.bones['weapon'].matrix_local.to_3x3().inverted()); G = np.array(W_.to_3x3()) @ L; lv = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', lv); nl = np.array([q.vector[:] for q in me.corner_normals]); T3 = np.array([t.loops for t in me.loop_triangles]); c = np.ones((len(Q), 3))
    if me.color_attributes: at_ = me.color_attributes[0]; q = np.empty(len(at_.data) * 4); at_.data.foreach_get('color', q); q = q.reshape(-1, 4)[:, :3]; c = q if at_.domain == 'POINT' else c; cl = q if at_.domain == 'CORNER' else c[lv]
    else: cl = c[lv]
    sp[0].append((Q @ G.T + np.array(W_.translation))[lv]); sp[1].append(nl @ G.T); sp[2].append(cl); sp[3].append(T3 + sp[4]); sp[4] += len(lv)
up = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1); S_ = [np.concatenate(x) for x in sp[:4]]
def tidy(P, N, C, F): q = np.concatenate([P, N, C], 1); u, i = np.unique(q.round(5), axis=0, return_inverse=True); return u[:, :3], u[:, 3:6], u[:, 6:], i.ravel()[F]
KEEP = float(os.environ.get('KEEP', .32))          # they are only ever seen from far below
if KEEP < 1:
    q = np.concatenate([P, col], 1).round(5); u, i = np.unique(q, axis=0, return_inverse=True); i = i.ravel(); me = bpy.data.meshes.new('d'); T = i[F_]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]; me.from_pydata(u[:, :3].tolist(), [], T.tolist()); o = bpy.data.objects.new('d', me); bpy.context.collection.objects.link(o); at_ = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); at_.data.foreach_set('color', np.concatenate([u[:, 3:], np.ones((len(u), 1))], 1).ravel()); nn = np.zeros((len(u), 3)); np.add.at(nn, i, N); nv = me.attributes.new('nn', 'FLOAT_VECTOR', 'POINT'); nv.data.foreach_set('vector', nn.ravel()); m_ = o.modifiers.new('d', 'DECIMATE'); m_.ratio = KEEP; upd(); dg = bpy.context.evaluated_depsgraph_get(); dg.update(); e = o.evaluated_get(dg).data; e.calc_loop_triangles(); k = len(e.vertices); P = np.empty(k * 3); e.vertices.foreach_get('co', P); P = P.reshape(-1, 3); col = np.empty(k * 4); e.color_attributes[0].data.foreach_get('color', col); col = col.reshape(-1, 4)[:, :3]; N = np.empty(k * 3); e.attributes['nn'].data.foreach_get('vector', N); N = N.reshape(-1, 3); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); F_ = np.array([t.vertices[:] for t in e.loop_triangles])
write_glb(DEST, dict(man=('paint', *tidy(up(P), up(N), col, F_)), spear=('paint', *tidy(up(S_[0]), up(S_[1]), S_[2], S_[3]))))
print('DEMBA', POSE, HEAD, 'tris', len(F_), len(S_[3]), 'low', P[:, 2].min().round(3), 'high', P[:, 2].max().round(3), 'x', P[:, 0].min().round(2), P[:, 0].max().round(2), 'spear z', S_[0][:, 2].min().round(2), S_[0][:, 2].max().round(2), 'middle of him', P.mean(0).round(2))
