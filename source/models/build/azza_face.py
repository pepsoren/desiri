"""Azza's mask: a woman's face cut out of big flat pieces, white-hot light in the seams. chin at z 0, metres, x: her right."""
from kit import *
import bmesh
P0 = dict(F0=(0, .080, .224), F1=(0, .110, .180), G=(0, .1090, .136), N1=(0, .1125, .118), NT=(0, .1360, .0825), NB=(0, .1180, .0725), U0=(0, .1200, .0610), MM=(0, .1185, .0510), L0=(0, .1205, .0370), CC=(0, .1100, .0275), CP=(0, .1140, .0120), CB=(0, .0980, -.0040))
P1 = dict(B1=(.0120, .1110, .1350), B2=(.0430, .1010, .1500), B3=(.0700, .0680, .1390), E1=(.0145, .1010, .1110), E2=(.0350, .1035, .1290), E3=(.0610, .0800, .1230), E4=(.0390, .0990, .1050), C1=(.0190, .1060, .0950), C2=(.0500, .0975, .0880), C3=(.0720, .0560, .1020), NW=(.0118, .1110, .0750), H=(.0360, .0930, .0600), U1=(.0065, .1190, .0635), MC=(.0220, .1040, .0535), L1=(.0110, .1165, .0365), P1=(.0135, .1060, .0085), PB=(.0110, .0930, -.0030), J1=(.0330, .0820, .0200), J2=(.0580, .0430, .0480), T1=(.0720, .0480, .1650), T2=(.0520, .0860, .1880), T3=(.0360, .0760, .2170))
TRI = """G B1 F1|B1 B2 F1|B2 T2 F1|F1 T2 T3|F1 T3 F0|B2 B3 T1|B2 T1 T2|B1 E1 E2|B1 E2 B2|B2 E2 E3|B2 E3 B3|G N1 B1|N1 E1 B1|N1 NT NW|N1 NW C1|N1 C1 E1|NT NB NW|E1 C1 E4|E4 C1 C2|E4 C2 E3|E3 C2 C3|E3 C3 B3|B3 C3 T1|C1 NW H|C1 H C2|C2 H J2|C2 J2 C3|NW NB U1|NB U0 U1|NW U1 MC|NW MC H|L0 CC L1|CC P1 L1|CC CP P1|L1 P1 MC|MC P1 J1|MC J1 H|H J1 J2|CP CB PB|CP PB P1|P1 PB J1"""
LIPS = "U0 MM MC|U0 MC U1"
LIPL = "MM L0 L1|MM L1 MC"
RIM = 'F0 T3 T2 T1 C3 J2 J1 PB CB'.split()
def visage(tones, lips, lips2, eye, seams, off, k=1.0, light=(.30, .55, .78), rim=None, seam_mt=None, w=.0013, th=(.42, .60, .76, .90)):
    """tones: five flat colours, dark to pale; seams: lines of light, each a row of points ('-X' is the mirrored one)"""
    pt = {n: V3(p) for n, p in P0.items()}
    for n, p in P1.items(): pt[n] = V3(p); pt['-' + n] = V3((-p[0], p[1], p[2]))
    W = lambda p: tuple(V3(p) * k + V3(off)); mid = V3((0, .02, .10)); L = unit(light); obs = []; by = {}
    def add(m, poly):
        q = [pt[n] if isinstance(n, str) else n for n in poly]; nn = np.cross(q[1] - q[0], q[2] - q[0]); 
        if nn @ (np.mean(q, 0) - mid) < 0: q = q[::-1]; nn = -nn
        if m is None: v = unit(nn) @ L; m = tones[int(np.searchsorted(th, v))]
        by.setdefault(m, []).append([W(p) for p in q])
    for txt, m in ((TRI, None), (LIPS, lips), (LIPL, lips2)):
        for t in txt.split('|'):
            t = t.split(); add(m, t); add(m, [('-' + n) if n in P1 else n for n in t])
    back = lambda n, s: V3((s * pt[n][0] * .97, .012, pt[n][2] * .985 + .002))
    for a, b in zip(RIM, RIM[1:]):
        for s in (1, -1):
            f = lambda n: pt[n] * V3((s, 1, 1)); add(rim or tones[0], [f(a), f(b), back(b, s), back(a, s)])
    for i, (m, polys) in enumerate(by.items()):          # every piece on its own, so each keeps its flat tone
        V, Q = [], []
        for q in polys: Q.append(tuple(range(len(V), len(V) + len(q)))); V += q
        me = bpy.data.meshes.new(f'Mask{i}'); me.from_pydata(V, [], Q); me.materials.append(m); o = bpy.data.objects.new(f'Mask{i}', me); bpy.context.collection.objects.link(o); obs.append(o)
    for s in (1, -1):                                    # the eyes: long, tilted up, light behind them
        e = [pt[n] * V3((s, 1, 1)) + V3((0, -.0035, 0)) for n in ('E1', 'E2', 'E3', 'E4')]; V = [W(p) for p in e]; o = make(f'Eye{s}', V, [(0, 1, 2, 3)] if s < 0 else [(3, 2, 1, 0)], eye); obs.append(o)
        if V3(o.data.polygons[0].normal)[1] < 0: o.data.flip_normals()
        for p in o.data.polygons: p.use_smooth = False
    for i, line in enumerate(seams):
        P = [V3(W(pt[n] if isinstance(n, str) else n)) for n in line.split()]; obs.append(tube(f'Seam{i}', P, [w * k * (.25 if j in (0, len(P) - 1) else 1) for j in range(len(P))], seam_mt or eye, 6))
    return obs
def blade(name, M, l, w, th, mt, mt2, wide=.35):
    """a kite of metal with a ridge: grows along z, flat towards y; two tones, one each side of the ridge"""
    b, a, r, t, f, k_ = [M @ Vector(p) for p in ((0, 0, 0), (-w, 0, l * wide), (w, 0, l * wide), (0, 0, l), (0, th, l * wide), (0, -th, l * wide))]
    for s, Q, m in (('L', ((b, f, a), (a, f, t), (b, a, k_), (a, t, k_)), mt), ('R', ((b, r, f), (f, r, t), (b, k_, r), (k_, t, r)), mt2)):
        V = [tuple(p) for q in Q for p in q]; me = bpy.data.meshes.new(name + s); me.from_pydata(V, [], [(i*3, i*3+1, i*3+2) for i in range(4)]); me.materials.append(m); o = bpy.data.objects.new(name + s, me); bpy.context.collection.objects.link(o); c = sum((V3(p) for p in (b, a, r, t)), V3((0, 0, 0))) / 4
        for p in o.data.polygons:
            if V3(p.normal) @ (V3(p.center) - c) < 0: p.flip()
