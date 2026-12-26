"""Everything that is nobody's hero: what you feel (hits, being hurt, dying), the interface, feet, the cart, the
point, the drowned city, the countdown, the calls and the plain test pistol. Wood, iron, bronze, rope, stone, water.
Every layer is a recording: no sines, no swept noise.

  . ../audio/env.sh; nice -n 19 $PY world.py [sound ...]
"""
from kit import *

T = lambda secs: np.arange(int(secs * SR)) / SR
ex = lambda a, decay: a * np.exp(-6.9 * np.arange(len(a)) / SR / decay)


def shave(a, d):
    """Rounds the top `d` dB off the highest peaks, so that a short sound can be as loud as it has to be."""
    t = np.abs(a).max() * db(-d); k = .7 * t; m = np.abs(a)
    return np.where(m > k, np.sign(a) * (k + (t - k) * np.tanh((m - k) / (t - k))), a)

def cut(fsid, start, secs):
    return src(fsid, start, start + secs)

def clip(fsid, start, secs, r=1.0, lo=None, hi=None):
    """`secs` seconds as heard, taken from `start` of a recording and run at speed `r`."""
    a = rate(cut(fsid, start, secs * r + .05), r)
    return band(a, lo, hi)[:int(secs * SR)]

def humped(a, up=.3, down=1.0):
    """Swells and dies: no edge at either end."""
    u = np.linspace(0, 1, len(a)); return a * np.sin(np.pi * np.interp(u, [0, up, 1], [0, .5, 1])) ** down

def weight(secs=.22, r=.7):
    """The push in the chest, from a real blow: only what lies under 160 Hz."""
    a = clip(348243, 0, secs, r, 32, 160)
    return norm(fade(a, .006, secs * .6))


# ------------------------------------------------------------ what you alone hear
TICKS = [(869107, .1, 1.0), (322414, 0.0, .8), (869107, .1, 1.14), (630593, 0.0, 1.3), (322411, .1, .75)]

def tick_(i, secs=.032):
    fsid, at, r = TICKS[i % 5]
    a = norm(band(onset(rate(cut(fsid, at, .2), r), -20), 3000, 8500)[:int(secs * SR)])
    return ex(a, secs * 1.3)

@sound(5, lufs=-17, says='you hit an enemy: a tight crisp snap of dry bone with a small meaty blow under it')
def hit(i): return shave(_hit(i), 8.5)
def _hit(i):
    r = [1.0, 1.06, .93, 1.03, .97][i]
    return fade(mix(L(tick_(i), gain=0, drive_=2.2), L(tick_(i + 1, .022), at=.004, gain=-3, drive_=2.0),
                    L(cut(348243, 0, .2), rate_=1.05 * r, hp=140, lp=1300, dur=.09, decay=.09, gain=-8, drive_=1.8, fin=.001),
                    L(clip(877025, 0, .07, 1.1 * r, 600, 6000), gain=-8, dur=.05),
                    L(clip(386228, 0, .06, 1.3 * r, 500, 2500), gain=-16, dur=.035),
                    L(cut(406494, 0, .2), pitch=4 + i % 3, hp=2600, lp=8000, dur=.05, gain=0, fout=.035, attack=5), # the clear little tick over any gun
                    secs=.11), .0003, .03)

@sound(3, lufs=-14, says='you hit an enemy hard: a big snap of bone, a wet meaty blow and a low thud')
def hit_big(i): return shave(_hit_big(i), 8)
def _hit_big(i):
    r = [1.0, .94, 1.05][i]
    return fade(mix(L(tick_(i, .05), gain=2, drive_=2.4), L(tick_(i + 2, .045), at=.012, gain=0, drive_=2.0),
                    L(cut(348243, 0, .3), rate_=.85 * r, hp=90, lp=1200, dur=.17, decay=.2, gain=-6, drive_=2.0, fin=.001),
                    L(clip(877027, 0, .14, .85 * r, 500, 6000), gain=-6, dur=.11),
                    L(clip(399183, .11, .2, .8 * r, 80, 900), gain=-6, dur=.15),
                    (weight(.18, .75), 0, -9),
                    secs=.2), .0003, .05)

def bronze(r, secs, decay, crack=0.0, hi=4500):
    """A struck bronze gong at speed `r`. `crack`: a second voice just off it, as a split bell rings."""
    n = int(secs * SR)
    a = pad(clip(473523, .82, secs, r, max(50, 70 * r), hi), n)
    if crack:
        a = a + crack * pad(clip(473523, .82, secs, r * 1.068, max(50, 70 * r), hi), n)
        a = a + .35 * pad(ex(clip(270589, .283, .25, .5 * r, 600, 5000), .2), n)
    blow = pad(ex(clip(270589, .283, .2, .42 * max(r, .6), 200, 3500), .12), n)
    return norm(norm(ex(a, decay) * np.minimum(T(secs)[:n] / .0025, 1)) + .7 * norm(blow))

def shipbell(r, secs, decay, hi=6000):
    """A ship's bell; a short decay is a hand laid on it."""
    n = int(secs * SR)
    a = pad(clip(674043, .285, secs, r, 120, hi), n)
    return norm(ex(a, decay) * np.minimum(T(secs)[:n] / .002, 1))

def bowed(r0, r1, secs, up=.4, down=1.0, lo=80, hi=3000):
    """A bowed iron tube; its speed (740 Hz at 1) moves from r0 to r1."""
    line = np.linspace(r0, r1, 100)
    a = rate(looped(src(854920, 1.2, 5.2), secs * max(r0, r1) + .6, .3), line)
    a = band(a, lo, hi)[:int(secs * SR)]
    return norm(humped(a, up, down))

def hawser(r0, r1, secs, up=.6, at=.1):
    """A thick rope taking strain (or letting go)."""
    a = rate(src(676986, at, at + secs * max(r0, r1) + .3), np.linspace(r0, r1, 100))
    return norm(humped(band(a, 140, 5000)[:int(secs * SR)], up, .8))

def timber(start, secs, r=1.0, up=.3, lo=50, hi=2500):
    """A deep wooden hull groaning: one unbroken creak."""
    return norm(humped(clip(452105, start, secs, r, lo, hi), up, .8))

@sound(1, lufs=-11, says='a kill: a dark clang of iron and a deep bronze stroke right behind it, heavy and satisfying')
def kill(i): return shave(_kill(i), 5.5)
def _kill(i):
    clang = ex(clip(270589, .283, .3, .55, 250, 5000), .3)
    x = mix(L(tick_(0, .04), gain=1, drive_=2.2),
            L(rate(clang, .8), gain=-3, fin=.001),
            (ex(pipe(156.0, .4), .45), 0, -5),
            (bronze(1.5, .46, .7), .085, 0),
            (bronze(.75, .46, .8, .5), .085, -6),
            L(cut(244983, 0, .4), hp=90, lp=1200, rate_=.8, dur=.14, gain=-6, drive_=1.6),
            L(cut(276600, .217, .4), hp=60, lp=900, rate_=.7, at=.085, dur=.3, gain=0, fin=.002, drive_=2),
            (weight(.3, .6), .085, -2), (weight(.14, .9), 0, -8), secs=.7)
    return np.tanh(norm(x) * 1.7)

def pipe(hz, secs):
    """A struck iron pipe (its ring stands at 531 Hz), tuned by tape."""
    return norm(pad(band(rate(cut(406490, 0, secs * hz / 531 + .2), hz / 531.0), max(90, hz * .6), 9000), int(secs * SR)))

@sound(4, lufs=-15, says='you are hit: a heavy blow to your own body, breath knocked out of you, cloth jolted')
def hurt(i): return shave(_hurt(i), 4)
def _hurt(i):
    fsid, at = [(276600, .217), (411693, 0), (321810, .097), (276600, .217)][i]
    r = [.82, .72, .78, .68][i]
    bs, bd, br = [(1.45, .3, 1.25), (.27, .24, 1.3), (1.5, .26, 1.35), (.26, .24, 1.15)][i]
    huff = clip(615047 if bs > 1 else 389612, bs, bd, br, 600, 3500)
    huff = huff * np.interp(np.linspace(0, 1, len(huff)), [0, .08, .45, 1], [0, 1, .6, 0])
    return mix(L(cut(348243, 0, .3), rate_=.8 + .05 * i, hp=60, lp=2200, dur=.18, gain=0, fin=.002, drive_=1.6),
               L(cut([522099, 522099, 862077, 862077][i], [.012, .02, .926, 1.739][i], .05), hp=1400, lp=8000, dur=.03, gain=-5, drive_=2, pitch=-2), # the crack of it
               L(cut(fsid, at, .4), hp=70, lp=1600, rate_=r, dur=.2, gain=-3, fin=.004, drive_=1.6),
               L(huff, at=.07, gain=-14, trim=False),
               L(cut(624478, [.76, 1.16, 1.9, 2.3][i], .24), hp=600, lp=5000, rate_=.85, dur=.17, gain=-13, fin=.008),
               (weight(.2, .65), 0, -6),
               tail=.22, wet=-24)

