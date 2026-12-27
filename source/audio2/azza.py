"""Azza (fire that is wrong: it breathes in before it burns; coal, furnace, low breath; black glass; cracking ice for the frost).

  . ../audio/env.sh; nice -n 19 $PY azza.py [sound ...]

The gesture is an in-breath, then release: the flame draws air IN, stops, and lets go. Real fire, real breath, real
ice; the only thing made from nothing is the sub.
"""
from kit import *
import kit
kit.main, _main = lambda: None, kit.main   # world.py builds its sounds when it is imported: not here
import world as W                          # the ground under everybody's feet
kit.main = _main; S.clear()
kit.OUT = os.path.join(kit.HERE, 'azza_out'); os.makedirs(kit.OUT, exist_ok=True)   # hers alone: out/ belongs to everybody

BALL, PASS, LIT, THROWER, PIT, WIND, BLAST, SMALL = 683179, 522705, 412558, 459884, 563138, 33943, 186932, 831929
COAL, OUT, BURST, CAN = 147252, 155660, 592572, 587887
GULP, INHALE, WOMAN, PANT, SIGH, LAST = 608216, 615047, 108160, 844097, 663651, 826716
CRACK, SPLIT, LAKE, FREEZE, CREAK, BREAK, SNOW, IGLOO = 262635, 329744, 591152, 723875, 838106, 377484, 639269, 450848
SHARDS, BOTTLE, CLOTH, FLAG = [(778600, .02), (778594, .20), (778600, .55), (778594, .30)], 212698, 624478, 57278
FORGE = [(386146, t) for t in (7.52, 6.04, 8.13, 3.11, 6.45, 4.40, 2.03)]            # coal in a forge, breathing: low soft puffs
LIGHT = [(386385, .03), (828434, 1.16), (637533, .01), (386379, .01), (855898, .0), (539972, .0), (828433, .96), (378637, .28)]   # eight fires catching, eight recordings
WAVE = [(249809, t, d) for t, d in ((.25, .45), (.95, .6), (1.72, .62), (2.5, .52), (3.42, .55))]     # a burning torch swung: flame that comes and goes
INHALED, FLUE, BONFIRE = 132865, 453850, 234548
THUMP, BRICK, ROCK = [(669719, t) for t in (4.55, 5.86, .67, 3.19)], [(706979, t) for t in (1.0, 3.07, 5.05)], [(567701, t) for t in (.01, 6.41, 9.41)]
SPILL = [(386143, .42), (386144, .10), (386143, 1.12), (386144, .99), (386143, 1.54), (386144, 1.42)]   # coal tipped on coal
LAKES, FLOE, PRESS, GASP, JUG, CARBOY, PLUG = 716136, 779044, 751706, 204606, 692093, 649639, 342815
GRIND, FROST, SPLITS, MELT, CUBES = 452645, 844261, 262632, 452664, 733814    # ice grinding as it freezes, a bed of frost, single cracks, melt water running off, ice creaking
SOLE = [(260120, t) for t in (.84, 2.09, 5.47, 8.26, 9.76, 11.27, 12.75, 15.79, 1.46, 6.83, 12.04, 10.54)]      # a light soft sole on tile
PLANK = [(404799, t) for t in (.34, 1.79, 4.29, 6.07, 7.31, 8.60, 10.25, 10.82, 11.96, 14.76, 16.09, 1.07)]
GOWN = [(565962, t) for t in (3.73, 7.66, 9.10, 13.76, 15.56, 16.35, 18.47, 19.30, 20.03, 20.77)]              # a woman walking in a ball gown
POOL = [(249911, t) for t in (1.41, 5.27, 6.59, 5.93, 3.92)]

ICE = [(135446, t) for t in (.97, 3.16, 5.12, 8.71, 12.80, 15.92, 10.62, 4.07)] + [(135445, t) for t in (.08, 1.83, 3.18, 4.44, 5.57, 6.45, 7.85)]     # dry ice cracking, out of the water
PUDDLE, LIVE = 518792, 813328       # a frozen puddle giving underfoot, brittle; flames that crackle and lap

@functools.lru_cache(maxsize=None)
def hits(i, least=.35, apart=.12, lo=None):
    """strikes() of a whole recording, looked for once."""
    return strikes(band(src(i), lo), least, apart)

def cut(i, t=0.0, d=None): return src(i, t, t + d if d else None)
def back(a): return a[::-1].copy()
def to(a, secs):
    """The end of a sound, so long: what comes in must arrive on time."""
    n = int(secs * SR); return a[-n:] if len(a) >= n else np.concatenate([np.zeros(n - len(a)), a])

def gulp(secs, semis=0.0, hp=250, lp=7000):
    """Air drawn in through a mouth or a grate, harder and harder, and closed off softly: no click."""
    a = rate(cut(GULP, 0, .385), .385 / secs) if secs < .5 else rate(cut(INHALE, .1, 1.05), 1.05 / secs)
    a = band(looped(cut(INHALE, .35, .7), max(.6, secs * 2)), hp, lp, 2)[:int(secs * SR)] if secs < .2 else to(rate(looped(a, len(a) / SR * st(semis) + .01) if semis > 0 else a, st(semis)), secs)
    n = len(a); u = np.linspace(0, 1, n); return norm(band(a, hp, lp, 2) * u ** 1.6 * np.minimum(1, (1 - u) / .16) ** 1.5)

def suck(secs, k=0, semis=-3, lp=5000):
    """Flame going the wrong way: back into where it came from."""
    a = [cut(BALL, .0, 1.2), cut(THROWER, .02, 1.2), cut(SMALL, .16, .7), cut(BALL, .1, 1.2)][k % 4]
    return norm(fade(band(to(rate(back(a), st(semis)), secs), 90, lp, 2), secs * .4, .006))

