"""The rules that can be read off the plan (work/mapdesign PLACEMENT.md): run after every change of layout.py. Prints what breaks one."""
from which import *; from layout import *
def low(f, c):
    """height of the lowest floor of a face and what is over it"""
    x = np.array([f.representative_point().coords[0]]); v = [(-1e9 if k[0] is None else float(k[0](x)[0]), float(k[1](x)[0])) for k in c]; return v
def main():
    P.build(); bad = 0
    def say(*a): nonlocal bad; bad += 1; print('  !!', *a)
    # the cart's way: 3.0 m to either side with nothing on it, 4.4 m of air, slope
    tr = shapely.STRtree([f for f, _ in P.faces])
    for n, f in zip(INFO['names'], INFO['ways']):
        ds = np.arange(.5, f.cum[-1] - 1, .5); worst = 9
        for d in ds:
            y = np.interp(d, f.cum, f.h); m = 9
            for o in np.arange(-3.6, 3.61, .15):
                q = f.side(d, o)[0]; h = P.height(*q, under=y + 3.4)
                if h is None or abs(h - y) > .45: m = min(m, abs(o))
            worst = min(worst, m)
            if m < 2.95: say(n, f'{d:.1f} m along, at {f.pt(d).round(1)}: only {m:.2f} m clear beside the middle')
        g = np.abs(np.gradient(f.h, f.cum)); print(n, 'least clear', round(worst, 2), 'steepest', round(np.degrees(np.arctan(g.max())), 1), 'deg'); 
        t = np.diff(f.p, axis=0); a = np.unwrap(np.arctan2(t[:, 1], t[:, 0])); k = np.abs(np.gradient(a, f.cum[1:])); print('   tightest curve, radius', round(1 / k.max(), 1), 'm at', f.p[k.argmax() + 1].round(1))
    # things: no gap a body cannot use
    walls = shapely.unary_union([f for f, c in P.faces if c and not any(o.get('tag') in KIND for _, o in c[0][4]) and low(f, c)[0][1] > 4.4]); T = [(t['kind'], t['p']) for t in THINGS]
    for i, (k, g) in enumerate(T):
        d = g.distance(walls)
        if .06 < d < 1.55: say(k, np.round(g.centroid.coords[0], 1), f'{d:.2f} m from a wall')
        for m, h in T[i + 1:]:
            d = g.distance(h)
            if .02 < d < 1.55: say(k, np.round(g.centroid.coords[0], 1), 'and', m, f'{d:.2f} m apart')
            if g.intersects(h): say(k, np.round(g.centroid.coords[0], 1), 'stands in', m, np.round(h.centroid.coords[0], 1))
        if k in ('fallen', 'lorry', 'stoop', 'shelter') and g.distance(walls) > .06: say(k, np.round(g.centroid.coords[0], 1), 'has no wall behind it')
    for a in range(92, 269, 2) if KEY == 'ring' else ():                                                   # the basin's edge: a rail on it, or a way down
        h = max(P.height(*rad(a, q), under=8) for q in (21.1, 21.2)) - MID
        if h < 1.0 and not (127 < a < 139 or 171 <= a <= 189 or 221 < a < 233 or a < 104 or a > 256): say('no rail on the basin edge at', a, 'degrees', round(h, 2))
    # small steps: a foot catches on anything between 3 and 55 cm
    st = {}
    for w in P.walls:
        L = np.hypot(*(w['p'][1] - w['p'][0])); on = [] if w['beyond'] is None else P.faces[w['beyond']][1]
        if not w['top'] or L < .12: continue
        q = w['p'][0] + (w['p'][1] - w['p'][0]) * np.linspace(0, 1, 21)[:, None]; hi = np.linspace(*w['hi'], 21); fl = [k[1](q) for k in on]; d = np.min([np.where(f <= hi, hi - f, 99) for f in fl], 0) if fl else np.full(21, 99)
        part = ((d > .03) & (d < .55)).mean() * L
        if part > .1 and w['hi'].max() < 6: st.setdefault((round(float(w['p'].mean(0)[0])), round(float(w['p'].mean(0)[1]))), []).append((f'{part:.1f} m of it', f'{d.min():.2f}..{d.max():.2f} high', w['op']['mat'], w['op']['side']))
    for k, v in sorted(st.items()): say('step at', k, v[:3])
    # nothing hangs: every column that does not go down to the ground must touch one that does
    F = [(f, c, low(f, c)) for f, c in P.faces]; ids = {}; par = {}
    def root(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    for i, (f, c, v) in enumerate(F):
        for j in range(len(c)): par[i, j] = (i, j)
    for i, (f, c, v) in enumerate(F):
        for m in tr.query(f, predicate='touches'):
            if m <= i or f.intersection(F[m][0]).length < .05: continue
            for j, a in enumerate(v):
                for l, b in enumerate(F[m][2]):
                    if a[0] < b[1] - .02 and b[0] < a[1] - .02: par[root((i, j))] = root((m, l))
    held = {root((i, j)) for i, (f, c, v) in enumerate(F) for j, a in enumerate(v) if a[0] < -1e8}
    for i, (f, c, v) in enumerate(F):
        for j, a in enumerate(v):
            if root((i, j)) not in held and f.distance(G.LineString([(0, -60), (0, 60)])) > .01: say('HANGS IN THE AIR', np.round(f.centroid.coords[0], 1), np.round(a, 2))
    print('things', len(T), 'faults', bad)
if __name__ == '__main__': main()
