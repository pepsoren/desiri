"""Stone on every wall and floor of the plan."""
from layout import *
import shapely, shapely.ops
C_ = {k: lin(v) for k, v in dict(stone='747772', stone2='646c6e', warm='837b6c', dark='434a4c', seam='2a3032', rock='4e565c', rock2='5d6468', pale='b3a890', pale2='978d79', moss='465a34', moss2='5c7338', earth='625747', earth2='4e463b', quarry='9a8d78', timber='5d4431', timber2='7a5a3e', timber3='402f25', plaster='b0836a', plaster2='9c6450', plaster3='a08b78', roof='85503a', roof2='72442f', roof3='5f544c', slate='4a5960', iron='454b4c', rust='5c3d33', bronze='46513f', bronze2='586248', canvas='8f8468', canvas2='6f5a58', leaf='2b4436', leaf2='3f5a38', red='74252e', glass='7fb09c', chain='3a3f42', rope='7d6a4c', bone='a9a493', flag='857f72', flag2='78766d', flag3='8f8370', black='14191c', brass='6c6a48', mud='4b4136', water='1d4a4c', blue='2c5a86').items()}
W3 = lambda xy, h: np.array([xy[0], h - OFF, xy[1]])
def shade(c, r, v=.12, warm=.05): return np.clip(c * (1 + r.normal() * v) * (1 + np.array([1, 0, -1]) * r.normal() * warm), 0, 1.5)
def noise(x, y, seed, oct=4):
    q = np.random.default_rng(seed); o = 0; a = 1.
    for k in range(oct): d = q.uniform(0, 6.28, 6); f = 2. ** k; o = o + a * (np.sin(x * f + d[0] + 1.3 * np.sin(y * f * .7 + d[1])) + np.sin(y * f * 1.1 + d[2] + 1.1 * np.sin(x * f * .8 + d[3]))) * .5; a *= .5
    return o
def crag(c, rx, rz, h, r, steps=3, taper=.5, green=.9, foot=2., n=40, m=30, rough=1., mat='rock', col=None, solid=False):
    """a rock standing by itself, in steps, split by deep upright cracks, green where it is flat. c: middle of its foot"""
    sd = int(r.integers(1e6)); a = np.linspace(0, 2 * np.pi, n + 1); a[-1] = 0; v = np.linspace(0, 1, m); s = v * steps; k = np.minimum(np.floor(s), steps - 1); f = s - k; up = (k + np.clip(f / .72, 0, 1)) / steps; go = (k + np.clip((f - .72) / .28, 0, 1)) / steps; ux, uz = np.cos(a)[:, None], np.sin(a)[:, None]
    wob = .16 * noise(ux * 1.5, uz * 1.5, sd, 3); lev = 1 + .22 * noise(ux * 1.3 + 5, uz * 1.3, sd + 1, 2) * (go < .999); crack = np.abs(noise(ux * 4.2, uz * 4.2 + k[None] * .7, sd + 2, 2)); R_ = (1 - taper * go[None] ** 1.2 - .05 * (f / .72).clip(0, 1)[None]) * (1 + wob) * (1 - rough * .13 * (1 - np.clip(crack * 2.4, 0, 1))) * (1 + rough * .035 * noise(ux * 7, uz * 7 + up[None] * 6, sd + 3, 2)); R_[:, -1] = 0; R_[:, -2] *= .55
    y = -foot + (h + foot) * up[None] * np.where(up[None] > 0, lev, 1) + .04 * h * noise(ux * 3, uz * 3 + go[None] * 4, sd + 4, 2) * go[None]; y[:, -1] = y[:, -2].mean() + .02 * h; V = np.stack([c[0] + ux * R_ * rx, c[1] + y, c[2] + uz * R_ * rz], 2)
    du = np.roll(V[:-1], -1, 0) - np.roll(V[:-1], 1, 0); du = np.r_[du, du[:1]]; dv = np.gradient(V, axis=1); N = np.cross(dv, du); N /= np.linalg.norm(N, axis=2, keepdims=True).clip(1e-9); N[:, -1] = [0, 1, 0]; k_ = (C_['rock'] if col is None else col) * (1 + .12 * noise(V[:, :, 1:2] / h * 5, ux[:, :, None] * 2, sd + 5, 2)); flat = np.clip((N[:, :, 1:2] - .62) / .12, 0, 1) * green; K = k_ * (1 - flat) + C_['moss'] * .85 * flat; I, J = np.mgrid[:n, :m - 1]; q = (I * m + J).ravel(); F = np.r_[np.c_[q, q + 1, q + m + 1], np.c_[q, q + m + 1, q + m]]; V, N = V.reshape(-1, 3), N.reshape(-1, 3); w = np.einsum('ij,ij->', np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), N[F[:, 0]]); out = np.einsum('ij,ij->', N * [1, 0, 1], V - c); N = N if out > 0 else -N; w = w if out > 0 else -w; N[m - 1::m] = [0, 1, 0]; bag.add(mat, V, N, K.reshape(-1, 3), F if w > 0 else F[:, ::-1], False)
    if solid:
        V = V.reshape(n + 1, m, 3)
        for j in range(steps): bag.hull(np.concatenate([V[::3, max(0, int(m * j / steps))], V[::3, min(m - 2, int(m * (j + .7) / steps))]]))
