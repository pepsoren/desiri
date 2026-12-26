"""Shared pieces for every hero: measuring off the sheet, hands, faces, tubes, turned parts, painted patches."""
import math, numpy as np, bpy
from mathutils import Vector, Matrix
from sdf import *

class Sheet:
    """turns pixels of the doubled sheet crop into metres. x: front view, s: side view, z: height"""
    def __init__(s, S, cx, cs, z0): s.S, s.cx, s.cs, s.z0 = S, cx, cs, z0
    def p(s, x, z, side=None): return ((s.cx - x) / s.S, 0 if side is None else (s.cs - side) / s.S, (s.z0 - z) / s.S)
    def z(s, px): return (s.z0 - px) / s.S
    def y(s, px): return (s.cs - px) / s.S
    def x(s, px): return (s.cx - px) / s.S

def V3(p): return np.array(p, float)
def unit(v): v = V3(v); return v / np.linalg.norm(v)

def lathe(name, prof, mt, M=Matrix(), n=20):
    V, Q = [], []; P = len(prof)
    for i in range(n):
        a = 2 * math.pi * i / n
        for r, z in prof: V.append(tuple(M @ Vector((r * math.sin(a), -r * math.cos(a), z))))
        for j in range(P - 1): Q.append((i*P+j, ((i+1) % n)*P+j, ((i+1) % n)*P+j+1, i*P+j+1))
    ob = make(name, V, Q, mt)
    import bmesh
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    for p in ob.data.polygons: p.use_smooth = True
    ob.data.set_sharp_from_angle(angle=math.radians(48)); return ob
def along(a, b):
    """matrix that puts z on the line a to b, origin at a"""
    a, b = Vector(a), Vector(b); return Matrix.Translation(a) @ (b - a).to_track_quat('Z', 'Y').to_matrix().to_4x4()
def tube(name, pts, rs, mt, n=8, smooth=0, closed=False):
    pts = [Vector(p) for p in pts]; rs = [rs] * len(pts) if np.isscalar(rs) else list(rs)
    for _ in range(smooth):
        q, r = [pts[0]], [rs[0]]
        for a, b, c, d in zip(pts, pts[1:], rs, rs[1:]): q += [a * .75 + b * .25, a * .25 + b * .75]; r += [c * .75 + d * .25, c * .25 + d * .75]
        pts, rs = q + [pts[-1]], r + [rs[-1]]
    V, Q = [], []; up = Vector((.31, .87, .38)); m = len(pts)
    for i, p in enumerate(pts):
        t = ((pts[(i + 1) % m] if closed else pts[min(i + 1, m - 1)]) - (pts[i - 1] if closed else pts[max(i - 1, 0)])).normalized(); u = (up - t * up.dot(t)).normalized(); v = t.cross(u); up = u
        for k in range(n): a = 2 * math.pi * k / n; V.append(tuple(p + (u * math.cos(a) + v * math.sin(a)) * rs[i]))
    for i in range(m if closed else m - 1):
        for k in range(n): j = (i + 1) % m; Q.append((i*n+k, i*n+(k+1) % n, j*n+(k+1) % n, j*n+k))
    if not closed: Q += [tuple(range(n))[::-1], tuple((m - 1) * n + k for k in range(n))]
    return make(name, V, Q, mt)
def flat(name, M, polys, mt, lift=.002):
    """painted patches on a flat face; M maps (u, v, out) to the world"""
    V, Q = [], []
    for poly in polys:
        area = sum(poly[i-1][0] * poly[i][1] - poly[i][0] * poly[i-1][1] for i in range(len(poly))); poly = poly if area > 0 else poly[::-1]
        b = len(V); V += [tuple(M @ Vector((u, v, lift))) for u, v in poly]; Q.append(tuple(range(b, b + len(poly))))
    ob = make(name, V, Q, mt)
    if M.to_3x3().determinant() < 0: ob.data.flip_normals()
    return ob
def frame(o, u, v):
    """a face's own axes: origin, direction of u, direction of v; out = u x v"""
    u = Vector(u).normalized(); v = Vector(v); v = (v - u * v.dot(u)).normalized(); w = u.cross(v); return Matrix(((u.x, v.x, w.x, o[0]), (u.y, v.y, w.y, o[1]), (u.z, v.z, w.z, o[2]), (0, 0, 0, 1)))
def convex(g, planes, k=.012, m=False): return I(k, *[g.plane(p, n, m) for p, n in planes])
def solid(g, corners, k=.012):
    """convex solid from 8 corners: bottom 4 then top 4, each going round"""
    c = [V3(p) for p in corners]; mid = sum(c) / 8; fs = [(0, 1, 2), (4, 5, 6), (0, 1, 5), (1, 2, 6), (2, 3, 7), (3, 0, 4)]; pl = []
    for a, b, d in fs:
        n = np.cross(c[b] - c[a], c[d] - c[a]); n = n / np.linalg.norm(n); n = n if n @ (c[a] - mid) > 0 else -n; pl.append((c[a], n))
    return convex(g, pl, k)
