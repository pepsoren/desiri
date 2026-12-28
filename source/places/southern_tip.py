"""The southern tip (WORLD.md): one narrow road between the mountains and the sea, held for months. Seen from the defenders' last wall."""
from kit2 import *
r = rng('southern tip'); SEA = -10.
RX = lambda z: -.0032 * z * z * (z < 0); RY = lambda z: .06 * np.minimum(z, 0)
def h(x, z):
    d = x - RX(z); n = noise(x * .22, z * .22, 3); m = noise(x * .06, z * .05, 4, 3); y = RY(z) - .25; up = np.maximum(d - (5.6 if np.ndim(z) and np.min(z) < -80 else 99) - .5 * n, 0); t = up * (2.1 + .5 * m) + 1.2 * n * ss(0, 3, up); st = 3.4; t = st * (np.floor(t / st) + ss(.15, .8, t / st - np.floor(t / st))) * .75 + t * .25; dn = np.maximum(-d - 5.2 - .5 * n, 0)
    return y + np.minimum(t, 62 + 14 * m) + .06 * n - np.minimum(dn * 1.7, 9 + RY(z) + 10) + ss(3, 9, dn) * (1.0 + 1.4 * n)
def col(x, y, z, up): n = noise(x * .5, z * .5, 7); return mixc(mixc(C_['rock'] * np.ones(3), C_['rock2'] * 1.15, .5 + n), mixc(C_['moss'] * np.ones(3), C_['earth'], .5 + n), ss(.72, .9, up)) * (.9 + .1 * n)[..., None]
def wall_at(u): z = -u; return RX(z) + 5.7, z, np.ones_like(z), np.zeros_like(z)
def wall_in(u, y):
    k = (y - RY(-u)) / 4.4 + .45 * noise(u * .09, y * .05, 21, 3); led = np.floor(k) + ss(.62, .95, k - np.floor(k)); return np.maximum(led * 2.0 + .8 * np.maximum(noise(u * .22, y * .16, 22, 3), -.9) + 2.6 * noise(u * .045, y * .03, 23, 2) * ss(2, 12, y - RY(-u)), -.3 + .02 * np.maximum(y, 0))
dark = lambda x, y, z, up: col(x, y, z, up) * .72
on = lambda z, y: RX(z) + 5.7 + float(np.min(wall_in(np.linspace(-z - .6, -z + .6, 5), np.full(5, y))))      # where the rock is at that height
bluff(wall_in, -9, 100, -9, 62, 1.25, 1.15, wall_at, dark); bluff(wall_in, 98, 190, -14, 70, 2.4, 2.2, wall_at, dark)
land(h, -34, 8, -72, 9, .6, 'rock', col); land(h, -150, 130, -290, -71, 2.6, 'rock', col)
# ---- the road: slabs, on the sea side gone for a stretch
CP = [lin('55585a'), lin('4b4f52'), lin('605f59')]
z = 6.
while z > -120:
    for s in (-1, 1):
        gone = s < 0 and -58 < z < -33; zz = z - 1.6; p = V3(RX(zz) + s * 2.4, RY(zz) - .12, zz); w = axes(np.degrees(np.arctan2(1, -.0064 * zz)) if zz < 0 else 90)      # x along the road
        if gone:
            if r.random() < .7: cbox('stone', V3(RX(zz) - 7 - r.random() * 3, RY(zz) - 3.6 - r.random() * 3, zz), (1.5, .16, 2.2), axes(r.uniform(60, 120), r.normal() * 10, 38 + r.normal() * 14), shade(CP[r.integers(3)], r, .07), .05, .05, 0, r)
        else:
            for u in (-1.2, 1.2): slabs(lambda a, b, zz=zz, w=w: (V3(RX(zz - b) + a, RY(zz - b), zz - b), w), s * 2.4 + u, 0, 2.36, 3.15, -.12, 1.3, r, CP)
            for _ in range(5): q = zz + r.uniform(-1.6, 1.6); e = r.choice([0, 1.2, 2.4, 4.7]); tuft(RX(q) + s * e + r.normal() * .1, RY(q) - .02, q, r.uniform(.12, .42) if e < 4 else r.uniform(.3, .75), r, 8, 'moss' if r.random() < .6 else 'moss2')
            r.random() < .5 and ball('soft', V3(RX(zz) + s * r.uniform(.4, 4.6), RY(zz) - .02, zz + r.uniform(-1, 1)), 1, C_['mud'] * r.uniform(.7, 1.1), r.integers(99), .12, (14, 6), (r.uniform(.5, 1.5), .07, r.uniform(.4, 1.0)))
    z -= 3.2