def chains(ws):
    key = lambda q: (round(q[0], 2), round(q[1], 2)); st = {}; used = set(); out = []
    for i, w in enumerate(ws): st.setdefault(key(w['p'][0]), []).append(i)
    en = {key(w['p'][1]) for w in ws}
    def nxt(i):
        w = ws[i]
        for j in st.get(key(w['p'][1]), []):
            v = ws[j]
            if j not in used and v['n'] @ w['n'] > .75 and abs(v['hi'][0] - w['hi'][1]) < .5 and v['lo'][0] < w['hi'][1] and v['hi'][0] > w['lo'][1]: return j
    order = sorted(range(len(ws)), key=lambda i: key(ws[i]['p'][0]) in en)
    for i in order:
        if i in used: continue
        used.add(i); c = [i]; back = [i]
        while (j := nxt(c[-1])) is not None: used.add(j); c.append(j)
        out.append([ws[k] for k in c])
    return out
class Run:
    def __init__(s, c):
        s.l = np.array([np.hypot(*(w['p'][1] - w['p'][0])) for w in c]); s.cum = np.r_[0, np.cumsum(s.l)]; s.c = c; s.L = s.cum[-1]
    def at(s, d):
        i = min(max(np.searchsorted(s.cum, d) - 1, 0), len(s.c) - 1); w = s.c[i]; t = np.clip((d - s.cum[i]) / max(s.l[i], 1e-6), 0, 1); return w['p'][0] + (w['p'][1] - w['p'][0]) * t, w['n'], w['lo'][0] + (w['lo'][1] - w['lo'][0]) * t, w['hi'][0] + (w['hi'][1] - w['hi'][0]) * t
def back(w, mat, col, sink=.0):
    a, b = w['p'] - w['n'] * sink; V = np.array([W3(a, max(w['lo'][0], -13)), W3(b, max(w['lo'][1], -13)), W3(b, w['hi'][1]), W3(a, w['hi'][0])]); n = np.array([w['n'][0], 0, w['n'][1]]); F = np.array([[0, 1, 2], [0, 2, 3]]); F = F if np.cross(V[1] - V[0], V[2] - V[0]) @ n > 0 or np.cross(V[2] - V[0], V[3] - V[0]) @ n > 0 else F[:, ::-1]; bag.add(mat, V, np.tile(n, (4, 1)), col, F)
def blocks(run, col, course=.62, long=(.8, 1.7), proud=(.02, .10), rough=.02, r=None, bevel=.055, gap=0., skip=0., mat='stone', lowest=-13.5):
    lo = min(w['lo'].min() for w in run.c); hi = max(w['hi'].max() for w in run.c); lo = max(lo, lowest); y = lo // course * course
    while y < hi:
        ch = course; d = -r.uniform(0, long[0])
        while d < run.L:
            w = r.uniform(*long); a, b = max(d, 0), min(d + w, run.L); d += w
            if b - a < .16: continue
            p, n, l, h = run.at((a + b) / 2); l = max(l, lowest); y0, y1 = max(y, l - .05), min(y + ch, h)
            if y1 - y0 < .14 or r.random() < skip: continue
            q0, _, l0, h0 = run.at(a + .02); q1, _, l1, h1 = run.at(b - .02); t = q1 - q0; e = r.uniform(*proud); y1 = min(y1, max(min(h0, h1) + .06, y0 + .1)); k = shade(col[0] if r.random() < .8 else col[1 + r.integers(len(col) - 1)], r)
            m = (q0 + q1) / 2; cbox(mat, W3(m + n * (e - .14), (y0 + y1) / 2), (np.hypot(*t) / 2 - gap - .008, (y1 - y0) / 2 - .008, .14), frame((t[0], 0, t[1])), k, bevel, rough, 0, r)
        y += ch