def profile_body(g, zs, w, yf, yb, p=2.6, x=None):
    """closed solid from half widths and front/back depths at heights"""
    X = g.ax if x is None else x; W, A, B = (smooth(g.z, zs, v) for v in (w, yf, yb)); c, d = (A + B) / 2, (A - B) / 2
    return g.dist((((X / W)**p + (np.abs(g.y - c) / d)**p)**(1 / p) - 1) * np.minimum(W, d))

def hand_axes(D, S):
    d = unit(D); s = V3(S); s = unit(s - d * (s @ d)); n = np.cross(s, d); return d, s, (n if n[0] > 0 else -n)
def hand(g, wr, D, S, k=1.0, thin=1.0, knuckle=.010, joints=False):
    """relaxed hand from the wrist. D: towards the fingers, S: towards the thumb, k: size, thin: finger thickness"""
    d, s, n = hand_axes(D, S); w = V3(wr); P = lambda t, a=0, b=0: tuple(w + (d * t + s * a + n * b) * k); R = np.stack([n, s, d], 1).astype(F)
    f = g.box(P(.075, .002), (.036 * k * (thin + 1) / 2, .092 * k, .076 * k), .030 * k, R)
    f = U(.02 * k, f, g.cone(P(.030, .055, -.016), P(.105, .092, -.026), .042 * k * thin, .034 * k * thin))
    for i, (o, l, r) in enumerate([(.070, .150, .0265), (.024, .172, .0275), (-.023, .162, .0265), (-.068, .130, .0235)]):
        r *= k * thin; a, b, c, e = P(.135, o, .004), P(.135 + l * .45, o * 1.08, .006), P(.135 + l * .76, o * 1.06, -.006), P(.135 + l, o * 1.04, -.026)
        q = .002 if joints else .006 * k; fin = U(q, g.cone(a, b, r, r * .92), g.cone(b, c, r * (1.0 if joints else .92), r * .84), g.cone(c, e, r * (.96 if joints else .84), r * .66))
        f = U(.010 * k if i == 0 else .003 * k, f, fin); f = U(knuckle * k, f, g.ball(P(.130, o, .017), .019 * k * thin))
    t = [P(.075, .095, -.024), P(.135, .138, -.044), P(.200, .140, -.056)]
    return U(.012 * k, f, U(.005 * k, g.cone(t[0], t[1], .034 * k * thin, .028 * k * thin), g.cone(t[1], t[2], .028 * k * thin, .021 * k * thin)))

def on_face(name, g, f, poly, mt, lift, deep=.004, tris=200, ymin=.03, both=True):
    """a crisp painted patch lying on a sculpted front, outlined in x/z (convex). both: mirrored in x"""
    X = g.ax if both else g.x; d = np.full_like(f, -1e3); sg = np.sign(sum(poly[i-1][0]*poly[i][1] - poly[i][0]*poly[i-1][1] for i in range(len(poly))))
    for i in range(len(poly)):
        (x0, z0), (x1, z1) = poly[i - 1], poly[i]; L = math.hypot(x1 - x0, z1 - z0); d = np.maximum(d, sg * ((X - x0) * (z1 - z0) - (g.z - z0) * (x1 - x0)) / L)
    return shape(name, g, I(.0015, f - lift, -f - deep, d, ymin - g.y), mt, tris)

def place(obs, k, off):
    """scale and move finished parts (normals survive)"""
    for o in obs: o.data.transform(Matrix.Translation(off) @ Matrix.Scale(k, 4)); 
def mirror(ob, name):
    o = ob.copy(); o.name = name; bpy.context.collection.objects.link(o); o.scale.x = -1; return o

def reach(g, f, x, z, side=1):
    """y of the outermost surface at x, z (side 1: front, -1: back)"""
    i = int(round((x - g.lo[0]) / g.step)); l = int(round((z - g.lo[2]) / g.step)); i = min(max(i, 0), g.n[0] - 1); l = min(max(l, 0), g.n[2] - 1); col = f[i, :, l]; idx = np.nonzero(col < 0)[0]
    if len(idx) == 0: return None
    j = idx[-1] if side > 0 else idx[0]; o = j + side
    if o < 0 or o >= g.n[1]: return float(g.lo[1] + j * g.step)
    return float(g.lo[1] + g.step * (j + side * col[j] / (col[j] - col[o])))