for k in range(14): zz = -34 - k * 1.7; p = V3(RX(zz) - .1, RY(zz) - .15, zz); tube('metal', [p, p + V3(-.6, -.02, 0), p + V3(-1.0 - r.random() * .5, -.3 - r.random() * .5, r.normal() * .2)], .03, C_['rust'], 5)
for zz in (-9, -62, -88): p = V3(RX(zz) - 4.9, RY(zz), zz); b = r.normal() * .5; tube('metal', [p, p + V3(.1, 4, 0), p + V3(.4 + b, 7.4, .2), p + V3(1.6 + b, 8.6, .4), p + V3(3.0 + b, 8.4 - abs(b) * 2, .5)], [.13, .11, .09, .07, .06], C_['iron'], 8)
# ---- the walls, one behind the other, of what there was
def barricade(zz, x0, x1, hi, seed, gap=None):
    q = rng('barricade', seed); y = RY(zz); x = x0
    while x < x1:
        k = q.integers(0, 6); w = q.uniform(1.1, 2.0)
        if gap and gap[0] < x + w / 2 < gap[1]: x += w; continue
        c = V3(RX(zz) + x + w / 2, y, zz + q.normal() * .15)
        if k in (0, 1, 2): shard(c - V3(0, .05, 0), w * 1.08, hi * q.uniform(.85, 1.15), .26, axes(q.normal() * 8, q.normal() * 4, -13 + q.normal() * 5), q, shade(CP[q.integers(3)], q, .1)); bm(c + V3(0, hi * .85, .15), c + V3(q.normal() * .1, 0, 1.25), .16, .16, q)
        elif k == 3: heap(*c, w * .6, 16, q, .34, up=hi * .9)
        elif k == 4: [bm(c + V3(-w * .6, .2 + .32 * i, q.normal() * .06), c + V3(w * .6, .2 + .32 * i + q.normal() * .08, q.normal() * .06), .1, .3, q) for i in range(int(hi / .33))]; bm(c + V3(-w * .3, 0, .1), c + V3(-w * .3, hi * 1.2, .1), .15, .15, q); bm(c + V3(w * .35, 0, .1), c + V3(w * .4, hi * 1.05, .1), .15, .15, q)
        else: put(lambda: wheel(.62, q), *(c + V3(0, .62, .1)), q.normal() * 10, 0, -14); heap(*(c - V3(0, 0, .3)), w * .5, 9, q, .3, up=hi * .5)
        bags(c + V3(-w * .5, 0, .55), c + V3(w * .5, 0, .55 + q.normal() * .1), max(2, int(w / .55)), q, 1 + int(q.integers(0, 3))); x += w * .97
    for _ in range(6): a = V3(RX(zz) + q.uniform(x0, x1), y + hi * .3, zz - .4); (gap and gap[0] < a[0] - RX(zz) < gap[1]) or bm(a, a + V3(q.normal() * .4, 1.2 + q.random() * .5, -1.4), .09, .09, q, C_['timber2'])
