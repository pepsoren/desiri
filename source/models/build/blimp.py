"""Two airships that carry pictures over the maps. 1 m = 1 m. y = the way they fly, z = up, x = right. The middle is the middle of the bags.
  one: a fat patched bag, a dead tram's cabin under it, an old ring that pushes. Two big claws hold a sign made of old screens.
  two: two thin bags that never belonged together on one keel, old floaters in front, fans behind.
     It pulls a cloth 24 x 6 m behind it.
Both pictures are four times as wide as high and read from both sides. What carries them is a node of its own (`sign`, `tow`), so it can swing and wave.
Every material is <kind>_<colour>; at the end all of a kind become one mesh with the colour painted on (paint, metal, glow) as map/cart has it.
The pictures are meshes of their own (material `ad`, whole picture 0..1). What turns is a node of its own round its own y.
blender -b -P build/blimp.py -- one|two"""
import sys, os, random; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import bmesh
PI = math.pi
CANVAS, CANVAS2, CANVAS3 = 'c3bda9', 'aea893', 'd0cbb9'; BRICK, BRICK2, BRICK3 = '94503f', '834337', 'a25c49'; SAGE, SAGE2 = '7c8f7a', '6c806d'
RUST, IRON, IRON2, STEEL, WOOD, ROPE, SOOT, TRAM, TRAM2 = '6e4433', '3a3a41', '2b2c33', '7b858b', '5d4634', '8d7a58', '1b1f24', '3f6b6c', '335657'
OLD, OLDD, GLOW = '9aa7a6', '56636a', '7ff0c4'
M = lambda kind, c: mat(f'{kind}_{c}', c, kind == 'glow')
P_ = lambda c: M('paint', c); T_ = lambda c: M('metal', c); G_ = lambda c=GLOW: M('glow', c)

# ---- small parts
def box(name, c, size, mt, r=.05, R=None, seg=1):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if r > 0: bmesh.ops.bevel(bm, geom=bm.edges, offset=r, segments=seg, profile=.5, affect='EDGES')
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(mt); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    me.transform(Matrix.Translation(Vector(c)) @ (R.to_4x4() if R is not None else Matrix())); return ob
def bar(a, b, w, mt, h=None):
    """a square beam from a to b"""
    a, b = Vector(a), Vector(b); return box('bar', (a + b) / 2, (w, h or w, (b - a).length), mt, min(w, h or w) * .18, (b - a).to_track_quat('Z', 'Y').to_matrix())
def rod(a, b, r, mt, n=6): return tube('rod', [a, b], r, mt, n)
def line(a, b, sag, r, mt, n=5, k=8):
    a, b = V3(a), V3(b); return tube('line', [a + (b - a) * t - V3((0, 0, sag * 4 * t * (1 - t))) for t in np.linspace(0, 1, k)], r, mt, n)
def turn(ob, m): ob.data.transform(m); return ob
def wheel(name, prof, mt, at, to=(0, 1, 0), n=20): return lathe(name, prof, mt, along(at, V3(at) + V3(to)), n)
def sack(at, r=.36, c=ROPE):
    lathe('sack', [(0, -.62*r*2), (.62*r, -.58*r*2), (r, -.2*r*2), (.9*r, .25*r*2), (.34*r, .55*r*2), (.2*r, .6*r*2), (.42*r, .78*r*2), (0, .74*r*2)], P_(c), Matrix.Translation(Vector(at)), 9)

