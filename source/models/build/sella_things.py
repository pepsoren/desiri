"""What Sella plants. pod: a ripe one, 0.30 m across, its foot at z 0 (younger ones are the same, smaller and white: scale it). bounce: the mushroom, 1.6 m wide, foot at z 0.
seed: the seed head she hangs under, its stalk's lower end at z 0. blender -b -P build/sella_things.py -- pod|bounce|seed"""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
W = 'e6e1d8'; PK = 'ee8e9b'; WHITE = mat('bone', W); PINK = mat('pink', PK); PINKD = mat('pink_dark', 'b9606f'); SH = mat('bone_shade', 'c3b8b2'); lin = lambda x: np.array([((int(x[i:i+2], 16) / 255 + .055) / 1.055)**2.4 for i in (0, 2, 4)])
def paint(ob, k):
    """k(points): 0 white, 1 pink"""
    me = ob.data; Q = np.array([v.co for v in me.vertices]); t = np.clip(k(Q), 0, 1)[:, None]; t = t * t * (3 - 2 * t); col = lin(W) * (1 - t) + lin(PK) * t; ca = me.color_attributes['Color']; old = np.empty(len(ca.data) * 4); ca.data.foreach_get('color', old); old = old.reshape(-1, 4); old[:, :3] *= col; ca.data.foreach_set('color', old.ravel())
def pod():
    g = Grid((-.19, -.19, -.01), (.19, .19, .36), .0062); a = np.arctan2(g.x, g.y); f = g.ball((0, 0, .150), (.150, .150, .146)) + .007 * (np.abs(np.sin(a * 4)) - .5) * np.clip(1 - np.abs(g.z - .14) / .16, 0, 1)
    f = U(.03, f, g.ball((.010, .0, .262), (.062, .060, .058))); f = U(.02, f, *[g.cone((.10 * math.sin(t), .10 * math.cos(t), .050), (.158 * math.sin(t + .2), .158 * math.cos(t + .2), .008), .022, .010) for t in np.linspace(0, 2 * math.pi, 6)[:-1]]); o = shape('Pod', g, I(.004, f, -g.z), mat('podpaint', 'ffffff'), 1900); paint(o, lambda Q: (Q[:, 2] - .185) / .080)
