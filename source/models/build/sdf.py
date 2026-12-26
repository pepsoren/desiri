"""Sculpting with distance fields: shapes are numpy arrays on a grid, meshed with surface nets.
Metres. x = the character's right, y = forward, z = up."""
import numpy as np, bpy
F = np.float32

class Grid:
    def __init__(s, lo, hi, step):
        s.lo, s.step = np.array(lo, F), step
        s.n = [int(np.ceil((b - a) / step)) + 1 for a, b in zip(lo, hi)]
        ax = [s.lo[i] + step * np.arange(s.n[i], dtype=F) for i in range(3)]
        s.x, s.y, s.z = np.meshgrid(*ax, indexing='ij', sparse=False)
        s.ax = np.abs(s.x)
    def grad(s, f): return np.gradient(f, s.step)
    def dist(s, f):
        """turn any field into a rough distance: divide by its slope"""
        g = s.grad(f); return f / np.maximum(np.sqrt(g[0]**2 + g[1]**2 + g[2]**2), 1e-3)
    # primitives; m=True mirrors in x
    def _p(s, m): return (s.ax if m else s.x), s.y, s.z
    def ball(s, c, r, m=False, rot=None):
        x, y, z = s._p(m); p = [x - c[0], y - c[1], z - c[2]]
        if np.isscalar(r): return np.sqrt(p[0]**2 + p[1]**2 + p[2]**2) - r
        if rot is not None: p = [sum(p[i] * rot[i][j] for i in range(3)) for j in range(3)]
        k0 = np.sqrt(sum((p[i] / r[i])**2 for i in range(3))); k1 = np.sqrt(sum((p[i] / r[i]**2)**2 for i in range(3)))
        return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
    def cone(s, a, b, ra, rb=None, m=False, flat=1.0, axis=None):
        """capsule with two radii; flat squashes it along `axis`"""
        rb = ra if rb is None else rb
        a, b = np.array(a, F), np.array(b, F); d = b - a; L2 = float(d @ d)
        x, y, z = s._p(m); p = [x - a[0], y - a[1], z - a[2]]
        t = np.clip((p[0]*d[0] + p[1]*d[1] + p[2]*d[2]) / L2, 0, 1)
        q = [p[i] - t * d[i] for i in range(3)]
        if axis is not None:
            u = np.array(axis, F); u /= np.linalg.norm(u); k = q[0]*u[0] + q[1]*u[1] + q[2]*u[2]
            q = [q[i] + u[i] * k * (1 / flat - 1) for i in range(3)]
        return (np.sqrt(q[0]**2 + q[1]**2 + q[2]**2) - (ra + (rb - ra) * t)) * (flat if axis is not None else 1)
    def box(s, c, h, r=0.0, rot=None, m=False):
        x, y, z = s._p(m); p = [x - c[0], y - c[1], z - c[2]]
        if rot is not None: p = [sum(p[i] * rot[i][j] for i in range(3)) for j in range(3)]
        q = [np.abs(p[i]) - (h[i] - r) for i in range(3)]
        o = np.sqrt(sum(np.maximum(v, 0)**2 for v in q))
        return o + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - r
    def plane(s, p, n, m=False):
        """negative behind the plane; n points out of the solid"""
        x, y, z = s._p(m); n = np.array(n, F); n /= np.linalg.norm(n)
        return (x - p[0]) * n[0] + (y - p[1]) * n[1] + (z - p[2]) * n[2]

def U(k, *fs):
    """union, blended over k metres"""
    r = fs[0]
    for f in fs[1:]:
        if k <= 0: r = np.minimum(r, f)
        else:
            h = np.maximum(k - np.abs(r - f), 0) / k; r = np.minimum(r, f) - h * h * k * 0.25
    return r
def I(k, *fs): return -U(k, *[-f for f in fs])
def cut(k, f, g): return I(k, f, -g)
def lerp(z, zs, vs): return np.interp(z, zs, vs).astype(F)
def smooth(z, zs, vs):
    """smooth curve through points (monotone cubic)"""
    zs, vs = np.array(zs, float), np.array(vs, float); h = np.diff(zs); d = np.diff(vs) / h
    m = np.r_[d[0], [0 if a * b <= 0 else 2 * a * b / (a + b) for a, b in zip(d[:-1], d[1:])], d[-1]]
    q = np.clip(z, zs[0], zs[-1]); i = np.clip(np.searchsorted(zs, q) - 1, 0, len(h) - 1); t = (q - zs[i]) / h[i]
    return ((1+2*t)*(1-t)**2*vs[i] + t*(1-t)**2*h[i]*m[i] + t*t*(3-2*t)*vs[i+1] + t*t*(t-1)*h[i]*m[i+1]).astype(F)