barricade(-3.4, -5.0, 5.4, 1.2, 1, (1.9, 3.3)); barricade(-4.2, -4.6, .4, .9, 14); barricade(-19, -5.2, 5.4, 1.7, 2, (-1.0, 1.2)); barricade(-30, -5.0, 5.4, 1.8, 5, (1.2, 3.4)); barricade(-61, -5, 5, 1.7, 8, (-1, 1.5))
# ---- where they slept
def shelter():
    for a, b in ((-1.6, -1.2), (1.6, -1.2), (-1.6, 1.2), (1.6, 1.2)): bm(V3(a, 0, b), V3(a, 2.1 if b > 0 else 1.7, b), .15, .15, r)
    for k in range(4): cbox('metal', V3(-1.35 + .92 * k, 2.02 + r.normal() * .02, 0), (.5, .015, 1.6), axes(r.normal() * 2, 0, -9), shade([lin('56605f'), lin('6b4636'), lin('4a5452')][k % 3], r), .005)
    [bm(V3(-1.65, .3 + .3 * k, -1.25), V3(1.65, .3 + .3 * k, -1.25), .05, .28, r) for k in range(5)]; cbox('wood', V3(-.6, .4, -.4), (.95, .05, .5), None, C_['timber'], .02); ball('soft', V3(-.6, .5, -.4), 1, C_['canvas'], 4, .06, squash=(.9, .1, .45)); tube('metal', [V3(1.2, .7, -.6), V3(1.2, 2.9, -.6), V3(1.32, 3.1, -.6)], .1, C_['rust'], 8); lathe('metal', V3(1.2, 0, -.6), [(.3, 0), (.32, .7), (.0, .78)], C_['iron'], None, 10); bags(V3(-1.7, 0, 1.5), V3(.4, 0, 1.6), 4, r, 3)
