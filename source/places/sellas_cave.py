"""Sella's cave (P5): deep, wet, quiet. The bone-white mushrooms have fed on whatever was left there; a small child slept under the biggest."""
from kit2 import *
r = rng('cave')
mid = lambda z: (1.7 * np.sin(z * .10 + .4) + .03 * z, 2.7 - .022 * z)
rad = lambda a, z: (4.9 + 1.0 * np.sin(z * .23) + 1.0 * noise(np.cos(a) * 1.7 + z * .11, np.sin(a) * 1.7 + z * .07, 4, 3)) * (1 - .74 * ss(-25, -34, z)) * (1 + .16 * np.cos(a) ** 2)
floor = lambda x, z: .10 + .34 * noise(x * .28 + 4, z * .22, 8, 3) + .55 * ss(2.4, 5., np.abs(x - mid(z)[0])) + 1.7 * ss(-24, -34, z)
def col(x, y, z, up): n = noise(x * .4, z * .4 + y * .3, 7); return mixc(mixc(lin('39444a') * np.ones(3), lin('4d5555'), .5 + n), lin('3f4a36'), ss(.6, .9, up) * ss(0, .5, n)) * (.9 + .12 * n)[..., None]
tunnel(mid, rad, 6, -36, .62, 40, col, floor)
tunnel(mid, lambda a, z: rad(a, z) + .5, 6, -26, 1.2, 26, col)
for k in range(34):                                           # stone teeth, from the ceiling and up from the floor
    z = r.uniform(-28, -1); a = r.uniform(.25, .75) * np.pi; mx, my = mid(z); R_ = float(rad(np.array(a), np.array(z))); p = V3(mx + np.cos(a) * R_, my + np.sin(a) * R_ + .2, z); l = r.uniform(.5, 1.9); lathe('rock', p, [(0, -l), (.05, -l * .8), (.12, -l * .4), (.3, .1)], shade(lin('4d5555'), r, .1), axes(0, r.normal() * 4, r.normal() * 4), 7)
def root(p, l, rad_, k=0):
    P = [p]; d = V3(r.normal() * .2, -1, r.normal() * .2)
    for _ in range(9): d = unit(d + r.normal(0, .28, 3) * [1, .2, 1]); P.append(P[-1] + d * l / 9)
    tube('wood', P, np.linspace(rad_, rad_ * .2, 10), C_['timber3'] * 1.3, 6); k < 1 and [root(P[int(r.integers(2, 7))], l * .5, rad_ * .5, 1) for _ in range(3)]
for _ in range(16): z = r.uniform(-19, -4); a = r.uniform(.3, .7) * np.pi; mx, my = mid(z); R_ = float(rad(np.array(a), np.array(z))); root(V3(mx + np.cos(a) * R_, my + np.sin(a) * R_ + .1, z), r.uniform(1.2, 3.2), r.uniform(.04, .10))
g = lambda x, z: max(float(floor(np.array(x), np.array(z))), 0)
# ---- the biggest, low on the right, and the hollow under it
bx, bz = 3.15, -6.6; mush(bx + .55, g(bx + .55, bz - .4) - .1, bz - .5, 2.75, 3.0, r, .10, yaw=2.6); mush(bx + 1.5, g(bx + 1.5, bz - 1.5), bz - 1.6, 1.7, 1.7, r, .1); mush(bx + 1.4, g(bx + 1.4, bz + .9), bz + .9, 1.0, .9, r, .2)
hx, hz = bx - .1, bz + 1.0; y0 = g(hx, hz)
for i in range(26): a = i / 26 * 6.283 + r.normal() * .1; q = r.uniform(.62, .86); ball('soft', V3(hx + np.cos(a) * q * 1.1, y0 + .03, hz + np.sin(a) * q * .85), 1, shade(lin('4e6438'), r, .16), i, .2, (9, 6), (.27, .15, .24))
ball('soft', V3(hx, y0 - .02, hz), 1, lin('41562f'), 3, .04, (16, 6), (.72, .09, .55))
for i in range(13): a = -.4 + i * .33; s = r.uniform(.035, .075); ball('stone', V3(hx + np.cos(a) * 1.13, y0 + .16 + s * .4, hz + np.sin(a) * .88), 1, [lin('c9c2b4'), lin('8fa7a0'), lin('b08f88'), lin('6d86a0'), lin('a7a06a')][i % 5], i, .08, (9, 6), (s * 1.2, s * .8, s))
# ---- what somebody left long ago
x, z = -2.4, -7.6; y = g(x, z)
def cart():
    [put(lambda: wheel(.5, r, C_['rust']), 0, .5, s * .55, 0, 0, 0) for s in (-1, 1)]; cbox('metal', V3(0, .68, 0), (.8, .03, .45), None, C_['rust'], .01); [cbox('metal', V3(0, .86, s * .45), (.8, .17, .02), axes(0, 0, s * 6), C_['rust'] * .9, .01) for s in (-1, 1)]; cbox('metal', V3(-.8, .86, 0), (.02, .17, .45), None, C_['rust'] * .8, .01); [tube('metal', [V3(.8, .68, s * .35), V3(1.7, .55, s * .32)], .03, C_['rust'], 6) for s in (-1, 1)]
