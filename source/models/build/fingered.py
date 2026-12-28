"""A hero's own arms, for their own eyes, with joints for every finger: what reva_arms.py and sella_arms.py share. The way of korda_arms.py,
which stays as it is. A hero gives joints, colours and what is on the arm; from here come the hand, the weights, the skeleton and the file.
Measures: H (the hand's own, times K metres), L (metres along d, s, n from the wrist), world (the model's). New bones per hand s:
fingers<s><1..4><a,b,c> (index to little finger; knuckle, middle, tip) and thumb<s><a,b,c>."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def rows(a): return a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-9)
def linear(h): return np.array([((int(h[i:i+2], 16) / 255 + .055) / 1.055)**2.4 for i in (0, 2, 4)])
def lin(m): return np.array(next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED').inputs['Base Color'].default_value)
def lin_of(m):
    """the colour of a material that has come back from a file, its vertex paint aside"""
    b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); i = b.inputs['Base Color']; c = np.array(i.default_value)
    if i.is_linked:
        for nd in m.node_tree.nodes:
            if nd.type == 'MIX':
                for q in nd.inputs:
                    if q.type == 'RGBA' and not q.is_linked and tuple(q.default_value)[:3] != (.5, .5, .5): c = np.array(q.default_value)
    return c
def seg(P, a, b, ra, rb): a, b = V3(a), V3(b); q = b - a; t = np.clip(((P - a) @ q) / (q @ q), 0, 1); return np.linalg.norm(P - a - t[:, None] * q, axis=1) - (ra + (rb - ra) * t)
def chain(root, ang, lens, curl):
    """joints of a finger. ang: how far it leans to the thumb, curl: degrees each joint is bent in already"""
    P = [V3(root)]; c = 0
    for l, q in zip(lens, curl): c += math.radians(q); P.append(P[-1] + V3((math.cos(c) * math.cos(ang), math.sin(ang) * math.cos(c), -math.sin(c))) * l)
    return P
THUMB_UP = V3((0, -.55, .84))
class Arm:
    def __init__(s, SH, EL, WR, D, S, K, fingers, radii, thumb, tradii):
        s.SH, s.EL, s.WR, s.K = V3(SH), V3(EL), V3(WR), K; s.d, s.s, s.n = hand_axes(D, S); s.R3 = np.stack([s.d, s.s, s.n], 1)
        s.FING, s.RAD, s.THUMB, s.TRAD = fingers, radii, [V3(p) for p in thumb], tradii; s.q = K / .74; s.l = np.linalg.norm(s.WR - s.EL) / .28; s.parts = []
        s.FM = [[V3(s.wm(p)) for p in P] for P in fingers]; s.TM = [V3(s.wm(p)) for p in s.THUMB]; s.e_, s.sh_ = s.L(s.EL), s.L(s.SH); s.up = unit(s.sh_ - s.e_)
        print('ARMS handed', round(float(np.linalg.det(s.R3)), 3), 'elbow', s.e_.round(3), 'shoulder', s.sh_.round(3))
    def L(s, p): return s.R3.T @ (V3(p) - s.WR)
    def wm(s, p): return tuple(V3(p) * s.K)
    def W(s, p): return s.WR + s.R3 @ V3(p)                     # L -> world
    def back(s, P, i): t = unit(P[i + 1] - P[i]); u = THUMB_UP if P is s.THUMB else V3((0, 0, 1)); return unit(u - t * (t @ u))
    # ---------- the hand as a field, joined to the end of the forearm `fore`
    def hand(s, g, fore, palm=1.0, claws=0.0, bone=True):
        K, FING, RAD, THUMB, TRAD = s.K, s.FING, s.RAD, s.THUMB, s.TRAD; wm = s.wm
        CO = lambda a, b, ra, rb: g.cone(wm(a), wm(b), ra * K, rb * K); ell = lambda p, r, q=None: g.ball(wm(p), tuple(v * K for v in r), rot=q)
        f = U(.006 * s.q, fore, g.ball((-.010 * s.q, -.020 * s.q, .019 * s.q), .0085 * s.q)) if bone else fore; p = None
        for P, r in zip(FING, RAD): root = P[0]; c = CO((.000, root[1] * .42, -.001), root - V3((.006, 0, .007)), .0250 * palm, r[0] * 1.10); p = c if p is None else U(.030 * K, p, c)
        p = U(.022 * K, p, ell((.082, .000, -.006), (.072, .060 * palm, .0235))); p = U(.026 * K, p, ell((.066, .050, -.024), (.050, .024, .024), rot(0, 0, 32))); p = U(.024 * K, p, ell((.058, -.040, -.018), (.056, .022, .022), rot(0, 0, -4)))
        p = U(.016 * K, p, CO((.112, .046, -.016), (.106, -.046, -.018), .0150, .0140)); p = I(.020 * K, p, -ell((.076, .004, -.058), (.040, .030, .024))); f = U(.030 * K, f, p)
        t = U(.008 * K, CO(THUMB[0], THUMB[1], TRAD[0], TRAD[1]), CO(THUMB[1], THUMB[2], TRAD[1] * .97, TRAD[2]), CO(THUMB[2], THUMB[3] - V3((.002, 0, 0)), TRAD[2], TRAD[3])); a, b = TRAD[1] / .0212, TRAD[2] / .0190
        t = U(.006 * K, t, ell(THUMB[2], (.0196 * b, .0192 * b, .0186 * b)), ell(THUMB[1] + V3((0, .002, .002)), (.0225 * a, .0222 * a, .0212 * a)), ell(THUMB[2] * .42 + THUMB[3] * .58 + V3((0, 0, -.004)), (.0200 * b, .0172 * b, .0148 * b)))
        f = U(.020 * K, f, t); m = THUMB[1] * .5 + FING[0][0] * .5; f = U(.022 * K, f, CO((.060, .062, -.024), (m[0] - .010, m[1] - .003, -.020), .0110, .0085)); fs = []
        for P, r in zip(FING, RAD):
            q = U(.004 * K, CO(P[0] - V3((.020, 0, .004)), P[1], r[0], r[1] * .97), CO(P[1], P[2], r[1] * .97, r[2] * .97), CO(P[2], P[3] - unit(P[3] - P[2]) * r[3] * .5, r[2] * .97, r[3])); u1, u2, u3 = (s.back(P, i) for i in range(3))
            q = U(.006 * K, q, g.ball(wm(P[1] + u1 * .0022), r[1] * 1.03 * K), g.ball(wm(P[2] + u2 * .0012), r[2] * 1.03 * K))
            fs.append(U(.013 * K, q, CO(P[0] * .75 + P[1] * .25 - u1 * .0022, P[0] * .35 + P[1] * .65 - u1 * .0022, r[0] * .93, r[1] * .90), g.ball(wm(P[1] * .5 + P[2] * .5 - u2 * .0018), r[2] * .98 * K), g.ball(wm(P[2] * .45 + P[3] * .55 - u3 * .0022), r[3] * 1.05 * K)))
        a = fs[0]
        for q in fs[1:]: a = U(.0028 * K, a, q)
        f = U(.011 * K, f, a)
        for P, r in zip(FING, RAD): k = P[0] + V3((-.003, 0, .006)); f = U(.012 * K, f, ell(k, (.0190, .0150, .0165) if palm > .9 else (.017, .014, .013))); f = U(.012 * K, f, CO((.040, P[0][1] * .55, .0195), k + V3((-.012, 0, .0090)), .0040, .0040))
        if claws:                                               # out of the end of each finger and a little down, thin to a point
            for P, r in list(zip(FING, RAD)) + [(THUMB, TRAD)]:
                t = unit(P[3] - P[2]); u = s.back(P, 2); a = P[3] - t * r[3] * .55 + u * r[3] * .10; m = P[3] + t * claws * .55 - u * .004; e = P[3] + t * claws - u * .019
                f = U(.0045 * K, f, U(.004 * K, CO(a, m, r[3] * .80, r[3] * .46), CO(m, e, r[3] * .46, .0014)))
        return f
    def nails(s, g, f, mt, tris=130):
        K, wm = s.K, s.wm; out = []
        for i, (P, r, wide) in enumerate([(P, r, .74) for P, r in zip(s.FING, s.RAD)] + [(s.THUMB, s.TRAD, .80)]):
            a, b = P[2], P[3]; t = unit(b - a); u = s.back(P, 2); side = np.cross(u, t); c = a * .30 + b * .70 + u * r[3] * .75; M = np.stack([t, side, u], 1); lo, hi = V3(wm(c)) - .016 * s.q, V3(wm(c)) + .016 * s.q; q = Grid(lo, hi, .0009 * s.q)
            X = [(q.x - wm(c)[0]), (q.y - wm(c)[1]), (q.z - wm(c)[2])]; l = [sum(X[k] * M[k, j] for k in range(3)) for j in range(3)]; A, B_ = r[3] * .92 * K, r[3] * wide * K; o = (((np.abs(l[0]) / A)**3 + (np.abs(l[1]) / B_)**3)**(1 / 3) - 1) * B_
            fld = sample(g, f, np.stack([q.x.ravel(), q.y.ravel(), q.z.ravel()], 1)).reshape(q.x.shape).astype(F); out.append(shape(f'Nail{i}', q, I(.0006 * s.q, fld - .0009 * s.q, -fld - .0025 * s.q, o, -l[2] - r[3] * .2 * K), mt, tris))
        return out
    # ---------- what follows which bone, for points in L
    BONES = ['upperarm', 'forearm', 'hand'] + [f'fingers{i}{q}' for i in range(1, 5) for q in 'abc'] + ['thumba', 'thumbb', 'thumbc']; BI = {b: i for i, b in enumerate(BONES)}
    def limb(s, P, wide=1.0):
        """of an arm or a sleeve: how much follows the forearm rather than the upper arm, and how much the hand"""
        at = lambda p, a, b, h: ss(-h, h, (P - p) @ unit(unit(a) + unit(b))); return at(s.e_, s.e_ - s.sh_, -s.e_, .045 * s.l * wide), at(V3((0, 0, 0)), -s.e_, V3((1, 0, 0)), .030 * s.q)
    def weights(s, P):
        K, q_, BI, FM, TM, RAD, TRAD, wm = s.K, s.q, s.BI, s.FM, s.TM, s.RAD, s.TRAD, s.wm; w = np.zeros((len(P), len(s.BONES))); e, h = s.limb(P)
        D = np.stack([np.minimum.reduce([seg(P, A[0], A[1], r[0]*K, r[1]*K), seg(P, A[1], A[2], r[1]*K, r[2]*K), seg(P, A[2], A[3] + (A[3] - A[2]) * 1.2, r[2]*K, r[3]*K*.5)]) for A, r in zip(FM, RAD)], 1)
        dt = np.minimum(seg(P, TM[1] * .6 + TM[0] * .4, TM[2], TRAD[1]*K, TRAD[2]*K), seg(P, TM[2], TM[3] + (TM[3] - TM[2]) * 1.0, TRAD[2]*K, TRAD[3]*K*.6)); dp = np.minimum(*[seg(P, V3(wm((.0, y * .4, 0))), V3(wm((.120, y, -.004))), .024 * K, .022 * K) for y in (.040, -.040)])
        S = np.exp(-(D - D.min(1, keepdims=True)) / (.0016 * q_)); S /= S.sum(1, keepdims=True); th = ss(-.007 * q_, .009 * q_, np.minimum(dp, D.min(1)) - dt) * ss(0, .030 * q_, (P - TM[0]) @ unit(TM[1] - TM[0])); fing = np.zeros(len(P))
        for i, (A, r) in enumerate(zip(FM, RAD)):
            j = [ss(-r[q] * K * m, r[q] * K * m, (P - A[q]) @ unit(unit(A[q] - (A[q-1] if q else V3(wm(s.FING[i][0] - V3((.1, 0, 0)))))) + unit(A[q+1] - A[q]))) for q, m in ((0, 1.0), (1, .80), (2, .80))]
            a = S[:, i] * j[0] * (1 - th); w[:, BI[f'fingers{i+1}a']] = a * (1 - j[1]) * h; w[:, BI[f'fingers{i+1}b']] = a * j[1] * (1 - j[2]) * h; w[:, BI[f'fingers{i+1}c']] = a * j[1] * j[2] * h; fing += a
        j1 = ss(-.013 * q_, .013 * q_, (P - TM[1]) @ unit(unit(TM[1] - TM[0]) + unit(TM[2] - TM[1]))); j2 = ss(-.011 * q_, .011 * q_, (P - TM[2]) @ unit(unit(TM[2] - TM[1]) + unit(TM[3] - TM[2])))
        w[:, BI['thumba']] = th * (1 - j1) * h; w[:, BI['thumbb']] = th * j1 * (1 - j2) * h; w[:, BI['thumbc']] = th * j1 * j2 * h; w[:, BI['hand']] = np.maximum(0, 1 - th - fing) * h; w[:, BI['forearm']] = e * (1 - h); w[:, BI['upperarm']] = 1 - e
        w[:, BI['forearm']] += np.maximum(0, 1 - w.sum(1)); return w
    def sleeve(s, P):
        """weights of cloth: never of the hand"""
        w = np.zeros((len(P), len(s.BONES))); e, _ = s.limb(P, 1.25); w[:, 1] = e; w[:, 0] = 1 - e; return w
    # ---------- gathering and writing
    def take(s, o, frame=True, glow=False, how=None, only=None):
        """one part, with its points, normals, triangles and colours. frame: built in L, not in the world"""
        me = o.data; M = o.matrix_world; flip = M.determinant() < 0; me.calc_loop_triangles(); P = np.array([M @ v.co for v in me.vertices]); N3 = M.to_3x3().inverted().transposed(); lv = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', lv); cn = np.array([(N3 @ q.vector).normalized() for q in me.corner_normals])
        T = np.array([t.loops for t in me.loop_triangles]); T = T[:, ::-1] if flip else T; key = np.c_[lv, (cn * 200).round()]; _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); tint = np.ones((len(lv), 4))
        if me.color_attributes: a = me.color_attributes[0]; q = np.empty(len(a.data) * 4); a.data.foreach_get('color', q); q = q.reshape(-1, 4); tint = q if a.domain == 'CORNER' else q[lv]; tint[:, 3] = 1
        pw = P[lv[first]]; nw = cn[first]
        if frame: hp = pw; pw = s.WR + hp @ s.R3.T; nw = nw @ s.R3.T; T = T[:, ::-1] if np.linalg.det(s.R3) < 0 else T
        else: hp = (pw - s.WR) @ s.R3
        s.parts.append((pw, nw, inv[T], ((lin if frame else lin_of)(me.materials[0]) * tint)[first], (how or s.weights)(hp), int(glow), only))
    def save(s, name, done, out, glow='glow_vein', glowcol='a64dff', past=.14, root=False, same=False):
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        bpy.ops.import_scene.gltf(filepath=done); rig = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
        for o in [o for o in bpy.data.objects if o is not rig]: bpy.data.objects.remove(o)
        for m in list(bpy.data.materials): bpy.data.materials.remove(m)
        bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT'); eb = rig.data.edit_bones
        if same:                                                # both arms as long as this one, whatever the model's are
            for sd, m in (('R', 1), ('L', -1)):
                for nm, a, b in (('upperarm', s.SH, s.EL), ('forearm', s.EL, s.WR), ('hand', s.WR, s.W((.13 * s.K, 0, 0)))): q = eb[nm + sd]; q.use_connect = False; q.head, q.tail = (Vector(V3(p) * V3((m, 1, 1))) for p in (a, b))
            r, l = eb['fingersR'], eb['fingersL']; l.use_connect = False; l.head, l.tail = (Vector(V3(p) * V3((-1, 1, 1))) for p in (r.head, r.tail))       # the root of the fingers too: the game reads from it where a hand points
        for sd, m in (('R', 1), ('L', -1)):
            if root: q = eb['upperarm' + sd]; q.use_connect = False; q.head = Vector(s.SH * V3((m, 1, 1)))       # an upper arm longer than the model's
            def add(nm, a, b, up): x = eb.new(nm); x.head, x.tail = (Vector(s.W(p) * V3((m, 1, 1))) for p in (a, b)); x.parent = eb[up]; x.use_deform = True
            for A, nm in [(A, f'fingers{sd}{i+1}') for i, A in enumerate(s.FM)] + [(s.TM, f'thumb{sd}')]:
                up = 'hand' + sd
                for q in range(3): add(nm + 'abc'[q], A[q], A[q+1], up); up = nm + 'abc'[q]
        bpy.ops.object.mode_set(mode='OBJECT'); name_of = lambda b, sd: b + sd if b in ('upperarm', 'forearm', 'hand') else b[:7] + sd + b[7:] if b.startswith('fingers') else b[:5] + sd + b[5:]
        u = unit(s.SH - s.EL); run_on = lambda P: P + np.outer(past * ss(.45, 1.0, (P - s.EL) @ u / np.linalg.norm(s.SH - s.EL)), u)     # the upper arm goes on behind the eyes: its end never swings into sight
        V_, N_, T_, C_, W_, G_ = [], [], [], [], [], []; base = 0; n = len(s.BONES)
        for sd, m in (('R', 1), ('L', -1)):
            for P, N, T, C, w, hot, only in s.parts:
                if only and only != sd: continue
                V_.append(run_on(P) * (m, 1, 1)); N_.append(N * (m, 1, 1)); T_.append((T if m > 0 else T[:, ::-1]) + base); base += len(P); C_.append(C); G_.append(np.full(len(T), hot)); z = np.zeros((len(P), 2 * n)); z[:, (0 if m > 0 else n):][:, :n] = w; W_.append(z)
        Va, Na, Ta, Ca, Wa, Ga = (np.concatenate(x) for x in (V_, N_, T_, C_, W_, G_)); me = bpy.data.meshes.new(name); me.from_pydata(Va.tolist(), [], Ta.tolist()); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
        for q in ['paint', glow][:Ga.max() + 1]:
            mt = bpy.data.materials.new(q); mt.use_nodes = True; b = mt.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = 1; b.inputs['Base Color'].default_value = (1, 1, 1, 1) if q == 'paint' else (*linear(glowcol), 1)
            if q == 'paint': a = mt.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Color'; mt.node_tree.links.new(a.outputs['Color'], b.inputs['Base Color'])
            me.materials.append(mt)
        me.polygons.foreach_set('material_index', Ga.astype(np.int32)); me.polygons.foreach_set('use_smooth', np.ones(len(Ta), bool)); ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', Ca.ravel()); me.color_attributes.active_color = ca; me.normals_split_custom_set_from_vertices(Na.tolist())
        order = np.argsort(-Wa, 1); np.put_along_axis(Wa, order[:, 4:], 0, 1); Wa /= np.maximum(Wa.sum(1, keepdims=True), 1e-6)
        for j, nm in enumerate([name_of(b, 'R') for b in s.BONES] + [name_of(b, 'L') for b in s.BONES]):
            idx = np.nonzero(Wa[:, j] > .004)[0]
            if len(idx):
                vg = ob.vertex_groups.new(name=nm)
                for i in idx: vg.add([int(i)], float(Wa[i, j]), 'REPLACE')
        ob.parent = rig; ob.modifiers.new('a', 'ARMATURE').object = rig; print('ARMS', name, len(Ta), 'triangles', len(Va), 'points')
        bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS', export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False); print('saved', out)