@sound(1, lufs=-24, says='you are burning: dry searing crackle and a hiss of embers close to your ear', loops=True)
def hurt_burn(i):
    n = 10.3
    hiss = even(band(grains(src(264827, .5, 9.5), n + .6, size=.4, seed=80), 2500, 9000), .08, .85)
    fry = even(band(grains(src(237406, 1.7, 8.2), n + .6, size=.55, seed=81), 1200, 4500), .06, .85)
    lick = even(band(grains(src(435643, .9, 6.9), n + .6, size=.7, seed=82), 500, 1800), .12, .85)
    m = len(fry)
    heat = even(band(grains(src(435643, .9, 6.9), n + .6, size=.8, seed=86), 90, 420), .25, .8)
    x = mix((heat * db(2.5 * drift(m, 87, 1.1)), 0, -12), (hiss * db(3 * drift(m, 83, 2.2)), 0, -5), (even(fry, .012, .85) * db(2 * drift(m, 84, 2.6)), 0, -3), (lick * db(2 * drift(m, 85, 2.0)), 0, -10),
            (even(band(grains(src(624478, .7, 4.8), n + .6, size=.14, seed=88), 700, 4000), .02, .8), 0, -4))
    return loop(even(np.tanh(norm(x) * 1.8), .02, .7), .6)

@sound(3, lufs=-17, says='fire bites you again: a short wet sear with a dull knock under it', window=.1)
def sear(i):
    a = band(src(237406, [2.0, 4.1, 6.3][i], [2.6, 4.7, 6.9][i]), 700, 7000); a = norm(a) * np.interp(np.arange(len(a)) / SR, [0, .006, .05, .24, .3], [0, 1, .6, .12, 0])
    b = band(src(435643, [1.2, 2.9, 4.6][i], [1.6, 3.3, 5.0][i]), 250, 2500); b = norm(b) * np.interp(np.arange(len(b)) / SR, [0, .01, .2], [0, 1, 0])
    a = bell(bell(np.tanh(a * 2), 4000, -7, .7), 1600, 3, .8)
    return mix((a, 0, 0), (b, 0, -1), L(cut(348243, 0, .3), rate_=.8, hp=70, lp=900, dur=.12, gain=1, fin=.003, drive_=2), tail=.2, wet=-22, secs=.34)

@sound(1, lufs=-20, says='your heart, slow and deep: two soft thumps', loops=True)
def low_health(i):
    period = 1.18
    n = int(period * SR); x = np.zeros(n * 4)
    for k in range(4):
        for at, g, fsid, r in ((.02, 0, 784656, 1.0), (.33, -5, 784658, 1.12)):
            th = mix(L(src(fsid), rate_=r, lp=300, gain=0, fin=.008, drive_=2.6, dur=.24),
                     L(cut(276600, .217, .3), hp=80, lp=900, rate_=.75, gain=-3, fin=.006, dur=.18, drive_=2),
                     (weight(.22, .55), 0, -6))
            j = int((k * period + at) * SR); x[j:j + len(th)] += th[:len(x) - j] * db(g + (0 if k % 2 == 0 else -.8))
    return x

@sound(1, lufs=-13, says='your great power is ready: iron bowed into a swell, then one deep warm stroke of bronze you cannot miss', window=.4)
def ult_ready(i):
    def side(d):
        draw = bowed(.25 * d, .3 * d, .42, up=.9, down=1.3)
        return mix((draw, 0, -7),
                   (bronze(1.0 * d, 1.0, 1.7), .36, 0),
                   (bronze(1.5 * d, .7, .9), .36, -5),
                   (shipbell(.4 * d, 1.0, 1.3, 3000), .365, -8), (shipbell(.6 * d, .8, .9, 3200), .47, -12), # two dark strokes over it, a fifth apart
                   L(cut(244983, 0, .7), at=.36, hp=70, lp=2000, rate_=.62 * d, dur=.7, fout=.4, gain=-6),
                   (weight(.4, .5), .36, -9), secs=1.4)
    a, b = side(1.0), side(1.006)
    return room(np.stack([a, b], 1), .9, -18, True)

@sound(1, lufs=-12, says='you have died: your body drops heavily, the air leaves you, and the world closes over like deep water', exact=1.6)
def down(i):
    def side(k):
        breath_ = clip(615047, 1.42, .75, .88, 150, 3500)
        breath_ = breath_ * np.interp(np.linspace(0, 1, len(breath_)), [0, .1, .5, 1], [0, 1, .55, 0])
        under = clip(322391, .95 + .09 * k, 1.2, .8, 40, 2500)
        under = under * np.interp(T(len(under) / SR), [0, .25, .6, 1.2], [0, 1, .8, 0])[:len(under)]
        rush = humped(clip(411617, 2.0 + .3 * k, 1.0, .8, 35, 700), .55)
        fall = mix(L(cut(348243, 0, .4), rate_=.62, hp=45, lp=2500, gain=0, dur=.35, drive_=2.0),
                   L(cut(276600, .217, .7), hp=40, lp=1800, rate_=.66, gain=-2, dur=.45, drive_=1.6),
                   L(cut(321810, .097, .4), at=.2, hp=60, lp=1500, rate_=.62, gain=-4, dur=.28),
                   L(cut(791907, 2.1 + .3 * k, .4), at=.21, hp=150, lp=1600, rate_=.8, gain=-13, dur=.3, fin=.01),
                   L(cut(624478, 1.69, .7), at=.03, hp=200, lp=3000, rate_=.8, gain=-10, dur=.5, fin=.02),
                   (weight(.5, .45), 0, -4), (weight(.3, .55), .2, -8), secs=1.6)
        x = mix((fall, 0, 0), (breath_, .16, -8), (under, .34, -5), (rush, .55, -4), secs=1.6)
        # the water closes over: the highs go, and then the middle
        muf = band(x, None, 1400, 2); deep = band(x, None, 380, 2)
        t = T(1.6)[:len(x)]
        a = np.interp(t, [0, .35, .7, 1.6], [0, 0, 1, 1]); b = np.interp(t, [0, .7, 1.25, 1.6], [0, 0, 1, 1])
        y = x * (1 - a) + muf * a * 1.2; y = y * (1 - b) + deep * b * 1.5
        return y * np.interp(t, [0, 1.15, 1.6], [1, .8, 0])
    a, b = side(0), side(1)
    return shave(room(np.stack([a, b[:len(a)]], 1), .7, -20, True, lp=2500), 3)

# ------------------------------------------------------------ the interface
@sound(1, lufs=-24, says='a soft click of wood and brass')
def click(i):
    return mix(L(cut(742277, 0, .2), rate_=.75, hp=200, lp=3500, decay=.1, dur=.08, gain=0),
               L(cut(386228, 0, .1), hp=120, lp=1200, rate_=.9, dur=.06, gain=-3),
               L(cut(406490, 0, .1), rate_=1.6, hp=1500, lp=7000, decay=.06, dur=.05, gain=-15), secs=.1)

@sound(1, lufs=-21, says='a wooden token set down on a table with a small brass ring')
def vote(i):
    return mix(L(cut(386228, 0, .3), hp=90, lp=3000, rate_=.75, dur=.14, gain=0, drive_=1.5),
               L(cut(104000, .123, .2), hp=110, lp=2500, rate_=.85, dur=.12, gain=-4),
               L(cut(406490, 0, .4), at=.045, rate_=1.5, hp=600, lp=8000, decay=.25, dur=.22, gain=-13), tail=.4, wet=-18)

@sound(1, lufs=-21, says='the dry click of an empty gun: the hammer falls on nothing')
def empty(i):
    return mix(L(cut(844168, 0, .2), hp=300, lp=8000, rate_=.85, dur=.09, gain=0),
               L(cut(881271, 0, .2), hp=90, lp=1500, dur=.09, gain=-4),
               L(cut(455921, .1, .1), hp=1500, lp=7000, rate_=.9, dur=.03, at=.006, gain=-12), secs=.16)