class Bag:
    """the skin: t runs from nose (0) to tail (1), th goes round from the top to the right"""
    def __init__(s, c, L, R, prof, gores=12, puff=.03, flat=.95, sag=0.0): s.c, s.L, s.R, s.prof, s.g, s.puff, s.flat, s.sag = V3(c), L, R, prof, gores, puff, flat, sag
    def r(s, t): return s.R * float(smooth(np.array([t]), *zip(*s.prof))[0])
    def p(s, t, th, lift=0.0):
        t = min(max(t, 0), 1); r = s.r(t); r = r * (1 - s.puff + s.puff * abs(math.sin(th * s.g / 2))**.6) + lift; z = math.cos(th)
        return s.c + V3((r * math.sin(th), s.L * (.5 - t), r * z * (s.flat if z < 0 else 1) - s.sag * math.sin(PI * t)))
    def n(s, t, th): a = s.p(t + .004, th) - s.p(t - .004, th); b = s.p(t, th + .02) - s.p(t, th - .02); return unit(np.cross(b, a)) * -1 if np.cross(b, a) @ (s.p(t, th) - s.p(t, th + PI)) < 0 else unit(np.cross(b, a))
    def skin(s, color, ts, per=6, name='Skin'):
        """color(gore, band) gives each panel's colour, or None for a hole"""
        n = s.g * per; V = []; F_ = []; cols = []
        for t in ts:
            for k in range(n): V.append(tuple(s.p(t, 2 * PI * k / n)))
        for i in range(len(ts) - 1):
            for k in range(n):
                c = color(k // per, (ts[i] + ts[i+1]) / 2)
                if c: F_.append((i*n + k, i*n + (k+1) % n, (i+1)*n + (k+1) % n, (i+1)*n + k)); cols.append(c)
        ob = make(name, V, F_, P_(cols[0])); names = [cols[0]]
        for c in dict.fromkeys(cols):
            if c not in names: ob.data.materials.append(P_(c)); names.append(c)
        for p, c in zip(ob.data.polygons, cols): p.material_index = names.index(c)
        bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        a = bm.faces[:][len(bm.faces) // 2]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.faces.ensure_lookup_table(); f = bm.faces[len(bm.faces) // 2]; q = f.calc_center_median()
        if V3(f.normal) @ (V3(q) - V3((s.c[0], q.y, s.c[2]))) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.to_mesh(ob.data); bm.free(); return ob
    def strap(s, t, w, mt, lift=.05, a=0, b=2 * PI, n=48):
        full = b - a > 6.2; V, Q = [], []; m = n if full else n + 1
        for i in range(m):
            th = a + (b - a) * i / n
            for d, h in ((-w/2, -.02), (-w/2, lift), (w/2, lift), (w/2, -.02)): V.append(tuple(s.p(t + d / s.L, th, h)))
        for i in range(n):
            j = (i + 1) % m
            for k in range(3): Q.append((i*4+k, i*4+k+1, j*4+k+1, j*4+k))
        return fix(make('strap', V, Q, mt))
    def seam(s, th, a, b, r, mt, n=24, lift=.0): return tube('seam', [s.p(a + (b - a) * i / n, th, lift) for i in range(n + 1)], r, mt, 5)
    def patch(s, t, th, w, h, c, turn_=0.0, seed=0, lift=.07, stitch=SOOT):
        """a piece of other cloth sewn on: middle, size in metres, turned a little, its edge uneven, big stitches across the edge"""
        rnd = random.Random(seed); n = 5; r = max(s.r(t), .5); ca, sa = math.cos(turn_), math.sin(turn_); j = {}
        def at(u, v, l):
            x, y = u * w / 2, v * h / 2; x, y = x * ca - y * sa, x * sa + y * ca; return tuple(s.p(t + x / s.L, th + y / r, l))
        E = {}
        for i in range(n + 1):
            for k in range(n + 1):
                u, v = i / n * 2 - 1, k / n * 2 - 1
                if i in (0, n): u *= 1 + rnd.uniform(-.09, .05)
                if k in (0, n): v *= 1 + rnd.uniform(-.09, .05)
                E[i, k] = (u, v)
        V = [at(*E[i, k], lift) for i in range(n + 1) for k in range(n + 1)]; Q = [(i*(n+1)+k, i*(n+1)+k+1, (i+1)*(n+1)+k+1, (i+1)*(n+1)+k) for i in range(n) for k in range(n)]
        ring = [(i, 0) for i in range(n)] + [(n, k) for k in range(n)] + [(i, n) for i in range(n, 0, -1)] + [(0, k) for k in range(n, 0, -1)]; o = len(V)
        V += [at(*E[q], -.03) for q in ring]; m = len(ring); Q += [(ring[i][0]*(n+1)+ring[i][1], ring[(i+1) % m][0]*(n+1)+ring[(i+1) % m][1], o + (i+1) % m, o + i) for i in range(m)]
        ob = make('patch', V, Q, P_(c)); fix(ob); f = ob.data.polygons[n * n // 2]
        if V3(f.normal) @ (V3(f.center) - s.c - V3((0, f.center[1] - s.c[1], 0))) < 0: ob.data.flip_normals()
        if stitch:
            for i in range(m):
                a, b = V3(E[ring[i]]), V3(E[ring[(i+1) % m]]); q = (a + b) / 2; d = V3((q[0] / (abs(q[0]) + 1e-6) if abs(q[0]) > abs(q[1]) else 0, q[1] / (abs(q[1]) + 1e-6) if abs(q[1]) >= abs(q[0]) else 0)); k = V3((.24 / (w / 2), .24 / (h / 2)))
                tube('stitch', [at(*(q - d * k), lift), at(*q, lift + .05), at(*(q + d * k), .03)], .045, P_(stitch), 4)
        return ob

WAVE = lambda d: .95 * (max(d, 0) / 24)**.8 * math.sin(d * .40 + .4)          # how far the cloth swings out, d metres behind its pole
def banner(at, y0, zc, holds, cloth, hem, pole, scraps, seed):
    """the cloth that is pulled: its front pole at y0, middle height zc. holds: points on the ship its ropes run to. It swings round `at`"""
    was = names(); rnd = random.Random(seed); L, H = 24.0, 6.0; m = .34; g = .55                 # picture, the cloth left round it, the gap to the pole
    q = lambda d, z, o=0.0: V3((WAVE(d) + o, y0 - d, zc + z)); n = 60; D = [g + (L + 2 * m) * i / n for i in range(n + 1)]
    for s, nm in ((1, 'ad_right'), (-1, 'ad_left')):
        V, Q, uv = [], [], []
        for i in range(n + 1):
            d = g + m + L * i / n
            for z, v in ((-H/2, 0), (0, .5), (H/2, 1)): V.append(tuple(q(d, z, s * .045))); uv.append((1 - i / n if s > 0 else i / n, v))
        for i in range(n):
            for k in range(2): f = (i*3+k, (i+1)*3+k, (i+1)*3+k+1, i*3+k+1); Q.append(f[::-1] if s > 0 else f)
        ob = make(nm, V, Q, mat('ad', 'd8d0bb')); lay = ob.data.uv_layers.new(name='UVMap')
        if ob.data.polygons[0].normal.x * s < 0: ob.data.flip_normals()
        for l in ob.data.loops: lay.data[l.index].uv = uv[l.vertex_index]
    V, Q = [], []                                     # the cloth itself, a little bigger, its edge uneven
    for i, d in enumerate(D):
        a, b = (rnd.uniform(-.07, .03) for _ in 'ab')
        for z in (-H/2 - m + a, H/2 + m + b):
            for o in (.03, -.03): V.append(tuple(q(d, z, o)))
    for i in range(n): a, b = i*4, i*4 + 4; Q += [(a, a+2, b+2, b), (a+1, b+1, b+3, a+3), (a, b, b+1, a+1), (a+2, a+3, b+3, b+2)]
    Q += [(0, 1, 3, 2), (n*4, n*4+2, n*4+3, n*4+1)]; fix(make('cloth', V, Q, P_(cloth)))
    for z in (H/2 + m * .55, -H/2 - m * .55): tube('hem', [q(d, z) for d in D], .10, P_(hem), 6)
    for i, (d, z) in enumerate(((3.1, H/2 + .1), (9.4, -H/2 - .1), (15.6, H/2 + .1), (20.9, -H/2 - .1))):      # mended where it tore, never over the picture
        c = scraps[i % len(scraps)]; w = rnd.uniform(1.1, 1.7); h = .36
        box('mend', q(d + g, z + (.12 if z > 0 else -.12)), (.14, w, h), P_(c), .02, Matrix.Rotation(rnd.uniform(-.06, .06), 3, 'X') @ Matrix.Rotation(math.atan2(WAVE(d + .5) - WAVE(d - .5), -1) + PI, 3, 'Z').inverted())
    top, low = q(0, H/2 + .75), q(0, -H/2 - .75)      # the pole in front, laced to the cloth
    bar(low, top, .26, pole, .26)
    for e, z in ((top, -.1), (low, .1)): box('shoe', e + V3((0, 0, z)), (.42, .42, .36), T_(IRON), .05)
    for i in range(9): z = -H/2 - .1 + (H + .2) * i / 8; rod(q(0, z + .12), q(g + .12, z - .05), .05, P_(ROPE), 5); rod(q(0, z - .12), q(g + .12, z + .02), .05, P_(ROPE), 5)
    kn = V3((0, y0 + 3.4, zc + .3)); wheel('ring', [(.24, -.07), (.36, -.07), (.36, .07), (.24, .07), (.24, -.07)], T_(STEEL), kn, (1, 0, 0), 12)
    for e in (top - V3((0, 0, .15)), q(0, 1.2), q(0, -1.2), low + V3((0, 0, .15))): rod(e, kn, .06, P_(ROPE), 5)
    for h_ in holds: line(h_, kn, .25, .085, P_(ROPE), 6)
    e0, e1 = q(g + L + 2*m, H/2 + .55), q(g + L + 2*m, -H/2 - .35); bar(e1, e0, .16, T_(IRON))                 # behind: a thinner one, and what keeps that end up
    f = e0 + V3((0, 0, .32)); T = Matrix.Translation(Vector(f)); lathe('float', [(0, .34), (.26, .32), (.38, .18), (.80, .13), (.98, .0), (.98, -.15), (.82, -.22), (.80, -.12), (0, -.12)], T_(OLD), T, 16); lathe('floatglow', [(.79, -.15), (.76, -.21), (.40, -.21), (.40, -.15)], G_(), T, 16); lathe('floatcore', [(.38, -.10), (.26, -.30), (0, -.34)], T_(OLDD), T, 10)
    for i in range(7):                                # what is left of the cloth's end
        z = H/2 - i * 1.0; d = g + L + 2*m; w = rnd.uniform(.5, .85); ln = rnd.uniform(.9, 2.1); V = [tuple(q(d, z)), tuple(q(d, z - w)), tuple(q(d + ln * .6, z - w * .9 - .1, .12)), tuple(q(d + ln, z - w * .55 - .25, .05)), tuple(q(d + ln * .55, z - .05, .1))]
        for f_ in ((0, 1, 2, 3, 4), (4, 3, 2, 1, 0)): make('rag', V, [f_], P_(scraps[i % len(scraps)] if i % 2 else cloth))
    for i in range(8): d = 1.9 + i * 3.1; p = q(d, H/2 + m + .16); wheel('lampcap', [(0, .12), (.13, .10), (.16, -.04), (0, -.04)], T_(IRON), p, (0, 0, 1), 8); wheel('lamp', [(.13, 0), (.15, -.06), (0, -.18)] if False else [(0, -.03), (.14, -.05), (.12, -.20), (0, -.26)], G_('dffbee'), p + V3((0, 0, .03)), (0, 0, 1), 8) if i != 4 else None
    alone('tow', at, was)

def claw_(top, grip, ang, L=2.5):
    """a salvage claw: three hooked fingers on a hub, spread by rams. top: its eye, grip: where the tips close"""
    top, grip = V3(top), V3(grip); hub = grip + V3((0, 0, L)); wheel('hub', [(0, .62), (.34, .60), (.40, .30), (.62, .18), (.66, -.16), (.40, -.34), (.22, -.62), (0, -.66)], T_(IRON), hub, (0, 0, 1), 12); wheel('band', [(.66, .12), (.71, .10), (.71, -.08), (.66, -.10)], P_(BRICK), hub, (0, 0, 1), 12)
    wheel('eye', [(.20, -.09), (.36, -.09), (.36, .09), (.20, .09), (.20, -.09)], T_(STEEL), hub + V3((0, 0, .86)), (1, 0, 0), 12)
    for k in range(4):
        a = ang + k * PI / 2; o = V3((math.cos(a), math.sin(a), 0)); side = V3((-o[1], o[0], 0)); up = V3((0, 0, 1)); near = abs(o[0]) > .5       # two fingers reach over the sign, two along it
        P = [hub + o * .55, hub + o * 1.35 - up * .35, hub + o * 1.62 - up * 1.35, hub + o * 1.25 - up * (L - .15), hub + o * (.34 if near else .5) - up * (L + .55)]; Wd = [.30, .36, .32, .24, .05]; Th = [.26, .34, .30, .22, .05]; V, Q = [], []
        for _ in range(1): pass
        for i, p in enumerate(P):
            t = unit(P[min(i+1, 4)] - P[max(i-1, 0)]); n = np.cross(side, t)
            for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)): V.append(tuple(p + side * u * Wd[i] * .62 + n * v * Th[i] * .62))
        for i in range(4): Q += [(i*4+j, i*4+(j+1) % 4, i*4+4+(j+1) % 4, i*4+4+j) for j in range(4)]
        Q += [(0, 3, 2, 1), (16, 17, 18, 19)]; fix(make('finger', V, Q, T_(IRON2)))
        rod(hub + o * .30 + up * .45, hub + o * 1.0 + up * .18, .11, T_(OLD), 8); rod(hub + o * 1.0 + up * .18, hub + o * 1.40 - up * .42, .07, T_(STEEL), 6); wheel('pin', [(0, .30), (.13, .28), (.13, -.28), (0, -.30)], T_(RUST), hub + o * 1.36 - up * .38, side, 8)
    d = np.linalg.norm(top - hub) - .95; n = max(3, int(round(d / .46)))       # the chain
    for i in range(n):
        z = hub[2] + 1.05 + (top[2] - hub[2] - 1.05) * (i + .5) / n; f = i % 2; c = V3((hub[0], hub[1], z)); tube('link', [c + V3(((.15 * math.cos(q) if f else 0), (0 if f else .15 * math.cos(q)), .33 * math.sin(q))) for q in np.linspace(0, 2 * PI, 11)[:-1]], .062, T_(STEEL if i % 5 else RUST), 5, 0, True)
def screens(c, W, H, nx, nz, seed):
    """a sign that lights itself, both sides: one smooth picture, nothing across it. Behind it the old boxes it is made of"""
    rnd = random.Random(seed); c = V3(c); w, h = W / nx, H / nz
    for s, nm in ((1, 'ad_right'), (-1, 'ad_left')):
        ob = make(nm, [tuple(c + V3((s * .40, s * u * W / 2, v * H / 2))) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(0, 1, 2, 3)], mat('ad', 'd8d0bb')); lay = ob.data.uv_layers.new(name='UVMap')
        for p in ob.data.polygons: p.use_smooth = False
        for l in ob.data.loops: lay.data[l.index].uv = ((0, 0), (1, 0), (1, 1), (0, 1))[l.vertex_index]
        if ob.data.polygons[0].normal.x * s < 0: ob.data.flip_normals()
        box('face', c + V3((s * .32, 0, 0)), (.12, W + .16, H + .16), T_(IRON2), .03)
        for i in range(nx):
            for k in range(nz): box('case', c + V3((s * rnd.uniform(.08, .14), -W/2 + w * (i + .5), -H/2 + h * (k + .5))), (.36, w - .04, h - .02), T_(rnd.choice([IRON2, SOOT, IRON])), .05)
def blade(at, k, n, r0, r1, w, mt, twist=.5, width_tip=.8, th=.06):
    """one blade of a fan that turns round y at `at`"""
    a = 2 * PI * k / n; d, s, y = V3((math.sin(a), 0, math.cos(a))), V3((math.cos(a), 0, -math.sin(a))), V3((0, 1, 0)); V = []
    for r, ww, tw in ((r0, w * .55, twist * 1.3), ((r0 + r1) / 2, w, twist), (r1, w * width_tip, twist * .7)):
        e = s * math.cos(tw) + y * math.sin(tw); nn = np.cross(d, e); c = V3(at) + d * r
        for q in (c - e*ww/2 - nn*th/2, c + e*ww/2 - nn*th/2, c + e*ww/2 + nn*th/2, c - e*ww/2 + nn*th/2): V.append(tuple(q))
    Q = [(3, 2, 1, 0), (8, 9, 10, 11)]
    for i in (0, 4): Q += [(i + k_, i + (k_+1) % 4, i + 4 + (k_+1) % 4, i + 4 + k_) for k_ in range(4)]
    return fix(make('blade', V, Q, mt))
def plate(name, O, U_, W_, poly, th, mt):
    """a flat sheet cut to an outline given in its own two directions"""
    O, U_, W_ = V3(O), V3(U_), V3(W_); n = unit(np.cross(U_, W_)) * th / 2; m = len(poly); A = [O + U_ * a + W_ * b for a, b in poly]
    return fix(make(name, [tuple(p + n) for p in A] + [tuple(p - n) for p in A], [tuple(range(m)), tuple(range(2*m - 1, m - 1, -1))] + [(i, (i+1) % m, m + (i+1) % m, m + i) for i in range(m)], mt))

ALONE = {}                                            # node name -> (objects, place) for what turns
def alone(name, at, before): ALONE[name] = ([o for o in bpy.data.objects if o.name not in before], Vector(at))
def names(): return {o.name for o in bpy.data.objects}

# ---- the fat one
def one():
    rnd = random.Random(4)
    b = Bag((0, 0, 0), 24, 5.3, [(0, 0), (.015, .20), (.06, .47), (.15, .76), (.28, .95), (.42, 1), (.58, .955), (.74, .78), (.88, .50), (.97, .27), (1, .20)], 14, .045, .93, .35)
    tone = {}
    def color(g, t):
        k = int(t * 7); return tone.setdefault((g, k), rnd.choice([CANVAS] * 5 + [CANVAS2] * 3 + [CANVAS3] * 2))
    b.skin(color, [0, .006, .015, .03, .055, .09] + list(np.linspace(1/7, 1, 31)))
    for g in range(b.g): b.seam(2 * PI * g / b.g, .05, .97, .06, P_('80765f'), 26, .02)
    # patches: where it was shot, burst and torn, in whatever cloth there was
    for i, (t, th, w, h, c, a) in enumerate([(.20, .62, 3.4, 2.5, BRICK, .15), (.33, -.45, 3.0, 3.2, '5f7772', -.12), (.62, .35, 4.2, 2.4, '8c7f66', .06), (.70, -.72, 2.8, 2.4, BRICK, .2), (.78, .95, 2.4, 2.0, '5f7772', -.2), (.13, -1.05, 2.4, 2.2, '8c7f66', .1),
                                              (.14, 1.75, 2.2, 1.8, SAGE, -.15), (.80, -1.75, 2.6, 2.0, SAGE, .12), (.24, 2.55, 2.6, 2.2, BRICK2, .05), (.68, -2.5, 3.0, 2.2, '8c7f66', -.1), (.49, .02, 2.6, 2.6, SAGE, .3)]): b.patch(t, th, w, h, c, a, i)
    # nose: iron cap, battens over the cloth, the ring it is tied up by
    lathe('cap', [(0, .30), (.30, .24), (.62, .02), (1.05, -.42), (1.42, -.98), (1.30, -1.0), (.9, -.5)], T_(IRON), Matrix.Translation(Vector((0, 12.0, 0))) @ Matrix.Rotation(-PI / 2, 4, 'X'), 14)
    for k in range(7): b.seam(2 * PI * (k + .5) / 7, .05, .15, .085, T_(RUST), 6, .05)
    tube('loop', [(.42 * math.cos(a), 12.55 + .42 * math.sin(a), 0) for a in np.linspace(0, 2 * PI, 13)[:-1]], .075, T_(STEEL), 6, 0, True)
    # straps that carry everything
    S = [.27, .40, .53, .66]
    for t in S: b.strap(t, .34, P_('4a4238'), .10)
    # ---- tail: four fins of roofing and road signs
    for k, th in enumerate((0, PI / 2, PI, -PI / 2)):
        d = V3((math.sin(th), 0, math.cos(th))); O = V3((0, 0, -.15)); y = V3((0, 1, 0)); big = 1.0 if k != 2 else .72; rt = lambda yy: b.r(.5 - yy / 24) * .9
        a, e = -4.6, -10.6; tip = 5.6 * big + (.4 if k == 0 else 0); m = (a + e) / 2 - .3
        plate('fin', O, y, d, [(a, rt(a)), (m, rt(m)), (m, tip * .93), (m + .6, tip * .92)], .12, P_([TRAM, CANVAS2, RUST, '8c7f66'][k])); plate('fin', O, y, d, [(m, rt(m)), (e, rt(e)), (e - .7, tip * .74), (m, tip * .74)], .12, P_([TRAM2, TRAM, TRAM2, TRAM][k]))
        plate('fin', O, y, d, [(m, tip * .74), (e - .7, tip * .74), (e - 1.0, tip), (m, tip * .93)], .12, P_([BRICK, TRAM2, TRAM, BRICK][k]))
        for q0, q1, w in (((a - .1, rt(a) - .3), (m + .5, tip * .92), .2), ((m, rt(m) - .3), (m, tip * .97), .2), ((m + .55, tip * .925), (e - 1.0, tip), .18), ((e, rt(e) - .3), (e - 1.0, tip + .1), .2), ((m, tip * .74), (e - .75, tip * .74), .14)): bar(O + y*q0[0] + d*q0[1], O + y*q1[0] + d*q1[1], w, T_(IRON))
        side = V3((math.cos(th), 0, -math.sin(th)))
        for g in (1, -1): rod(O + y * m + d * tip * .74 + side * .1 * g, b.p(.5 - m / 24, th + g * .62), .05, T_(IRON), 5)
        if k in (1, 3):                                                   # a road sign screwed on
            wheel('sign', [(0, .10), (.62, .10), (.62, .02), (0, .02)], P_(CANVAS3), O + y * (e + 1.0) + d * (rt(e) + 1.35) + V3((0, 0, .06)), (0, 0, 1), 8); wheel('sign2', [(0, .12), (.40, .12), (.40, .05), (0, .05)], P_(BRICK), O + y * (e + 1.0) + d * (rt(e) + 1.35) + V3((0, 0, .06)), (0, 0, 1), 8)
    # ---- the ring behind: nobody knows how it pushes. Its casing is off in one place
    Y = -12.9; R0 = 2.15; C = V3((0, Y, -.15))
    n = 12; gap = (2, 3, 8)
    tube('coil', [C + V3((R0 * math.sin(a), 0, R0 * math.cos(a))) for a in np.linspace(0, 2 * PI, 37)[:-1]], .30, G_(), 8, 0, True)
    for i in range(n):
        if i in gap: continue
        a0, a1 = 2 * PI * (i + .10) / n, 2 * PI * (i + .90) / n; V, Q = [], []; pr = [(-.42, .62), (.30, .72), (.46, .40), (.46, -.55), (.12, -.62), (.12, -.34), (-.24, -.34), (-.30, .10)]
        for j in range(5):
            a = a0 + (a1 - a0) * j / 4
            for u, v in pr: rr = R0 + u; V.append(tuple(C + V3((rr * math.sin(a), v, rr * math.cos(a)))))
        m = len(pr)
        for j in range(4): Q += [(j*m+k, j*m+(k+1) % m, (j+1)*m+(k+1) % m, (j+1)*m+k) for k in range(m)]
        Q += [tuple(range(m))[::-1], tuple(4*m + k for k in range(m))]; fix(make('case', V, Q, T_(OLD if i % 3 else OLDD)))
    for i in range(4):
        a = PI / 4 + i * PI / 2; d = V3((math.sin(a), 0, math.cos(a))); bar(b.p(.90, a, -.1), C + d * (R0 + .25) + V3((0, .55, 0)), .22, T_(IRON)); bar(b.p(.975, a, -.2), C + d * (R0 - .1) + V3((0, .5, 0)), .14, T_(RUST))
    wheel('tailcap', [(1.12, .12), (1.16, -.25), (.75, -.75), (.55, -1.35), (.20, -1.55), (0, -1.58)], T_(IRON), (0, -11.9, -.0), n=14)
    was = names(); H_ = (0, -13.15, -.15)
    wheel('hub', [(0, .35), (.30, .30), (.36, -.1), (.22, -.4), (0, -.46)], T_(OLD), H_, n=12)
    for k in range(5): blade(H_, k, 5, .28, 1.62, .62, T_(OLD if k != 2 else RUST), .6, .7)
    alone('spin_ring', H_, was)
    # old cells strapped to its sides, a window of light in each; they feed the ring
    for s in (1, -1):
        for t, on in ((.33, 1), (.50, s > 0)):
            c = b.p(t, s * 1.92, .62); d = V3((0, 1, 0)); L_ = 1.75
            wheel('cell', [(0, -L_), (.36, -L_), (.52, -L_ + .22), (.52, -.55), (.46, -.50), (.46, .50), (.52, .55), (.52, L_ - .22), (.36, L_), (0, L_)], T_(OLD if on else OLDD), c, d, 14)
            if on: wheel('cellglow', [(.475, -.48), (.50, -.44), (.50, .44), (.475, .48)], G_(), c, d, 14)
            for y in (-1.15, 1.15): wheel('hoop', [(.52, -.12), (.59, -.12), (.59, .12), (.52, .12)], T_(RUST), c + d * y, d, 14)
            for y in (-1.15, 1.15): rod(c + d * y, b.p(t - y / b.L, s * 1.74, -.1), .10, T_(IRON), 5); rod(c + d * y, b.p(t - y / b.L, s * 2.12, -.1), .10, T_(IRON), 5)
        q = [b.p(.50 + 1.7 / 24, s * 1.92, .62)] + [b.p(t, s * 1.92, .16) for t in (.62, .72, .84, .93)] + [C + V3((s * R0 * .75, .45, -R0 * .66))]; tube('feed', q, .13, P_(SOOT), 6, 2); tube('feed', [V3(p) + V3((s * .16, 0, .2 if i else 0)) for i, p in enumerate(q)], .07, G_('55c49c'), 6, 2)
    # ---- the cabin: half a tram
    zc = -7.55; L = 7.6; y = 1.3
    box('body', (0, y, zc), (2.5, L, 1.5), P_(TRAM), .22, None, 2); box('sill', (0, y, zc + .10), (2.58, L + .06, .16), P_(CANVAS2), .03); box('upper', (0, y, zc + 1.2), (2.34, L - .1, 1.2), P_(TRAM2), .16, None, 2); box('roof', (0, y, zc + 1.88), (2.7, L + .5, .26), P_(SOOT), .11, None, 2)
    for s in (1, -1):
        for i in range(5):
            yy = y - 2.9 + i * 1.45; lit = (i, s) in ((3, 1), (1, -1), (4, -1)); dead = (i, s) in ((1, 1), (3, -1))
            if dead: [box('board', (s * 1.21, yy + .02 * j, zc + .92 + .33 * j), (.08, 1.12, .27), P_(WOOD), .02, Matrix.Rotation(.06 * (j - 1), 3, 'X')) for j in range(3)]
            else: box('pane', (s * 1.165, yy, zc + 1.24), (.06, 1.0, .80), G_('8fd9bd') if lit else P_(SOOT), .02)
        box('door', (s * 1.26, y + 2.2 * s, zc - .1), (.05, .95, 1.1), P_(BRICK if s > 0 else CANVAS2), .02); box('plate', (s * 1.27, y - 1.6 * s, zc - .25), (.05, 1.7, .8), P_(RUST), .02)
        for i in range(4): sack((s * 1.52, y - 2.6 + i * 1.7 + .3 * s, zc - .62), .30 + .05 * (i % 2)); rod((s * 1.52, y - 2.6 + i * 1.7 + .3 * s, zc - .2), (s * 1.28, y - 2.6 + i * 1.7 + .3 * s, zc + .3), .04, P_(ROPE), 4)
    box('screen', (0, y + L/2 - .03, zc + 1.22), (1.8, .10, .82), G_('8fd9bd'), .03); box('mull', (0, y + L/2 + .02, zc + 1.22), (.12, .12, .9), P_(TRAM2), .02); wheel('eye', [(0, .16), (.24, .13), (.30, .02), (.30, -.05), (0, -.05)], G_('dffbee'), (0, y + L/2 + .02, zc - .02), n=12); wheel('eyering', [(.28, .16), (.40, .14), (.40, -.05), (.28, -.05)], T_(IRON), (0, y + L/2 + .02, zc - .02), n=12)
    box('bump', (0, y + L/2 + .06, zc - .52), (2.3, .3, .3), T_(IRON), .06)
    # the open deck behind it, with what they live off
    dy = y - L/2 - 1.35; box('deck', (0, dy, zc - .55), (2.3, 2.9, .2), P_(WOOD), .04); box('crate', (.55, dy + .5, zc + .02), (.95, 1.0, .95), P_('6d5540'), .05); wheel('drum', [(0, .9), (.42, .9), (.44, .45), (.42, 0), (0, 0)], P_(BRICK), (-.55, dy + .45, zc - .45), (0, 0, 1), 12); wheel('drum', [(0, .8), (.36, .8), (.36, 0), (0, 0)], P_(SAGE), (-.45, dy - .65, zc - .45), (0, 0, 1), 12)
    for a, c in (((-1.1, dy - 1.4), (1.1, dy - 1.4)), ((1.1, dy - 1.4), (1.1, dy + 1.3)), ((-1.1, dy - 1.4), (-1.1, dy + 1.3))):
        rod((*a, zc + .45), (*c, zc + .45), .05, T_(IRON)); rod((*a, zc - .5), (*a, zc + .45), .05, T_(IRON))
    rod((1.1, dy - 1.4, zc - .5), (1.1, dy - 1.4, zc + .45), .05, T_(IRON))
    # the old thing under the floor that keeps it up
    wheel('lift', [(0, .1), (.9, .1), (1.15, -.10), (1.15, -.34), (.95, -.44), (.95, -.30), (0, -.30)], T_(OLD), (0, y - .2, zc - .82), (0, 0, 1), 18); wheel('liftglow', [(.92, -.36), (.92, -.42), (.55, -.42), (.55, -.36)], G_(), (0, y - .2, zc - .82), (0, 0, 1), 18); wheel('liftcore', [(.5, -.28), (.42, -.5), (0, -.54)], T_(OLDD), (0, y - .2, zc - .82), (0, 0, 1), 12)
    # what it hangs on, crossed so it does not swing
    for t in S:
        for s in (1, -1): rod(b.p(t, s * 2.35), (s * 1.15, min(max(12 - 24 * t, y - 3.4), y + 3.4), zc + 1.98), .07, P_(ROPE), 5)
    for s in (1, -1): rod(b.p(.27, s * 2.35), (s * 1.15, y, zc + 1.98), .045, P_(ROPE), 4); rod(b.p(.66, s * 2.5), (s * 1.15, y - .6, zc + 1.98), .045, P_(ROPE), 4); rod(b.p(.66, s * 2.5), (s * 1.05, dy - 1.35, zc + .45), .05, P_(ROPE), 4)
    # thick cables from the ring to the cabin along the belly
    for s, c in ((.28, SOOT), (-.22, OLDD), (.02, BRICK2)):
        q = [C + V3((s * 2, .5, -R0 - .1))] + [b.p(t, PI + s * .5, .16 + .1 * abs(s)) for t in (.94, .86, .76, .66)] + [V3((s * 2, y - 3.0, zc + 2.5)), V3((s * 2, y - 2.8, zc + 1.95))]; tube('cable', q, .11, P_(c), 6, 2)
    # ---- the sign: hangs in two claws from winches on the belly
    was = names(); W, H = 18.4, 4.6; zs = -9.55; c = V3((0, .2, zs - H/2)); screens(c, W, H, 8, 2, 5)
    y0, y1 = c[1] - W/2, c[1] + W/2
    bar((0, y0 - .5, zs + .16), (0, y1 + .5, zs + .16), .42, T_(RUST)); bar((0, y0 - .3, zs - H - .14), (0, y1 + .3, zs - H - .14), .36, T_(IRON)); bar((0, y0 - .16, zs + .4), (0, y0 - .16, zs - H - .4), .36, T_(IRON)); bar((0, y1 + .16, zs + .3), (0, y1 + .16, zs - H - .6), .36, P_(TRAM2))
    for i in range(7): y = y0 + W * (i + 1) / 8; bar((0, y, zs), (0, y, zs - H), .16, T_(IRON2))
    for s in (1, -1):                                 # wires that hang out of it, and a lamp or two
        for a, b_, sag, col_ in ((-8.2, -5.1, .55, SOOT), (-4.6, .8, .8, BRICK2), (2.0, 4.1, .45, SOOT), (4.6, 8.6, .7, OLDD)): line((s * .30, c[1] + a, zs - H - .1), (s * .30, c[1] + b_, zs - H - .1), sag, .06, P_(col_))
        for y in (y0 + .5, y1 - .5): wheel('lamp', [(0, .16), (.15, .12), (.18, -.02), (0, -.06)], G_(), (s * .26, y, zs + .20), (s, 0, 0), 10)
    for yy, w_, col_ in ((y0 + 1.5, .8, CANVAS2), (y0 + 6.3, .6, BRICK), (y1 - 3.0, .7, SAGE)): plate('rag', (0, yy, zs - H - .3), (0, 1, 0), (0, 0, 1), [(-w_/2, 0), (w_/2, 0), (w_ * .4, -1.1), (.05, -.8), (-w_ * .35, -1.5)], .05, P_(col_))
    for y in (7.4, -7.4): claw_((0, y, -4.3), (0, y, zs + .78), 0)
    alone('sign', (0, 0, -4.0), was)
    for y in (7.4, -7.4):                             # the winches
        t = .5 - y / 24; z = b.p(t, PI)[2]; box('bed', (0, y, z - .12), (1.7, 1.5, .26), T_(IRON), .05); wheel('winch', [(0, -.62), (.52, -.62), (.52, -.52), (.30, -.48), (.30, .48), (.52, .52), (.52, .62), (0, .62)], T_(OLDD), (0, y, z - .52), (1, 0, 0), 14); b.strap(t, .30, P_('4a4238'), .10)
        for s in (1, -1): bar((s * .70, y, z - .1), (s * .66, y, z - .6), .16, T_(RUST)); rod(b.p(t, PI + s * .75), (s * .8, y, z - .15), .09, T_(IRON))
    wheel('light', [(0, .5), (.16, .48), (.26, .20), (.26, -.2), (0, -.24)], G_('55c49c'), (.95, -7.4, b.p(.5 + 7.4 / 24, PI)[2] - .5), (1, 0, 0), 8)
    # a chimney pipe and a pole with a rag on top
    tube('pipe', [(.7, y + 1.2, zc + 1.9), (.7, y + 1.2, zc + 2.35), (1.5, y + 1.0, zc + 2.45), (2.2, y + .7, zc + 2.9)], .13, T_(RUST), 8, 1)
    top = b.p(.30, 0); rod(top - V3((0, 0, .1)), top + V3((0, 0, 1.9)), .06, T_(IRON)); flag(top + V3((0, 0, 1.75)), 1.9, .8, BRICK)
    return b
def flag(at, L, h, c):
    n = 7; V, Q = [], []
    for i in range(n + 1):
        t = i / n; e = h * (1 - .35 * t) * (.8 if i == n else 1); yy = -L * t * (1 if i % 2 == 0 else .97)
        for z in (0, -e): V.append((at[0] + .16 * math.sin(t * 6) * t, at[1] + yy, at[2] + z - .25 * t * t))
    for i in range(n): Q.append((2*i, 2*i+1, 2*i+3, 2*i+2))
    make('flag', V, Q, P_(c)); make('flag', V, [q[::-1] for q in Q], P_(c))

# ---- the two thin ones
def two():
    rnd = random.Random(9)
    cig = [(0, 0), (.012, .24), (.045, .52), (.11, .80), (.22, .97), (.40, 1), (.62, .98), (.78, .84), (.90, .56), (.97, .30), (1, .12)]
    A = Bag((3.0, .8, 0), 27, 2.5, cig, 10, .05, .97, .2); B = Bag((-3.0, -.6, .12), 25, 2.65, cig, 10, .05, .97, .2)
    tone = {}
    def col(i, base):
        def f(g, t):
            if i == 0 and t < .185 and g in (0, 1, 2, 3, 9) and t > .02: return None        # torn open: the ribs show, and what is in it
            return tone.setdefault((i, g, int(t * 6)), rnd.choice(base))
        return f
    ts = [0, .005, .012, .02, .045, .075, .11, .15, .185] + list(np.linspace(.22, 1, 26))
    A.skin(col(0, [BRICK] * 4 + [BRICK2] * 3 + [BRICK3] * 2), ts); B.skin(col(1, [SAGE] * 4 + [SAGE2] * 3 + ['889a85']), ts)
    for g in range(10): A.seam(2*PI*g/10, .02 if g not in () else .2, .97, .05, P_('4a2a25'), 24, .02); B.seam(2*PI*g/10, .03, .97, .05, P_('404d3e'), 24, .02)
    for t in (.045, .10, .15): tube('rib', [A.p(t, a, -.05) for a in np.linspace(0, 2*PI, 25)[:-1]], .075, T_(IRON), 6, 0, True)
    A.strap(.187, .24, P_(ROPE), .07)
    lathe('cell', [(0, 1.5), (.55, 1.25), (.95, .5), (1.0, -.4), (.8, -1.15), (0, -1.4)], G_('55c49c'), Matrix.Translation(Vector(A.p(.105, 0)) - Vector((0, 0, A.r(.105) + .02))) @ Matrix.Rotation(-PI/2, 4, 'X'), 14)
    for a in range(6): tube('cage', [V3((3.0, .8 + 27 * (.5 - t), -.05)) + V3((math.sin(a*PI/3), 0, math.cos(a*PI/3))) * r for t, r in ((.045, .5), (.075, .98), (.105, 1.10), (.14, .98), (.165, .4))], .06, T_(OLD), 5, 1)
    for i, (bag, t, th, w, h, c, a) in enumerate([(A, .34, .55, 3.0, 1.9, CANVAS, .1), (A, .58, 1.2, 2.4, 1.8, '8c7f66', -.15), (A, .72, .2, 2.6, 1.7, SAGE, .12), (A, .45, 2.1, 2.2, 1.7, CANVAS2, .1), (B, .20, -.7, 2.6, 1.9, CANVAS2, .12), (B, .44, -.35, 2.4, 2.0, BRICK, -.1), (B, .63, -1.15, 3.0, 1.9, CANVAS, .08), (B, .80, -.5, 2.0, 1.5, BRICK2, .2), (B, .38, -1.9, 2.2, 1.6, '8c7f66', -.1), (B, .52, .3, 2.0, 1.7, CANVAS2, .2)]): bag.patch(t, th, w, h, c, a, 40 + i)
    for bag, x in ((A, 3.0), (B, -3.0)):
        y0 = bag.c[1] + bag.L / 2; lathe('cap', [(0, .22), (.22, .16), (.45, -.05), (.72, -.42), (.60, -.44)], T_(IRON if x < 0 else OLDD), Matrix.Translation(Vector((x, y0, bag.c[2]))) @ Matrix.Rotation(-PI/2, 4, 'X'), 12)
    # ---- the keel: a crane's arm, hoops round both bags
    K = -1.35; ya, yb = 10.2, -11.6; w_ = .55
    for x in (w_, -w_): bar((x, yb, K), (x, ya, K), .20, T_(IRON))
    bar((0, yb, K - .95), (0, ya - .6, K - .95), .22, T_(IRON)); m = 12
    for i in range(m):
        a, c = yb + (ya - yb) * i / m, yb + (ya - yb) * (i + 1) / m; col_ = T_(RUST if i % 3 else OLDD)
        for x in (w_, -w_): rod((x, a, K), (0, (a + c) / 2, K - .95), .06, col_, 5); rod((0, (a + c) / 2, K - .95), (x, c, K), .06, col_, 5)
        rod((w_ if i % 2 else -w_, a, K), (-w_ if i % 2 else w_, c, K), .055, col_, 5)
    for y in (7.0, 2.6, -2.2, -7.0):
        for bag in (A, B):
            t = .5 - (y - bag.c[1]) / bag.L; bag.strap(t, .26, T_(IRON), .11); s = 1 if bag is A else -1
            bar(bag.p(t, -s * 1.75, .0), (s * w_, y, K), .17, T_(RUST)); rod(bag.p(t, PI, .02), (s * .1, y, K - .95), .07, T_(IRON), 6)
        bar(A.p(.5 - (y - .8) / 27, -1.35, .05), B.p(.5 - (y + .6) / 25, 1.35, .05), .18, T_(IRON))
    # ---- slung under the keel: what they found on the way, in a net, and the drum the tow rope runs off
    for i, (y, c, w) in enumerate(((2.9, WOOD, 1.5), (1.2, TRAM2, 1.3), (-.6, '6d5540', 1.7))): box('crate', (0, y, K - 2.0 - .1 * (i % 2)), (1.25, w, 1.15 + .2 * (i % 2)), P_(c), .06)
    for y in (3.5, 2.05, .4, -1.3): tube('net', [(.5, y, K - .9), (.74, y, K - 1.5), (.74, y, K - 2.6), (0, y, K - 2.85), (-.74, y, K - 2.6), (-.74, y, K - 1.5), (-.5, y, K - .9)], .055, P_(ROPE), 5)
    for x, z in ((.76, -1.6), (.76, -2.3), (-.76, -1.6), (-.76, -2.3)): rod((x, 3.6, K + z), (x, -1.4, K + z), .05, P_(ROPE), 5)
    wheel('drum', [(0, -.7), (.72, -.7), (.72, -.6), (.46, -.55), (.46, .55), (.72, .6), (.72, .7), (0, .7)], T_(RUST), (0, -8.6, K - 1.5), (1, 0, 0), 16); wheel('drumrope', [(.46, -.5), (.60, -.46), (.60, .46), (.46, .5)], P_(ROPE), (0, -8.6, K - 1.5), (1, 0, 0), 14)
    for x in (.78, -.78): bar((x, -8.6, K - 1.5), (x * .7, -7.9, K), .14, T_(IRON)); bar((x, -8.6, K - 1.5), (x * .7, -9.4, K), .14, T_(IRON))
    banner((0, -11.5, 0), -19.0, -3.6, [(0, -8.8, K - 2.05), (.5, -11.5, K - .1), (-.5, -11.5, K - .1)], CANVAS, BRICK2, T_(OLDD), [BRICK, SAGE, CANVAS2], 8)
    # ---- the cockpit: the nose of some old flying machine, wired on under the front
    cy, cz = 8.5, K - 2.0; Mx = Matrix.Translation(Vector((0, cy, cz))) @ Matrix.Rotation(-PI/2, 4, 'X') @ Matrix.Scale(.86, 4, Vector((1, 0, 0)))
    lathe('nose', [(0, 2.6), (.42, 2.42), (.85, 1.85), (1.15, .95), (1.25, 0), (1.18, -1.1), (1.0, -1.9), (0, -1.95)], P_(CANVAS2), Mx, 16); lathe('stripe', [(1.24, .30), (1.285, .30), (1.29, -.25), (1.25, -.25)], P_(BRICK), Mx, 16)
    lathe('glass', [(0, 1.05), (.45, .92), (.80, .5), (.90, -.05), (.72, -.75), (0, -1.0)], P_(SOOT), Matrix.Translation(Vector((0, cy + .55, cz + .62))) @ Matrix.Rotation(-PI/2, 4, 'X') @ Matrix.Scale(.72, 4, Vector((1, 0, 0))), 12)
    for yy in (cy + 1.1, cy + .55, cy + .0): rr = .90 * math.cos((yy - cy - .5) * .75) + .03; tube('hoop', [(rr * .72 * math.cos(a), yy, cz + .62 + rr * math.sin(a)) for a in np.linspace(.35, PI - .35, 9)], .05, T_(OLD), 5)
    wheel('eye', [(0, .12), (.20, .10), (.26, 0), (0, 0)], G_('dffbee'), (.45, cy + 2.15, cz - .25), (.15, 1, -.1), 10); wheel('eye', [(0, .12), (.20, .10), (.26, 0), (0, 0)], T_(SOOT), (-.45, cy + 2.15, cz - .25), (-.15, 1, -.1), 10)
    for s in (1, -1):
        rod((s * .9, cy + .9, cz + .5), (s * w_, cy + 1.2, K), .08, T_(IRON)); rod((s * .95, cy - 1.0, cz + .5), (s * w_, cy - 1.2, K), .08, T_(IRON)); box('patch', (s * 1.02, cy - .6, cz - .1), (.10, .9, .8), T_(RUST), .03, Matrix.Rotation(.1, 3, 'X')); sack((s * 1.25, cy - .9, cz - .8), .33)
    # ---- in front two old floaters, the only thing on it that was made to fly
    for s in (1, -1):
        y = 5.2; bag = A if s > 0 else B; p = V3((s * 7.6, y, -1.5)); bar(bag.p(.5 - (y - bag.c[1]) / bag.L, s * 1.75, -.05), p + V3((-s * .9, 0, .15)), .24, T_(IRON)); rod(bag.p(.5 - (y - bag.c[1]) / bag.L, s * 1.1, -.05), p + V3((-s * .3, 0, .35)), .07, T_(RUST)); rod(bag.p(.5 - (y + 2.4 - bag.c[1]) / bag.L, s * 1.7, -.05), p + V3((-s * .7, .3, .2)), .07, T_(RUST))
        tilt = Matrix.Translation(Vector(p)) @ Matrix.Rotation(s * .10, 4, 'Y') @ Matrix.Rotation(-.12, 4, 'X')
        lathe('float', [(0, .46), (.38, .44), (.55, .26), (1.15, .20), (1.42, .02), (1.42, -.20), (1.20, -.30), (1.18, -.16), (0, -.16)], T_(OLD), tilt, 20); lathe('floatglow', [(1.16, -.20), (1.12, -.27), (.70, -.27), (.70, -.20)], G_(), tilt, 20); lathe('floatcore', [(.66, -.14), (.5, -.42), (0, -.48)], T_(OLDD), tilt, 12)
        for k in range(3): a = k * 2.1 + .5; box('clamp', tuple(tilt @ Vector((1.33 * math.cos(a), 1.33 * math.sin(a), -.06))), (.26, .26, .42), T_(RUST), .04, tilt.to_3x3() @ Matrix.Rotation(a, 3, 'Z'))
        tube('cable', [p + V3((-s * .3, 0, .42)), p + V3((-s * 1.2, -.2, .75)), V3(bag.p(.5 - (y - bag.c[1]) / bag.L, s * 1.35, .1))], .085, G_('55c49c') if s > 0 else P_(SOOT), 6, 2)
    # ---- behind two fans that do not match
    for s in (1, -1):
        y = -7.6; bag = A if s > 0 else B; R0 = 1.75 if s > 0 else 1.45; p = V3((s * (6.9 if s > 0 else 6.6), y, -.9)); t = .5 - (y - bag.c[1]) / bag.L
        bar(bag.p(t, s * 1.5, -.05), p + V3((-s * R0, 0, 0)), .24, T_(IRON)); rod(bag.p(t, s * 2.3, -.05), p + V3((-s * R0 * .8, 0, -R0 * .6)), .08, T_(RUST)); rod(bag.p(t, s * .9, -.05), p + V3((-s * R0 * .7, 0, R0 * .7)), .08, T_(RUST))
        wheel('duct', [(R0 + .02, .42), (R0 + .16, .36), (R0 + .16, -.36), (R0 + .02, -.42), (R0 - .04, -.36), (R0 - .04, .36)] + [(R0 + .02, .42)], P_(BRICK2 if s > 0 else CANVAS2), p, n=22)
        for a in (.3, .3 + PI / 2): d = V3((math.cos(a), 0, math.sin(a))); bar(p - d * R0 - V3((0, .28, 0)), p + d * R0 - V3((0, .28, 0)), .10, T_(IRON))
        wheel('motor', [(0, .1), (.30, .1), (.34, -.2), (.30, -.75), (.16, -.9), (0, -.9)], T_(IRON), p - V3((0, .2, 0)), n=12)
        was = names(); q = p + V3((0, .12, 0)); n = 4 if s > 0 else 3
        wheel('hub', [(0, .36), (.16, .28), (.24, 0), (.24, -.14), (0, -.14)], T_(STEEL), q, n=10)
        for k in range(n): blade(q, k, n, .18, R0 - .10, .52 if s > 0 else .42, (P_(WOOD) if s < 0 and k == 1 else T_(STEEL if k else OLDD)), .55, .75)
        alone('spin_right' if s > 0 else 'spin_left', q, was)
    # ---- tail: two tall sheets on the bags' ends and one across
    for bag, c1, c2, lean in ((A, SAGE, CANVAS2, .16), (B, BRICK, TRAM, -.16)):
        d = unit(V3((lean, 0, 1))); O = bag.c + V3((0, 0, 0)); y = V3((0, 1, 0)); r = lambda t: bag.r(t) * .85; Y_ = lambda t: bag.L * (.5 - t)
        a, m_, e = .74, .86, .955
        plate('fin', O, y, d, [(Y_(a), r(a)), (Y_(m_), r(m_)), (Y_(m_) - .5, 4.6), (Y_(m_) + .5, 4.5)], .11, P_(c1)); plate('fin', O, y, d, [(Y_(m_), r(m_)), (Y_(e), r(e)), (Y_(e) - 1.1, 4.0), (Y_(m_) - .5, 4.6)], .11, P_(c2))
        for q0, q1 in (((Y_(a) + .1, r(a) - .2), (Y_(m_) + .5, 4.55)), ((Y_(m_), r(m_) - .2), (Y_(m_) - .5, 4.7)), ((Y_(m_) + .5, 4.52), (Y_(m_) - .5, 4.62)), ((Y_(m_) - .5, 4.62), (Y_(e) - 1.1, 4.0)), ((Y_(e), r(e) - .2), (Y_(e) - 1.1, 4.08))): bar(O + y*q0[0] + d*q0[1], O + y*q1[0] + d*q1[1], .17, T_(IRON))
        for g in (1, -1): rod(O + y * (Y_(m_) - .3) + d * 3.4, bag.p(m_ - .02, g * 1.0), .05, T_(IRON), 5)
    plate('across', (0, -11.4, .35), (1, 0, 0), (0, 1, 0), [(-2.2, .9), (2.2, .9), (2.6, -1.3), (.4, -1.0), (-2.6, -1.5)], .11, P_(CANVAS)); plate('across2', (.9, -11.5, .43), (1, 0, 0), (0, 1, 0), [(-.7, .7), (.8, .6), (.7, -.7), (-.8, -.6)], .08, P_(BRICK))
    bar((-2.4, -10.5, .35), (2.4, -10.5, .35), .18, T_(IRON)); bar((0, -10.6, .3), (0, -11.4, K), .16, T_(IRON))
    top = B.p(.24, 0); rod(top - V3((0, 0, .1)), top + V3((0, 0, 2.3)), .055, T_(IRON)); flag(top + V3((0, 0, 1.3)), 1.6, .6, CANVAS); wheel('dish', [(0, .0), (.35, .08), (.62, .28), (.58, .30), (0, .06)], T_(OLD), top + V3((0, 0, 2.2)), (.5, .7, .5), 12); wheel('dishtip', [(0, .34), (.07, .30), (0, .26)], G_(), top + V3((0, 0, 2.2)), (.5, .7, .5), 6)

# ---- all of a kind in one
def pack(key):
    kinds = {}; turning = {o.name: k for k, (obs, _) in ALONE.items() for o in obs}
    for o in list(bpy.data.objects):
        me = o.data
        if o.name.startswith('ad_'): o.name = o.name; continue
        me.transform(o.matrix_world); o.matrix_world = Matrix(); ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER'); col = np.ones((len(me.loops), 4)); kind = {p.material_index: me.materials[p.material_index].name.split('_') for p in me.polygons}
        for p in me.polygons:
            h = kind[p.material_index][1].split('.')[0]; v = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]; col[p.loop_start:p.loop_start + p.loop_total, :3] = [c / 12.92 if c <= .04045 else ((c + .055) / 1.055)**2.4 for c in v]
        ca.data.foreach_set('color', col.ravel()); me.color_attributes.active_color = ca; k = next(iter(kind.values()))[0]; me.set_sharp_from_angle(angle=math.radians(38))
        for p in me.polygons: p.material_index = 0
        me.materials.clear(); me.materials.append(mat(k, 'ffffff', k == 'glow')); kinds.setdefault((turning.get(o.name, 'body'), k), []).append(o)
    empties = {}
    for n, (_, at) in ALONE.items(): e = bpy.data.objects.new(n, None); bpy.context.collection.objects.link(e); e.location = at; empties[n] = (e, at)
    for o in bpy.data.objects:
        if o.name.startswith('ad_'): e, at = empties['tow' if 'tow' in empties else 'sign']; o.data.transform(Matrix.Translation(-at)); o.parent = e
    total = 0
    for (n, k), obs in kinds.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in obs: o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = f'{n}_{k}'; o.data.name = o.name; total += sum(len(p.vertices) - 2 for p in o.data.polygons)
        if n in empties: e, at = empties[n]; o.data.transform(Matrix.Translation(-at)); o.parent = e
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'out', 'blimps'); os.makedirs(out, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, key + '.glb'), export_format='GLB', export_yup=True, export_animations=False, export_vertex_color='ACTIVE'); print('PART', key, total, 'triangles')
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
key = sys.argv[sys.argv.index('--') + 1]; dict(one=one, two=two)[key](); pack(key)