def coping(run, col, r, wide=.5, high=.2, over=.09, skip=.1):
    d = 0
    while d < run.L - .3:
        w = min(r.uniform(.8, 1.6), run.L - d); (p, n, l0, h0), (q, _, l1, h1) = run.at(d), run.at(d + w); d += w
        if min(h0 - l0, h1 - l1) < .6 or abs(h0 - h1) > .6 or r.random() < skip: continue
        t = W3(q, h1) - W3(p, h0); m = (W3(p, h0) + W3(q, h1)) / 2 + np.array([n[0], 0, n[1]]) * (over - wide / 2); m[1] += .0; cbox('stone', m, (np.linalg.norm(t) / 2 - .015, high / 2, wide / 2), frame(t), shade(col, r), .06, .02, 0, r)
def columns(run, col, r, wide=(.7, 1.5), deep=.35, over=(-.1, .25), low=-1., mat='rock', lean=1.5):
    """upright slabs of rock, shoulder to shoulder"""
    d = -r.uniform(0, .5)
    while d < run.L:
        w = r.uniform(*wide); a, b = max(d, -.1), min(d + w, run.L + .1); d += w * .96
        if b - a < .25: continue
        p, n, l, h = run.at((a + b) / 2); 
        if h - l < .5: continue
        q0, q1 = run.at(a)[0], run.at(b)[0]; t = q1 - q0; t = t if np.hypot(*t) > .1 else np.array([-n[1], n[0]]); cut = 1 if h - l < 3.2 or r.random() < .35 else 2; y0 = max(l, low) - .3; y1 = h + r.uniform(*over); ys = [y0, y1] if cut == 1 else [y0, y0 + (y1 - y0) * r.uniform(.3, .7), y1]; e = r.uniform(.05, deep)
        for i, (u, v) in enumerate(zip(ys, ys[1:])):
            z = .55; cbox(mat, W3(p + n * (e - z), (u + v) / 2), ((b - a) / 2, (v - u) / 2 - .02, z), frame((t[0], 0, t[1])) @ axes(0, r.normal() * lean, r.normal() * lean), shade(col[r.integers(len(col))], r, .1), min(.2, (b - a) * .2), .06, .06, r); e = np.clip(e + r.normal() * .07, .02, deep)
def flags(poly, f, r, cells, col, lift=(0, .035), gap=.03, mat='stone', bev=.05):
    """flat stones on a floor: cells are polygons, cut to `poly`, laid at height f"""
    tree = shapely.STRtree(cells); poly = poly.buffer(-.01)
    for i in tree.query(poly, predicate='intersects'):
        c = cells[i].intersection(poly).buffer(-gap - .03, join_style='mitre').buffer(.03, quad_segs=1)
        for g in getattr(c, 'geoms', [c]):
            if g.geom_type != 'Polygon' or g.area < .06: continue
            g = G.polygon.orient(g.simplify(.02)); ii = g.buffer(-bev, join_style='mitre', mitre_limit=2); z = r.uniform(*lift); tl = r.normal(0, .006, 2); k = shade(col[0] if r.random() < .75 else col[r.integers(len(col))], r, .10)
            if ii.geom_type != 'Polygon' or ii.is_empty or g.interiors: continue
            T = tri2(ii); q = T.reshape(-1, 2); m = q.mean(0); V = np.c_[q[:, 0], f(q) - OFF + z + .02 + (q - m) @ tl, q[:, 1]]; F = np.arange(len(V)).reshape(-1, 3); c_ = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, 1] < 0; F[c_] = F[c_][:, ::-1]; bag.add(mat, V, np.tile([0, 1., 0], (len(V), 1)), k, F)
            a = np.array(g.exterior.coords)[:-1]; b = np.array([ii.exterior.interpolate(ii.exterior.project(G.Point(p))).coords[0] for p in a]); n = len(a); o = a - b; o /= np.linalg.norm(o, axis=1, keepdims=True).clip(1e-6); A3 = np.c_[a[:, 0], f(a) - OFF - .03, a[:, 1]]; B3 = np.c_[b[:, 0], f(b) - OFF + z + .02 + (b - m) @ tl, b[:, 1]]; V = np.r_[A3, B3]; N = np.r_[np.c_[o[:, 0] * .8, np.full(n, .6), o[:, 1] * .8], np.tile([0, 1., 0], (n, 1))]; j = np.arange(n); k2 = (j + 1) % n; F = np.r_[np.c_[j, k2, k2 + n], np.c_[j, k2 + n, j + n]]; t = V[F[0]]; F = F if np.cross(t[1] - t[0], t[2] - t[0]) @ N[F[0][0]] > 0 else F[:, ::-1]; bag.add(mat, V, N, k * .8, F, False)
