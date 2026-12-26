"""Reva's boomerang, 1 m from tip to tip, two equal arms and one bend. Lies flat (x across, y towards the bend), turns round its own middle; the bound grip is the arm at -x."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
STEEL = mat('steel', '8492a2'); LIGHT = mat('steel_light', 'b4c2cd'); EDGE = mat('glow_pane', 'e6eef5', True); GRIP = mat('grip', '4e3d33'); WRAP = mat('wrap', 'c9b28a'); WRAPL = mat('wrap_light', 'dcc8a2'); WRAPD = mat('wrap_dark', '8f7a5a')
A, C, B = V3((-.47, -.235, 0)), V3((0, .19, 0)), V3((.47, -.235, 0)); MID = .055
def curve(t):                                          # two straight arms, a tight round bend between them
    r = .17; La = np.linalg.norm(C - A)
    if t < .5 - r / 2: q = A + (C - A) * (t / .5)
    elif t > .5 + r / 2: q = C + (B - C) * ((t - .5) / .5)
    else: u = (t - .5 + r / 2) / r; p0, p2 = A + (C - A) * (1 - r), C + (B - C) * r; q = p0 * (1-u)**2 + C * 2*u*(1-u) + p2 * u*u
    return q
def W(t):                                             # half the width: narrower where the hand goes round it
    w = .062 + .036 * math.exp(-((t - .5) / .20)**2); g_ = np.clip((t - .035) / .045, 0, 1) * np.clip((.285 - t) / .075, 0, 1); g_ = g_ * g_ * (3 - 2 * g_); w = w * (1 - g_) + .037 * g_; e = min(t, 1 - t); return w * min(1, (1 - (1 - e / .045)**2)**.5 if e < .045 else 1) + .002
def blade():
    n = 40; T = [0, .008, .02] + list(np.linspace(.04, .96, n)) + [.98, .992, 1]; V = [];
    for t in T:
        c = curve(t); d = unit(curve(min(t + .004, 1)) - curve(max(t - .004, 0))); s = V3((-d[1], d[0], 0)); w = W(t); h = .017 * min(1, w / .037)
        for u, z in ((1, 0), (.74, .62), (.10, 1), (-.62, .8), (-1, .22), (-1, -.22), (-.62, -.8), (.10, -1), (.74, -.62)): V.append(tuple(c + s * u * w + V3((0, -MID, z * h))))
    m = 9; Q = {0: [], 1: [], 2: []}
    for i in range(len(T) - 1):
        for j in range(m): k = 0 if j in (0, 8) else 1 if j in (1, 7) else 2; Q[k].append((i*m+j, i*m+(j+1) % m, (i+1)*m+(j+1) % m, (i+1)*m+j))
    for k, (nm, mt) in enumerate((('Edge', EDGE), ('Bevel', LIGHT), ('Flat', STEEL))):
        me = bpy.data.meshes.new(nm); me.from_pydata(V, [], Q[k]); me.materials.append(mt); o = bpy.data.objects.new(nm, me); bpy.context.collection.objects.link(o); mid = V3((0, 0, 0))
        for p in me.polygons: p.use_smooth = False
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.to_mesh(me); bm.free()
    # outward: a face on the upper side looks up, one below looks down
    for o in bpy.data.objects:
        for p in o.data.polygons:
            if (p.center.z > .0005 and p.normal.z < 0) or (p.center.z < -.0005 and p.normal.z > 0): p.flip()
def grip():
    """linen wound round the handle: broad strips crossing each other, drawn tight, two loose ends"""
    g = Grid((-.56, -.38, -.06), (-.05, .12, .06), .0040); d = unit(C - A); L = np.linalg.norm(C - A) / .5; o = A + V3((0, -MID, 0)); s = V3((-d[1], d[0], 0)); a = (g.x - o[0]) * d[0] + (g.y - o[1]) * d[1]; b = (g.x - o[0]) * s[0] + (g.y - o[1]) * s[1]
    ts = np.linspace(0, .40, 60); hw = np.interp(a / L, ts, [W(t) for t in ts]) + .003; core = g.dist((np.sqrt((b / hw)**2 + (g.z / .0205)**2) - 1) * .0205); core = blur(core, 1)
    lo, hi = .052 * L, .272 * L; shape('Under', g, I(.006, core - .001, lo + .012 - a, a - hi + .012), WRAPD, 1500)
    n = 9; at = np.linspace(lo + .022, hi - .022, n)
    for i, t in enumerate(at):
        k = (.034 if i % 2 else -.034) * (.25 if i in (0, n - 1) else 1); c = o + d * t
        band(f'Strip{i}', g, core, [c + s * math.cos(q) * .060 + V3((0, 0, .034 * math.sin(q))) + d * k * math.cos(q) for q in np.linspace(0, 2 * math.pi, 15)[:-1]], .036, .0042, WRAP if i % 3 != 1 else WRAPL, True, 1, .0030 * (i % 2) + (.003 if i in (0, n - 1) else 0))
    c = o + d * (hi - .020); n_ = [1, .96, .99, .90, .97, .88, .95, .92, 1, .94, .98, .90, .96]                                  # the ends hang off the inner side, by the last turn
    sheetcloth('End1', [(c - s * .036 + V3((0, 0, .010)), d * .015), (c - s * .075 - d * .006 + V3((0, 0, .016)), d * .016), (c - s * .125 - d * .028 + V3((0, 0, .010)), d * .017 + s * .004), (c - s * .170 - d * .062 + V3((0, 0, -.004)), d * .017 + s * .008)], WRAP, n_, .004)
    sheetcloth('End2', [(c - s * .034 - V3((0, 0, .008)), d * .012), (c - s * .066 + d * .012 - V3((0, 0, .014)), d * .013), (c - s * .108 + d * .018 - V3((0, 0, .012)), d * .013)], WRAPL, n_[::-1], .004)
    print('GRIP at', (o + d * .158).round(4), 'along', d.round(4))
finish('reva_blade', dict(blade=blade, grip=grip))