def tear(k, secs=.3, semis=-2, hp=700, lp=15000):
    """The ragged edge of a flame let go."""
    return L(cut(THROWER, [.0, .11, .23, .36, .5][k % 5], secs * 1.6), pitch=semis + .5 * (k % 3), hp=hp, lp=lp, dur=secs, fin=.004, fout=secs * .8, trim=False)[0]

def whump(k, secs=.4, semis=-3, lp=1400):
    """The body of it: a mass of air catching fire at once."""
    a = L(cut(BALL, [0, .02, .01, .03, 0][k % 5], 1.0), pitch=semis - .6 * (k % 3), hp=60, lp=lp, dur=secs, drive_=1.8)[0]
    b = L(cut(SMALL, .15 + .015 * (k % 4), .7), pitch=semis + 1 + .5 * (k % 2), hp=60, lp=700, dur=secs * .8, drive_=1.8)[0]
    n = max(len(a), len(b)); return norm(pad(a, n) + pad(b, n) * db(-1))

def sigh(secs, k=0, semis=-6, lp=3500):
    """A low breath let out: hers, or the fire's."""
    i, t, d = [(INHALE, 1.32, 1.4), (PANT, 1.42, .4), (INHALE, 1.7, 1.1), (PANT, 1.0, .36), (WOMAN, .8, .5)][k % 5]
    a = rate(cut(i, t, d), st(semis)); return norm(fade(band(looped(a, max(secs, .05)), 140, lp, 2)[:int(secs * SR)], .02, secs * .7))

def glass(k, secs=.18, semis=-8, lp=6000):
    """Black glass giving: thick, dull, short. Never a ring."""
    i, t = SHARDS[k % 4]; return L(cut(i, t, .5), pitch=semis - .8 * (k % 3), hp=350, lp=lp, dur=secs, decay=secs * 1.4)[0]

def furnace(secs, seed=0, semis=-6, lp=2500):
    """A bed of deep fire with a door open on it."""
    a = rate(cut(PIT, .5 + seed * .7, 6), st(semis)); b = rate(cut(WIND, 4.0 + seed * .4, 5), st(semis + 1))
    n = int(secs * SR); a, b = [norm(even(band(looped(x, secs, .5), 45, lp, 2), .12)) for x in (a, b)]
    return norm(a[:n] + b[:n] * db(-1))

def flutter(secs, k=0, semis=-2, lo=180, hi=9000, deep=.75):
    """Flame whipping in moving air: real fire, torn by its own flicker."""
    n = int(secs * SR); a = rate(cut(PIT, .6 + k * 1.37 % 7.5, 3.5), st(semis)); a = norm(band(looped(a, secs + .1)[:n], lo, hi, 2))
    w = .5 + .5 * np.interp(np.arange(n), np.linspace(0, n, max(4, int(secs * 44))), rng('flutter', k).uniform(-1, 1, max(4, int(secs * 44)))); return norm(a * (1 - deep + deep * w))

def pops(secs, seed=0, many=12, semis=0):
    """Embers falling: single small cracks of coal, thinning out."""
    r = rng('pops', seed); at = hits(COAL, .35, .05, 2500); out = np.zeros(int((secs + .1) * SR))
    for k in range(many):
        t = secs * r.uniform(0, 1) ** 1.6; j = int(t * SR); g = L(cut(COAL, at[r.integers(len(at))], .1), pitch=semis + r.uniform(-5, 3), hp=1100, dur=.035)[0] * db(-r.uniform(0, 12) - 8 * t / secs); g = g[:len(out) - j]; out[j:j + len(g)] += g
    return norm(out)

def hollow(a, hz=300, much=9):
    """Heard through her staff: a long iron throat."""
    return norm(bell(bell(a, hz, much, 3), hz * 2.03, much * .7, 4))

def cloth(k, secs=.5, semis=-3, lp=4500):
    """Heavy cloth moved slowly through the air: it swells, billows and lies down. No knock anywhere."""
    f, t = [(481896, 4.38), (589127, .70), (589127, 2.55), (682869, .55)][k % 4]
    a = rate(cut(f, t, secs * 1.3), st(semis))[:int(secs * SR)]; a = shape(a, -10, 0); n = len(a)
    return norm(band(a, 110, lp, 2) * np.sin(np.pi * np.linspace(0, 1, n) ** .75) ** 1.4)

def cinders(secs, seed=0, semis=-4):
    """Coal ticking as it cools or takes."""
    return norm(band(rate(looped(cut(COAL, .5 + seed, 4), secs * st(semis) + .3), st(semis)), 900, 9000, 2)[:int(secs * SR)])

def of(pool, k, secs, **kw):
    i, t = pool[k % len(pool)]; return L(cut(i, max(0, t - .01), secs + .25), dur=secs, **kw)[0]

def lick(k, semis=0.0, lp=2200, hp=55):
    """One tongue of real fire: it swells, tears and is gone. Nothing steady in it."""
    i, t, d = WAVE[k % 5]; return norm(fade(band(rate(cut(i, t, d), st(semis)), hp, lp, 2), .02, .08))

def catch(k, secs=.26, semis=0.0, lp=1800):
    """Fire catching all at once, eight different ones."""
    return norm(fade(bell(of(LIGHT, k, secs, pitch=semis, hp=60, lp=lp, attack=-3), 800, -6, .8), .004, secs * .6))

def spit(k, semis=0.0, lp=9000):
    """A coal cracking as the fire leaves it: the dry edge that places a sound. Another crack every time."""
    at = hits(COAL, .35, .05, 2500); a = L(cut(COAL, at[(k * 5 + 1) % len(at)], .12), pitch=semis - 5, hp=700, lp=lp, dur=.05)[0]
    b = L(cut(COAL, at[(k * 7 + 3) % len(at)], .12), .018 + .006 * (k % 4), -5, pitch=semis - 2, hp=900, lp=lp, dur=.03); return norm(mix((a, 0, 0), b))