def road_cells(f, w, course=(.75, 1.15), r=None, n=4):
    out = []; d = 0
    while d < f.cum[-1] - .2:
        c = r.uniform(*course); x = [-w / 2]; 
        while x[-1] < w / 2 - .5: x.append(x[-1] + r.uniform(.9, 1.9))
        x[-1] = w / 2; x = np.array(x); x[1:-1] += r.uniform(-.2, .2)
        for a, b in zip(x, x[1:]): out.append(G.Polygon([f.side(d, a)[0], f.side(d, b)[0], f.side(min(d + c, f.cum[-1]), b)[0], f.side(min(d + c, f.cum[-1]), a)[0]]))
        d += c
    return [c for c in out if c.is_valid]
def polar_cells(c, rs, r, size=1.3, a0=0):
    out = []
    for r0, r1 in zip(rs, rs[1:]):
        n = max(5, int(2 * np.pi * (r0 + r1) / 2 / size)); o = r.uniform(0, 1)
        for i in range(n): a = np.radians(np.linspace(360 * (i + o) / n, 360 * (i + 1 + o) / n, 4)); out.append(G.Polygon(np.r_[np.c_[c[0] + r1 * np.cos(a), c[1] + r1 * np.sin(a)], np.c_[c[0] + r0 * np.cos(a), c[1] + r0 * np.sin(a)][::-1]]))
    return out
def crazy_cells(b, size, r):
    """old paving: big slabs split again and again, never quite square"""
    x0, y0, x1, y1 = b; c = G.Point((x0 + x1) / 2, (y0 + y1) / 2); todo = [A.rotate(G.box(x0 - 3, y0 - 3, x1 + 3, y1 + 3).buffer(max(x1 - x0, y1 - y0) * .25, join_style='mitre'), r.uniform(12, 38), origin=c)]; out = []
    while todo:
        p = todo.pop(); q = np.array(p.minimum_rotated_rectangle.exterior.coords)[:4]; e0, e1 = q[1] - q[0], q[2] - q[1]; l0, l1 = np.hypot(*e0), np.hypot(*e1)
        if l0 < l1: e0, e1, l0, l1 = e1, e0, l1, l0
        if p.area < (size * r.uniform(.95, 1.75)) ** 2 and l0 < size * 2.3 or l0 < size * .7: out.append(p); continue
        m = np.array(p.centroid.coords[0]) + e0 / l0 * l0 * r.uniform(-.17, .17); d = e1 / l1 + e0 / l0 * r.normal() * .10; d = d * 400
        for g in shapely.get_parts(shapely.ops.split(p, G.LineString([m - d, m + d]))): todo.append(g)
    return out
FLOOR = dict(moss=('soft', 'moss'), earth=('soft', 'earth'), quarry=('soft', 'quarry'), rocktop=('soft', 'moss'), pave=('stone', 'seam'), road=('stone', 'seam'), yard=('stone', 'seam'), yard2=('stone', 'seam'), dais=('stone', 'seam'), flag=('stone', 'seam'), none=('stone', 'seam'))
def base_floor(p, g, mat, col, up=1, sink=0.):
    T = tri2(p).reshape(-1, 2)
    if not len(T): return
    V = np.c_[T[:, 0], g(T) - OFF - sink, T[:, 1]]; F = np.arange(len(V)).reshape(-1, 3); n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); c = n[:, 1] * up < 0; F[c] = F[c][:, ::-1]; n[c] *= -1; n /= np.linalg.norm(n, axis=1, keepdims=True).clip(1e-9); bag.add(mat, V, np.repeat(n, 3, 0), col, F)