def rot(x=0, y=0, z=0):
    from mathutils import Euler
    return np.array(Euler((np.radians(x), np.radians(y), np.radians(z))).to_matrix(), F)

def sample(g, f, P):
    q = (P - g.lo) / g.step; i = np.clip(np.floor(q).astype(int), 0, np.array(g.n) - 2); t = q - i; out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (t[:, 0] if a else 1 - t[:, 0]) * (t[:, 1] if b else 1 - t[:, 1]) * (t[:, 2] if c else 1 - t[:, 2])
                out = out + w * f[i[:, 0] + a, i[:, 1] + b, i[:, 2] + c]
    return out

def nets(g, f):
    """surface nets: one vertex per crossing cell, one quad per crossing edge"""
    f = np.where(f == 0, 1e-7, f); neg = f < 0; n = np.array(f.shape)
    c = [neg[a:n[0]-1+a, b:n[1]-1+b, d:n[2]-1+d] for a in (0, 1) for b in (0, 1) for d in (0, 1)]
    cells = np.argwhere(~(np.logical_and.reduce(c) | ~np.logical_or.reduce(c)))
    idx = np.full(tuple(n - 1), -1, np.int64); idx[tuple(cells.T)] = np.arange(len(cells))
    S = np.zeros((len(cells), 3)); N = np.zeros(len(cells))
    for ax in range(3):
        o = [i for i in range(3) if i != ax]
        for a in (0, 1):
            for b in (0, 1):
                p = cells.copy(); p[:, o[0]] += a; p[:, o[1]] += b; q = p.copy(); q[:, ax] += 1
                fa, fb = f[tuple(p.T)], f[tuple(q.T)]; m = (fa < 0) != (fb < 0)
                t = fa[m] / (fa[m] - fb[m]); v = p[m].astype(float); v[:, ax] += t; S[m] += v; N[m] += 1
    V = S / N[:, None] * g.step + g.lo; Q = []
    for ax in range(3):
        o = [(ax + 1) % 3, (ax + 2) % 3]
        a = [slice(None)] * 3; b = [slice(None)] * 3; a[ax] = slice(0, -1); b[ax] = slice(1, None)
        e = np.argwhere(neg[tuple(a)] != neg[tuple(b)]); ok = (e[:, o[0]] > 0) & (e[:, o[1]] > 0) & (e[:, o[0]] < n[o[0]] - 1) & (e[:, o[1]] < n[o[1]] - 1); e = e[ok]
        flip = ~neg[tuple(e.T)]; r = []
        for u, v in ((0, 0), (1, 0), (1, 1), (0, 1)):
            k = e.copy(); k[:, o[0]] -= 1 - u; k[:, o[1]] -= 1 - v; r.append(idx[tuple(k.T)])
        r = np.stack(r, 1); r[flip] = r[flip][:, ::-1]; Q.append(r)
    return V, np.concatenate(Q)

MATS = {}
def mat(name, hexa, glow=False):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); c = [int(hexa[i:i+2], 16) / 255 for i in (0, 2, 4)]
    lin = [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055)**2.4 for v in c] + [1]
    m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = lin; b.inputs['Roughness'].default_value = 1
    if glow: b.inputs['Emission Color'].default_value = lin; b.inputs['Emission Strength'].default_value = 1
    MATS[name] = m; return m

def make(name, V, Q, material, normals=None, tris=None):
    me = bpy.data.meshes.new(name); me.from_pydata(np.asarray(V).tolist(), [], np.asarray(Q).tolist() if not isinstance(Q, list) else Q); me.materials.append(material)
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    for p in me.polygons: p.use_smooth = True
    return ob

CAVITY = [1.0]
def cavity(g, f, P, N):
    """light and dark paint from the form itself: below 1 in folds, above 1 on edges"""
    out = np.ones(len(P))
    for h, dark, light in ((.007, .9, .30), (.018, .75, .22)):
        h = max(h, g.step * 1.05); a = np.abs(N); t = np.where(a[:, :1] < .8, 1, 0) * np.array([[1., 0, 0]]) + np.where(a[:, :1] < .8, 0, 1) * np.array([[0, 1., 0]]); u = np.cross(N, t); u /= np.linalg.norm(u, axis=1, keepdims=True); v = np.cross(N, u)
        c = sum(sample(g, f, P + d * h) for d in (u, -u, v, -v)) / 4 / h; out += np.where(c < 0, dark * 2.2, light * 1.4) * np.clip(c, -.22, .25)
    return np.clip(1 + (out - 1) * CAVITY[0], .45, 1.22)