@sound(1, lufs=-19, says='a heavy old gun reloaded: the magazine pulled out, a new one slammed in, the slide released', exact=1.5)
def reload(i):
    low = lambda at, g, r: L(cut(881271, 0, .25), at=at, hp=70, lp=1100, rate_=r, gain=g, dur=.16, drive_=1.8)
    return mix(L(cut(455921, .1, .4), at=.02, hp=150, lp=7000, rate_=.66, gain=-4, dur=.34), low(.03, -6, .9),
               L(cut(624478, .97, .5), at=.22, hp=150, lp=3000, gain=-15, dur=.4, fin=.05),
               L(cut(674569, 1.32, .47), at=.72, hp=150, lp=8000, rate_=.66, gain=0, dur=.32), low(.724, -1, .7),
               L(cut(386228, 0, .2), at=.724, hp=80, lp=900, rate_=.7, gain=-5, dur=.12),
               L(cut(693124, 1.347, .5), at=1.13, hp=180, lp=9000, rate_=.7, gain=-1, dur=.34), low(1.135, -5, .8),
               tail=.4, wet=-20, secs=1.5)

# ------------------------------------------------------------ feet: one sound a stride, both feet
STONE = [(558472, t) for t in (1.87, 3.76, 4.71, 6.51, 7.46, 8.37, 9.29, 11.26, 12.25, 13.21, 14.09, 18.02)]
HIKE = [(521590, t) for t in (.10, .70, 1.26, 1.81, 2.40, 3.02)]
WOOD = [(852320, t) for t in (.02, .77, 3.06, 3.75, 9.96, 10.87, 11.63, 13.20, 18.27, 22.29, 23.11, 16.71)]
# each walker splashes in its own way: (recording, where, speed, band low, band high)
SPLASH = {
    'heavy': [(398039, .02, .72), (398038, .02, .7), (398039, .17, .66), (390005, .29, .7), (398032, 0.0, .72), (390005, .64, .65)],
    'boots': [(861369, .22, 1.0), (861369, .74, 1.05), (861369, 1.35, .95), (861369, 2.38, 1.0), (861369, 3.05, 1.1), (861369, 3.97, .95)],
    'wire': [(841834, 0.0, 1.25), (390005, .29, 1.35), (861369, 2.6, 1.3), (390005, .645, 1.3), (861369, 3.42, 1.25), (861369, .97, 1.4)],
    'paws': [(637948, .78, .9), (637948, 1.34, .85), (637948, 1.64, .95), (637948, 2.53, .85), (637948, 3.11, .9), (390005, .29, .9)],
    'thin': [(249911, 1.4, 1.0), (249911, 3.92, .95), (249911, 4.61, 1.05), (249911, 5.27, .9), (249911, 5.93, 1.0), (249911, 6.59, 1.1)]}
GRIT = [.18, .35, .52, .7, .88, 1.02]

def shot_of(pool, i, secs=.24):
    fsid, at = pool[i % len(pool)]; return cut(fsid, at, secs)

def lay(a, g, at=0.0, fin=.012, **kw):
    s, t = L(a, at=at, fin=fin, **kw); return (s, t, g)

def grit(i, k, secs, lo=350, hi=4000, r=1.0):
    return humped(clip(449931, GRIT[(i + 3 * k) % 6] + .02 * k, secs, r, lo, hi), .18)