def dress():
    r = rng('ground'); by = {}
    for k_, (f, col) in enumerate(P.faces):
        if col and k_ in P.floor and (col[-1][2]['mat'] == 'none' or col[-1][2]['side'] == 'none'):   # under what stands there
            g, o = P.floor[k_]; m, k = FLOOR[o['mat']]; base_floor(f, g, m, C_[k], 1, .0 if m == 'soft' else .035); by.setdefault((id(o), 'under'), [o, g, []])[2].append(f)
        for i, c in enumerate(col):
            o = c[2]
            if o['tag'] in ('house', 'well', 'stairs', 'hedge') or o['side'] == 'none' and o['mat'] == 'none': continue
            by.setdefault(id(o) if not isinstance(c[1], Up) or c[1] is o['top'] else (id(o), id(c[1])), [o, c[1], []])[2].append(f)
            m, k = FLOOR[o['mat']]; base_floor(f, c[1], m, C_[k], 1, .0 if m == 'soft' else .035)
        for c in col:
            if c[0] is not None and c[3]['mat'] == 'flag': base_floor(f, c[0], 'stone', C_['dark'], -1)
    town_c = road_cells(RA, 8.2, r=r); pol = polar_cells(BASE, [0, 1.6, 3.2, 4.8, 6.4, 8, 9.6, 11.2], r); dai = polar_cells((0, 0), [0, 1.2, 2.4, 3.4, 4.7, 6., 7.2, 8.4], r, 1.5)
    top = polar_cells((0, 0), [8.4, 9.6, 10.9, 12.4, 14], r, 1.7)
    for o, g, fs in by.values():
        u = shapely.unary_union(fs, grid_size=.002); m = o['mat']
        if m == 'road': cells = town_c
        elif m == 'yard2': cells = pol
        elif m == 'dais': cells = dai
        elif m in ('pave', 'yard', 'flag'): cells = top if m == 'pave' and u.bounds[2] - u.bounds[0] < 15 and abs(u.bounds[1]) < 14.2 and u.bounds[0] > -14.2 else crazy_cells(u.bounds, 1.35 if m == 'pave' else 1.1, r)
        else: continue
        colr = dict(road=['flag', 'flag3', 'flag2'], pave=['flag2', 'flag', 'stone2'], yard=['flag3', 'flag', 'earth'], yard2=['flag', 'flag3', 'flag2'], dais=['flag', 'flag3', 'flag2'], flag=['stone2', 'flag2', 'stone'])[m]
        if m in ('pave', 'yard'):                             # worn through here and there
            cells = [c for c in cells if r.random() > .07]
        flags(u, g, r, cells, [C_[c] for c in colr])
    wall_runs = {}
    for w in P.walls:
        o = w['op']; s = o['side']
        if s == 'none': 
            if o['mat'] == 'none': continue
        wall_runs.setdefault((s, id(o)), []).append(w)
    for (s, _), ws in wall_runs.items():
        for c in chains(ws):
            R = Run(c); drop = max((w['hi'] - w['lo']).max() for w in c); r = rng('w', *c[0]['p'][0], R.L)
            if R.L < .05 or drop < .05: continue
            if s in ('block', 'none', 'room'):
                for w in c: back(w, 'stone', C_['seam'], .05)
                far = c[0]['op']['mat']; pal = [C_['stone'], C_['stone2'], C_['warm'], C_['stone']] if s != 'room' else [C_['stone2'], C_['dark'], C_['warm']]
                blocks(R, pal, .62 if drop > 1.2 else min(.62, max(drop, .2)), (.8, 1.7) if s != 'room' else (.7, 1.4), r=r)
                if s == 'block' and drop > .7 and c[0]['top']: coping(R, C_['stone'] * 1.08, r)
            elif s == 'rock':
                for w in c: back(w, 'rock', C_['dark'], .1)
                if drop > .6: columns(R, [C_['rock'], C_['rock2'], C_['rock']], r)
                elif drop > .15: blocks(R, [C_['rock2'], C_['rock']], .5, (.6, 1.4), (.05, .2), .05, r)
            elif s == 'cut':
                for w in c: back(w, 'stone', C_['pale2'] * .5, .08)
                blocks(R, [C_['pale'], C_['pale2'], C_['pale']], 1.5 if drop > 1.2 else .7, (1.3, 2.6), (.0, .2), .05, r, .09)
                for d in np.arange(.6, R.L - .3, 1.0):        # the drill's round grooves
                    if r.random() < .55 and drop > 1: p, n, l, h = R.at(d + r.uniform(-.2, .2)); tube('stone', [W3(p + n * .13, h - .1), W3(p + n * .13, h - r.uniform(.5, 1.1))], .05, C_['pale2'] * .45, 6)
            elif s == 'cliff':
                for w in c: back(w, 'rock', C_['dark'], .3)
                columns(R, [C_['rock'], C_['rock2'], C_['dark'] * 1.3], r, (2.2, 4.5), 1.5, (-.4, .1), -13.5, 'rock', 2.5); columns(R, [C_['rock'], C_['dark'] * 1.3], r, (1.5, 3.2), 2.6, (-9, -2), -13.5, 'rock', 4)
if __name__ == '__main__':
    P.build(); dress(); print({k: (sum(map(len, v[0])), sum(map(len, v[3]))) for k, v in bag.b.items()})