def shape(name, g, f, material, tris, calm=None):
    """mesh a field, thin it out to about `tris` triangles, and take exact normals from the field"""
    f = f.astype(F); V, Q = nets(g, f); ob = make(name, V, Q, material); me = ob.data
    n = len(Q) * 2
    if n > tris:
        mod = ob.modifiers.new('d', 'DECIMATE'); mod.ratio = tris / n; mod.use_collapse_triangulate = True
        dg = bpy.context.evaluated_depsgraph_get(); new = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)); ob.modifiers.clear(); ob.data = new; me = new
    P = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', P); P = P.reshape(-1, 3)
    G = np.stack([sample(g, d, P) for d in g.grad(f)], 1); G /= np.maximum(np.linalg.norm(G, axis=1, keepdims=True), 1e-9)
    if calm:      # (field, weight): light the form as if it were this simpler one, so the edge of the shadow stays clean
        S = np.stack([sample(g, d, P) for d in g.grad(calm[0].astype(F))], 1); S /= np.maximum(np.linalg.norm(S, axis=1, keepdims=True), 1e-9); w = sample(g, calm[1].astype(F), P)[:, None]
        G0 = G; G = G * (1 - w) + S * w; G /= np.maximum(np.linalg.norm(G, axis=1, keepdims=True), 1e-9)
    for p in me.polygons: p.use_smooth = True
    me.normals_split_custom_set_from_vertices(G.tolist())
    c = cavity(g, f, P, G); ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.c_[c, c, c, np.ones(len(c))].ravel()); me.color_attributes.active_color = ca
    print(f'{name}: {len(me.polygons)} faces'); return ob

def finish(key, parts):
    """build the parts named after -- , one file each, but only those whose code changed"""
    import sys, os, inspect, hashlib
    here = os.path.dirname(os.path.abspath(__file__)); out = os.path.join(here, '..', 'out', key); os.makedirs(out, exist_ok=True)
    src = open(sys.modules['__main__'].__file__).read() if hasattr(sys.modules['__main__'], '__file__') else open(os.path.join(here, key + '.py')).read()
    funcs = '\n'.join(inspect.getsource(f) for f in parts.values()); common = open(__file__).read() + (open(os.path.join(here, 'kit.py')).read() + open(os.path.join(here, 'face.py')).read() if 'from kit' in src else '')
    for f in parts.values(): src = src.replace(inspect.getsource(f), '')
    names = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else list(parts)
    for n in names:
        h = hashlib.sha1((src + common + inspect.getsource(parts[n])).encode()).hexdigest(); glb = os.path.join(out, n + '.glb'); mark = glb + '.sha'
        if os.path.exists(glb) and os.path.exists(mark) and open(mark).read() == h: continue
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        parts[n](); obs = list(bpy.data.objects)
        print('PART', n, sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs if o.type == 'MESH'))
        bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', export_yup=True, export_animations=False, export_vertex_color='ACTIVE'); open(mark, 'w').write(h)

def blur(f, n):
    """n passes of a small smoothing"""
    for _ in range(n):
        for ax in range(3):
            p = np.concatenate([np.take(f, [0], ax), f, np.take(f, [-1], ax)], ax); m = f.shape[ax]
            f = (np.take(p, range(0, m), ax) + 2 * f + np.take(p, range(2, m + 2), ax)) / 4
    return f.astype(F)
def mask(g, yc, rows):
    """a face from a table: at each height five points going round from the middle of the front to the ear"""
    rows = [(z, list(p) + [(p[-1][0] * .8, p[-1][1] - .022), (0, p[-1][1] - .028)]) for z, p in rows]; zs = [z for z, _ in rows]
    X, Y = g.ax, g.y - yc; th = np.arctan2(X, Y); T = []; R = []
    for i in range(len(rows[0][1])):
        x = smooth(g.z, zs, [p[i][0] for _, p in rows]); y = smooth(g.z, zs, [p[i][1] - yc for _, p in rows]); T.append(np.arctan2(x, y)); R.append(np.stack([x, y]))
    out = np.full(X.shape, np.inf, F)
    for i in range(len(T) - 1):          # straight flat between neighbours: where the ray crosses that edge
        a, b = R[i], R[i + 1]; dx, dy = b[0] - a[0], b[1] - a[1]; s, c = np.sin(th), np.cos(th); den = s * dy - c * dx; rr = (a[0] * dy - a[1] * dx) / np.where(np.abs(den) < 1e-6, 1e-6, den)
        m = (th >= T[i] - 1e-6) & (th <= T[i + 1] + 1e-6); out = np.where(m, np.minimum(out, np.abs(rr)), out)
    out = np.where(np.isfinite(out), out, .03); return g.dist(np.sqrt(X**2 + Y**2) - out)