def floor_of(hero, surface, i, k):
    """What the ground itself says: foot k (0, 1) of stride i. Returns layers (none for stone: the foot says it)."""
    j = i * 2 + k
    if surface == 'wood':
        # the plank answers under every walker: a hollow knock, and now and then a board giving
        g = {'heavy': 3, 'boots': 1, 'wire': -1, 'paws': -1, 'thin': 0 if k == 0 else -6}[hero]
        r = {'heavy': .68, 'boots': 1.0, 'wire': .9, 'paws': .74, 'thin': .82}[hero]
        out = [lay(shot_of(WOOD, j + 2), g, hp=80, lp=1500 if hero in ('wire', 'paws') else 2600, rate_=r, dur=.19, attack=-4, drive_=1.3)]
        if hero == 'boots': out.append((band(ex(clip(386228, 0, .09, 1.5, 450, 1600), .07), 450, 1600), .004, -4))
        if hero in ('wire', 'boots', 'heavy') and k == 0 and i % 2 == 0:
            out.append((humped(clip(218163, [8.3, 4.0, 13.1][i // 2] + .9, .2, 1.1, 300, 2500), .3), .045, -10))
        if hero in ('heavy', 'paws', 'wire', 'thin'):
            out.append((band(ex(clip(103998, .095, .14, .7 if hero in ('heavy', 'paws') else .9, 90, 900), .12), 90, 900), .008, -5))
        if hero in ('heavy', 'paws', 'thin') and k == 0 and i % 3 != 2:
            out.append((humped(clip(218163, [4.0, 8.3, 13.1][i % 3] + .2 * i, .22, 1.0, 150, 1400), .3), .03, -8 if hero == 'heavy' else -12))
        return out
    if surface == 'water':
        fsid, at, r = SPLASH[hero][(i + k * 2) % 6]
        w = clip(fsid, at, .3 if hero != 'wire' else .2, r, 250 if hero != 'heavy' else 110, 9000 if hero != 'heavy' else 5000)
        w = w * np.interp(np.linspace(0, 1, len(w)), [0, .05, .3, 1], [0, 1, .6, 0])
        out = [(w, 0.0, {'heavy': 3, 'boots': 2, 'wire': 0, 'paws': 2, 'thin': 1}[hero])]
        if hero == 'heavy': out.append((clip(322391, .29 + .1 * j % 3, .2, .9, 60, 700), 0, -3))
        return out
    return []

def stride(i, surface, hero, second=-9.0, gap=.2, wet=-22):
    """Two feet: the second much softer, and no two strides alike in pace or weight."""
    foot = FOOT[hero][0]; out = []
    gap = gap + [-.022, .014, -.008, .03, 0, -.034][i % 6]
    second = second + [0, -2, 1.5, -1, 2, -3][i % 6]
    for k, (at, g) in enumerate(((0.0, 0.0), (gap, second))):
        layers = foot(i, k)
        if surface == 'water':      # the sole under water is dull; the water speaks
            layers = [(band(a, None, 700 if hero != 'thin' else 1500), t, gg - 4) for a, t, gg in layers]
        if surface == 'wood' and hero == 'wire': layers = [(a, t, gg - 5) for a, t, gg in layers]
        if surface == 'wood' and hero == 'heavy': layers = [(a, t, gg - 3) for a, t, gg in layers]
        one = mix(*(layers + floor_of(hero, surface, i, k)))
        if surface == 'wood' and hero != 'paws': one = bell(one, 300, -4, 1.0)
        if surface == 'water' and hero == 'wire': one = bell(one, 1200, -6, .6)
        if surface != 'water': one = bell(one, 2100, -6, .8)
        one = band(one, {'heavy': 42, 'paws': 120}.get(hero, 75), 6500 if surface == 'water' else 4800, 2)
        a = int((.034 if hero in ("thin", "wire") else .022) * SR); one[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
        out.append((norm(one) * db(g), at))
    return mix(*out, tail=.3, wet=wet, lp=6000 if surface == 'water' else 3500)

def heavy_foot(i, k):
    """A very heavy boot: the body's weight first, the sole crushing wet grit."""
    r = [.64, .6, .68, .58, .66, .62][i]
    l = [lay(shot_of(STONE, i * 2 + k + [0, 3, 1, 5, 2, 4][i], .3), 0, rate_=r, hp=90, lp=2400, dur=.24, attack=-6, drive_=2.4),
         (weight(.2, [.62, .55, .7, .5, .66, .58][i]), 0, -6),
         lay(cut(276600, .217, .35), -8, rate_=r + .1, hp=60, lp=600, dur=.2, attack=-4, drive_=1.8),
         lay(shot_of(HIKE, i + k * 3, .24), -2, rate_=r + .12, hp=320, lp=3000, dur=.17, attack=-6, drive_=1.6),
         (grit(i, k, .18, 350, 4000, .72), .022, [-3, -6, -1, -4, -2, -5][i])]
    if k == 0 and i in (1, 4):
        at = {1: 1.79, 4: 3.92}[i]
        l.append(lay(cut(791907, at, .3), -13, at=.03, rate_=.75, hp=180, lp=1500, dur=.2, attack=-6, fin=.02))
    return l

def boots_foot(i, k):
    l = [lay(shot_of(STONE, i * 2 + k + 5, .26), 0, hp=110, lp=1800, rate_=[1.0, .94, 1.08, .9, 1.04, .97][i], dur=.16, attack=-6, drive_=1.4),
         lay(shot_of(HIKE, i + k * 2 + 1, .22), -4, hp=250, lp=2800, rate_=.88, dur=.14, attack=-7),
         (grit(i, k, .11, 700, 4500, 1.0), .018, -16)]
    if k == 0: l.append(lay(cut(676987, [.14, .58, .92, 1.25, 1.56, 1.96][i], .16), -11, at=.045, rate_=.55, hp=300, lp=2600, dur=.15, attack=-6, fin=.02))
    return l

def wire_foot(i, k):
    """A soft boot in grit, and something small geared inside."""
    l = [lay(shot_of(HIKE, i * 2 + k + [0, 2, 4, 1, 3, 5][i], .2), 0, rate_=[1.02, 1.1, .96, 1.15, 1.06, .92][i], hp=200, lp=2600, dur=.12, attack=-8),
         (grit(i + 2, k, .15, 600, 4200, [1.15, 1.0, 1.25, .95, 1.1, 1.05][i]), .008, -3),
         lay(shot_of(STONE, i * 2 + k + 2, .2), -10, hp=150, lp=800, rate_=1.1, dur=.09, attack=-8)]
    l = [(band(a, None, 3000), t, g) for a, t, g in l]
    if k == 0:
        at = [.144, .93, 3.577, 4.018, 4.553, 5.024][i]
        l.append(lay(cut(584880, at, .2), -15, at=.02, rate_=.62, hp=500, lp=3200, dur=.13, attack=-6, trim=True))
    return l

def paws_foot(i, k):
    """A wide soft pad: fur and leathery skin laid down. No stamp, no boom."""
    pat = lay(cut(321810, .097, .25), 1, rate_=[1.25, 1.15, 1.35, 1.2, 1.3, 1.1][i] * (1 + .04 * k), hp=170, lp=800, dur=.12, attack=-9, fin=.025)
    fur = lay(cut(624478, [.76, 1.16, 1.69, 2.13, 2.68, 4.6][i], .18), -8, rate_=.7, hp=300, lp=2200, dur=.15, attack=-6, fin=.02)
    skin = lay(cut(559079, [.55, 1.34, 3.23, 4.56, .9, 1.53][i], .16), -18, rate_=.7, hp=200, lp=1400, dur=.12, fin=.025)
    claw = lay(cut(830466, [.36, 1.69, 2.74, 3.41, 4.72, 6.82][i], .5), -17 if k == 0 else -22, at=.03, hp=2200, lp=5000, dur=.05, attack=-5, fin=.004)
    l = [pat, fur, skin, claw]
    if k == 0 and i == 3:           # it breathes now and then, not on every stride
        huff = humped(clip(389612, .26, .22, .9, 140, 1600), .4)
        l.append((huff, .03, -21))
    return l

def thin_foot(i, k):
    """One soft boot, one leg of old dull iron with a tired joint."""
    if k == 0:
        return [lay(shot_of(HIKE, i + 2, .22), 0, rate_=[.92, .86, .98, .83, .95, .89][i], hp=120, lp=1800, dur=.14, attack=-6),
                lay(shot_of(STONE, i + 9, .22), -7, lp=600, dur=.12),
                lay(cut(624478, [.76, 1.16, 1.69, 2.13, 2.68, 4.6][i], .18), -16, at=.02, hp=300, lp=2200, dur=.12)]
    r = [1.0, .92, 1.1, .86, 1.05, .96][i]
    return [lay(cut(669693, [.072, .987][i % 2], .3), 3, rate_=1.5 * r, hp=90, lp=2200, dur=.17, drive_=1.6, fin=.004),
            lay(cut(638613, 0, .3), 1, rate_=1.15 * r, hp=120, lp=1800, dur=.14, fin=.004),
            (ex(pipe(265.0 * r, .18), .07), .002, -12),
            lay(cut(270589, .283, .2), -2, rate_=.62 * r, hp=1400, lp=4200, decay=.07, dur=.055, fin=.001),
            lay(cut(791907, [1.06, 2.1, .5, 3.92, 1.79, 4.28][i], .14), -8, at=.035, rate_=1.1, hp=900, lp=4000, dur=.1, fin=.008),
            lay(grit(i, k, .12, 500, 3000, .8), -10, at=.02),
            lay(cut(791907, [.5, 2.1, 4.28, 1.79, 3.92, 1.06][i], .1), -16, at=.01, rate_=1.3, hp=500, lp=2800, dur=.07),
            (weight(.1, 1.0), 0, -7)]

FOOT = {'heavy': (heavy_foot, 'a very big armoured person: a heavy boot crushing wet grit, the whole weight behind it', -8.0, .21),
        'boots': (boots_foot, 'light leather boots and a creak of rope', -9.0, .19),
        'wire': (wire_foot, 'a soft boot in grit with a faint turn of small gears', -9.0, .19),
        'paws': (paws_foot, 'big soft padded paws of a burrowing beast, a breath', -8.0, .2),
        'thin': (thin_foot, 'a tall thin old machine: one soft boot, then one dull metal leg', -6.0, .22)}
GROUND = {'stone': 'on stone', 'wood': 'on wooden planks', 'water': 'in shallow water'}

def make_step(hero, surface):
    _, says, second, gap = FOOT[hero]
    def f(i): return stride(i, surface, hero, second, gap)
    f.__name__ = f'step_{hero}_{surface}'
    sound(6, lufs=-22, says=f'one walking stride (two feet) of {says}, {GROUND[surface]}')(f)

def make_land(hero):
    says = FOOT[hero][1]
    def f(i):
        a = stride(i, 'stone', hero, -3.0, .05, wet=-18); b = stride(i + 3, 'stone', hero, -5.0, .08, wet=-18)
        extra = [L(cut(624478, [1.69, 2.13, 4.6][i], .3), at=.02, hp=200, lp=2800, fin=.01, dur=.22, gain=-13)]
        if hero == 'heavy':
            extra += [(weight(.4, [.5, .45, .55][i]), .004, 1),
                      L(cut(348243, 0, .4), at=.006, rate_=.6, hp=45, lp=900, gain=-1, dur=.3, drive_=2.0, fin=.004),
                      L(cut(791907, [.5, 2.1, 4.28][i], .4), at=.05, rate_=.7, hp=150, lp=1600, dur=.3, gain=-13, fin=.02),
                      (grit(i, 0, .35, 250, 3000, .65), .03, -9)]
        elif hero == 'paws':
            huff = humped(clip(389612, .26, .3, .85, 140, 1600), .3)
            extra += [L(cut(321810, .097, .4), rate_=.85, hp=110, lp=900, gain=-2, dur=.24, attack=-6, fin=.015),
                      (huff, .012, -15),
                      L(cut(830466, [.36, 2.74, 4.72][i], .4), at=.03, hp=1800, lp=5000, gain=-12, dur=.16)]
        elif hero == 'thin':
            extra += [(weight(.2, .8), .004, -7), L(cut(421136, .045, .3), at=.05, rate_=.66, hp=150, lp=2500, dur=.2, gain=-5, attack=-4)]
        else:
            extra += [(weight(.2, .8), .004, -8 if hero == 'boots' else -11)]
            if hero == 'wire': extra.append(L(cut(624478, 1.16, .3), hp=200, lp=1800, rate_=.75, dur=.2, gain=-7, fin=.012))
        x = mix((a, 0, 0 if hero != 'paws' else -2), (b, .012, -3), *extra, tail=.5, wet=-18, lp=3500)
        return shave(x, 3) if hero == 'heavy' else x
    f.__name__ = f'land_{hero}'
    sound(3, lufs=-17 if hero == 'heavy' else -20 if hero == 'paws' else -19, says=f'landing after a jump: {says}')(f)

for hero in FOOT:
    for surface in GROUND: make_step(hero, surface)
    make_land(hero)

@sound(3, lufs=-23, says='someone pushing off into a jump: a scuff of the boot, cloth and leather')
def jump(i):
    return mix((weight(.14, 1.1), 0, -4), L(cut(276600, .217, .3), hp=100, lp=300, dur=.12, gain=-4, fin=.008),
               L(grit(i, 0, .2, 200, 1500, .8), gain=-3, dur=.15, fin=.025),
               L(shot_of(STONE, i + 4, .24), lp=800, rate_=.85, dur=.14, fin=.006, gain=-1, drive_=1.6),
               L(cut(624478, [.76, 1.16, 1.9][i], .35), at=.015, hp=200, lp=3000, dur=.26, fin=.03, gain=-3),
               L(cut(559079, [.9, 1.53, 3.62][i], .2), at=.02, hp=200, lp=2500, rate_=.75, dur=.16, fin=.01, gain=-8),
               tail=.3, wet=-22)

# ------------------------------------------------------------ the cart and the point
def stretch(fsid, a, b, secs, seed, lo, hi, r=1.0):
    """The recording itself, running on, so that it keeps the grain of real wheels: joins well apart."""
    x = looped(rate(src(fsid, a, b), r), secs + 6, 1.2)
    k = int(rng('stretch', seed).uniform(0, 5) * SR)
    return norm(even(band(x[k:k + int(secs * SR)], lo, hi), .8, .7))

def bed_of(fsid, a, b, secs, seed, lo, hi, r=1.0, size=.45):
    g = grains(rate(src(fsid, a, b), r), secs, size=size, over=4, seed=seed, cents=8)
    return even(band(g, lo, hi), .35, .85)

@sound(1, lufs=-26, says='a very heavy wooden cart on iron-bound wheels rolling slowly over wet stone: grinding grit, a deep groan of timber', loops=True)
def cart_loop(i):
    n = 17.2
    wagon = stretch(437092, 9.0, 49.0, n, 112, 110, 3200, .78)
    heavy = stretch(675230, .3, 6.6, n, 111, 60, 900, .62)
    stone = bed_of(844329, 2.6, 9.0, n, 119, 180, 1500, .9, .3)
    crunch = norm(even(band(grains(src(449931, .1, 1.5), n, size=.16, over=4, seed=120, cents=60), 700, 5000), .05, .8))
    m = len(wagon)
    # the rim bites, grinds and frees itself, never at a steady pace
    bite = db(drift(m, 123, 1.7, 3.5))
    x = mix((wagon * db(drift(m, 115, .8, 1.5)), 0, 0), (heavy * db(drift(m, 116, .5, 1.5)), 0, -7),
            (stone * bite, 0, -6), (crunch * bite * db(drift(m, 117, 2.9, 3.0)), 0, -5))
    x = bell(even(band(x, 55, 5000), .12, .7), 260, -4, .7)
    # the loaded axle groans, long and low, at odd times
    for at, a, secs, r, g in ((2.1, 1.0, 2.2, .7, -5), (7.9, 4.2, 2.0, .62, -7), (12.6, 13.5, 2.1, .75, -6)):
        c = humped(clip(675493, a, secs, r, 60, 900), .45)
        j = int(at * SR); c = c[:len(x) - j]; x[j:j + len(c)] += norm(c) * np.abs(x).max() * db(g)
    # nothing may knock or tick: each register is levelled by itself
    x = sum(even(band(x, lo, hi), win, .85) for lo, hi, win in ((None, 250, .045), (250, 2000, .07), (2000, None, .02)))
    return loop(x, 1.4)

CREAKS = [(675493, .8, 2.3, .95), (675493, 3.0, 2.4, .85), (675493, 5.5, 2.1, 1.05), (675493, 13.4, 2.5, .9), (441041, 2.0, 2.2, 1.0)]

@sound(5, lufs=-22, says='one long unbroken groan of strained timber under a great weight')
def cart_creak(i):
    fsid, at, secs, r = CREAKS[i]
    c = humped(clip(fsid, at, secs, r, 80, 4000), .4, .8)
    under = humped(clip(fsid, at, secs, r * .5, 45, 500), .5)
    return mix((c, 0, 0), (under, 0, -9), tail=.8, wet=-18)

@sound(1, lufs=-21, says='a huge loaded cart grinding to a halt: iron rims scraping wet stone, one deep timber groan settling dead')
def cart_stop(i):
    t = np.linspace(0, 1, 100)
    skid = rate(src(844329, 2.6, 5.2), .95 - .45 * t)
    skid = band(skid, 90, 3500)[:int(1.6 * SR)]; skid = skid * np.interp(T(len(skid) / SR), [0, .1, 1.0, 1.55], [.3, 1, .7, 0])[:len(skid)]
    roll = rate(src(437092, 14.0, 17.0), .85 - .55 * t)[:int(1.4 * SR)]
    roll = band(roll, 80, 2500); roll = roll * np.interp(T(len(roll) / SR), [0, .1, .9, 1.4], [.6, 1, .5, 0])[:len(roll)]
    scrape = rate(grit(2, 0, 1.2, 800, 5000, .6), 1.0 - .35 * t)
    groan = humped(clip(675493, 3.4, 1.7, .66, 45, 1500), .35)
    return mix((skid, 0, 0), (roll, 0, -3), (scrape, .05, -7), (groan, .7, 0),
               (weight(.5, .45), 1.25, -5), tail=1.0, wet=-16, secs=2.5)

@sound(1, lufs=-21, says='a huge loaded cart breaking free: chain and rope drawn taut, oak groaning under the load, iron wheels biting wet stone')
def cart_go(i):
    t = np.linspace(0, 1, 100)
    chain = rate(src(791907, .5, 1.8), .65 + .2 * t)[:int(.8 * SR)]
    chain = band(chain, 200, 3500); chain = chain * np.interp(T(len(chain) / SR), [0, .1, .55, .8], [.3, 1, .7, 0])[:len(chain)]
    pull = hawser(.36, .55, .9, .7, .1)
    groan = humped(clip(675493, 1.2, 1.5, .8, 60, 2000), .55)
    bite = rate(src(844329, 5.5, 8.5), .55 + .4 * t)[:int(1.5 * SR)]
    bite = band(bite, 90, 3000); bite = bite * np.interp(T(len(bite) / SR), [0, .15, 1.0, 1.5], [0, 1, .8, 0])[:len(bite)]
    roll = rate(src(437092, 20.0, 23.0), .5 + .35 * t)[:int(1.6 * SR)]
    roll = band(roll, 90, 3200); roll = roll * np.interp(T(len(roll) / SR), [0, .5, 1.2, 1.6], [0, 1, .85, 0])[:len(roll)]
    return mix((chain, 0, -4), (pull, 0, -9), (groan, .1, -4), L(cut(558254, .1, .5), at=.55, hp=45, lp=160, dur=.4, gain=-2, fin=.02),
               (weight(.4, .5), .6, -5), (bite, .6, -3), (roll, .7, 0),
               (grit(4, 0, 1.0, 800, 5000, .55), .85, -10), tail=1.0, wet=-16, secs=2.5)

@sound(1, lufs=-27, says='something enormous waking: a deep slow breathing drone of bowed iron and bronze', loops=True)
def capture_loop(i):
    n = 14.6
    N = int(n * SR); t = np.arange(N) / SR
    gong = even(band(grains(src(473523, 1.2, 9.0), n, size=1.2, over=4, seed=130, cents=4), 45, 700), .4, .75)
    iron_ = even(band(grains(rate(src(854920, 1.2, 5.2), .25), n, size=1.1, over=4, seed=131, cents=4), 90, 1200), .4, .75)
    low_iron = even(band(grains(rate(src(854925, 1.2, 8.0), .125), n, size=1.3, over=4, seed=132, cents=4), 45, 500), .4, .75)
    bowl = even(band(grains(rate(src(616335, 1.0, 9.0), 185 / 155.0), n, size=1.1, over=4, seed=141, cents=3), 90, 900), .4, .7)
    deep = bed_of(524307, 2.5, 20.0, n, 142, 40, 350, .8, .6)
    breath = even(band(grains(src(195878, 1.0, 29.0), n, size=.5, seed=143), 300, 1500), .4, .8)
    # it breathes: a slow swell, five times a loop, never quite the same
    ph = 2 * np.pi * (5 * t / (n - 1.4)) + .5 * drift(N, 144, .3)
    b = .5 - .5 * np.cos(ph)
    x = mix((gong * (.7 + .3 * b), 0, 0), (low_iron * (.72 + .28 * b), 0, -4), (iron_ * (.5 + .5 * b), 0, -9),
            (bowl * (.7 + .3 * b), 0, -10), (deep, 0, -7), (breath * (.15 + .85 * b ** 1.5), 0, -12))
    return loop(x, 1.4)

@sound(1, lufs=-18, says='one deep toll of cracked bronze and timber: the point is filling')
def capture_step(i):
    return mix((bronze(.72, 2.0, 2.0, .45, 3000), 0, 0),
               (shipbell(.25, 1.6, 1.0, 2200), .004, -12),
               L(cut(244983, 0, 1.0), hp=60, lp=2000, rate_=.55, gain=-4, dur=1.2, fout=.6),
               L(cut(386228, 0, .4), hp=90, lp=1500, rate_=.55, gain=-5, dur=.35, attack=-2),
               (timber(1.0, 1.2, .9, .2, 40, 500), .05, -12),
               (weight(.5, .5), 0, -8),
               tail=1.6, wet=-12, secs=2.2)

# ------------------------------------------------------------ the drowned city
def placed(a, pan):
    return np.stack([a * np.cos((pan + 1) * np.pi / 4), a * np.sin((pan + 1) * np.pi / 4)], 1)

@sound(1, lufs=-36, says='a drowned stone city: water lapping on stone, wind in ruins, old iron and timber creaking far off, something huge settling', loops=True)
def ambient(i):
    n = 62.0; N = int(n * SR); out = np.zeros((N, 2))
    for ch in (0, 1):
        wind = even(band(grains(src(516040, 3.0, 45.0), n, size=2.2, over=4, seed=150 + ch, cents=10), 90, 1400), 1.2, .7)
        lap = even(band(grains(src(195878, 1.0, 29.0), n, size=2.4, over=4, seed=170 + ch, cents=8), 220, 4500), 1.5, .35)
        wall = even(band(grains(src(851906, .3, 14.4), n, size=2.6, over=4, seed=180 + ch, cents=8), 250, 4000), 1.5, .35)
        high = even(band(grains(src(527281, 3.0, 42.0), n, size=1.8, over=4, seed=155 + ch, cents=10), 500, 2500), 1.5, .8)
        out[:, ch] = (norm(band(wind, None, 1000)) * db(-5 + drift(N, 151 + ch, .12, 5)) + norm(lap) * db(-7 + drift(N, 171 + ch, .17, 4)) +
                      norm(wall) * db(-11 + drift(N, 181 + ch, .11, 6)) + norm(high) * db(-16 + drift(N, 156 + ch, .1, 6)))
    out = norm(out)
    def far(a, at, g, pan, t60=2.6, lp=2500, wet=-3):
        w = room(a, t60, wet, False, hp=60, lp=lp)
        w = norm(w) * db(g); j = int(at * SR); w = w[:N - j]
        out[j:j + len(w)] += placed(w, pan)
    def creak(fsid, a, secs, r, lo=90, hi=3500):
        return humped(clip(fsid, a, secs, r, lo, hi), .35, .7)
    # old iron and timber, never at an even pace
    far(creak(452105, .34, 2.4, 1.3), 2.6, -5, -.6)
    far(creak(172407, .35, 3.6, .55, 90, 1100), 9.9, -18, .7)
    far(creak(455756, 3.56, 1.6, .8), 13.1, -8, .35)
    far(creak(496836, 1.7, 3.0, .85), 21.7, -8, -.75)
    far(creak(455756, 19.05, 1.4, .75), 29.8, -10, .8)
    far(creak(556714, .4, 2.6, .75), 36.9, -7, -.3)
    far(creak(452105, 15.9, 2.6, 1.2), 39.1, -9, .55)
    far(creak(172407, .35, 2.4, .5), 49.4, -10, -.65)
    far(creak(455756, 36.3, 1.5, .7), 55.6, -8, .15)
    far(creak(496836, .42, .9, .7), 57.9, -13, .6)
    # something enormous settling, very far
    far(fade(src(581124, .55, 3.4), .25, 1.4), 6.4, -5, -.3, 2.8, 900, -3)
    far(fade(rate(src(879283, .0, 3.6), .9), .05, 1.6), 33.0, -6, .25, 2.8, 900, -3)
    far(fade(rate(src(172407, .4, 4.0), .27), .9, 2.5), 45.2, -12, -.35, 3.5, 900, -3)
    # a slap of water in a hollow
    for at, g, pan, k in [(5.3, -8, .6, .69), (17.4, -10, -.5, 2.29), (25.9, -7, .2, 3.31), (43.0, -9, -.7, 1.1), (52.2, -8, .75, 2.01)]:
        far(humped(clip(851906, k, .7, .8, 200, 4000), .2), at, g, pan, 1.6, 4000, -9)
    for at, g, pan, k in [(3.9, -16, .7, 1.926), (15.8, -18, -.8, 3.607), (27.4, -17, .35, 5.188), (40.9, -19, -.2, 2.633), (54.0, -17, .8, 4.9)]:
        far(fade(src(234554, k, k + .18), .002, .08), at, g, pan, 2.2, 6000, -5)
    return loop(out, 2.0)


# ------------------------------------------------------------ the count: wood and bronze, one family
def wood(r=1.0, i=0, secs=.3, hi=3000):
    fsid, at = [(386228, 0), (103998, .095), (104000, .123)][i % 3]
    return band(rate(cut(fsid, at, secs * r + .05), r), 80, hi)[:int(secs * SR)]

def iron(hz, secs=.6, decay=.5):
    """A small iron pipe struck."""
    a = ex(pipe(hz, secs), decay) * np.minimum(T(secs) / .0015, 1)
    s = fade(band(cut(270589, .283, .06), 1500, 8000), .0005, .03)
    return mix((a, 0, 0), (s, 0, -12))

@sound(1, lufs=-28, says='a very soft tap on wood')
def count_tick(i):
    return mix(L(cut(742277, 0, .3), rate_=.6, hp=200, lp=2600, decay=.14, dur=.13, gain=0, fin=.002),
               L(wood(.9, 0, .1), lp=1200, dur=.07, gain=-4), secs=.16)

@sound(1, lufs=-23, says='a firm knock on wood over a low bronze murmur: time is getting short')
def count_near(i):
    stir = norm(humped(clip(791907, 2.1, .22, .9, 300, 3500), .85))
    return mix((stir, 0, -7), L(cut(742277, 0, .3), at=.16, rate_=.62, hp=150, lp=3000, decay=.16, dur=.16, gain=0),
               L(wood(.7, 1, .2), at=.16, dur=.14, gain=-3), (bronze(.8, .7, .6), .162, -5), (weight(.2, .6), .16, -11), tail=.5, wet=-17)

def count_n(n):
    # each stroke a clear step up, harder and brighter than the one before
    r = {3: .9, 2: 1.2, 1: 1.6}[n]; k = 3 - n
    return mix(L(wood(.6 + .12 * k, 2, .3, 2500 + 1200 * k), dur=.22, gain=-1, drive_=1.5),
               L(cut(742277, 0, .3), rate_=.62 + .17 * k, hp=200, lp=3000 + 1500 * k, decay=.2, dur=.2, gain=-7 + 2 * k),
               (bronze(r, .75, .75 - .12 * k, .3 * (k == 2), 3000 + 1500 * k), .002, -1),
               (iron(262 * r / .9, .5, .4), .002, -13 + 3 * k),
               (weight(.25, .6), 0, -8 + 1.5 * k), tail=.7, wet=-15)

@sound(1, lufs=-19, says='three: a wooden knock and a low stroke of bronze')
def count_3(i): return count_n(3)
@sound(1, lufs=-19, says='two: the same stroke, clearly higher and harder')
def count_2(i): return count_n(2)
@sound(1, lufs=-18, says='one: higher again, bright and tense')
def count_1(i): return count_n(1)

@sound(1, lufs=-15, says='the doors open: an iron catch knocked free, a great weight dropping, chain running and heavy wood booming')
def count_go(i):
    run = src(611673, 9.4, 11.0)
    return mix(L(cut(213124, .53, .8), hp=100, lp=6000, rate_=.85, gain=-1, dur=.35),
               (iron(392, 1.0, .8), .0, -9),
               L(run, at=.06, hp=250, lp=7000, rate_=.8, gain=-5, dur=1.0, fin=.02, fout=.6),
               L(src(636877, .04, 1.9), at=.16, lp=1500, rate_=1.1, gain=-2, dur=1.4, fout=.7),
               L(wood(.45, 0, .7, 1500), at=.16, dur=.6, gain=-2, drive_=1.8),
               (weight(.7, .4), .16, -2),
               L(src(438357, 43.33, 44.3), at=.25, hp=150, lp=2500, rate_=.7, gain=-13, dur=1.1, fin=.1, fout=.5, trim=False),
               tail=1.4, wet=-13, secs=2.2)

@sound(1, lufs=-17, says='the round is over: an iron bar drops home and a heavy block of wood shuts')
def count_end(i):
    return mix(L(cut(213124, .53, 1.2), hp=80, lp=4500, rate_=.72, gain=0, dur=.6),
               L(wood(.5, 1, .5, 1800), at=.11, dur=.4, gain=-1, drive_=1.6),
               (iron(196, 1.2, 1.1), .11, -10), (bronze(.55, 1.6, 1.7, 0, 2500), .11, -4),
               (weight(.45, .5), .11, -4), tail=1.3, wet=-13, secs=2.0)

@sound(1, lufs=-20, says='you are back: two small dull knocks of wood, muffled')
def count_back(i):
    return mix(L(wood(.8, 0, .2, 1400), dur=.11, gain=-3, fin=.003), L(wood(.62, 1, .2, 1200), at=.13, dur=.15, gain=0, fin=.003),
               (weight(.16, .7), .13, -8), tail=.5, wet=-13, secs=.7)


# ------------------------------------------------------------ the calls
def make_way(a, at=.46, over=.09):
    """A voice comes half a second in: from then on nothing lives between 300 Hz and 3 kHz."""
    lo = band(a, None, 260, 6); hi = band(a, 3600, None, 6); thin = lo + hi * db(-4)
    n = len(a); k = np.clip((np.arange(n) / SR - at) / over, 0, 1)
    k = k if a.ndim == 1 else k[:, None]
    return a * (1 - k) + thin * k

def thud(r=.5, secs=.5): return band(rate(cut(276600, .217, secs * r + .1), r), 45, 900)[:int(secs * SR)]
def boom(r=1.0, secs=1.6): return band(rate(src(636877, .04, 1.9), r), 35, 2500)[:int(secs * SR)]

def horn(hz0, hz1, secs, bend=1.0, up=.12, fsid=328541, own=176.0):
    """The one great horn, only for the end of a match. Its note is bent from hz0 to hz1."""
    a = src(fsid, .3, 4.2)
    a = looped(a, secs * max(hz0, hz1) / own + .5, .3)
    n = int(secs * 100); u = np.clip(np.arange(n) / 100 / bend, 0, 1); line = (hz0 + (hz1 - hz0) * (.5 - .5 * np.cos(np.pi * u))) / own
    x = rate(a, line)[:int(secs * SR)]
    t = np.arange(len(x)) / SR
    return norm(band(x, 45, 2600)) * np.minimum(t / up, 1) * np.minimum((len(x) / SR - t) / (secs * .45), 1) ** 1.3

# Ours: a rope drawn up, bronze and the ship's bell climbing, iron bowed upward. Theirs: split bronze choked or
# falling, the hull groaning, iron bowed down.
@sound(1, lufs=-15, says='we took the point: rope drawn taut, a bronze stroke and a higher one with the ship\'s bell, iron bowed upward')
def captured_us(i):
    a = mix((hawser(.45, .75, .3, .85), 0, -9),
            (bronze(1.0, 1.8, 1.8), 0, -1), (bronze(1.5, 1.6, 1.5), .19, 0),
            (shipbell(.5, 1.4, 1.3), .19, -6),
            (bowed(.25, .375, 1.6, .7, 1.0), .05, -8), (weight(.5, .55), 0, -7),
            (horn(98, 147, 1.6, .7, .2), .19, -11), (humped(clip(386228, 0, .4, .6, 60, 900), .1), .19, -8),
            tail=1.0, wet=-15, secs=1.9)
    return make_way(a, .48)

@sound(1, lufs=-15, says='they took the point: a split bronze bell struck and choked, the hull groaning, iron sagging downward')
def captured_them(i):
    a = mix((bronze(.9, .9, .55, .8), 0, 0), (bronze(.6, 1.6, 1.5, .8), .26, -1),
            (iron(233, .5, .35), 0, -10), (iron(247, .5, .35), 0, -11),
            (timber(9.98, 1.5, .8, .2, 45, 900), .12, -6),
            (bowed(.3, .17, 1.6, .2, .8, 60, 1500), .1, -9), (weight(.5, .5), .26, -6),
            L(cut(558254, .1, .5), at=.26, hp=40, lp=700, rate_=.8, dur=.4, gain=-5), L(cut(616295, .06, .4), at=.26, rate_=.6, hp=60, lp=1500, dur=.35, gain=-6),
            (humped(clip(615047, .25, .8, .8, 250, 2500), .35), .3, -14),
            tail=1.2, wet=-15, secs=1.9)
    return make_way(a, .5)

@sound(1, lufs=-15, says='they have begun to take it: an iron lock thrown over, a dark horn sagging, a low split bronze', window=.4)
def claim(i):
    return mix(L(cut(558254, .1, .5), hp=50, lp=1600, rate_=.8, dur=.4, gain=1, drive_=2), (iron(150, .5, .4), 0, -9), (bronze(.5, 1.2, 1.0, .7, 2600), .02, -2),
               L(cut(558254, .1, .5), at=.2, hp=50, lp=1200, rate_=.62, dur=.4, gain=0, drive_=2), (weight(.4, .55), .2, -4),
               (horn(110, 82, 1.1, .8, .06), .06, -4), (timber(9.98, .9, .8, .15, 60, 900), .1, -9), tail=.8, wet=-15, secs=1.4)

@sound(1, lufs=-15, says='we have stolen the point: a hawser hauled in fast and the ship\'s bell struck twice, high and urgent')
def stolen_us(i):
    a = mix((hawser(.6, 1.2, .24, .5, .9), 0, -5), L(wood(.6, 0, .3, 2000), dur=.14, gain=-6),
            (shipbell(.5, .5, .35, 2200), .13, -7), (shipbell(.55, 1.2, 1.2, 2500), .27, -6),
            (bronze(1.0, 1.2, 1.1, 0, 2500), .13, -1), (bronze(1.5, 1.2, 1.1, 0, 3000), .27, 0),
            (bowed(.375, .5, 1.1, .6, 1.0), .13, -11), (bronze(.67, 1.3, 1.2), .27, -6), L(wood(.8, 1, .3), at=.13, dur=.18, gain=-9), (weight(.3, .7), .13, -9),
            tail=.9, wet=-16, secs=1.6)
    return make_way(a, .5)

@sound(1, lufs=-15, says='they have stolen the point: split bronze struck twice going down and a rope running out')
def stolen_them(i):
    a = mix((bronze(1.35, .6, .35, .8), 0, -2), (bronze(.9, 1.5, 1.2, .8), .17, 0), (iron(311, .4, .25), 0, -8),
            (hawser(1.0, .4, .8, .15, 1.6), .18, -6),
            (bowed(.45, .2, 1.3, .15, .9, 70, 1800), .12, -9), (weight(.4, .55), .17, -7),
            (bronze(.45, 1.4, 1.3, 0, 1500), .17, -6), (horn(110, 73, 1.4, 1.0, .05), .15, -12),
            tail=1.0, wet=-15, secs=1.65)
    return make_way(bell(a, 320, -5, .9), .48)

@sound(1, lufs=-15, says='the tunnels open: a stone slab grinding aside and dropping, a hollow bronze toll answering from below')
def tunnels(i):
    grind = band(rate(src(844329, 7.4, 9.4), 1.0), 60, 3000)[:int(1.3 * SR)]
    grind = grind * np.interp(T(len(grind) / SR), [0, .12, .95, 1.3], [.3, 1, .8, 0])[:len(grind)]
    toll = room(bronze(.62, 1.6, 1.6, .25, 2500), 2.0, -6)
    grind = band(grind, 110, None)
    a = mix(L(cut(637583, 1.65, .5), hp=150, lp=4000, rate_=.7, gain=-9, dur=.35, fin=.01),
            (grind, 0, 0), (toll, .18, -3),
            L(cut(791907, 1.79, .9), at=.05, rate_=.8, hp=500, lp=6000, dur=.8, gain=-8, fin=.02),
            (grit(3, 0, 1.0, 1200, 6000, .6), .05, -10),
            L(cut(558254, .1, .6), at=1.05, hp=40, lp=1200, rate_=.9, gain=-2, dur=.5),
            (bronze(.5, 1.0, .9, 0, 1800), 1.07, -7), (weight(.6, .45), 1.07, -5), tail=1.2, wet=-13, secs=2.1)
    return make_way(a, .5)

@sound(1, lufs=-15, says='round won: three bronze strokes climbing, short short long, the ship\'s bell ringing out over bowed iron')
def round_won(i):
    a = mix((bronze(.9, .5, .4), 0, -4), (bronze(1.125, .5, .4), .13, -3), (bronze(1.35, 1.9, 2.0), .27, 0),
            (shipbell(.45, 1.7, 1.8), .275, -5),
            L(wood(.6, 0, .4, 2200), dur=.2, gain=-8), L(wood(.7, 0, .4, 2200), at=.13, dur=.2, gain=-8),
            L(cut(244983, 0, .8), at=.27, rate_=.9, hp=70, lp=2000, gain=-7, dur=.8, fout=.4),
            (bowed(.3, .45, 1.7, .6, 1.0), .27, -10), (weight(.5, .55), .27, -6),
            (horn(110, 147, 1.9, .8, .25), .2, -6), (bronze(.675, 1.8, 2.0), .27, -6), tail=1.1, wet=-14, secs=2.1)
    return make_way(a, .5)

@sound(1, lufs=-15, says='round lost: the ship\'s bell tolling twice, low and heavy, as a deep horn sinks under it')
def round_lost(i):
    a = mix((shipbell(.26, 1.0, .8, 2000), 0, -1), (bronze(.6, .8, .5, .6, 2000), 0, -5),
            (shipbell(.2, 1.9, 2.0, 1600), .34, 0), (bronze(.45, 1.8, 1.8, .6, 1500), .34, -5),
            (horn(110, 62, 2.0, 1.4, .1), .05, -5), (horn(82, 46, 2.0, 1.4, .15), .1, -8),
            (weight(.5, .5), .34, -5), tail=1.3, wet=-14, secs=2.2)
    return make_way(a, .5)

@sound(1, lufs=-16, says='nobody won the round: two iron pipes struck together, level and hollow, ringing away into an empty hall')
def round_none(i):
    n = int(1.9 * SR)
    pipes = norm(ex(pipe(196.0, 1.9), 2.0) + .8 * ex(pipe(277.0, 1.9), 1.6))
    drift_ = norm(humped(clip(496836, 1.8, 1.7, .6, 80, 1200), .5))
    a = mix((pipes, 0, 0), L(wood(.45, 0, .6, 1500), dur=.4, gain=-4), L(cut(669693, .072, .5), hp=60, lp=1500, dur=.4, gain=-5),
            (drift_, .2, -11), (weight(.4, .55), 0, -8), tail=2.0, wet=-7, secs=1.9)
    return make_way(a, .5)

@sound(1, lufs=-14, says='the match is won: bronze climbing, the ship\'s bell pealing and a deep horn swelling upward')
def match_won(i):
    a = mix((bronze(.675, 3.3, 3.8), 0, 0), (bronze(1.35, 3.0, 3.5), .3, -4), (weight(1.2, .35), 0, -1),
            (humped(clip(348243, 0, 1.6, .3, 40, 110), .25), 0, -6),
            (shipbell(.45, 2.0, 2.0), .3, -5), (shipbell(.6, 1.6, 1.6), .95, -9), (shipbell(.45, 1.8, 2.0), 1.6, -10),
            (horn(98, 147, 3.0, .9, .25), .1, 0), (horn(73.4, 98, 2.9, .9, .35), .15, -3), (horn(147, 220, 2.6, 1.2, .5), .45, -7),
            (bronze(.45, 3.0, 3.5), .02, -4), (bronze(1.0, 2.4, 3.0), .9, -7),
            (bowed(.3, .45, 2.6, .6, 1.0), .5, -10), (boom(1.47, 2.6), .3, -9), (weight(.7, .5), .3, -5),
            tail=1.6, wet=-13, secs=3.3)
    return make_way(a, .5)

@sound(1, lufs=-14, says='the match is lost: a split bell tolls twice, lower the second time, as a horn and bowed iron sink away')
def match_lost(i):
    a = mix((bronze(.75, 1.6, 1.4, .8), 0, 0), (bronze(.5, 2.4, 2.6, .8), .9, -1), (iron(247, .7, .6), 0, -11),
            (horn(117, 55, 3.2, 2.2, .08), .05, -5), (horn(124, 58, 3.1, 2.2, .12), .07, -10),
            (bowed(.3, .14, 2.8, .2, .9, 50, 1400), .3, -9), (timber(1.0, 2.0, .7, .3, 35, 600), 1.0, -9),
            (weight(.6, .5), 0, -5), (weight(.9, .4), .9, -5),
            (horn(73.4, 55, 1.9, .8, .3), 1.5, -4), (horn(87, 65.4, 1.8, .8, .35), 1.55, -8), tail=1.8, wet=-13, secs=3.4)
    return make_way(a, .5)


# ------------------------------------------------------------ the fallen pistol bearer and the pistol
@sound(1, lufs=-17, says='a person with a pistol falling dead: the body hits the ground, cloth, the gun clatters away')
def fall_gun(i):
    return mix(L(cut(276600, .217, .6), hp=50, lp=1600, rate_=.66, gain=0, dur=.45, drive_=2.0),
               L(cut(624478, 1.69, .9), at=.01, hp=150, lp=3500, gain=-6, dur=.65, fin=.02),
               (weight(.35, .55), 0, -1), L(cut(348243, 0, .4), rate_=.55, hp=40, lp=600, dur=.3, gain=-1, drive_=1.8, fin=.003),
               L(cut(321810, .097, .35), at=.21, hp=60, lp=1600, rate_=.62, gain=-3, dur=.25, drive_=1.5),
               (grit(1, 0, .4, 400, 3500, .7), .25, -12),
               L(cut(455921, .1, .4), at=.42, hp=400, lp=7000, rate_=.6, gain=-13, dur=.3),
               tail=.8, wet=-15)

SHOTS = [(828786, .0), (427592, .12), (159703, .025), (828786, .0)]

def pistol(i, far=False):
    fsid, at = SHOTS[i % 4]
    return cut(fsid, at, 1.2), [.88, .86, .9, .83][i % 4]

@sound(4, lufs=-13, says='your own pistol firing once')
def shot(i): return shave(_shot(i), 3.5)
def _shot(i):
    a, r = pistol(i)
    r *= [1.0, 1.07, .93, 1.03][i]
    return mix(L(cut(348243, 0, .3), rate_=1.0 + .06 * i, hp=100, lp=300, dur=.14, gain=-4, drive_=1.8),
               L(cut(455921, .1, .2), at=.004, hp=900, lp=6000, rate_=.8, gain=-9, dur=.07),
               L(a, rate_=r, hp=110, lp=12000, dur=.6, gain=0, fout=.4, attack=2),
               L(a, rate_=r * .7, hp=90, lp=900, dur=.2, gain=-4, drive_=2.0),
               (weight(.16, .9), 0, -6),
               L(cut(455921, .1, .2), at=.045, hp=1500, lp=7000, gain=-18, dur=.08),
               tail=.8, wet=-18, secs=.85)

@sound(4, lufs=-16, says='a pistol shot from someone close by')
def shot_near(i):
    a, r = pistol(i)
    x = mix(L(a, rate_=r * .95, hp=220, lp=5500, dur=.6, gain=0, fout=.4, attack=-2),
            L(a, rate_=r * .7, hp=200, lp=900, dur=.2, gain=-8, drive_=2.0), secs=.8)
    # the stone beside and behind the shooter answers
    return room(echo(x, [(.021, -4), (.043, -7), (.077, -10)], lp=4000), 1.0, -8, hp=200)[:int(.95 * SR)]

@sound(3, lufs=-20, says='a pistol shot far off between stone walls, dull with an echo')
def shot_far(i):
    fsid, at = [(427597, .596), (159703, .025), (427597, .596)][i]
    s = band(rate(cut(fsid, at, .8), [.9, .78, .82][i]), 130, 2200)
    s = fade(s[:int([.6, .45, .6][i] * SR)], .006, .08)
    a = mix((s, 0, 0), (weight(.15, .8), 0, -13))
    a = echo(a, [(.11 + .015 * i, -10), (.24 + .02 * i, -15), (.41, -20)], lp=1400)
    return band(room(a, 1.0, -9, lp=1800)[:int(1.25 * SR)], 220, None, 2)

main()