def puff(k, secs=.22, semis=0, lp=1500):
    """Coal taking a breath: the warm soft middle of everything small she does."""
    return norm(fade(band(of(FORGE, k, secs, pitch=semis), 70, lp, 2), .006, secs * .7))

def blaze(k, secs, semis=0.0, hp=130, lp=9000, line=None):
    """A burst of living flame: it opens at once, holds, tears and thins out. A breath of fire, not a knock."""
    a = rate(cut(LIVE, .4 + k * 3.17 % 32, secs * 1.8 + .1), st(semis)); a = shape(band(looped(a, secs + .05), hp, lp, 2), -6, 0)[:int(secs * SR)]
    return norm(curve(a, line or [(0, -14), (.018, 0), (secs * .35, -3), (secs * .7, -13), (secs, -36)]))

def ice(k, semis=-5, lp=12000, secs=.25): return of(ICE, k, secs, pitch=semis, hp=120, lp=lp)

# ---------------------------------------------------------------- the small ball: heard hundreds of times, so short, low and never sharp
@sound(5, lufs=-33, exact=.13, says='0.1 s: a flame drawn in, low and soft, hardly there')
def azza_fire_draw(i):
    return mix((suck(.128, i, -5 + i, 900) * np.minimum(1, np.linspace(9, 0, int(.128 * SR))), 0, 0), (gulp(.128, 0, 150, 900), 0, -6), secs=.13)

def _fire(i, own):
    semi = [0, -3, 3, -1.5, -4.5, 4, -2, 1.5][i]; long = [.29, .36, .24, .32, .38, .26, .3, .34][i]; n = i if own else i + 3
    flame = blaze(n, long, -3 + semi, 140, 7000); air = curve(even(bell(of(LIGHT, n, long, pitch=semi, hp=110, lp=6000, attack=-6, fin=.006, trim=False), 330, -4, .9), .06, .6), [(0, -4), (.02, 0), (long * .5, -5), (long, -32)])
    rip = curve(tear(n, long * .8, -3 + semi, 700, 8000), [(0, -9), (.015, 0), (.12, -8), (long * .8, -30)]); tongue = curve(bell(lick(n, 2 + semi, 5000, 150), 300, -4, 1), [(0, 0), (long, -24)])
    flame, air = [bell(x, 210, -5, .8) for x in (flame, norm(air))]      # no boom that piles up over twenty of them
    if own:   # what leads differs from shot to shot: the living flame, the air catching, the rip
        f, a, t, l = [(0, -3, -5, -8), (-3, 0, -8, -5), (0, -7, -2, -12), (-4, -2, -4, -3), (-1, 0, -10, -7), (-2, -6, 0, -9), (0, -2, -9, -3), (-5, -1, -3, -6)][i]
        return mix((flame, 0, f), (norm(air), 0, a), (rip, 0, t), (tongue, .03, l), (sub(.1, 95, 55, .03, .06), 0, -19), tail=.2, wet=-28, secs=.46)
    return mix((suck(.12, i, -4, 1200), -.11, -12), (flame, 0, 0), (norm(air), 0, -2), (rip, 0, -4), (rate(tongue, np.linspace(1.1, .8, 6)), .04, -5), (sub(.12, 90, 50, .03, .07), 0, -17), tail=.5, wet=-15, secs=.8)

@sound(8, lufs=-20.5, says='your own small ball of black fire leaving the staff: air catching, a ragged flame that tears and thins out, no knock in it')
def azza_fire(i): return _fire(i, True)

@sound(5, lufs=-19, says='someone else throwing a small ball of dark fire: a gulp of air, a dull whump, the flame going away')
def azza_fire_near(i): return _fire(i, False)

@sound(3, lufs=-17, says='a small ball of fire tearing past your head: a fluttering roar that swells, drops in pitch and is gone')
def azza_fire_pass(i):
    n = int(.62 * SR); t = np.arange(n) / SR; at = .16; drop = np.interp(np.linspace(0, 1, 40), [0, .2, .36, 1], [1.7, 1.6, .95, .72])
    g = lambda sharp: 1 / (1 + ((t - at) / sharp) ** 2)
    roar = pad(rate(flutter(1.2, i, 0, 150, 6000, .85), drop), n) * g(.08); low = pad(rate(cut(PASS, 1.75 + .1 * i, 1.4), drop), n) * g(.11); rag = pad(rate(cut(THROWER, .1 + .12 * i, 1.1), drop), n) * g(.045)
    return mix((roar, 0, 0), (band(low, 60, 500), 0, -2), (band(rag, 900, 12000), 0, -7), tail=.4, wet=-20, secs=.8)

