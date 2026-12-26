"""Morra's kite, off concepts/round-3/sheet-morra-kite.png. x across, z up, the frame faces +y (towards her); origin at the middle."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
S = 184.0; BAM = mat('bamboo', '9a7850'); BAML = mat('bamboo_light', 'c09a68'); BIND = mat('binding', '4a4040'); LINE = mat('line', 'b09a78'); ST = mat('glow_stitch', '8fdcff', True); EDGE = mat('cloth_edge', '1f1f2a'); THREAD = mat('thread', '15151c')
CL = [mat('cloth0', '3a394a'), mat('cloth1', '4b4148'), mat('cloth2', '3f4a54'), mat('cloth3', '2c2c3c'), mat('cloth4', '55494c')]; PA = mat('patch0', '5a6068'); PB = mat('patch1', '625258')
UP = [(-267, 404), (-191, 342), (-106, 298), (-74, 298), (0, 278), (74, 298), (106, 298), (191, 342), (267, 404)]
def depth(x): return -.40 * (abs(x) / 267)**1.7                     # tips sweep back, away from her
# ribs: top and bottom point of each, in picture units from the spine
RIB = [((-267, 404), (-267, 404)), ((-191, 342), (-185, 440)), ((-92, 298), (-102, 456)), ((0, 278), (0, 494)), ((92, 298), (102, 456)), ((191, 342), (187, 440)), ((267, 404), (267, 404))]
MID = [0, -14, -8, 0, 8, 14, 0]
def rib(i, t):
    (x0, z0), (x1, z1) = RIB[i]; return x0 + (x1 - x0) * t - (MID[i] * -1) * math.sin(math.pi * t) * -1, z0 + (z1 - z0) * t
def notch(i, u):
    c, w, d = {0: (.42, .13, .55), 1: (.62, .05, .13), 3: (.55, .04, .11), 4: (.30, .06, .16), 5: (.66, .05, .22)}.get(i, (0, 1, 0)); return d * max(0, 1 - abs(u - c) / w)
def cloth_pt(i, u, v):
    v *= 1 - notch(i, u)
    a, b = rib(i, v), rib(i + 1, v); x, z = a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u; bow = math.sin(math.pi * u); z -= bow * v * (20 if i in (0, 5) else 26 if i in (1, 4) else 22) * (1 if i not in (2, 3) else 1.0); z += bow * (1 - v) * (3 if i in (2, 3) else -2); return x, z, depth(x) - .055 * bow * math.sin(math.pi * min(v * .85 + .1, 1))
def W(x, z, y): return (x / S, y, (379 - z) / S)
SEED = [(-235, 395, 0), (-190, 385, 1), (-150, 340, 2), (-160, 425, 4), (-95, 335, 4), (-85, 410, 1), (-40, 310, 0), (-45, 370, 2), (0, 440, 3), (-60, 445, 1), (45, 310, 3), (55, 370, 4), (110, 340, 1), (100, 420, 2), (165, 350, 0), (155, 420, 1), (215, 380, 2), (0, 310, 3), (245, 400, 4)]
NV, NU = 18, 18
def tear(x, z): return min(math.hypot(x + 216, z - 408), math.hypot(x - 206, (z - 412)), 9e9) < 9 or (abs(x + 66) < 3.2 and z > 446) or (abs(x - 126) < 3.2 and z > 432)
def cloth():
    pts, faces, cols = [], [], []
    for i in range(6):
        b = len(pts); pts += [cloth_pt(i, u / NU, v / NV) for v in range(NV + 1) for u in range(NU + 1)]
        for v in range(NV):
            for u in range(NU):
                a = b + v * (NU + 1) + u; q = (a, a + 1, a + NU + 2, a + NU + 1); cx = sum(pts[k][0] for k in q) / 4; cz = sum(pts[k][1] for k in q) / 4
                if True:
                 for q in (((q[0], q[1], q[2]), (q[0], q[2], q[3])) if (u + v) % 2 else ((q[0], q[1], q[3]), (q[1], q[2], q[3]))):
                  cx = sum(pts[k][0] for k in q) / 3; cz = sum(pts[k][1] for k in q) / 3; faces.append(q); cols.append(min(SEED, key=lambda s: math.hypot(cx - s[0] + 7 * math.sin(cz * .15), cz - s[1] + 6 * math.sin(cx * .13)))[2])
    for side, off, tag in ((1, .004, 'A'), (-1, -.004, 'B')):
        for c in range(5):
            Q = [f for f, k in zip(faces, cols) if k == c]
            if Q: ob = make(f'Cloth{tag}{c}', [W(x, z, y + off) for x, z, y in pts], [f if side > 0 else f[::-1] for f in Q], CL[c]); clean(ob, V3((0, side, 0)))
    # dark rim along the free edge
    for i in range(6): tube(f'Hem{i}', [W(*cloth_pt(i, u / 25, 1)) for u in range(26)], .0065, EDGE, 5)
def clean(ob, want):
    import bmesh
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); n = sum((V3(f.normal) for f in bm.faces), np.zeros(3))
    if n @ want < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(ob.data); bm.free()
def surf(x, z):
    """depth of the cloth at a picture point"""
    i = max(0, min(5, next((k for k in range(6) if x <= max(RIB[k + 1][0][0], RIB[k + 1][1][0])), 5))); best = min(((u / 12, v / 12) for u in range(13) for v in range(13)), key=lambda q: math.hypot(cloth_pt(i, *q)[0] - x, cloth_pt(i, *q)[1] - z)); return cloth_pt(i, *best)[2]
def seams():
    HALF = [[(-191, 342), (-170, 364), (-145, 382)], [(-145, 382), (-150, 405), (-154, 430)], [(-122, 352), (-95, 362), (-66, 372)], [(-52, 298), (-34, 320), (0, 336)], [(-66, 372), (-50, 345), (-44, 330)], [(-66, 372), (-46, 392), (-34, 408)], [(-34, 408), (-38, 430), (-44, 452)], [(-34, 408), (-16, 402), (0, 398)]]
    k = 0
    for m in (1, -1):
        for s, L in enumerate(HALF):
            if m < 0 and s in (2,): L = [(-40, 422), (-20, 416), (6, 405)][::1] if False else [(x * 1.0, z + 4) for x, z in L]
            P = [(x * -m, z) for x, z in L]; d = [math.dist(a, b) for a, b in zip(P, P[1:])]; T = sum(d); n = max(3, int(T / 8.5))
            at = lambda t: tuple(np.interp(t, np.r_[0, np.cumsum(d)], [p[j] for p in P]) for j in (0, 1)); path = [at(T * i / 14) for i in range(15)]; dep = [surf(*p) for p in path]
            for side in (1, -1): tube(f'Seam{k}{side}', [W(x, z, y + side * .0155) for (x, z), y in zip(path, dep)], .0032, THREAD, 4)
            for i in range(n):
                t = T * (i + .5) / n; x, z = at(t); a, b = at(max(t - 2, 0)), at(min(t + 2, T)); q = unit((b[0] - a[0], b[1] - a[1])); l = 4.8; y = surf(x, z)
                for side in (1, -1): tube(f'Stitch{k}_{i}{side}', [W(x - q[1] * l + q[0] * 1.2, z + q[0] * l + q[1] * 1.2, y + side * .018), W(x + q[1] * l - q[0] * 1.2, z - q[0] * l - q[1] * 1.2, y + side * .018)], .0044, ST, 4)
            k += 1
def patches():
    for i, (x, z, w, h, a, m) in enumerate(((-118, 380, 20, 21, 5, PB), (-58, 441, 13, 14, 15, PA), (82, 358, 14, 25, -18, PA), (60, 340, 26, 22, 10, PB), (176, 417, 12, 12, -20, PA), (205, 383, 14, 10, 22, PB), (-134, 324, 14, 8, -22, PA))):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); n = 5; G = [(x + (u * w) * c - (v * h) * s, z + (u * w) * s + (v * h) * c) for v in np.linspace(-1, 1, n) for u in np.linspace(-1, 1, n)]; D = [surf(*p) for p in G]
        for side in (1, -1):
            ob = make(f'Patch{i}{side}', [W(p[0], p[1], d + side * (.0085 + .0008 * i)) for p, d in zip(G, D)], [(r*n+k, r*n+k+1, r*n+n+k+1, r*n+n+k) for r in range(n-1) for k in range(n-1)], m); clean(ob, V3((0, side, 0)))
            ring = [k for k in range(n)] + [r*n+n-1 for r in range(1, n)] + [(n-1)*n+k for k in range(n-2, -1, -1)] + [r*n for r in range(n-2, 0, -1)]
            for j, r in enumerate(ring): p = G[r]; o = unit((p[0] - x, p[1] - z)); tube(f'Sew{i}_{j}{side}', [W(p[0] - o[0] * 3, p[1] - o[1] * 3, D[r] + side * .0155), W(p[0] + o[0] * 3, p[1] + o[1] * 3, D[r] + side * .012)], .0028, THREAD, 3)
def pole(name, pts, r, node=True):
    ob = tube(name, pts, r, BAM, 8)
    if node:
        P_ = [V3(p) for p in pts]; L = [math.dist(a, b) for a, b in zip(P_, P_[1:])]; T = sum(L); rr = r if np.isscalar(r) else r[0]
        for i in range(1, int(T / .22) + 1):
            t = i * .22 - .06
            if t < T: c = [float(np.interp(t, np.r_[0, np.cumsum(L)], [p[k] for p in P_])) for k in range(3)]; d = [float(np.interp(t + .012, np.r_[0, np.cumsum(L)], [p[k] for p in P_])) for k in range(3)]; tube(f'{name}N{i}', [c, d], rr * 1.18, BAML, 8)
def tie(name, p, r=.028): p = V3(p); [tube(f'{name}{k}', [p - V3(d) * r, p + V3(d) * r], r * .82, BIND, 7) for k, d in enumerate(((1, 0, .25), (.2, 0, 1)))]
def poles():
    f = .030; pole('Spine', [W(0, 250, f), W(0, 508, f)], .0215)
    for m in (1, -1):
        e = [(106, 298), (150, 318), (191, 342), (232, 373), (270, 406)]; pole(f'Edge{m}', [W(m * x, z, depth(x) + f * (1 - i * .15)) for i, (x, z) in enumerate(e)], [.0200, .0190, .0175, .0155, .0125])
        for k, i in enumerate((1, 2)): n = 9; q = [rib(i, t) for t in np.linspace(0, 1.04, n)]; pole(f'Rib{k}{m}', [W(abs(x) * m, z, surf(-abs(x), min(z, 455)) * .6 + depth(x) * .4 + .020) for x, z in q], [.0165 - .0006 * j for j in range(n)])
        pole(f'Brace{m}', [W(m * 110, 296, depth(106) + .085), W(0, 366, .16)], .0165)
        for i, (a, b) in enumerate((((0, 262, .05), (106, 298, depth(106) + .05)), ((0, 262, .05), (44, 338, .11)), ((44, 338, .11), (0, 494, .05)), ((44, 338, .11), (0, 354, .17)))): tube(f'Line{i}{m}', [W(m * a[0], a[1], a[2]), W(m * b[0], b[1], b[2])], .0045, LINE, 5)
        tie(f'TieE{m}', W(m * 106, 298, depth(106) + .05), .032); tie(f'TieR{m}', W(m * 191, 342, depth(191) + .02), .024); tie(f'TieM{m}', W(m * 44, 338, .115), .020); tie(f'TieQ{m}', W(m * 74, 298, depth(74) + .06), .024)
    pole('Cross', [W(-112, 299, depth(106) + .055), W(0, 299, .055), W(112, 299, depth(106) + .055)], .0180); tie('TieA', W(0, 262, .032), .030); tie('TieB', W(0, 299, .045), .034); tie('TieC', W(0, 364, .10), .032); tie('TieD', W(0, 494, .032), .030); tube('Strut', [W(0, 366, .16), W(0, 366, .02)], .013, BAM, 6)
finish('morra_kite', dict(cloth=cloth, seams=seams, patches=patches, poles=poles))
