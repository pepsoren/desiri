"""What the game reads: map/ring/solid.bin (all that can be touched, both halves), fence.bin (the unseen edge) and plan.json."""
from which import *; from layout import *
OUT = GAME; I = INFO
r3 = lambda *p: [round(float(q), 2) for q in p]
def fence():
    c = np.array(LAND.buffer(-.12).exterior.coords); T = []
    for a, b in zip(c, c[1:]): q = [V3(a[0], -8, a[1]), V3(b[0], -8, b[1]), V3(b[0], 32, b[1]), V3(a[0], 32, a[1])]; T += [q[0], q[1], q[2], q[0], q[2], q[3]]
    np.array(T, '<f4').tofile(OUT + 'fence.bin')
def plan(lamps=(), props=(), once=()):
    d = dict(name=I['name'], comment='Made by tools/ring/export.py. Blue half only; the other half is the same turned half round (x,z -> -x,-z).', low=I['low'], box=I['box'], point=I['point'], route_names=I['names'], routes=[])
    for f in I['ways']:
        q = np.r_[np.arange(0, f.cum[-1] - .5, 1.), f.cum[-1]]; h = np.interp(q, f.cum, f.h); d['routes'].append([r3(f.pt(s)[0], y, f.pt(s)[1]) for s, y in zip(q, h)])
    d['base'] = r3(I['base'][0], I['home'], I['base'][1]); d['spawns'] = [r3(x, I['home'] + .12, y) for x, y in SPAWNS]; d['gates'] = []
    for n, at in GATES: o = unit(np.array(at) - np.array(I['base'])); d['gates'].append(dict(name=n, at=r3(at[0], I['home'], at[1]), out=r3(*o)))
    d['rooms'] = [{**{k: r[k] for k in ('name', 'route', 'floor', 'height')}, 'poly': [r3(*q) for q in r['poly']], 'doors': [dict(name=q['name'], at=r3(*q['at']), out=r3(*q['out']), width=q['width'], arch=q['arch']) for q in r['doors']]} for r in DOORS]
    d['stairs'] = [[r3(*a), r3(*b), w] for a, _, b, _, w in I['stairs']]; d['lamps'] = [r3(*p) for p in lamps]; d['props'] = list(props); once and d.update(lamps_once=[r3(*p) for p in once])
    json.dump(d, open(OUT + 'plan.json', 'w'), separators=(',', ':'))
def solid(extra=(), once=()):
    """once: what stands in one half only, in the game's own metres. Gives back the first half, for the shadows"""
    X = np.concatenate([P.solid().reshape(-1, 3), *extra]); Y = np.concatenate([X, X * [-1, 1, -1], *once]).astype('<f4'); Y.tofile(OUT + 'solid.bin'); print('solid', len(Y) // 3, 'triangles'); return X.astype('<f4')
if __name__ == '__main__': os.makedirs(OUT, exist_ok=True); P.build(); f = HERE + '/out/extra.npz'; k = np.load(f) if os.path.exists(f) else None; q = lambda n: k[n] if k is not None and n in k else np.zeros((0, 3)); solid([q('solid')], [q('once')]); fence(); plan(q('lamps').tolist(), once=q('lamps_once').tolist())