@sound(8, lufs=-18, says='a small ball of fire bursting on stone: a short splash of flame flattening out, the dullest touch of stone under it')
def azza_fire_burst(i):
    semi = [0, -3, 2.6, -4.2, 1.2, -1.6, 3.8, -2.4][i]
    return mix((blaze(i + 9, .3, -5 + semi, 200, 6000, [(0, -4), (.01, 0), (.1, -6), (.3, -34)]), 0, 0), (bell(catch(i + 4, .24, semi, 5000), 400, -6, .8), 0, -3), (bell(of(BRICK if i % 2 else ROCK, i // 2 if i % 2 else i, .05, pitch=semi - 3, hp=200, lp=3500), 420, -6, .8), 0, -11),
               (sub(.1, 90, 50, .03, .06), 0, -18), tail=.25, wet=-22, secs=.5)

@sound(8, lufs=-18, says='a small ball of fire bursting on a person: a heavy thud in the chest, flame wrapping round cloth, a short low sear')
def azza_fire_hit(i):
    semi = [0, -1.2, .9, -2, 1.6, -.5, -2.6, .4][i]
    return mix(L(cut(348243, 0, .4), 0, 0, pitch=-5 + semi, hp=55, lp=800, dur=.18, drive_=2, attack=-3), L(cut(CLOTH, [4.60, 4.72, 2.30, 2.48][i % 4], .3), .01, -7, pitch=-6 + semi, hp=120, lp=2800, dur=.2, fin=.01, fout=.12, trim=False), (catch(i + 2, .24, -3 + semi, 4000), .004, -2), (curve(lick(i + 3, semi + 1, 4000), [(0, 0), (.4, -22)]), .02, -6),
               (sub(.17, 105, 52, .035, .14), 0, -7), tail=.25, wet=-26, secs=.55)

@sound(5, lufs=-34, says='the flame in the staff taking again: one soft low breath of glowing coal, very small')
def azza_core(i):
    return mix((fade(puff(i, .26, 1 - .7 * i, 800), .05, .2), 0, 0), (fade(puff(i + 3, .2, 3, 1400), .03, .15), .05, -9), tail=.2, wet=-28, secs=.36)

# ---------------------------------------------------------------- the cold
def crackle(secs, seed=0, semis=-3, thins=True):
    """Ice splitting, many small ones, dense first and then here and there. Each is a real crack."""
    r = rng('crackle', seed); out = np.zeros(int((secs + .5) * SR)); t = 0.0
    pool = [(CREAK, t0) for t0 in hits(CREAK, .22, .06)] + [(BREAK, t0) for t0 in hits(BREAK, .3, .08)] + [(SPLIT, t0) for t0 in hits(SPLIT, .3, .08)]
    while t < secs:
        f, at = pool[r.integers(len(pool))]; u = t / secs
        g = L(cut(f, at, .3), pitch=semis + r.uniform(-4, 3), hp=350, lp=15000, dur=r.uniform(.03, .11))[0] * db(-14 * u - r.uniform(0, 9)); i = int(t * SR); out[i:i + len(g)] += g
        t += r.uniform(.012, .035) * (1 + 7 * u * u if thins else 1)
    return norm(out)

def groan(secs, t=1.6, semis=-7):
    """Thick ice under load."""
    return L(cut(FREEZE, t, 3), pitch=semis, hp=45, lp=900, dur=secs, fin=secs * .15, fout=secs * .6, trim=False, drive_=1.6)[0]

def lakes(k=0, semis=0, secs=.8):
    """A thick sheet of ice struck far off: it sings downwards. A real frozen lake."""
    return L(cut(426852, [.95, 1.67, 2.10][k % 3], secs + .3), pitch=semis, hp=120, lp=9000, dur=secs, fout=secs * .7)[0]

@sound(1, lufs=-18, exact=.4, says='0.4 s: a sharp cold in-breath between the teeth while ice tightens and creaks')
def azza_frost_windup(i):
    n = int(.4 * SR); up = lambda a: curve(pad(a, n), [(0, -12), (.31, 0), (.335, -3), (.35, -30), (.4, -50)])
    creak = rate(looped(cut(PRESS, 9.45, .75), 1.2, .1), np.linspace(.6, 1.0, 8))   # packed snow and ice pressed together
    teeth = L(cut(INHALE, .3, .8), 0, 0, pitch=-3, hp=500, lp=4200, dur=.36, trim=False)[0]
    return mix((up(teeth), 0, 0), (up(band(creak, 200, 3500)), 0, -2), (up(gulp(.36, 1, 500, 5000)), 0, -4), secs=.4)

@sound(1, lufs=-15.5, says='frost let out over the ground: thick dry ice cracks hard, then crack after crack runs outwards, finer and further until it is still')
def azza_frost_creep(i):
    r = rng('grow'); grow = np.zeros(int(2.2 * SR)); t = .05; k = 1       # crack after crack, running away from the staff
    while t < 1.6:
        g = ice(k, -7 + 4 * t + r.uniform(-2, 2), 13000, r.uniform(.08, .22)) * db(-1 - 9 * t / 1.6 - r.uniform(0, 5)); j = int(t * SR); grow[j:j + len(g)] += g; t += r.uniform(.03, .09) * (1 + 1.2 * t); k += 1 + int(r.integers(3))
    brittle = curve(L(cut(PUDDLE, 7.5, 2.4), pitch=-3, hp=250, lp=12000, dur=1.7, trim=False)[0], [(0, -4), (.15, 0), (.7, -6), (1.7, -34)])
    return mix((ice(0, -9, 12000, .4), 0, 0), (ice(4, -12, 9000, .4), .012, -1), (norm(grow), 0, -1), (norm(brittle), .03, -5), (sub(.2, 85, 45, .04, .14), 0, -7), tail=1.0, wet=-13, secs=2.2)

@sound(1, lufs=-31, loops=True, says='a field of ice lying there: dry cracks as it settles, near silence between them')
def azza_frost_loop(i):
    secs = 13.0; n = int(secs * SR); out = np.zeros(n + 2 * SR); q = rng('ice'); t = .1; k = 0
    while t < secs:       # it settles: one crack, two together, then nothing for a while
        for m in range(int(q.integers(1, 4))):
            g = ice(k, q.uniform(-9, -3), 9000, q.uniform(.06, .2)) * db(-q.uniform(0, 12) - 3 * m); j = int((t + m * q.uniform(.04, .11)) * SR); g = g[:len(out) - j]; out[j:j + len(g)] += g; k += 1 + int(q.integers(4))
        t += q.uniform(.35, 1.0)
    out[:2 * SR] += out[n:]; bed = loop(even(looped(band(rate(cut(FROST, .1, 4.6), st(-4)), 600, 5000, 2), secs + 1, .8), .4, .6)[:int((secs + 1) * SR)], 1.0)[:n]
    far = room(out[:n], .8, -9)[:n]; return norm(band(far, 150, 7500, 1)) * db(-3) + norm(bed) * db(-21)

@sound(3, lufs=-18, says='a boot coming down on frozen ground and sticking: a crunch, ice cracking round it, a cold gasp of air')
def azza_frost_step(i):
    return mix(L(cut(276600, .217, .35), 0, -3, pitch=-1, hp=70, lp=500, dur=.14), L(src(IGLOO), 0, 0, pitch=-1 - i, hp=120, dur=.3, fin=.006, attack=-4), L(cut(SNOW, [5.45, 5.75, 6.1][i], .5), .03, -2, pitch=-2, hp=400, dur=.3, fin=.02, fout=.2, trim=False),
               (crackle(.35, 10 + i, 0), .02, -5), (gulp(.32, 1, 900, 9000), .05, -9), tail=.4, wet=-20, secs=.7)

@sound(1, lufs=-19, says='the ice giving way: three soft cracks, slush, and melt water runs off it, less and less')
def azza_frost_thaw(i):
    water = curve(L(shape(even(cut(MELT, 2.0, 2.4), .08, .7), -8, 0), pitch=-1, hp=350, lp=5000, dur=2.1, fin=.2, trim=False)[0], [(0, -20), (.45, 0), (1.0, -3), (2.1, -36)])
    slush = curve(L(cut(SNOW, 5.45, 1.2), pitch=-3, hp=250, lp=5000, dur=.8, fin=.02, trim=False)[0], [(0, 0), (.3, -5), (.8, -28)])
    return mix((ice(5, -7, 7000), 0, -2), (ice(9, -5, 7000), .11, -5), (ice(12, -6, 5000), .26, -9), (slush, .02, -2), (water, .1, -8), tail=.9, wet=-12, secs=2.4)

# ---------------------------------------------------------------- what she takes
def siphon(secs, r0, r1, lp=4500, far=False):
    """Air dragged up a chimney, faster and faster: all of it goes in, nothing comes out."""
    a = rate(looped(cut(FLUE, .3, 1.9), 3.2, .3), np.linspace(r0, r1, 14))[:int(secs * SR)]; w = band(rate(looped(cut(INHALE, .35, .7), 2.4, .2), np.linspace(r0 * .6, r1 * .8, 14)), 500, lp, 2)[:len(a)]
    body = band(a, 70, 2500, 2); body = norm(hollow(body, 260, 11) if far else bell(body, 300, 4, 1.2))
    return norm(pad(body, len(w)) + w * db(-22 if far else -7))

def gulps(a, f0=9, f1=22, deep=.93):
    """Swallowed, faster and faster."""
    n = len(a); ph = np.cumsum(np.linspace(f0, f1, n)) / SR; return a * (1 - deep + deep * (ph % 1) ** 1.3 * np.minimum(1, (1 - ph % 1) / .12))

def _pull(own):
    n = int(.3 * SR); up = lambda a: curve(pad(a, n), [(0, -18), (.03, -8), (.235, 0), (.27, -3), (.3, -30 if own else -12)])
    chest = band(rate(cut(INHALED, 1.2, 1.6), np.linspace(2.0, 3.6, 8)), 55, 500, 2); a = [(up(siphon(.3, .9, 1.7, far=not own)), 0, 0), (up(chest), 0, -5), (up(suck(.29, 1, 0, 5000)), 0, -5)]
    return mix(*a, secs=.3) if own else mix(*a, tail=.9, wet=-9, secs=.9)

@sound(1, lufs=-15, exact=.3, says='0.3 s: air and flame dragged in, rising, with a chest behind it, into the staff at your ear')
def azza_drain_windup(i): return _pull(True)

@sound(1, lufs=-19, says='the same from across the street: a rising pull of air and flame, and the room it empties')
def azza_drain_windup_near(i): return _pull(False)

def _draw(own):
    long = curve(siphon(.85, 1.5, 2.3, far=not own), [(0, -3), (.12, -6), (.5, 0), (.7, -4), (.85, -40)]); long = long if own else gulps(long)
    fl = np.concatenate([back(curve(lick(k, 2 + k, 5000), [(0, 0), (.4, -20)])) * db(-3 * (2 - k)) for k in range(3)])[:int(.85 * SR)]
    return [(long, 0, 0), (fade(fl, .02, .15), 0, -4), (fade(sub(.4, 55, 85, .2, 2), .15, .05), .2, -11)]

@sound(1, lufs=-18, says='a hollow orb leaving a staff: the pull goes on and on, thinner and higher, flame running backwards into it')
def azza_drain(i): return mix(*_draw(True), tail=.4, wet=-22, secs=1.1)

@sound(1, lufs=-20, says='the same from across the street')
def azza_drain_near(i): return mix(*_draw(False), tail=1.0, wet=-9, secs=1.5)

@sound(1, lufs=-23, loops=True, says='a hollow dark orb going by: fire that breathes in and never out, low, with a slow throb')
def azza_drain_hum(i):
    beat = .72; k_ = 11; n = int(beat * k_ * SR); a = loop(back(furnace(beat * k_ + .8, 1, -4, 1700)), .8)[:n]; b = np.zeros(n + SR)
    for k in range(k_): g = to(hollow(back(curve(flutter(beat, 20 + k, -4, 130, 2200, .5), [(0, 0), (beat, -16)])), 280, 10), beat); g = fade(g, .1, .05); j = int(k * beat * SR); b[j:j + len(g)] += g
    return norm(a) * db(-5) + norm(b[:n])

@sound(1, lufs=-17, says='life drawn out of a person: no blow, but a long pull that starts deep and tears loose upwards, flame running backwards in it')
def azza_drain_hit(i): return _taken(.5, -18, False)

@sound(1, lufs=-17, says='the same from across the street')
def azza_drain_hit_near(i): return _taken(1.0, -9, True)

def _taken(tail, wet, far):
    pull = curve(siphon(.7, .8, 2.4, far=far), [(0, -10), (.05, -3), (.3, 0), (.55, -5), (.7, -36)]); fl = back(blaze(3, .66, 0, 200, 7000)) if far else np.concatenate([back(curve(lick(k, 3 * k - 2, 5500), [(0, 0), (.4, -18)])) * db(-2 * k) for k in range(2)])[:int(.7 * SR)]
    if far: pull = gulps(pull, 11, 26)
    return mix((pull, 0, 0), (fade(fl, .02, .12), 0, -2), (curve(of(THUMP, 0, .14, pitch=-4, hp=50, lp=350), [(0, 0), (.14, -12)]), 0, -8), (curve(cinders(.6, 1), [(0, -20), (.3, 0), (.6, -24)]), .05, -12), tail=tail, wet=wet, secs=.75 + tail * .6)

@sound(1, lufs=-21, says='the dark orb going out against a wall: a dull puff and a wet hiss, nothing gained')
def azza_drain_gone(i):
    return mix((hollow(whump(3, .16, -3, 1100), 330, 6), 0, -1), L(src(OUT), .01, 0, pitch=-2, hp=1300, lp=11000, dur=.6, fin=.02, fout=.5, trim=False), (sigh(.4, 0, -4), .02, -4), tail=.4, wet=-18, secs=.75)

@sound(1, lufs=-22, loops=True, says='stolen life on its way through the air: a warm thin fire with uneasy breaths in it')
def azza_drain_light(i):
    n0 = 9.6; n = int(n0 * SR); pants = np.zeros(n); t, k = .1, 0; r = rng('light')
    while t < n0 - 1.2:
        d = r.uniform(.55, 1.0); f, s, e = [(INHALE, .25, .85), (INHALE, 1.4, 1.2), (WOMAN, .85, .45), (PANT, 1.42, .36)][int(r.integers(4))]
        a = norm(band(looped(rate(cut(f, s, e), st(r.uniform(0, 3))), d), 350, 5000, 2)); a = a * np.sin(np.pi * np.linspace(0, 1, len(a)) ** r.uniform(.6, 1.5)) ** 1.5 * db(-r.uniform(0, 7)); j = int(t * SR); a = a[:n - j]; pants[j:j + len(a)] += a; t += d * r.uniform(.7, 1.3)
    fire = flutter(n0, 1, 1, 220, 3800, .45); fire = norm(even(fire, .3, .6)); warm = furnace(n0, 3, -1, 900)[:n]
    return loop(fire[:n] + warm * db(-3) + pants * db(-3), .5)

@sound(1, lufs=-19, says='stolen life arriving: the last of the pull runs out into her and turns into warmth, a glow of coal that swells and settles')
def azza_drain_back(i): return _taken_in(.4, -22)

@sound(1, lufs=-21, says='the same from across the street')
def azza_drain_back_near(i): return _taken_in(1.0, -9)

def _taken_in(tail, wet):
    pull = gulps(curve(siphon(.55, 1.0, 2.2, far=True), [(0, -6), (.3, 0), (.45, -4), (.55, -34)]), 10, 24, .8); warm = curve(band(looped(rate(cut(386146, 6.0, 3), st(-2)), 1.2, .3)[:int(1.1 * SR)], 80, 1800, 2), [(0, -30), (.3, 0), (.55, -5), (1.1, -34)])
    return mix((pull, 0, 1), (warm, .22, 0), (curve(furnace(1.0, 2, -3, 900), [(0, -30), (.28, 0), (1.0, -34)]), .02, -3), (curve(cinders(.8, 2), [(0, -26), (.3, 0), (.8, -26)]), .1, -12), (fade(sub(.5, 60, 75, .2, 1), .2, .25), .1, -9), tail=tail, wet=wet, secs=1.2 + tail * .4)

# ---------------------------------------------------------------- Blackfire
@sound(1, lufs=-13, exact=1.3, says='1.3 s warning of an ultimate: a furnace draws in all the air there is, one enormous breath, deeper and fiercer, thick black glass straining, then silence')
def azza_black_windup(i):
    W_ = 1.3; n = int(W_ * SR); gate = [(1.165, 0), (1.185, -30), (1.3, -65)]
    up = lambda a, lo: curve(pad(a, n), [(0, lo), (.5, lo * .55), (1.0, -2), (1.16, 0)] + gate)
    fire = pad(rate(back(furnace(1.9, 3, -5, 4500)), np.linspace(.7, 1.4, 12)), n); rag = pad(rate(looped(back(flutter(1.6, 4, -2, 350, 9000)), 2.6), np.linspace(.6, 1.3, 12)), n)
    air = pad(rate(cut(INHALE, .1, 1.1), np.linspace(.62, 1.0, 10)), n); throat = pad(rate(looped(cut(WOMAN, .8, .45), 1.6), np.linspace(.5, .8, 6)), n)
    strain = np.zeros(n)
    for k, t in enumerate([.10, .42, .64, .78, .89, .98, 1.05, 1.10]):
        for g in (glass(k, .16, -9 + k * .8, 9000), L(cut(CREAK, .3 + .23 * k, .5), pitch=-11 + k, hp=200, lp=4000, dur=.16)[0]): g = g * db(-9 + 1.3 * k); j = int(t * SR); g = g[:n - j]; strain[j:j + len(g)] += g
    start = L(cut(LIT, .4, .7), 0, -7, pitch=-6, hp=50, lp=900, dur=.5)   # it opens with a mouthful, so that nobody misses its beginning
    return mix(start, (up(fire, -20), 0, 0), (up(rag, -26), 0, -4), (up(hollow(band(air, 200, 5000), 300, 6), -14), 0, 0), (up(drive(band(throat, 90, 1800), 1.8), -18), 0, -4), (curve(strain, gate), 0, 0), (up(fade(sub(1.25, 34, 62, .5, 6), .3, .02), -14), 0, -3), secs=W_)

@sound(1, lufs=-13, says='a huge ball of black fire let go: a heavy whump like a furnace door blown open, a long low roaring breath out')
def azza_black(i):
    roar = L(furnace(1.6, 4, -6, 3000), .02, -2, dur=1.4, fin=.03, fout=1.1, trim=False)
    return mix((whump(0, .6, -8, 1500), 0, 0), L(cut(LIT, .46, 1.2), 0, -1, pitch=-7, hp=45, lp=1500, dur=.7, drive_=1.8), (tear(0, .9, -6, 400), 0, -1), (sigh(1.2, 0, -10, 2500), .03, -2), roar, (glass(1, .2, -10), 0, -9),
               (sub(.5, 90, 36, .08, .45), 0, -2), tail=1.2, wet=-12, secs=2.0)

@sound(1, lufs=-18, loops=True, says='a big slow ball of black fire coming: a deep roaring furnace that heaves in and out like the breath of something huge')
def azza_black_hum(i):
    heave, k_ = 1.5, 7; n = int(heave * k_ * SR); secs = heave * k_ + .8; a = loop(furnace(secs, 0, -8, 1100), .8)[:n]; b = loop(flutter(secs, 5, -6, 200, 3500, .6), .8)[:n]; c = np.zeros(n + SR)
    for k in range(k_):
        out_ = pad(rate(cut(INHALE, 1.35, 1.35), st(-9)), int(1.1 * SR)); in_ = to(rate(cut(INHALE, .2, .9), st(-8)), .6)
        for g, at in ((norm(out_) * np.sin(np.pi * np.linspace(0, 1, len(out_)) ** .6), 0), (norm(in_) * np.linspace(0, 1, len(in_)) ** 1.5 * db(-4), .9)): g = fade(g, .05, .06); j = int((k * heave + at) * SR); g = g[:n - j]; c[j:j + len(g)] += g
    t = np.arange(n) / SR; lean = (.5 + .5 * np.cos(2 * np.pi * (t / heave - .3)))
    return norm(a) * db(-3 + 5 * lean) + b * db(-9 + 8 * lean) + norm(band(c[:n], 100, 2600, 2)) * db(-3)

@sound(1, lufs=-10, says='the ultimate bursts: a gulp of air, then a colossal black explosion, thick glass giving once inside it, a wall of low fire rolling out in tongues')
def azza_black_burst(i):
    g = .1; front = fade(tear(0, .12, -4, 500, 11000), .0005, .09)
    roll = np.zeros(int(3.2 * SR))
    for k, at in enumerate((.1, .32, .6, .85, 1.2, 1.5, 1.9, 2.3)): x = lick(k, -7 + k % 3, 1500) * db(-3 * k); roll[int(at * SR):][:len(x)] += x[:len(roll) - int(at * SR)]      # tongues of it, not a rush
    return mix((gulp(g, 0, 200, 6000), 0, -6), (front, g, 0), L(cut(621002, 0, 2.5), g, -1, pitch=-4, hp=40, lp=3500, dur=1.4, drive_=1.8),
               (whump(0, .9, -9, 1300), g, -1), (glass(1, .3, -9, 9000), g + .004, -3), (glass(2, .3, -12, 7000), g + .05, -6), (catch(4, .6, -7, 5000), g, 0), (catch(1, .7, -10, 3000), g + .06, -2),
               L(cut(BLAST, 1.5, 2.6), g + .04, -8, pitch=-6, hp=50, lp=1500, dur=1.0, fin=.06, fout=.9, trim=False), (tear(1, .8, -5, 500), g + .01, -3), (roll, g + .1, -3), (blaze(5, 3.0, -4, 180, 6000, [(0, -20), (.25, 0), (1.2, -5), (3.0, -30)]), g + .05, -3),
               (sub(.9, 88, 30, .1, .8), g, -1), tail=1.4, wet=-13, secs=3.5)

@sound(1, lufs=-23, loops=True, says='low black flames lying on the ground: single dark tongues of fire that lick up, tear and drop, coal cracking between them')
def azza_flames(i):
    secs = 9.6; n = int(secs * SR); laps = np.zeros(n + 2 * SR); r = rng('licks'); t = 0.0; k = 0
    while t < secs:
        g = lick(k * 3 + int(r.integers(2)), -3 + r.uniform(-3, 2), 3200) * db(-r.uniform(0, 8)); j = int(t * SR); laps[j:j + len(g)] += g; t += r.uniform(.12, .34); k += 1
    laps[:2 * SR] += laps[n:n + 2 * SR]                                     # what hangs over the end goes on at the start
    bed = loop(band(rate(cut(LIVE, 2, 9), st(-3)), 200, 8000, 2)[:int((secs + 1) * SR)], 1.0)[:n]
    co = np.zeros(n + SR)
    for k in range(int(secs * 2.5)): g = pops(.03, 300 + k, 1, -4) * db(-abs(r.normal(0, 7))); j = int(r.uniform(0, secs) * SR); co[j:j + len(g)] += band(g, 400, 4500, 2)
    co[:SR] += co[n:n + SR]
    return norm(laps[:n]) * db(-8) + norm(bed) + co[:n] * db(-5)

@sound(1, lufs=-18, says='the black flames put out: one last lick sucked under, a soft low thud of air closing over it, a breath of steam that dies away')
def azza_flames_end(i):
    dying = curve(L(src(OUT), pitch=-3, hp=400, lp=8000, dur=1.1, fin=.12, fout=.9, trim=False)[0], [(0, 0), (1.1, -20)])
    return mix((fade(blaze(7, .5, -6, 120, 5000), .05, .35), 0, 0), (fade(suck(.4, 0, -6, 2500), .05, .12), 0, -5), (puff(2, .3, -5, 900), .38, -1), (dying, .36, -4), (sub(.3, 70, 38, .08, .2), .38, -8), tail=.6, wet=-17, secs=1.7)

# ---------------------------------------------------------------- herself
@sound(1, lufs=-16, says='a slim woman in long heavy cloth falling dead: the breath leaves her, the body and the cloth go down on wet stone, her mask of thick glass cracks, the iron staff drops, its flame hisses out')
def fall_azza(i):
    staff = [x for t, g, p in ((.78, -3, 0), (1.0, -9, 1), (1.13, -14, 2)) for x in (L(cut(213124, 0, 1.0), t, g, pitch=-3 + p, hp=250, lp=5000, dur=.3, decay=.5), L(cut(504618, .352, .3), t, g - 3, pitch=p, hp=100, lp=2200, dur=.12))]
    return mix(L(cut(LAST, .3, .8), 0, -4, pitch=0, hp=200, lp=6000, dur=.45, fin=.01, fout=.25, trim=False), L(cut(568799, .023, .5), .26, 0, pitch=1, hp=80, lp=3000, dur=.3), L(cut(400188, 6.937, .5), .26, -4, pitch=1, hp=80, lp=1500, dur=.22),
               (cloth(0, .5, -4), .08, -3), (cloth(1, .55, -5), .3, -3), (glass(2, .3, -5, 11000), .5, -1), L(cut(BOTTLE, .5, .8), .5, -6, pitch=-6, hp=400, lp=9000, dur=.18), *staff,
               L(src(OUT), .95, -6, pitch=-4, hp=900, lp=9000, dur=.9, fin=.05, fout=.8, trim=False), (sub(.2, 90, 48), .26, -7), tail=.6, wet=-17, secs=1.95)

@sound(3, lufs=-27, says='a long heavy cape thrown up and falling: one slow flap of cloth')
def azza_cape(i):
    return mix((cloth(i, .55, -2), 0, 0), (cloth(i + 1, .4, -5, 2500), .2, -6), secs=.62)

def foot(i, k, surface='stone'):
    """A small hard-soled foot set down with care; the long cloth answers a moment later, once, and softly."""
    j = i * 2 + k; hem = curve(band(cloth(i + k, .22, 1, 4500), 500, 4500, 2), [(0, -6), (.08, 0), (.22, -16)]); gown = (of(GOWN, j, .2, pitch=1, hp=400, lp=3800, fin=.03, fout=.14, trim=False, attack=-6), .05)
    if surface == 'wood': return [(bell(of(PLANK, j, .24, pitch=2, hp=110, lp=6500, attack=3), 850, 5, .9), 0, 0), (of(SOLE, j, .05, pitch=1, hp=500, lp=5500, attack=2), 0, -7), gown + (-14,), (hem, .09, -16)] + [(a, t, g - 3) for a, t, g in W.floor_of('boots', 'wood', i, k)]
    if surface == 'water':
        w = L(cut(*POOL[(j * 2) % 5], .42), pitch=[1, -1, 2, 0, 3, 1][i], hp=250, lp=5500, dur=.26, fin=.002, fout=.2)[0]
        return [(w, 0, 0), (of(SOLE, j, .07, hp=150, lp=1200), 0, -8)] + [(a, t, g - 2) for a, t, g in W.floor_of('wire', 'water', i, k)] + [gown + (-9,), (hem, .1, -15)]
    return [(of(SOLE, j, .12, pitch=0, hp=140, lp=5500, attack=2), 0, 0), (W.lay(W.shot_of(W.HIKE, i * 2 + k + 3, .22), 0, rate_=1.4, hp=900, lp=5500, dur=.05, attack=-2)[0], .004, -11), gown + (-10,), (hem, .09, -14)]

def stride(i, surface, second=-6.0, gap=.23, wet=-22):
    out = []; gap += [-.02, .015, -.01, .03, 0, -.03][i % 6]; second += [0, -2, 1.5, -1, 2, -3][i % 6]
    for k, (at, g) in enumerate(((0.0, 0.0), (gap, second))):
        one = mix(*foot(i, k, surface)); a = int(.0015 * SR); one[:a] *= np.linspace(0, 1, a); out.append((norm(one) * db(g), at))
    return mix(*out, tail=.3, wet=wet, lp=5000)

@sound(6, lufs=-22, says='one walking stride of a light woman in long heavy cloth on stone: a small careful sole and a hem brushing after it')
def step_robe_stone(i): return stride(i, 'stone')
@sound(6, lufs=-22, says='the same on wooden planks')
def step_robe_wood(i): return stride(i, 'wood')
@sound(6, lufs=-22, says='the same in shallow water')
def step_robe_water(i): return stride(i, 'water')
@sound(3, lufs=-20, says='a light woman landing: two small soles tap down, then a lot of heavy cloth settles after her')
def land_robe(i):
    a, b = [mix((of(SOLE, [5, 1, 7][i] + q, .12, pitch=-1, hp=130, lp=5500, attack=4), 0, 0), (of(PLANK, i * 2 + q, .14, pitch=-2, hp=60, lp=700), 0, -5)) for q in (0, 1)]
    return mix((a, 0, 0), (b, .055 + .01 * i, -3), (W.lay(W.shot_of(W.HIKE, i + 2, .24), 0, rate_=1.2, hp=500, lp=3500, dur=.09, attack=-4)[0], .01, -11), (cloth(i, .45, -2, 3000), .11, -11), (sub(.1, 95, 60), 0, -10), tail=.3, wet=-22, secs=.72)

if __name__ == '__main__':
    main()