put(shelter, RX(-12) - 3.1, RY(-12), -12.5, 62)
# ---- the dead, along the rock
for i, zz in enumerate(np.arange(-7, -54, -1.75)):
    if -20.6 < zz < -17.6 or -31.5 < zz < -28.6: continue
    p = V3(RX(zz) + 4.55 + r.normal() * .12, RY(zz) - .05, zz); [cbox('stone', p + V3(r.normal() * .2 * (1 - k / 7), .10 + .17 * k, r.normal() * .16 * (1 - k / 7)), (.36 - .035 * k, .1, .28 - .025 * k), axes(r.uniform(0, 180), r.normal() * 5, r.normal() * 5), shade(C_[['stone', 'warm', 'stone2'][r.integers(3)]], r), .05, .03, 0, r) for k in range(int(r.integers(5, 8)))]
    if i % 3 == 0: bm(p + V3(.25, 0, 0), p + V3(.33, 1.7, .05), .04, .04, r, C_['timber2']); lathe('metal', p + V3(-.12, .85, 0), [(.33, 0), (.24, .06), (.07, .09), (.0, .13)], [C_['red'] * .3, C_['iron'], C_['bronze']][i % 9 // 3], axes(0, 0, 0) @ np.array([[0, -1, 0], [1, 0, 0], [0, 0, 1.]]) @ axes(0, 25), 14)
for _ in range(16):                                           # left where they fell
    zz = r.uniform(-44, -8); d = r.uniform(-1.5 if zz < -32 else -4, 3); p = V3(RX(zz) + d, RY(zz) + .1, zz); a = r.uniform(0, 6.28); bm(p, p + V3(np.cos(a), .03, np.sin(a)) * r.uniform(.8, 1.7), .045, .045, r, C_['timber2'])
    if r.random() < .5: lathe('metal', p + V3(.6, .0, .3), [(.36, 0), (.26, .06), (.07, .09), (.0, .12)], [C_['iron'], C_['bronze'], C_['red'] * .28][r.integers(3)], axes(0, r.normal() * 9, r.normal() * 9), 14)
# ---- up to the lookout
for k in range(26): zz = -33 - k * .5; x = on(zz, RY(-33) + .3 + k * .36) - .25; cbox('stone', V3(x, RY(-33) + .25 + k * .36, zz), (.85, .16, .34), axes(r.normal() * 6, r.normal() * 3), shade(C_['warm'], r), .05, .03, 0, r); k % 4 == 0 and bm(V3(x - .7, RY(-33) + .2 + k * .36, zz), V3(x - .7, RY(-33) + 1.4 + k * .36, zz), .1, .1, r)
def lookout():
    [cbox('wood', V3(0, 0, (k - 4) * .34), (1.9, .06, .15), None, wood(r), .02) for k in range(9)]; [bm(V3(a, -2.4, b), V3(a, 2.2, b), .17, .17, r) for a in (-1.7, 1.7) for b in (-1.3, 1.3)]; [bm(V3(-1.8, .9, b), V3(1.8, .9, b), .1, .12, r) for b in (-1.3, 1.3)]; bm(V3(-1.7, .9, -1.3), V3(-1.7, .9, 1.3), .1, .12, r); [cbox('wood', V3(0, 2.3 + .1 * s, s * .75), (2.1, .04, .85), axes(0, 0, -16 * s), wood(r) * .8, .02) for s in (-1, 1)]; tube('cloth', [V3(-1.7, 2.2, -1.3), V3(-1.75, 4.6, -1.3)], .04, C_['timber2'], 6); loft('cloth', [[V3(-1.75 + .1 * np.sin(k), 4.5 - j * .55, -1.3 + k * .28) + V3(0, -.05 * k, 0) for k in range(5)] for j in range(3)], C_['flag2'])
put(lookout, on(-47, RY(-33) + 10) - .9, RY(-33) + 9.7, -47, 12)
# ---- one trader comes through
def cart():
    [put(lambda: wheel(.55, r), 0, .55, s * .62) for s in (-1, 1)]; cbox('wood', V3(0, .75, 0), (.95, .05, .5), None, C_['timber2'], .02); [cbox('wood', V3(0, .95, s * .5), (.95, .18, .03), None, wood(r), .01) for s in (-1, 1)]; [bm(V3(.9, .75, s * .4), V3(2.1, .95, s * .35), .07, .07, r) for s in (-1, 1)]; ball('soft', V3(-.1, 1.15, 0), 1, C_['canvas'], 8, .08, squash=(.85, .42, .48)); ball('soft', V3(.45, 1.5, .1), 1, C_['earth'], 9, .08, squash=(.35, .25, .3)); [tube('metal', [V3(-.6, 1.2, .5 * s), V3(-.6, .8, .56 * s)], .1, C_['rust'], 8) for s in (-1, 1)]
put(cart, RX(-25) + .5, RY(-25), -24.6, 95); person(RX(-26) + .35, RY(-26), -26.6, 95, '6a4a3a', r, lean=8, arms=.1)
crags = [(6, -52, 3, 7), (-9, -44, 2.4, 4), (-13, -57, 3, 5), (-26, -78, 4, 7), (-7.5, -24, 1.8, 3)]
for x, zz, w, hi in crags: crag((x if x > 0 else RX(zz) + x + 2, SEA - 1 if x < 0 else RY(zz) - 1, zz), w, w * .8, hi, r)
for a, b, w, hi in ((-120, -230, 40, 46), (-190, -300, 60, 70), (-75, -330, 50, 58)): crag((a, SEA - 4, b), w, w * .6, hi, r, 4, .6)
scene('southern-tip', eye=(1.3, 2.35, 1.2), at=(-3.0, .7, -30), fov=52, water=SEA, tide=1.2, sun=(-19, 222, 0), energy=2.6, colour='ffdcb4', haze=(.80, .74, .60, .30),
      air=dict(AIR, fog_shape=(12, .0085, 170, .95), mist_shape=(1., 0, 60, 0), fog_far_col='86aaa3'), shadows=120, deep='13343a', sheen='4b7a78')