def slope(g, f, p):
    p = V3(p)[None]; e = g.step; n = np.array([sample(g, f, p + d) - sample(g, f, p - d) for d in np.eye(3) * e]).ravel(); return n / max(np.linalg.norm(n), 1e-9)
def hug(g, f, p, lift):
    """move a point along the surface's slope until it floats `lift` above it"""
    p = V3(p)
    for _ in range(14): p = p + slope(g, f, p) * (lift - float(sample(g, f, p[None])[0])) * .8
    return p
def seam(name, g, f, pts, w, mt, side=1, lift=.0012, n=26):
    """a painted line on the surface, drawn in x/z from the front or back; ends run out thin"""
    d = [0]; pts = [tuple(p) for p in pts]
    for a, b in zip(pts, pts[1:]): d.append(d[-1] + math.dist(a, b))
    V, Q = [], []; t = np.linspace(0, d[-1], n); X, Z_ = np.interp(t, d, [p[0] for p in pts]), np.interp(t, d, [p[1] for p in pts]); m = 0
    for i in range(n):
        y = reach(g, f, X[i], Z_[i], side)
        if y is None: continue
        p = V3((X[i], y, Z_[i])); p = hug(g, f, p, lift); nn = slope(g, f, p); j = min(i, n - 2); q = V3((X[j+1] - X[j], 0, Z_[j+1] - Z_[j])); s = np.cross(nn, q); s = s / max(np.linalg.norm(s), 1e-9); ww = w / 2 * (min(1, .35 + 3 * min(i, n - 1 - i) / n)); V += [tuple(p - s * ww), tuple(p + s * ww)]; m += 1
    for i in range(m - 1): Q.append((2*i, 2*i+1, 2*i+3, 2*i+2))
    ob = make(name, V, Q, mt); p = ob.data.polygons[len(Q) // 2]; nn = slope(g, f, p.center)
    if V3(p.normal) @ nn < 0: ob.data.flip_normals()
    return ob
def band(name, g, f, pts, w, th, mt, closed=False, smooth=2, lift=0.0):
    """a strap of width w and thickness th lying on a sculpted body, through points near its surface"""
    P = [V3(p) for p in pts]
    for _ in range(smooth):
        q = [] if closed else [P[0]]
        for a, b in zip(P, P[1:] + ([P[0]] if closed else [])): q += [a * .75 + b * .25, a * .25 + b * .75]
        P = q + ([] if closed else [P[-1]])
    P = [hug(g, f, p, lift + th * .3) for p in P]; m = len(P); V, Q = [], []
    for i, p in enumerate(P):
        a, b = P[(i + 1) % m] if closed else P[min(i + 1, m - 1)], P[i - 1] if closed else P[max(i - 1, 0)]; t = unit(a - b); n = slope(g, f, p); s = unit(np.cross(t, n)); n = np.cross(s, t)
        for u, h in ((-1, -.6), (-1, .7), (-.86, 1), (.86, 1), (1, .7), (1, -.6)): V.append(tuple(p + s * u * w / 2 + n * h * th))
    for i in range(m if closed else m - 1):
        j = (i + 1) % m
        for k in range(6): Q.append((i*6+k, i*6+(k+1) % 6, j*6+(k+1) % 6, j*6+k))
    if not closed: Q += [tuple(range(6))[::-1], tuple((m - 1) * 6 + k for k in range(6))]
    ob = make(name, V, Q, mt); fix(ob); return ob
def fix(ob):
    import bmesh
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free(); return ob
def sheetcloth(name, rows, mt, cut=None, th=.005):
    """a hanging strip of cloth: rows of (centre, half width vector); cut gives each column's end (0..1) for torn edges"""
    n = 13; m = len(rows); C = np.array([r[0] for r in rows], float); W = np.array([r[1] for r in rows], float); cut = [1] * n if cut is None else cut; V, Q = [], []
    for side in (1, -1):
        for i in range(n):
            u = i / (n - 1) * 2 - 1
            for j in range(m):
                t = j / (m - 1) * cut[i] * (m - 1); a = min(int(t), m - 2); q = t - a; c = C[a] * (1 - q) + C[a+1] * q; w = W[a] * (1 - q) + W[a+1] * q; T = unit(C[a+1] - C[a]); N = unit(np.cross(w, T)); V.append(tuple(c + w * u + N * (side * th / 2 + .016 * math.sin(u * 4.2 + .5) * (.35 + .65 * t / m))))
    A = lambda s, i, j: s * n * m + i * m + j
    for i in range(n - 1):
        for j in range(m - 1): Q.append((A(0, i, j), A(0, i+1, j), A(0, i+1, j+1), A(0, i, j+1))); Q.append((A(1, i, j), A(1, i, j+1), A(1, i+1, j+1), A(1, i+1, j)))
        for j in (0, m - 1): Q.append((A(0, i, j), A(1, i, j), A(1, i+1, j), A(0, i+1, j)))
    for i in (0, n - 1):
        for j in range(m - 1): Q.append((A(0, i, j), A(0, i, j+1), A(1, i, j+1), A(1, i, j)))
    return fix(make(name, V, Q, mt))
def claw(name, pts, r, mt, n=8, flat=.72):
    """tapered curved claw through points"""
    m = len(pts); return tube(name, pts, [r * (1 - (i / (m - 1))**1.6) + .0012 for i in range(m)], mt, n, 2)
def stroke(name, g, f, pts, w, mt, lift=.0012, n=22, smooth=2, taper=.12, m=False):
    """a brush stroke lying on a sculpted form, through 3d points near its surface; thin at the ends"""
    P = [V3(p) for p in pts]
    for _ in range(smooth):
        q = [P[0]]
        for a, b in zip(P, P[1:]): q += [a * .75 + b * .25, a * .25 + b * .75]
        P = q + [P[-1]]
    d = np.r_[0, np.cumsum([np.linalg.norm(b - a) for a, b in zip(P, P[1:])])]; T = np.linspace(0, d[-1], n); A = np.array(P); P = [hug(g, f, [np.interp(t, d, A[:, k]) for k in range(3)], lift) for t in T]; V, Q = [], []
    for i, p in enumerate(P):
        t = P[min(i + 1, n - 1)] - P[max(i - 1, 0)]; s = np.cross(slope(g, f, p), t); s = s / max(np.linalg.norm(s), 1e-9); u = i / (n - 1); ww = w / 2 * (taper + (1 - taper) * math.sin(math.pi * u)**.7)
        V += [tuple(hug(g, f, p - s * ww, lift)), tuple(p), tuple(hug(g, f, p + s * ww, lift))]
    for i in range(n - 1):
        for k in (0, 1): Q.append((3*i+k, 3*i+k+1, 3*i+k+4, 3*i+k+3))
    return facing(make(name, V, Q, mt), g, f, m)
def facing(ob, g, f, m=False):
    """turn a painted patch outward and give it the form's own normals"""
    me = ob.data; p = me.polygons[len(me.polygons) // 2]
    if V3(p.normal) @ slope(g, f, p.center) < 0: me.flip_normals()
    me.normals_split_custom_set_from_vertices([tuple(slope(g, f, v.co)) for v in me.vertices])
    if m: mirror(ob, ob.name + '_L')
    return ob
def decal(name, g, f, c, u, poly, mt, lift=.0012, rings=3, m=False):
    """a flat outline wrapped onto the form round point c; u is its sideways direction, up follows the surface"""
    c = hug(g, f, c, lift); n = slope(g, f, c); u = V3(u); u = unit(u - n * (u @ n)); v = np.cross(n, u); v = v if v[2] > 0 else -v; k = len(poly); mx, my = np.mean(poly, 0); V, Q = [tuple(hug(g, f, c + u * mx + v * my, lift))], []
    for r in range(1, rings + 1): V += [tuple(hug(g, f, c + u * (mx + (x - mx) * r / rings) + v * (my + (y - my) * r / rings), lift)) for x, y in poly]
    for i in range(k):
        j = (i + 1) % k; Q.append((0, 1 + i, 1 + j))
        for r in range(rings - 1): Q.append((1 + r*k + i, 1 + (r+1)*k + i, 1 + (r+1)*k + j, 1 + r*k + j))
    return facing(make(name, V, Q, mt), g, f, m)
def lock(name, pts, w, th, side, mt, prof=(.55, .92, 1, .86, .60, .30, .03), n=9):
    """a flat lock of hair: lens section, `side` is the direction across it"""
    P = np.array(pts, float); k = len(P) - 1; from math import comb
    T = np.linspace(0, 1, n); C = [sum(comb(k, i) * t**i * (1-t)**(k-i) * P[i] for i in range(k + 1)) for t in T]; V, Q = [], []
    for i, c in enumerate(C):
        t = unit(C[min(i+1, n-1)] - C[max(i-1, 0)]); s = V3(side); s = unit(s - t * (s @ t)); u = np.cross(s, t); q = float(np.interp(T[i], np.linspace(0, 1, len(prof)), prof))
        for x, y in ((-1, 0), (-.45, .8), (.25, 1), (1, 0), (.45, -.7), (-.45, -.7)): V.append(tuple(c + s * x * w * q + u * y * th * (.35 + .65 * q)))
    for i in range(n - 1):
        for j in range(6): Q.append((i*6+j, i*6+(j+1) % 6, (i+1)*6+(j+1) % 6, (i+1)*6+j))
    return fix(make(name, V, Q, mt))