def bounce():
    M = Matrix.Translation((0, 0, .60)); R, H = .80, .30; n = 44; prof = [(R * math.sin(a), H * math.cos(a)**.9 * (1 - .22 * math.exp(-(math.sin(a) / .42)**2))) for a in np.linspace(0, math.pi / 2, 18)] + [(R * .995, -.045), (R * .95, -.085), (R * .90, -.060)]; lathe('Cap', prof, PINK, M, n); lathe('Under', [(R * .91, -.062), (R * .55, .02), (.12, .02), (0, .02)], SH, M, n)
    lathe('Lip', [(R * .985, .030), (R * 1.012, .022), (R * 1.022, -.020), (R * 1.000, -.052), (R * .955, -.090)], WHITE, M, n)
    for i in range(32):
        a = 2 * math.pi * i / 32; c, s = math.cos(a), math.sin(a); V = [tuple(M @ Vector((r * c - u * .007 * s, r * s + u * .007 * c, z))) for r, z in ((.13, .03), (R * .55, .03), (R * .90, -.055), (R * .62, -.115), (.15, -.10)) for u in (-1, 1)]; k = 5; o = fix(make(f'Gill{i}', V, [tuple(j * 2 for j in range(k)), tuple(j * 2 + 1 for j in range(k))[::-1]] + [(j * 2, ((j + 1) % k) * 2, ((j + 1) % k) * 2 + 1, j * 2 + 1) for j in range(k)], WHITE if i % 2 else PINKD)); [setattr(p, 'use_smooth', False) for p in o.data.polygons]
    for i, (az, e, r) in enumerate(((20, 58, .17), (100, 48, .13), (160, 62, .19), (235, 52, .15), (300, 64, .17), (340, 38, .09), (62, 74, .09), (200, 76, .09), (270, 78, .08), (130, 78, .09))):
        a, e = math.radians(az), math.radians(e); P = lambda t, b: M @ (Vector((R * math.sin(t) * math.sin(b), R * math.sin(t) * math.cos(b), H * max(math.cos(t), 0)**.9 * (1 - .22 * math.exp(-(math.sin(t) / .42)**2)))) * 1.006); m, k = 16, 3; V = [tuple(P(e, a))]
        for j in range(1, k + 1): V += [tuple(P(min(e + r * j / k * math.cos(q), 1.47), a + r * j / k * math.sin(q) / math.sin(e))) for q in np.linspace(0, 2 * math.pi, m + 1)[:-1]]
        o = fix(make(f'Spot{i}', V, [(0, 1 + (u + 1) % m, 1 + u) for u in range(m)] + [(1 + j*m + u, 1 + j*m + (u + 1) % m, 1 + (j+1)*m + (u + 1) % m, 1 + (j+1)*m + u) for j in range(k - 1) for u in range(m)], WHITE))
        if o.data.polygons[0].normal.z < 0: o.data.flip_normals()
    g = Grid((-.42, -.42, -.01), (.42, .42, .66), .014); a = np.arctan2(g.x, g.y); r = np.hypot(g.x, g.y); f = (r - (.150 + .055 * np.clip((.25 - g.z) / .25, 0, 1)**2 + .030 * np.clip((g.z - .45) / .2, 0, 1)) + .008 * np.sin(a * 7)) * .9; f = U(.05, f, *[g.cone((.14 * math.sin(t), .14 * math.cos(t), .09), (.33 * math.sin(t + .25), .33 * math.cos(t + .25), .015), .055, .024) for t in np.linspace(0, 2 * math.pi, 7)[:-1]]); shape('Stem', g, I(.01, f, -g.z, g.z - .64), WHITE, 2200)
    lathe('Skirt', [(.165, .44), (.205, .425), (.262, .360), (.255, .350), (.200, .405), (.165, .42)], SH, Matrix(), 26)
def seed():
    """a giant seed head: a pale stalk, a pink heart and forty parachutes standing round it"""
    tube('Stalk', [(0, 0, 0), (.015, 0, .30), (-.012, .010, .62), (0, 0, .90)], [.020, .022, .022, .028], WHITE, 9, 2); C = V3((0, 0, .96)); lathe('Heart', [(.085 * math.sin(t), .085 * math.cos(t)) for t in np.linspace(0, math.pi, 12)], PINK, Matrix.Translation(C), 18); n = 44
    for i in range(n):
        z = 1 - 2 * (i + .5) / n
        if z < -.80: continue
        t = i * 2.39996; r = math.sqrt(1 - z * z); d = V3((r * math.cos(t), r * math.sin(t), z)); e = C + d * .50; tube(f'Ray{i}', [tuple(C + d * .07), tuple(e)], [.0055, .0038], SH, 5); u = unit(np.cross(d, (0, .3, 1))); v = np.cross(d, u); V, Q = [tuple(e + d * .004)], []; m = 7
        for k in range(m): a0 = 2 * math.pi * (k + .5) / m; V.append(tuple(e + d * .062 + (u * math.cos(a0) + v * math.sin(a0)) * .098)); a1 = 2 * math.pi * (k + 1) / m; V.append(tuple(e + d * .040 + (u * math.cos(a1) + v * math.sin(a1)) * .046))
        for k in range(2 * m): Q.append((0, 1 + k, 1 + (k + 1) % (2 * m)))
        for s, nm in ((1, 'A'), (-1, 'B')): o = make(f'Tuft{i}{nm}', V, Q if s > 0 else [q[::-1] for q in Q], WHITE); [setattr(p, 'use_smooth', False) for p in o.data.polygons]
        lathe(f'Seed{i}', [(0, -.020), (.011, .0), (0, .034)], PINKD, axes(C + d * .092, d), 6)
def axes(o, d): return Matrix.Translation(Vector(o)) @ Vector(d).to_track_quat('Z', 'Y').to_matrix().to_4x4()
K_ = sys.argv[-1]
finish('sella_' + K_, {K_: dict(pod=pod, bounce=bounce, seed=seed)[K_]})
