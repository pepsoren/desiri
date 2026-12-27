"""The plan the game reads: routes and doors at the heights they really have, and the unseen fence."""
from layout import *
def fence(path):
    c = np.array(LAND.buffer(-.12).exterior.coords)          # on the low wall that runs round it all
    T = []
    for a, b in zip(c, c[1:]): q = [V3(a[0], -16, a[1]), V3(b[0], -16, b[1]), V3(b[0], 26, b[1]), V3(a[0], 26, a[1])]; T += [q[0], q[1], q[2], q[0], q[2], q[3]]
    np.array(T, '<f4').tofile(path)
def middle(k):
    """how far in along a door's way its wall stands: where both sides are closed"""
    if k['porch']: return .75
    s = np.array([-k['d'][1], k['d'][0]]) * (k['w'] / 2 + .2); shut = []
    for t in np.arange(-.3, 2.2, .05):
        ok = True
        for e in (-1, 1): q = k['o'] + k['d'] * t + s * e; h = P.height(*q, under=k['z1'] + 1.9); full = P.height(*q); ok &= full - h < .1 and full > k['z1'] + 1.5 if h is not None else True
        if ok: shut.append(t)
    print('door', k['name'], shut[:1], shut[-1:]); return float(np.mean(shut))
def plan(path, old='~/projects/hero-shooter/work/join/hill/map/hill/plan.json'):
    d = json.load(open(old)); r3 = lambda *p: [round(float(q), 2) for q in p]; d['routes'] = []
    for f in (RA, RB):
        q = np.r_[np.arange(0, f.cum[-1], 1.), f.cum[-1]]; h = np.array([P.bare(*f.pt(s)) or np.interp(s, f.cum, f.h) for s in q]) - OFF; h[0] = .4; h = np.maximum(h, 0 * h + h); k = np.array([1, 2, 1]) / 4; g = np.convolve(np.pad(h, 1, 'edge'), k, 'valid'); g[0] = .4; d['routes'].append([r3(f.pt(s)[0], y, f.pt(s)[1]) for s, y in zip(q, g)])
    for x in d['doors'] if 'doors' in d else []: pass
    for i, room in enumerate(d['rooms']):
        room['floor'] = round((3.0 if i == 0 else 1.6) - OFF, 2); room['height'] = 2.8 if i == 0 else 3.3; room['poly'] = [[round(float(v), 2) for v in q] for q in (CELLAR, UNDER)[i]['poly']]
        for q in room['doors']: k = next(e for e in DOORS if e['room'] == i and e['name'] == q['name']); at = k['o'] + k['d'] * middle(k); q['at'] = r3(at[0], float(k['f'](at[None])[0]) - OFF, at[1]); q['out'] = r3(*(-k['d'])); q['arch'] = [round(k['spring'], 2), round(k['rise'], 2)]      # high at its sides, and more in the middle
    d['spawns'] = [[x, 0, y] for x, y in SPAWNS]; d['base'] = r3(BASE[0], P.bare(BASE[0], BASE[1]) - OFF, BASE[1])      # the yard has walls inside it: its middle is given, not measured
    for s in d['spawns']: s[1] = round(P.height(s[0], s[2]) - OFF + .12, 2)
    for g in d['gates']: g['at'][1] = round((P.bare(g['at'][0], g['at'][2]) or 0) - OFF, 2)
    d['stairs'] = [[r3(*a[:2]), r3(*b[:2]), w] for a, b, w in STAIRS]
    d['lamps'] = [r3(*p) for p in bag.lamps]
    q = os.path.dirname(path) + '/boxes.json'; d['props'] = json.load(open(q)) if os.path.exists(q) else []
    json.dump(d, open(path, 'w'), separators=(',', ':'))
if __name__ == '__main__': P.build(); O = os.path.dirname(os.path.abspath(__file__)) + '/../out/'; fence(O + 'fence.bin'); plan(O + 'plan.json')