put(cart, x, y - .12, z, 28, -9, 6); cluster(x - .1, y + .55, z, 9, .75, r, .42); cluster(x + .9, g, z + .9, 7, .5, r, .5)
x, z = -.55, -5.2; y = g(x, z); ball('soft', V3(x, y + .22, z), 1, lin('5b4c3a'), 6, .10, (11, 8), (.33, .3, .24)); cbox('soft', V3(x + .05, y + .42, z + .06), (.26, .04, .22), axes(20, 12, 4), lin('4a3d30'), .03); [tube('soft', [V3(x + s * .12, y + .4, z + .2), V3(x + s * .2, y + .2, z + .34), V3(x + s * .3, y + .04, z + .3)], .025, lin('3f342a'), 5) for s in (-1, 1)]; cluster(x + .02, y + .38, z - .02, 7, .42, r, .2); cluster(x - .4, g, z + .2, 5, .3, r, .25)
a_, b_ = V3(-4.3, g(-3.9, -10.5), -10.4), V3(-3.6, 5.7, -11.9); ladder(a_, b_, r, .5)
# ---- from every crack
for x, z, n, s, w in ((-3.6, -14.5, 9, 1.9, 1.2), (4.2, -12.5, 8, 2.1, 1.1), (-4.2, -4.3, 7, 1.1, .7), (2.4, -17.5, 8, 1.6, 1.0), (-1.4, -20, 9, 1.5, 1.2), (.9, -25, 7, 1.0, 1.0), (-3.4, -1.6, 6, .7, .6), (1.2, -10.5, 5, .55, .5)): cluster(x + mid(z)[0] * .5, g, z, n, s, r, w)
for z, a in ((-9, .05), (-13, 3.05), (-16, .3), (-6, 2.9), (-19, 2.8), (-11, .5)):
    for i in range(6): zz = z + r.normal() * .5; aa = a + r.normal() * .09; mx, my = mid(zz); R_ = float(rad(np.array(aa % 6.28), np.array(zz))) - .15; s = r.uniform(.3, .75); mush(mx + np.cos(aa) * R_, my + np.sin(aa) * R_, zz, s * .6, s, r, .5, yaw=aa + 3.14)
for _ in range(120): z = r.uniform(-20, -1); ball('glowspore', V3(mid(z)[0] + r.uniform(-3.6, 3.6), r.uniform(.4, 5), z), r.uniform(.006, .014), V3(1, 1, 1), 1, .0, (6, 4))
for _ in range(70): z = r.uniform(-26, 1); x = mid(z)[0] + r.uniform(-4, 4); s = r.uniform(.08, .4); ball('rock', V3(x, g(x, z) + s * .1, z), 1, shade(lin('454f53'), r, .12), r.integers(99), .2, (8, 6), (s, s * .6, s * .8))
scene('sellas-cave', eye=(-.35, 1.75, 1.6), at=(.55, 1.95, -20), fov=56, water=.13, tide=.12, sun=(-33, 186, 0), energy=3.2, colour='cfeee6', haze=(.30, .52, .48, .25), shade_energy=.40, shade='6a8794', shadows=60, contrast=1.08, deep='081a1e', sheen='2c5557',
      glows=dict(glowpink=('d98f98', .42), glowspore=('e6d6cc', 1.4)),
      lamps=[(mid(-31)[0], 3.9, -30, 6, 17, 'a5d8cf'), (bx, 1.5, bz + .2, 1.5, 4.2, 'f0b0b4'), (-3.4, 2.2, -10.6, 1.3, 5, 'f0b8b8'), (-2.2, 1.3, -6.6, .9, 3.4, 'f0b8b8'), (3.6, 1.6, -12, 1.0, 4.5, 'f0b8b8'), (0, 3.6, -2, .9, 9, '8fb3b8'), (2.2, 4.0, -5.2, 2.0, 4.5, 'd8d2c6'), (-3, 1.5, -15, 1.0, 4.5, 'f0b8b8')],
      air=dict(AIR, fog_shape=(5, .028, 36, .85), mist_shape=(.8, .25, 10, 0), fog_near_col='0f2328', fog_far_col='5f9a92', sky_top_col='3f7f7c', mist_col='1f4347'))
