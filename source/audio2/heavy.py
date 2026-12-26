"""Sunday (cracked bronze bell, iron chain) and Koshen (claws, breath, earth, stone).

  . ../audio/env.sh; nice -n 19 $PY heavy.py [sound ...]

Everything is a CC0 recording; the only thing made from nothing is the sub.
"""
from kit import *

# ---- recordings
BELL, TEMPLE, TITAN, SHIMMER, HAND, TONK = 73678, 668647, 674043, 270587, 791480, 390200   # five different castings
ANVIL, SLAM, BAR, RICO = 270589, 841804, 213124, 148840
CHAIN, HEAVYCHAIN, SLUMP, PLATE, DIRTCHAIN, GROAN = 611669, 791907, 453301, 167917, 376665, 878048
SWOOSH, ROPE, SLOW, SWISHES, WHIP = 475131, 719638, 475133, 875462, 735907
FALL, FALL2, DIRTFALL = 346692, 346694, 504626
CONCRETE, ROCK, ROCKS, ROCKFALL, QUAKE, CAVE, CRUST, DROPROCK, PEBBLES = 522099, 512243, 336023, 389303, 222521, 524307, 366089, 746473, 734669
BLOCKS, CLACK, SLATE, SLIDE, BIGSLIDE, HIT = 268055, 33940, 801971, 608957, 500638, 321478
SAND, SHOVELDIRT, CLAWWOOD, SCRAPE, GRIND, RUB, GRAVEL, GRAVEL2 = 651294, 353907, 830466, 667283, 390862, 846434, 569746, 569738
TEAR, CLOTH, FLESH, CELERY = 591195, 591527, 30928, 862077
KONST, OLDBELL, PIPE = 341866, 633208, 543809                  # two real church bells and the wind across a pipe
TOW, GATE, GATE2, TRUCK = 734608, 399460, 399446, 508281        # heavy chain, rusty iron gates, a truck groaning
CRACKS, ROCKFALLS, ICESTONE = 489905, 157804, 426852
BAMBOO, BAMBOO2, BAMBOO3, LOWBAMBOO = 850165, 850168, 850166, 706678
SNORT, SNORT2, SNORT3, SNORT4, BOAR, PIG, GRUNT, BEAR = 475480, 475479, 475483, 397236, 842313, 618486, 612685, 763026
STRAIN, BOLT, DEADBOLT, PIPEDRAG, ANCHOR = 496836, 191095, 629507, 164676, 347837     # steel under load, bolts, the anchor chain
STONEPUSH, DRAG, THUD, WET, BLADE, SLASH = 558254, 578488, 734629, 626405, 840716, 118792


def cut(fsid, at, secs, fin=.002, fout=None):
    """A slice picked by hand, with soft ends."""
    a = src(fsid, at, at + secs); return fade(a, fin, fout if fout is not None else secs * .35)

env_ = curve

def panned(a, line):
    """Mono into stereo along a drawn line of -1..1."""
    p = np.interp(np.linspace(0, 1, len(a)), np.linspace(0, 1, len(line)), line)
    return np.stack([a * np.cos((p + 1) * np.pi / 4), a * np.sin((p + 1) * np.pi / 4)], 1) * 1.2

def wide(a, ms=11):
    """Own tails: the two ears a little apart above 500 Hz."""
    lo = band(a, None, 500); hi = a - lo; d = int(ms / 1000 * SR)
    return np.stack([lo + pad(hi, len(a)), lo + pad(np.concatenate([np.zeros(d), hi]), len(a))], 1)

def clear(a, box=-4, air=.45):
    """Out of the box: less round 450 Hz, more air."""
    a = bell(a, 430, box, .8); return a + band(a, 6500, None, 2) * air

def peak_at(a, t):
    """Where to lay a recording so that its loudest moment is at t."""
    e = follower(np.abs(a), 5, 40); return t - int(np.argmax(e)) / SR

def part(fsid, at, dur, semis, n, decay=None):
    a = pad(onset(rate(src(fsid, at, at + dur), st(semis))), n)
    if decay: a = a * np.exp(-6.9 * np.arange(n) / SR / decay)
    return norm(fade(a, .0005, min(n / SR * .4, .5)))


def cracked(secs, semis=0.0, fsid=BELL, at=0.0, decay=None, buzz=-13, seed=0):
    """A bell's voice: the strike, a second casting 45 cents off that beats against it, and the split lip rattling."""
    a = src(fsid, at, at + min(secs * st(semis + .5) + .3, 7.5))
    n = int(secs * SR); one, two = pad(onset(rate(a, st(semis))), n), pad(onset(rate(a, st(semis + .45))), n)
    out = norm(one) + norm(two) * db(-4)
    if buzz is not None:
        t = np.arange(n) / SR; slap = np.maximum(0, np.sin(2 * np.pi * 34 * st(semis / 3) * t + seed)) ** 4
        r = band(drive(norm(one), 4), 900, 5500) * slap * np.exp(-t / .16)
        out = out + norm(r) * np.abs(out).max() * db(buzz)
    if decay: out = out * np.exp(-6.9 * np.arange(n) / SR / decay)
    return norm(fade(out, .0005, min(secs * .4, .6)))


def bronze(secs, semis=0.0, i=0, decay=None, bright=-4.0, buzz=-14, belly=True):
    """Cast bronze with its irregular overtones: two church bells for the belly, two others for the ring above."""
    n = int(secs * SR)
    body = cracked(secs, semis, decay=decay, buzz=buzz, seed=i)
    huge = part(KONST, 2.13, min(2.2, secs + .2), semis * .5 - 3 + .15 * i, n, decay)
    mid = part(TITAN, .283, min(3.3, secs * st(semis * .5 - 1) + .2), semis * .5 - 1 + .2 * i, n, decay)
    top = part(SHIMMER, .836, min(4.1, secs * st(semis * .5 - 3) + .2), semis * .5 - 3 + .25 * i, n, decay)
    return norm(body + huge * db(-3 if belly else -90) + mid * db(bright + 1) + top * db(bright - 2))


def tow(at, secs, semis=-5):
    """A heavy chain, the kind that tows: a slice of it, slowed to the size it is here."""
    return rate(cut(TOW, at, secs, .002, secs * .3), st(semis))


def mass(a, low=4, harsh=-6, grind=-9):
    """As big as a car: the belly up, the tin between 2 and 5 kHz down, and the lowest octave made rough so that small speakers tell of it too."""
    a = norm(bell(bell(a, 105, low, .7), 3000, harsh, .7)); deep = band(a, 45, 170)
    return a + norm(band(drive(norm(deep), 5), 110, 700)) * db(grind) if a.ndim == 1 else a


def thud(k=0, semis=0.0):
    """A very heavy body meeting the ground, three takes."""
    s = [.477, 2.961, 4.262][k % 3]
    return rate(onset(src(THUD, s - .06, s + .5)), st(semis))


def toneof(secs, semis, decay, fsid=BELL, a=.3, b=2.5, seed=5):
    """The note a struck bell goes on humming: its own recording, held, then left to die."""
    n = int(secs * SR); y = rate(even(src(fsid, a, b), .2, .8), st(semis))
    y = grains(y, secs, .3, 4, seed=seed, cents=4)[:n]; t = np.arange(len(y)) / SR
    y = y * np.exp(-6.9 * t / decay) * (1 - .25 * (.5 + .5 * np.sin(2 * np.pi * 3.3 * t)))
    return norm(fade(pad(y, n), .05, secs * .3))


def clinks(times, gains, i=0, seed=0, pitch=0.0):
    """Single links striking, each another one."""
    pool = [(CHAIN, .79), (CHAIN, 1.211), (CHAIN, 2.019), (CHAIN, 2.359), (CHAIN, 3.865), (CHAIN, 4.076), (CHAIN, 4.511),
            (HEAVYCHAIN, 1.09), (HEAVYCHAIN, 2.805), (HEAVYCHAIN, 4.287), (HEAVYCHAIN, 5.719)]
    r = rng('clink', i, seed); picks = r.permutation(len(pool))
    out = []
    for k, (t, g) in enumerate(zip(times, gains)):
        f, s = pool[picks[k % len(pool)]]
        out.append(L(cut(f, s, .09), t, g, hp=250, pitch=pitch + r.uniform(-2.5, .5)))
    return out


# ======================================================================== SUNDAY

def _swing(i, own):
    r = rng('swing', i, own); hit = .36 + r.uniform(-.012, .012)
    # the chain takes the weight, groaning; a wall of air goes by; far down in the bronze something answers
    groan = rate(cut(STRAIN, [1.85, 2.0, 4.5, 2.1][i], .6, .06, .2), st(-9)); groan = L(groan, 0, -5, hp=60, lp=1100, trim=False, drive_=2)
    links = L(tow([1.433, 3.228, 6.324, 4.903][i], .42, -8), .02, 0, hp=140, lp=2600, trim=False, drive_=2.2)
    snap = L(tow([.694, 2.137, 2.606, 7.009][i], .24, -7), hit + .08, 1, hp=140, lp=2600, drive_=2.4)
    links, snap = [(bell(x[0], 1100, 7, .8),) + tuple(x[1:]) for x in (links, snap)] # links as thick as an arm, not a necklace
    low = rate(fade(src(LOWBAMBOO), .03, .35), st([-9, -10, -8, -9.5][i])); sw = rate(src(SWOOSH), st([-12, -13, -11, -12.5][i]))
    air = mix(L(low, peak_at(low, hit), 2, hp=45, lp=900, trim=False, drive_=1.6), L(sw, peak_at(sw, hit), 0, hp=60, lp=2600, trim=False))
    ring = bronze(1.3, [-11, -12, -10.3, -11.5][i], i, decay=1.5, bright=-14, buzz=-8); ring = band(ring, 50, 1500) * np.minimum(1, np.arange(len(ring)) / (.05 * SR))
    push = (sub(.5, 72, 38, .09, .42), hit - .1, -3)
    if own:
        side = [1, -1, 1, -1][i]; air = panned(air, [.6 * side, .5 * side, 0, -.55 * side, -.65 * side])
    links, snap = [(bell(x[0], 2500, -4, .7),) + tuple(x[1:]) for x in (links, snap)] # many of these at once hurt up there
    a = mix((air, 0, 0), push, groan, links, snap, (ring, hit, -4 if own else -3), tail=.7 if own else .9, wet=-18 if own else -13, stereo=own, secs=1.6)
    return np.stack([mass(a[:, 0]), mass(a[:, 1])], 1) if own else mass(a)


@sound(4, lufs=-18, says='your own swing: an iron bell clapper on a chain whirled past you: chain takes up, heavy air, the clapper ringing low bronze at the end of its arc, no hit')
def swing(i): return _swing(i, True)

@sound(4, lufs=-18, says='someone else swinging the iron clapper on its chain past: chain, heavy air, a low bronze ring, no hit')
def swing_near(i): return _swing(i, False)


@sound(4, lufs=-13, says="a bronze bell as big as a car swung into a body: one enormous dull blow, deep cracked bronze growling after it, heavy chain")
def swing_hit(i):
    semis = [-10, -11, -9.2, -10.6][i]
    ring = band(bronze(1.7, semis, i, decay=1.7, bright=-12, buzz=-5), 50, 2400)
    a = mix(L(cut(CONCRETE, [0, .012, .02, .006][i], .05), 0, -11, hp=1200, lp=5000, dur=.03, drive_=2),
            L(thud(i, -3), 0, 0, hp=45, lp=700, dur=.34, drive_=2.6),
            (sub(.36, 96, 42, .05, .3), 0, 2),
            L(cut(CRACKS, 1.279, .12, .001, .08), .001, -3, hp=700, lp=2600, pitch=[-5, -6, -4, -5.5][i], drive_=2.4), # bronze giving way
            L(ring, .004, -1, trim=False, drive_=2.0),
            L(cut(SLAM, 0, .5, .001), .003, -6, pitch=[-10, -11, -9, -10.5][i], hp=90, lp=2200, dur=.4, drive_=2),
            L(cut(CELERY, [.926, 1.739, 8.379, 10.349][i], .1, .001, .05), .004, -9, hp=250, lp=4000, pitch=-9, drive_=2),
            L(tow([8.52, 9.69, 10.033, 3.805][i], .6, -10), .22, -10, hp=100, lp=3000),
            tail=.8, wet=-16, secs=1.9)
    return mass(a, 3, -6)


@sound(exact=.5, lufs=-17, says='0.5 s wind-up: a heavy chain cinched tight, metal grinding on metal harder and harder, then an iron bolt slams home')
def ring_windup(i):
    n = int(.5 * SR)
    scrape = rate(cut(PIPEDRAG, 1.45, .7, .02, .05), np.linspace(st(-5), st(-1), 20))[:n]
    bend = rate(cut(STRAIN, 2.0, .7, .02, .05), st(-3))[:n]
    bolt = onset(src(DEADBOLT, .5, .75))
    a = mix(L(tow(4.903, .22, -6), 0, 1, hp=120, trim=False),
            L(tow(.694, .14, -5), .02, -1, hp=200),
            (env_(pad(scrape, n), [(0, -20), (.08, -13), (.42, -1), (.5, -4)]), 0, -1),
            (env_(pad(bend, n), [(0, -22), (.2, -12), (.42, -3), (.5, -6)]), 0, -5),
            L(tow(2.606, .16, -5), .18, -6, hp=250),
            L(tow(7.487, .12, -3), .3, -5, hp=300),
            L(bolt, .425, 3, pitch=-4, hp=150, dur=.07, drive_=2.0),
            L(cut(BOLT, .575, .08), .425, -1, pitch=-6, hp=200),
            L(cut(ANVIL, .283, .06), .427, -3, pitch=-8, hp=500, dur=.05),
            (sub(.07, 110, 55, .02, .06), .425, -3))[:n]
    return clear(a, -3, .25)


@sound(exact=2.0, lufs=-17, says='a shield: the clapper strikes a great cracked bell and a dome of bronze sound rings up round a person and stands humming for two seconds')
def ring_up(i):
    n = int(2.0 * SR)
    strike = bronze(2.0, -10, 0, decay=3.0, bright=-7, buzz=-6)
    body = even(src(BELL, .3, 2.5), .2, .8); old = even(src(OLDBELL, .15, 2.4), .2, .8)
    hum = np.zeros(n)
    for x, semi, g, at in [(body, -10, 1.0, .1), (body, -9.5, .8, .12), (old, -9, .8, .1), (body, -3, .3, .2)]:
        y = rate(x, st(semi)); j = int(at * SR); y = y[:n - j]; hum[j:j + len(y)] += y * g
    shim = grains(even(src(SHIMMER, .9, 3.4), .2, 1.0), 2.0, .25, 5, seed=7, cents=5)
    t = np.arange(n) / SR; wob = 1 - .16 * (.5 + .5 * np.sin(2 * np.pi * 3.7 * t))
    hum = norm(hum) * wob; shim = shim * (1 - .3 * (.5 + .5 * np.sin(2 * np.pi * 3.7 * t + 1.9)))
    rattle = norm(band(drive(hum, 3.5), 900, 4000)) * np.maximum(0, np.sin(2 * np.pi * 27 * t)) ** 4
    a = mix(L(cut(ANVIL, .283, .25), 0, -5, pitch=-7, hp=500),
            L(cut(SLAM, 0, .5, .001), 0, -4, pitch=-5, hp=150, drive_=1.6),
            (strike, 0, 0),
            (sub(.9, 80, 40, .12, .8), 0, 1),
            (env_(hum, [(0, -30), (.12, -30), (.4, -3), (1.6, -3), (2.0, -9)]), 0, -4),
            (env_(rattle, [(0, -30), (.2, -12), (.5, 0), (2.0, -8)]), 0, -20),
            (env_(band(shim, None, 5000), [(0, -30), (.15, -18), (.5, -3), (1.6, -5), (2.0, -12)]), 0, -23),
            *clinks([.03, .14], [-11, -15], i, 12, pitch=-4),
            tail=.9, wet=-17)
    return fade(pad(mass(a, 3, -5), n), 0, .06)


@sound(4, lufs=-16, says='a bullet stopped dead by the bell shield: a ricochet crack and a short warm bronze TONK, unmistakably blocked')
def ring_hit(i):
    n = int(.8 * SR); semis = [-3, -4.5, -1.5, -2.6][i]
    tonk = norm(part(TITAN, .283, 1.2, semis, n, .8) + part(TONK, .018, 1.2, semis - 2, n, .7) * db(-4) + cracked(.8, semis, decay=.6, seed=i) * db(-5))
    bloom = band(part(KONST, 2.13, 1.0, semis * .5, n, .5), 450, 1300)
    zing = cut(RICO, [.028, .446, .871, 1.362][i], .26, .001, .16)
    return clear(mix(L(cut(ANVIL, .283, .09, .0005), 0, -5, pitch=semis / 2 - 2, hp=900, dur=.07, drive_=2.0),
                     L(zing, .002, -3, hp=1500, dur=.22),
                     L(tonk, 0, 0, hp=300, trim=False, drive_=2.0),
                     (bloom, 0, -3),
                     L(cut(HIT, .455, .1), 0, -9, pitch=-4, hp=200, lp=5000, dur=.07),
                     (sub(.18, 140, 70, .03, .14), 0, -6),
                     tail=.55, wet=-16, secs=.85), -1, .25)


@sound(lufs=-18, says='the humming bell shield dying: the bronze note sags lower with a buzzing rattle and dies, heavy iron links drop into a dead pile')
def ring_down(i):
    n = int(1.3 * SR); t = np.arange(n) / SR
    hum = toneof(1.3, -3, 2.4, a=.3, b=2.5, seed=5) + toneof(1.3, -2.6, 2.0, seed=6) * .7 + toneof(1.3, -2, 2.2, OLDBELL, .15, 2.4, 8) * .8
    fall = np.array([1.0, .99, .95, .89, .82, .76])
    low = norm(rate(hum, fall))[:n]; m = len(low)
    rattle = norm(band(drive(low, 4), 700, 3500)) * np.maximum(0, np.sin(2 * np.pi * np.cumsum(np.linspace(30, 14, m)) / SR)) ** 4
    low = fade(low * np.exp(-2.2 * np.arange(m) / SR), .008, .4); rattle = env_(rattle, [(0, -16), (.3, -2), (.7, -4), (1.3, -24)])
    a = mix((low, 0, 0), (rattle, 0, -11),
            L(tow(9.69, .5, -10), .55, -5, hp=90, lp=3000),
            L(src(ANCHOR, 6.6, 7.2), .62, -7, hp=50, lp=3000, dur=.45),
            L(cut(SLUMP, .234, .55, .004, .25), .78, -6, hp=150, pitch=-7, lp=4000),
            L(thud(1, -2), .8, -10, hp=50, lp=500, dur=.3),
            tail=.8, wet=-16, secs=1.6)
    return clear(a, -3, .15)


@sound(exact=.7, lufs=-17, says='0.7 s wind-up: a giant heaving a huge bell off their back: steel straining low and slow, heavy links paying out, the hollow bronze shifting, a dense shove of air')
def bell_throw(i):
    n = int(.7 * SR)
    hull = rate(cut(STRAIN, 4.5, 1.0, .05, .1), st(-13))[:n]
    bronze_ = band(bronze(1.4, -12, 1, decay=4, bright=-14, buzz=-6), 45, 1200)[int(.1 * SR):][:n]
    deep = rate(src(LOWBAMBOO), st(-12)); sw = rate(src(SWOOSH), st(-14))
    a = mix(L(hull, 0, -5, hp=50, lp=700, trim=False, drive_=2.4),
            (env_(pad(bronze_, n), [(0, -18), (.3, -8), (.64, 0), (.7, -5)]), 0, -1),
            *[L(tow(at, .3, -11), t, g, hp=90, lp=2800, drive_=1.6) for t, at, g in [(0, 1.433, -5), (.2, 3.228, -5), (.37, 4.903, -4), (.52, 6.324, -3)]],
            L(deep, peak_at(deep, .62), 2, hp=40, lp=700, trim=False, drive_=1.8), L(sw, peak_at(sw, .62), 0, hp=50, lp=1800, trim=False),
            (sub(.5, 34, 66, .2, 1.0), .2, 0))[:n]
    return mass(env_(a, [(0, -9), (.2, -7), (.5, -3), (.64, 0), (.7, -6)]), 4, -8)


@sound(exact=.4, lufs=-16, says='0.4 s: a bell as big as a car falling through the air: wind roaring across its hollow mouth and a low bronze drone coming closer')
def bell_fall(i):
    n = int(.4 * SR); fall = np.linspace(1.15, .8, 40)
    drone = band(rate(bronze(1.2, -10, 2, decay=5, bright=-12, buzz=-5)[int(.12 * SR):], fall), 45, 1500)[:n]
    old = rate(src(OLDBELL, .2, 1.2), fall * st(-11))[:n]
    pipe = rate(rate(src(PIPE, 3.5, 5.0), st(-14)), fall)[:n]
    rush = rate(src(SWOOSH), st(-13))[::-1][-n:]
    a = mix((pad(drone, n), 0, 0), (pad(old, n), 0, -4), L(pad(pipe, n), 0, -5, lp=900, trim=False), L(pad(rush, n), 0, -4, hp=50, lp=2200, trim=False), (sub(.4, 70, 40, .2, 1.4), 0, -2))[:n]
    return fade(mass(env_(a, [(0, -14), (.2, -7), (.4, 0)]), 4, -6), .02, .006)


@sound(lufs=-11, says='a bronze bell as big as a car lands on a stone street: flagstone crack, deep boom, the cracked bell ringing out, heavy stone and chain skittering')
def bell_land(i):
    voice = bronze(3.0, -12, 0, decay=3.6, bright=-9, buzz=-5)
    high = bronze(2.0, -6, 2, decay=1.6, bright=-8, buzz=-8)
    a = mix(L(cut(HIT, .455, .25), 0, 0, pitch=-3, hp=500, drive_=1.8),
            L(cut(CRACKS, 1.279, .3, .001, .2), 0, -3, hp=900),
            L(cut(ANVIL, .283, .1), 0, -5, pitch=-4, hp=900),
            L(cut(BLOCKS, 8.391, .6, .001, .2), .002, -5, pitch=-4, hp=70, drive_=1.6),
            L(src(DIRTFALL, .42, 1.6), 0, -6, pitch=-5, hp=35, lp=220, drive_=2, dur=.7),
            (sub(1.0, 76, 33, .08, .85), 0, 3),
            L(cut(SLAM, 0, 1.4, .001), .003, -4, pitch=-8, hp=350, drive_=1.8),
            L(voice, .012, 3, hp=45, trim=False, drive_=2.2),
            L(high, .02, -8, hp=250, trim=False),
            (toneof(3.0, -12, 4.2), .05, -8), (toneof(2.6, -9, 3.2, OLDBELL, .15, 2.4, 9), .05, -11),
            L(cut(ROCKS, .553, 1.8, .01, .6), .09, -10, hp=700),
            L(cut(BLOCKS, 12.018, 1.0, .002, .4), .38, -12, hp=200),
            L(tow(6.324, .8, -5), .3, -11, hp=300),
            L(cut(CLACK, .494, .5, .001, .2), .62, -13, hp=800, pitch=-5),
            L(cut(BLOCKS, 15.989, .5, .001, .2), .9, -15, hp=200, pitch=-2),
            L(cut(GRAVEL, .155, 1.6, .01, .7), .6, -15, hp=1200),
            L(cut(SLUMP, .234, .8, .005, .3), .13, -12, hp=350, pitch=-4),
            tail=1.5, wet=-13)
    return fade(pad(mass(a, 3, -4), int(3.3 * SR)), 0, .8)


@sound(4, lufs=-16, says='a bullet hitting a huge bronze bell used as cover: a sharp ricochet ping and a deep cracked bronze bong ringing')
def bell_hit(i):
    semis = [-3, -4.5, -2, -3.8][i]
    bong = bronze(1.4, semis, i, decay=1.7, bright=-3, buzz=-12, belly=False)
    a = mix(L(cut(ANVIL, .283, .2, .0005), 0, -3, pitch=[1, 3, 0, 2][i], hp=1800, dur=.16),
            L(cut(RICO, [.028, .446, .871, 1.362][i], .32, .001, .2), .004, -8, hp=1500),
            L(cut(SLAM, 0, .5, .001), 0, -10, pitch=semis - 1, hp=600, dur=.3, drive_=1.6),
            L(bong, 0, 0, hp=90, trim=False),
            (sub(.3, 110, 55, .04, .24), 0, -8),
            tail=.8, wet=-15, secs=1.4)
    return clear(a, -5, .4)


@sound(lufs=-13, says='a great bronze bell cracking apart and collapsing: a hard stress snap, a discordant clang, the note bending and dying, thick slabs dropping dead onto stone')
def bell_break(i):
    clash = norm(cracked(.6, -5.0, decay=.6, buzz=-3) + cracked(.6, -3.4, decay=.5, buzz=-3, seed=4))
    voice = bronze(1.9, -11, 1, decay=1.8, bright=-9, buzz=-3); voice = rate(voice, np.array([1.0, 1.0, .93, .82, .72, .66]))
    a = mix(L(cut(ANVIL, .283, .05, .0005), 0, 0, pitch=3, hp=1500, dur=.04, drive_=2.5),
            L(cut(ICESTONE, 16.779, .09, .001, .05), 0, 0, hp=600, pitch=1, drive_=2.0),
            L(cut(CRACKS, 2.042, .08), .004, -3, hp=1500, drive_=2.0),
            L(clash, .11, -1, hp=300, trim=False),
            L(cut(ANVIL, .283, .2), .11, -3, pitch=-6, hp=500),
            L(cut(CRACKS, 1.279, .2), .11, -5, hp=700, pitch=-4),
            (sub(.9, 90, 32, .06, .7), .12, 2),
            L(voice, .12, 1, hp=50, trim=False, drive_=2),
            L(thud(0, -1), .36, -2, hp=45, lp=1600, drive_=1.8),
            L(cut(BLOCKS, 8.391, .35, .001, .25), .36, -5, hp=60, pitch=-9, lp=2200),
            L(thud(1, -3), .66, -3, hp=45, lp=1400, drive_=1.8),
            L(cut(SLAM, 0, .5, .001), .66, -9, pitch=-10, hp=100, lp=2500),
            L(thud(2, -5), 1.02, -6, hp=45, lp=1100, drive_=1.6),
            L(cut(BLOCKS, 12.018, .35, .001, .25), 1.02, -9, hp=60, pitch=-9, lp=1800),
            L(cut(ROCKS, 1.457, .8, .01, .5), .45, -17, hp=600, lp=5000, pitch=-4),
            tail=1.2, wet=-14)
    return fade(pad(mass(a, 3, -4), int(2.8 * SR)), 0, .6)


@sound(exact=1.5, lufs=-14, says='1.5 s wind-up of an ultimate: a giant drags a huge bell back: rusted iron groaning under strain, heavy chain ratcheting taut, a hollow bronze moan swelling, one bronze clack half way')
def toll_windup(i):
    n = int(1.5 * SR)
    groan = src(GATE2, .048, 1.7); groan = rate(groan, np.linspace(st(-6), st(-1), 30))[:n]
    truck = cut(TRUCK, 1.675, 1.2, .02, .1)
    pipe = rate(src(PIPE, .408, 2.5), np.linspace(st(-13), st(-8), 30))[:n]
    moan = grains(even(src(OLDBELL, .2, 2.4), .2, 1.0), 1.5, .3, 5, seed=21, cents=6)
    mark = bronze(.75, -9, decay=.8, bright=-8, buzz=-5)
    run = [.02, .3, .52, .9, 1.04, 1.15, 1.24, 1.31, 1.37]
    slots = [.694, 1.433, 2.137, 2.606, 2.828, 3.228, 3.588, 3.805, 7.009]
    links = [L(tow(a, .16 if t > 1 else .24, -6 + k * .4), t, -8 + k * .8, hp=200) for k, (t, a) in enumerate(zip(run, slots))]
    a = mix((pad(groan, n), 0, -1),
            L(truck, .28, -5, pitch=-3, hp=80, trim=False),
            L(cut(GATE, 1.949, 1.0, .1, .1), .5, -5, pitch=-4, hp=150, trim=False),
            (env_(pad(pipe, n), [(0, -18), (1.0, -6), (1.5, 0)]), 0, -3),
            (env_(moan, [(0, -24), (.8, -8), (1.45, 0)]), 0, -4),
            (sub(1.5, 28, 62, .7, 4.0) * np.linspace(.1, 1, n) ** 2, 0, -5),
            L(mark, .75, 1, hp=60, trim=False, drive_=2), L(cut(ANVIL, .283, .08), .75, -6, pitch=-6, hp=700),
            *links)[:n]
    return mass(env_(a, [(0, -9), (.7, -8), (.76, -2), (.9, -7), (1.43, 0), (1.46, -5), (1.5, -16)]), 3, -6)


@sound(lufs=-10, says='the ultimate: one colossal stroke of iron on a great cracked bronze bell heard across a whole city: searing clang, enormous boom, a shuddering ring for seconds')
def toll(i):
    n = int(4.2 * SR)
    konst = part(KONST, 2.13, 2.2, -8, int(3.0 * SR))
    old = part(OLDBELL, .02, 2.5, -8, int(3.2 * SR))
    main = cracked(4.2, -7, decay=5.5, buzz=-8)
    deep = cracked(4.2, -14, decay=5.2, buzz=-12, seed=2)
    titan = part(TITAN, .283, 3.3, -9, n, 3.6)
    titan2 = part(TITAN, .283, 3.3, -8.4, n, 3.0)
    shim = part(SHIMMER, .836, 4.1, -7, n, 3.8)
    shim2 = part(SHIMMER, .836, 4.1, -1, int(2.8 * SR), 2.4)
    ring = mix((main, 0, -2), (konst, 0, 0), (old, .002, -2), (titan, .004, -3), (titan2, .004, -5), (shim, .006, -10), (shim2, .006, -14))
    t = np.arange(len(ring)) / SR; depth = np.minimum(.42, t * .22); ph = 2 * np.pi * np.cumsum(4.2 - .45 * np.minimum(t, 4)) / SR
    ring = ring * (1 - depth * (.5 - .5 * np.cos(ph)))
    clang = mix(L(cut(ANVIL, .283, .3), 0, 0, pitch=-4, hp=1200, drive_=2.0),
                L(cut(SHIMMER, .836, .35, .001, .2), 0, -2, hp=1500, drive_=2.0),
                L(cut(HIT, .455, .12), 0, -4, hp=1500),
                L(cut(SLAM, 0, .5, .001), 0, -3, pitch=-3, hp=800, drive_=2.0))
    a = mix((clang, 0, -2),
            L(ring, .004, 0, hp=130, trim=False, drive_=2.0),
            L(deep, .01, -6, hp=50, lp=1800, trim=False, drive_=1.6),
            L(src(DIRTFALL, .42, 1.6), 0, -10, pitch=-6, hp=30, lp=200, dur=.8, drive_=2),
            (sub(2.0, 70, 33, .12, 1.7), 0, -3))
    a = bell(a, 270, -5, 1.0)
    a = echo(a, [(.19, -12), (.41, -16), (.83, -21)], 3800)
    a = room(a, 2.6, -13, lp=9000, pre=.03)
    return fade(pad(clear(a, -2, .4), n), 0, 1.0)


@sound(lufs=-15, says='you are stunned: a hard dry snap like a slap on both ears, then a thin piercing ear-ring that slides down and dies as if the world were a tape being stopped')
def staggered(i):
    n = int(1.3 * SR); t = np.arange(n) / SR
    fall = np.interp(t, [0, .08, .5, 1.3], [1, .985, .72, .4])                        # everything sinks, no bell does that
    def ear(hz, seed):
        ph = 2 * np.pi * np.cumsum(hz * fall * (1 + .004 * drift(n, seed, 6.0))) / SR
        g = grains(even(src(SHIMMER, .9, 3.2), .2, 1.0), 1.3 * 1.05, .3, 5, seed=seed, cents=4); g = pad(rate(g, st(4) * fall[::400]), n)
        return norm(np.sin(ph) + .5 * np.sin(1.006 * ph) + .3 * np.sin(1.5 * ph)) + .5 * norm(band(g, 1500, 4000))
    ring = np.stack([ear(2350, 81), ear(2368, 82)], 1)
    ring = env_(ring, [(0, -30), (.012, 0), (.25, -2), (.6, -9), (1.0, -20), (1.28, -40)])
    stop = rate(even(src(QUAKE, 6.5, 9.6), .15, .8), np.interp(np.linspace(0, 1, 60), [0, .5, 1], [st(7), st(-3), st(-16)])); stop = env_(pad(stop, n), [(0, -30), (.02, 0), (.4, -5), (.9, -16), (1.25, -40)])
    snap = mix(L(cut(CRACKS, 1.279, .3, .001, .1), 0, 0, hp=700, lp=6500, pitch=0, drive_=2.8, dur=.07), L(cut(CRACKS, .873, .3, .001, .1), .001, -2, hp=900, lp=6500, pitch=2, drive_=2.6, dur=.06),
               L(cut(BLOCKS, 8.391, .3, .001, .1), 0, -3, pitch=2, hp=350, drive_=2, dur=.08), secs=.2)
    return mix((wide(snap, 9), 0, 3), L(onset(src(FALL, .48, 1.0)), 0, -1, hp=50, lp=450, dur=.2, drive_=2), (sub(.45, 120, 30, .16, .4), 0, 0),
               (ring, .015, -5), (wide(band(stop, 90, 900), 14), .02, -6), stereo=True, secs=1.3)


@sound(lufs=-15, says='a heavy armoured giant falling dead onto stone: a knee hits, then the whole body with grit, heavy chain pouring after, and the hollow bronze clonk of the bell tipping over')
def fall_sunday(i):
    a = mix(L(cut(HIT, .455, .2), 0, -6, pitch=-4, hp=150, drive_=1.6),
            L(src(FALL2, .5, .9), 0, -5, hp=60, lp=1800, dur=.2),
            L(cut(CLOTH, .404, .12), 0, -12, pitch=-5, hp=400),
            L(src(DIRTFALL, .42, 1.6), .42, -1, pitch=-2, hp=40, lp=4000, drive_=1.6),
            (sub(.6, 85, 32, .06, .45), .42, -3),
            L(cut(GRAVEL, 1.472, .8), .45, -10, hp=700),
            L(tow(8.52, .6, -6), .55, -8, hp=200),
            L(tow(10.033, .4, -6), .82, -12, hp=200),
            L(bronze(1.2, -8, 1, decay=.9, bright=-14, buzz=-9), 1.02, -5, hp=80, lp=2600, trim=False),
            L(cut(SLAM, 0, .7, .001), 1.02, -5, pitch=-9, hp=120, drive_=1.6),
            L(cut(HIT, .455, .15), 1.02, -10, pitch=-6, hp=300),
            L(cut(SLUMP, .831, .5), 1.2, -13, hp=250, pitch=-4),
            tail=.9, wet=-15)
    return fade(pad(clear(a, -4, .4), int(2.3 * SR)), 0, .4)


# ======================================================================== KOSHEN

def huff(i, semis=-1):
    """His breath: a big animal blowing through its nose. Never a voice."""
    pool = [(SNORT3, .026, .5), (SNORT4, .60, .5), (SNORT4, 2.09, .5), (SNORT2, .045, .45), (SNORT, .08, .45)]
    f, s, d = pool[i % len(pool)]
    return rate(cut(f, s, d, .006, d * .4), st(semis))


def claws(i, own, spread=.062):
    """Three talons one after the other, each lower than the last: horn through air with stone grit on it."""
    out = []
    r = rng('claws', i)
    for k in range(3):
        p = [0, -2.5, -5][k] + r.uniform(-.6, .6)
        blade = mix(L(rate(onset(src(SLASH)), st(-11 + p)), 0, 0, hp=350, lp=3600, dur=.075, attack=5, drive_=1.6),
                    L(cut([SCRAPE, GRIND, SCRAPE][k], [.489, .339, 1.131][k], .08, .002, .04), .004, -4, hp=500, lp=3800, pitch=-6 + p, drive_=2),
                    L(cut(CLAWWOOD, [1.883, 3.417, 12.195][(i + k) % 3], .05, .001, .025), 0, -5, hp=400, lp=3500, pitch=-6 + p, drive_=2.2))
        if own:
            side = 1 if i % 2 == 0 else -1
            blade = panned(blade, [side * (.65 - .5 * k), side * (.45 - .5 * k)])
        out.append((blade, .11 + spread * k + r.uniform(-.003, .003), [-1, 0, 1][k]))
    return out


def _claw_swing(i, own):
    low = rate(fade(src(LOWBAMBOO), .01, .3), st([-2, -1, -3, 0][i]))
    heave = rate(cut(CLOTH, [1.405, 2.548, .404, 1.405][i], .4, .02, .2), st([-8, -7, -9, -8.5][i]))
    deep = rate(src(SWOOSH), st([-7, -6, -8, -9][i]))
    snort = shape(huff(i, -1), 4, 0)
    grunt = cut(BOAR, [.031, .886, .031, .886][i], .2, .006, .1)
    shove = bell(mix((low, peak_at(low, .2), 0), L(heave, peak_at(heave, .19), -2, trim=False), L(deep, peak_at(deep, .2), -3, hp=70, lp=2500, trim=False)), 200, 5, .8)
    layers = claws(i, own) + [L(snort, 0, -5, hp=90, pitch=-4, trim=False, drive_=1.8),
                              L(grunt, 0, -5, hp=70, pitch=-6, drive_=2),
                              L(shove, 0, -5, hp=60, trim=False),
                              (sub(.22, 75, 48, .05, .18), .14, -9)]
    a = mix(*layers, tail=.5 if own else .85, wet=-19 if own else -15, stereo=own, secs=.85)
    if not own: a = echo(a, [(.047, -11), (.083, -15)], 4500)[:int(.85 * SR)]
    return clear(a, -2, 0)


@sound(4, lufs=-19, says='your own swipe with three great digging claws: a short animal snort, three fast raking scrapes and a low push of air')
def claw_swing(i): return _claw_swing(i, True)

@sound(4, lufs=-19, says='a burrowing beast swiping at you with three great claws: a snort, three fast scrapes, air cut')
def claw_swing_near(i): return _claw_swing(i, False)


@sound(4, lufs=-14, says='three claws tearing into a body: three wet ripping strokes one after another over a tight heavy thud')
def claw_hit(i):
    rips = []
    for k in range(3):
        t = k * .078; p = [0, -2, -4][k]
        rips.append(L(cut(TEAR, .076 + .05 * ((i + k) % 3), .07, .001, .03), t, 0, hp=700, lp=5500, pitch=-5 + p, drive_=2.4))
        rips.append(L(cut(FLESH, [.042, .25, .5, .72][(i + k) % 4], .08, .001, .03), t + .003, 0, hp=250, lp=4500, pitch=-7 + p, dur=.06, drive_=2.4))
        rips.append(L(cut([SCRAPE, GRIND, SCRAPE][k], [.489, .339, 1.131][k], .06, .001, .03), t, -5, hp=600, lp=4500, pitch=-5 + p, drive_=2))
        rips.append((sub(.1, 130 - 18 * k, 62 - 6 * k, .02, .09), t, -4 + 2 * k))
    a = mix(*rips,
            L(onset(src(WET, .1, .5)), .16, -1, pitch=[-3, -4, -5, -2][i], hp=50, lp=1800, dur=.24, drive_=2.2),
            L(cut(BOAR, [.031, .886, .031, .886][i], .26, .006, .14), .05, -8, hp=70, lp=2500, pitch=-7, drive_=2),
            tail=.55, wet=-19, secs=.95)
    return clear(a, -2, .05)


@sound(6, lufs=-21, exact=.3, says='0.3 s: claws hooking under stone and a heavy lump coming loose with a deep pop')
def rubble_lift(i):
    k = i % 3; r = rng('lift', i); p = r.uniform(-2.5, 1.5) - 1.5 * (i > 2); pop = .15 + r.uniform(-.02, .03)
    slate = rate(cut(SCRAPE, [.489, .339, 1.131][k], .2, .001, .06), st(-2 + p))
    grate = rate(cut(DRAG, [.85, 3.55, 4.8][k] + .25 * (i > 2), .4, .01, .05), np.linspace(.6, 1.0, 20) * st(p))
    claw = L(cut(CLAWWOOD, [1.883, 3.417, 12.195][k], .08), 0, -5, hp=600, pitch=-3 + p, drive_=2.0)
    a = mix(claw, L(slate, .01 * (i > 2), [-5, -9, -6, -12, -5, -8][i], hp=900, lp=7000, drive_=2.0, dur=[.07, .05, .09, .05, .1, .06][i]),
            L(grate, .02, [-7, -4, -9, -3, -6, -5][i], hp=80, lp=3000, trim=False, drive_=1.8),
            L(cut(CRACKS, [.873, 2.042, 3.353][(i + 1) % 3], .14, .001, .06), pop + .002, [-6, -2, -9, -4, -3, -8][i], hp=1200, lp=8000, pitch=p, drive_=1.8),
            L(thud(i % 3, p), pop, 1, hp=60, lp=450, dur=.15, drive_=2.5),
            L(cut(BLOCKS, [1.625, 4.213, 6.881, 2.967, 8.391, 12.018][i], .14), pop + .003, 0, hp=80, pitch=-6 + p, drive_=1.8),
            (sub(.14, 105, 55, .04, .2), pop, -3))[:int(.3 * SR)]
    return clear(env_(bell(a, 170, 3, .9), [(0, -5), (.05, -11), (pop - .005, -3), (pop, 0), (.22, -3), (.3, -10)]), -3, .25)


@sound(6, lufs=-19, says='hurling a heavy rock: a throaty animal grunt, a great weight of stone heaved off the claws, chunks clacking and tumbling')
def rubble_throw(i):
    k = i % 3; r = rng('throw', i); p = r.uniform(-2, 1.5); late = r.uniform(0, .05, 6); g = r.uniform(-4, 1, 6)
    bark = [cut(BOAR, .031, .36, .006, .14), cut(BOAR, .886, .36, .006, .14), cut(GRUNT, .111, .36, .006, .14)][(i + i // 3) % 3]
    heave = rate(cut(CLOTH, [1.405, 2.548, .404][k], .5, .01, .2), st(-8 + p))
    sw = rate(src(LOWBAMBOO), st([-3, -4, -2][k] + p))
    push = rate(cut(STONEPUSH, [.08, .3, .5][k], .4, .01, .15), st([0, 1, -1][k] - 2 * (i > 2)))
    a = mix(L(bark, 0, [-2, -5, -3, -9, -2, -6][i], hp=90, pitch=[0, 0, 0, -2, -3, 1][i], drive_=2.0),
            L(push, .02, 1, hp=60, lp=5000, trim=False, drive_=1.8),
            L(thud(k, 1 + p), .1, -3, hp=55, lp=600, dur=.2, drive_=2.0),
            L(heave, peak_at(heave, .13), -4, hp=90, trim=False),
            L(sw, peak_at(sw, .13), -2, hp=50, trim=False),
            L(cut(CLACK, .494, .16, .001, .08), .1 + late[0], -3 + g[0], pitch=[-7, -9, -6, -10, -8, -5][i], hp=250),
            L(cut(BLOCKS, [8.391, 10.147, 14.552, 4.213, 12.018, 1.625][i], .3, .001, .15), .15 + late[1], 1 + g[1], hp=90, pitch=-3 + p),
            L(cut(BLOCKS, [2.967, 5.416, 6.881, 11.224, 8.391, 15.989][i], .2, .001, .1), .24 + 2 * late[2], -3 + g[2], hp=250, pitch=1 + p),
            L(cut(BLOCKS, [11.224, 15.989, 2.967, 5.416, 1.625, 10.147][i], .16, .001, .08), .38 + 2 * late[3], -8 + g[3], hp=300, pitch=3),
            L(cut(ROCKS, [.553, .911, 1.954][k], .5, .003, .25), .15 + late[4], -6 + g[4], hp=600, lp=8000),
            L(cut(GRAVEL, [.155, 1.901, 2.47][k], .5, .003, .25), .22 + late[5], -12 + g[5], hp=900, lp=8000),
            (sub(.25, 80, 40, .05, .2), .11, -5),
            tail=.65, wet=-16, secs=.95)
    return clear(a, -3, .2)


@sound(4, lufs=-13, says='a thrown boulder smashing to pieces: rock cracking apart, a heavy boom, stone blocks and grit raining down')
def rubble_hit(i):
    a = mix(L(cut(CONCRETE, [0, .015, .03, .008][i], .25, .001), 0, -2, hp=900, dur=.12, pitch=[0, -2, 1, -1][i], drive_=2.2),
            L(cut(ROCK, ROCKHITS[i], .5, .001, .2), 0, -2, hp=120, dur=.4, pitch=[-2, -3, -1, -4][i], drive_=2.2),
            L(cut(BLOCKS, [1.625, 4.213, 8.391, 12.018][i], .5, .001, .2), .004, 0, hp=80, pitch=-3, drive_=2.0),
            (sub(.5, 90, 34, .05, .4), 0, -3),
            L(cut(CLACK, .494, .3, .001, .15), .12, -10, hp=700, pitch=[-4, -7, -2, -6][i]),
            L(cut(BLOCKS, [10.147, 11.224, 14.552, 15.989][i], .4, .001, .2), .24, -10, hp=200, pitch=2),
            L(cut(ROCKS, [.553, .911, 1.457, 1.954][i], .9, .005, .4), .08, -9, hp=600),
            L(cut(PEBBLES, [.185, 1.841, 4.227, 5.476][i], .7, .005, .3), .2, -12, hp=1200, pitch=-3),
            tail=.8, wet=-15, secs=1.4)
    return clear(a, -5, .5)

ROCKHITS = [.37, 2.658, 4.197, 6.675]


@sound(exact=.9, lufs=-18, says='0.9 s wind-up: heavy claws chopping into packed earth and stone, slow and heavy then quicker and louder, grunting')
def dig_scrape(i):
    scoops = []
    for k, (t, g) in enumerate(zip([0, .24, .43, .57, .68, .77], [-3, -3, -2, -1, -.5, 0])):
        s = [1.648, .324, 4.987, 3.257, 7.406, 6.962][k]
        scoops.append(L(cut(SHOVELDIRT, s, .2, .004, .09), t, g - 2, hp=80, lp=6000, pitch=-7 + k * .5, drive_=1.8))
        scoops.append(L(thud(k, -1 + k * .4), t, g + 1, hp=65, lp=350, dur=.13, drive_=2.5))
        scoops.append((sub(.13, 130, 65, .03, .1), t, g - 3))
        scoops.append(L(cut(BLOCKS, [.239, 1.625, 2.967, 4.213, 5.416, 6.881][k], .12, .001, .06), t + .012, g - 4, hp=200, pitch=-3 + k * .4))
        scoops.append(L(cut(CLAWWOOD, [1.883, 3.417, 12.195][k % 3], .08, .002, .04), t + .025, g - 9, hp=500, pitch=-4 + k * .5))
    stones = [L(cut(CLACK, .494, .14, .001, .07), .445, -2, pitch=-4, hp=600, drive_=2.0), L(cut(CRACKS, .873, .1, .001, .05), .775, -1, hp=1000, drive_=2.0)]
    grunts = [L(cut(BOAR, .031, .2, .01, .08), .03, -6, pitch=-3, hp=90), L(huff(0, -2)[:int(.2 * SR)], .45, -6, hp=110), L(cut(BOAR, .886, .2, .01, .08), .68, -4, pitch=-2, hp=90)]
    a = mix(*scoops, *stones, *grunts)
    return clear(env_(bell(a[:int(.9 * SR)], 180, 2, .9), [(0, -3), (.5, -2), (.82, 0), (.86, -4), (.9, -11)]), -3, .12)


@sound(exact=.9, lufs=-19, says='0.9 s: something large tunnelling under the ground: earth and rock churning in uneven heaves, coming closer')
def dig_under(i):
    n = int(.9 * SR)
    grind = mix(L(src(SLIDE, 1.308, 2.3), 0, 0, pitch=-5, hp=70, trim=False), L(src(RUB, 6.279, 7.4), 0, -2, hp=60, trim=False),
                L(src(ROCKFALL, 1.338, 2.4), 0, -6, pitch=-6, hp=90, trim=False))[:n]
    near = band(grind, None, 5000); far = band(grind, None, 900)
    u = np.linspace(0, 1, len(grind)) ** 1.5; grind = far * (1 - u) + near * u
    heaves = []
    for k, (t, g) in enumerate([(.07, -6), (.36, -3), (.62, 0)]):
        heaves += [L(thud(k, -3), t, g + 2, hp=45, lp=300, dur=.2, drive_=2.5),
                   L(cut(SHOVELDIRT, [1.648, 4.987, 7.406][k], .22, .01, .1), t + .01, g - 2, hp=100, lp=1400 + 700 * k, pitch=-7, drive_=1.8),
                   L(cut(BLOCKS, [2.967, 8.391, 5.416][k], .18, .002, .1), t + .03, g - 1, hp=90, lp=1100 + 600 * k, pitch=-7, drive_=1.8),
                   L(cut(STONEPUSH, .1 + .2 * k, .2, .02, .08), t, g - 4, hp=50, lp=900),
                   (sub(.18, 100, 45, .03, .14), t, g - 3)]
    a = mix((env_(grind, [(0, -15), (.45, -10), (.82, -4), (.9, -10)]), 0, -1), *heaves)[:n]
    return fade(a, .01, .02)


@sound(lufs=-12, says='the ground bursting open: a dry crust of earth and stone snapping upward, a heavy boom, clods and stones falling back')
def hole_open(i):
    a = mix(L(cut(CRACKS, 1.499, .2, .001, .1), 0, -1, hp=600, drive_=1.8),
            L(cut(ROCKFALLS, 0, .25), 0, -4, hp=300, pitch=-2),
            L(cut(BLOCKS, 8.391, .5, .001, .2), 0, 0, hp=60, pitch=-4, drive_=1.8),
            (sub(.7, 90, 32, .07, .55), 0, -2),
            L(cut(SHOVELDIRT, 4.987, .7, .004, .3), .02, -5, hp=150, pitch=-3),
            L(cut(SAND, 6.659, .7, .004, .3), .04, -12, hp=900, lp=7000, pitch=-3),
            L(cut(BLOCKS, 12.018, .5), .27, -8, hp=150),
            L(cut(SHOVELDIRT, 6.962, .5, .01, .2), .42, -10, hp=200, pitch=-5),
            L(cut(CLACK, .494, .3), .55, -13, hp=600, pitch=-7),
            L(cut(BLOCKS, 15.989, .4), .72, -14, hp=200, pitch=-2),
            L(cut(ROCKS, 1.954, 1.2, .01, .5), .22, -10, hp=600),
            L(cut(GRAVEL, 1.901, 1.3, .01, .6), .55, -13, hp=900),
            tail=1.0, wet=-15)
    return fade(pad(clear(a, -4, .3), int(2.0 * SR)), 0, .4)


@sound(lufs=-18, says='a large animal diving into a hole: a short snort, a heavy body plunging into dirt, earth and pebbles pouring shut over it, then a muffled thump from underground')
def hole_in(i):
    pour = env_(rate(mix(L(src(SHOVELDIRT, 4.987, 6.2), 0, 0, trim=False), L(src(GRAVEL, 1.472, 2.8), 0, -2, trim=False)), np.linspace(1.0, .75, 30)), [(0, -8), (.12, 0), (.55, -5), (.85, -28)])
    thump = mix(L(src(FALL, .48, 1.1), 0, 0, hp=35, lp=300, dur=.35, drive_=2), L(cut(BLOCKS, 4.213, .3), 0, -5, pitch=-7, lp=700), (sub(.4, 75, 34, .05, .32), 0, -2))
    a = mix(L(src(DIRTFALL, .42, 1.1), 0, 0, hp=50, lp=5000, pitch=-2, dur=.4, drive_=1.6),
            L(huff(0, -2)[:int(.28 * SR)], 0, -3, hp=110),
            L(cut(SHOVELDIRT, 3.257, .4, .005, .2), .08, -3, hp=100, pitch=-3),
            (sub(.25, 90, 45, .04, .2), 0, -6),
            L(pour, .2, -2, hp=200),
            L(cut(PEBBLES, 4.227, .5, .01, .25), .34, -13, hp=700, pitch=-4),
            L(cut(PEBBLES, 1.841, .4, .01, .2), .6, -17, hp=900, pitch=-6),
            L(thump, .92, -1, trim=False),
            tail=.7, wet=-15)
    return fade(pad(clear(a, -3, .2), int(1.5 * SR)), 0, .25)


@sound(lufs=-17, says='a large animal bursting up out of a hole: a deep rupture of earth, then its fierce snort, soil spraying, stones clattering down after')
def hole_out(i):
    snort = shape(huff(1, -1), 4, 0)
    a = mix(L(cut(BLOCKS, 6.881, .4, .001, .2), 0, -4, hp=60, pitch=-4, drive_=1.8),
            L(thud(0, -2), 0, 0, hp=45, lp=300, dur=.3, drive_=2.5),
            (sub(.4, 60, 135, .08, .32), 0, -1),
            L(src(DIRTFALL, .42, 1.0), 0, -5, hp=60, lp=2500, pitch=-3, dur=.3, drive_=1.6),
            L(cut(SHOVELDIRT, 7.406, .3), 0, -8, hp=150, pitch=-4),
            L(snort, .12, 6, hp=110, trim=False, drive_=2.2),
            L(cut(BOAR, .031, .36, .008, .16), .12, -1, pitch=-3, hp=90, drive_=1.8),
            L(cut(CLACK, .494, .25), .56, -9, hp=500, pitch=-6),
            L(cut(BLOCKS, 15.989, .3), .68, -10, hp=300, pitch=3),
            L(cut(PEBBLES, 1.841, .6), .74, -11, hp=900, pitch=-3),
            L(cut(CLACK, .494, .25), .9, -15, hp=800, pitch=-1),
            tail=.8, wet=-15)
    return fade(pad(clear(a, -3, .2), int(1.4 * SR)), 0, .25)


@sound(2, lufs=-17, says='someone knocking twice from under a covered hole: two heavy muffled stone thumps from below, grit jumping on the lid')
def hole_knock(i):
    def knock(k):
        return mix(L(cut(BLOCKS, [1.625, 2.967, 4.213, 5.416][k + 2 * i], .3, .001, .2), 0, 0, pitch=-4 - k, hp=60, lp=1400, drive_=2.0),
                   L(src(FALL, .48, 1.0), 0, -3, pitch=k, hp=45, lp=350, dur=.25, drive_=2.4),
                   (sub(.24, 105, 50, .03, .2), 0, -3))
    gap = [.28, .24][i]
    low = mix((knock(0), 0, -1.5), (knock(1), gap, 0))
    low = room(low, .5, -8, lp=900, lo=1.6, hi=.2)
    a = mix((low, 0, 0),
            L(cut(GRAVEL2, [.157, 1.348][i], .2, .003, .12), .02, -13, hp=1500),
            L(cut(GRAVEL2, [.829, 1.955][i], .22, .003, .12), gap + .02, -11, hp=1500),
            L(cut(PEBBLES, [1.47, 5.68][i], .4, .01, .2), gap + .09, -15, hp=1000, pitch=-3))
    return fade(pad(clear(a, -3, .2), int(1.1 * SR)), 0, .3)


@sound(exact=.4, lufs=-19, says='0.4 s: a heavy paw slams into dense earth and three claws dig in with a crunch, then held still')
def listen_plant(i):
    prongs = []
    for k in range(3):
        prongs.append(L(cut(SHOVELDIRT, [3.257, 1.648, 4.987][k], .12, .002, .06), .075 + .038 * k, -2 - k, hp=300, pitch=-3 + k, attack=3))
        prongs.append(L(cut(CLAWWOOD, [1.883, 3.417, 12.195][k], .07, .002, .03), .08 + .038 * k, -7, hp=600, pitch=-4))
    a = mix(L(src(FALL2, .5, .9), 0, 0, hp=80, lp=500, dur=.16, drive_=2.4),
            L(src(FALL, .48, .9), 0, -2, hp=45, lp=700, dur=.2, drive_=2),
            (sub(.25, 100, 42, .03, .2), 0, -3),
            *prongs,
            L(cut(BLOCKS, 5.416, .2, .001, .1), .08, -7, hp=200, pitch=-3),
            L(cut(GRAVEL2, .374, .2, .003, .1), .16, -11, hp=1200))[:int(.4 * SR)]
    return clear(env_(a, [(0, 0), (.22, -2), (.32, -8), (.4, -16)]), -4, .3)


@sound(lufs=-18, says='listening through stone: one clear mineral clack of rock on rock, then it travels outward through the ground in slow fading echoes over a deep stone thud')
def listen_ping(i):
    tock = norm(rate(cut(CLACK, .494, .3, .001, .2), st(-7)))
    knock = norm(rate(cut(ICESTONE, .834, .25, .001, .15), st(-2)))
    stone = pad(tock, int(.8 * SR)) + pad(knock, int(.8 * SR)) * .5
    hall = room(stone, 2.4, -9, lp=4500, pre=.02)
    rub = env_(rate(src(RUB, 1.822, 4.4), st(-7)), [(0, -20), (.25, -4), (1.0, -12), (2.2, -34)])
    a = mix((hall, 0, 0),
            L(cut(BLOCKS, 8.391, .5, .001, .25), 0, -3, pitch=-7, lp=2000),
            (sub(.8, 78, 44, .1, .65), 0, -4),
            (band(hall, 150, 3000), .36, -8), (band(hall, 150, 2000), .72, -14), (band(hall, 150, 1200), 1.08, -20),
            L(rub, .06, -13, hp=80, lp=1500, trim=False),
            L(cut(PEBBLES, .783, .2, .002, .1), .4, -20, hp=900, lp=6000, pitch=-4))
    return fade(pad(a, int(2.5 * SR)), 0, .8)


@sound(3, lufs=-22, says='a footstep felt through the earth by a digging beast: one soft deep drop with a little shifting soil')
def ripple(i):
    f0 = [150, 135, 170][i]
    soft = band(rate(src(FALL2, .5, 1.1), st([-3, -5, -2][i])), 45, 600)
    stone = rate(cut(BLOCKS, [1.625, 4.213, 6.881][i], .25, .004, .15), st(-9))
    soil = cut(SHOVELDIRT, [1.648, 4.987, 7.406][i], .3, .03, .2)
    a = mix((fade(sub(.45, f0, f0 * .4, .05, .34), .012, .05), 0, 0), L(soft, 0, -3, fin=.012), L(stone, .006, -10, lp=1200, fin=.004),
            L(soil, .02, -14, hp=400, lp=3500, pitch=-7, fin=.02), L(cut(PEBBLES, [.783, 1.47, 5.68][i], .3, .02, .15), .1, -19, hp=800, lp=5000, pitch=-6),
            tail=.9, wet=-14, lp=3000)
    return fade(pad(a, int(.75 * SR)), 0, .25)


@sound(lufs=-17, says='rock closing round your feet and holding you: rough granite slabs dragging inward, one heavy deep slam, then crushing pressure and grit squeezing tight')
def held(i):
    def slab(a, b): return mix(L(rate(src(DRAG, a, a + .4), st(-4)), 0, 0, hp=80, trim=False, drive_=2.2), L(cut(STONEPUSH, b, .34, .02, .05), 0, -2, hp=60, trim=False, drive_=1.8))[:int(.3 * SR)]
    l, r = slab(.85, .1), slab(3.55, .45)
    lr = np.stack([pad(l, int(.3 * SR)), pad(r, int(.3 * SR))], 1)
    wideness = np.interp(np.arange(len(lr)) / SR, [0, .2], [1, .15])
    mid = lr.mean(1, keepdims=True); lr = mid + (lr - mid) * wideness[:, None]
    lr = bell(lr, 300, 3, .8)
    under = env_(rate(src(QUAKE, 8.34, 9.6), st(-2))[:int(.6 * SR)], [(0, -3), (.25, -4), (.45, -12), (.6, -30)])
    grit = env_(rate(cut(GRAVEL, 1.472, .5, .02, .1), st(-8)), [(0, -6), (.15, 0), (.4, -8), (.55, -30)])
    squeeze = env_(rate(src(DRAG, 4.75, 5.3), st(-9)), [(0, -4), (.2, -3), (.45, -20)])
    a = mix((env_(lr, [(0, -10), (.2, 0), (.24, -10), (.3, -30)]), 0, 0),
            L(thud(0, -5), .21, 2, hp=45, lp=350, dur=.35, drive_=2.8),
            L(thud(1, -2), .21, -3, hp=80, lp=1500, dur=.2, drive_=2.0),
            L(cut(CLACK, .494, .12, .001, .05), .21, 4, hp=500, lp=6000, pitch=-3, drive_=2.6), L(cut(CLACK, .494, .12, .001, .05), .29, 2, hp=500, lp=6000, pitch=-5, drive_=2.6), # two jaws of stone lock
            L(cut(SLAM, 0, .3, .001), .21, -9, pitch=-9, hp=150, lp=2500),
            (sub(.7, 85, 34, .05, .55), .21, 0),
            (band(under, 35, 260), .27, -5),
            (wide(band(grit, 250, 6000), 15), .3, -9),
            (band(squeeze, 90, 900), .3, -9),
            L(cut(CRACKS, 2.306, .12, .001, .06), .56, -15, hp=1200, pitch=-3),
            tail=.55, wet=-18, stereo=True)
    return fade(pad(clear(a, -4, .2), int(1.3 * SR)), 0, .3)


@sound(exact=2.0, lufs=-15, says='2 s wind-up of an ultimate, at the beast: two claws slam onto stone, a raw bear snarl and ragged nasal breath, then bedrock fracturing harder and harder')
def cave_start(i):
    n = int(2.0 * SR)
    snarl = pad(rate(src(BEAR, 2.817, 5.0), st(-1)), n)
    cr = []
    for t, f, at, d, g, pp in [(.55, CRACKS, .873, .25, -11, -2), (.8, BLOCKS, 1.625, .3, -9, -3), (1.02, ROCKFALLS, .248, .3, -8, -2),
                               (1.18, CRACKS, 2.042, .25, -7, -3), (1.36, BLOCKS, 4.213, .3, -6, -4), (1.47, ICESTONE, 11.635, .25, -6, -4),
                               (1.6, CRACKS, 1.279, .25, -4, -4), (1.7, BLOCKS, 8.391, .3, -2, -5), (1.79, ROCKFALLS, 0, .25, -1, -4), (1.86, CRACKS, 2.523, .1, 0, -3)]:
        cr.append(L(cut(f, at, d, .001, d * .5), t, g, hp=90, pitch=pp, drive_=1.6))
    a = mix(L(cut(HIT, .455, .2), 0, -1, hp=500, pitch=-2), L(cut(CLACK, .494, .25), .045, -2, hp=500, pitch=-6),
            L(cut(BLOCKS, 14.552, .5), 0, 0, hp=60, pitch=-4, drive_=1.8), L(cut(BLOCKS, 8.391, .4), .045, -2, hp=60, pitch=-3),
            L(cut(CLAWWOOD, 1.883, .2), .005, -6, hp=400, pitch=-5),
            (sub(.5, 95, 36, .05, .4), 0, -3),
            (env_(snarl, [(0, -30), (.1, -10), (.4, -2), (1.3, -1), (1.9, -3), (1.95, -14), (2.0, -20)]), 0, -1),
            L(huff(1, -3), .16, -3, hp=100, trim=False), L(huff(2, -3), .9, -4, hp=100, trim=False),
            (env_(pad(band(src(CAVE, 4.146, 6.3), None, 250), n), [(0, -20), (1.9, 0), (2.0, -10)]), 0, -5),
            *cr)
    return fade(clear(a[:n], -3, .2), .001, .004)


@sound(exact=2.0, lufs=-14, says='2 s warning: the street floor breaking under your feet: uneven sharp splits and heavy cracks of rock, more and bigger, over a deep quake')
def cave_rumble(i):
    n = int(2.0 * SR)
    bed = mix(L(src(CAVE, 4.146, 6.3), 0, 0, lp=160, hp=35, trim=False), L(src(QUAKE, .4, 2.6), 0, -3, lp=200, trim=False))[:n]
    # by hand: when, what, how long, how loud, how big
    plan = [(0.00, CRACKS, .873, .34, -6, -2), (0.37, ICESTONE, 17.365, .2, -13, 3), (0.49, ROCKFALLS, .248, .4, -8, -3), (0.86, CRACKS, 2.306, .2, -12, 1),
            (1.02, QUAKE, 8.755, .45, -5, 0), (1.34, ICESTONE, 11.635, .18, -9, -1), (1.41, CRACKS, 1.499, .3, -6, -4), (1.63, BLOCKS, 1.625, .3, -4, -4),
            (1.72, CRACKS, 2.042, .2, -5, 0), (1.83, QUAKE, 9.352, .17, -1, -2)]
    cr = [L(cut(f, at, d, .001, d * .55), t, g, hp=250, pitch=pp, drive_=1.5) for t, f, at, d, g, pp in plan]
    quake = sub(2.0, 40, 80, 1.0, 6.0) * np.linspace(.15, 1, n) ** 1.6
    a = mix((env_(bed, [(0, -12), (1.0, -7), (1.9, 0), (1.93, -10), (2.0, -16)]), 0, -1), (fade(quake, .03, .08), 0, -5), *cr)[:n]
    return fade(a, .002, .004)


@sound(lufs=-10, says='the ultimate lands: a whole street floor caving in: a colossal crack and boom, slabs of stone collapsing and tumbling into a pit, rubble settling')
def cave_drop(i):
    a = mix(L(cut(CONCRETE, 0, .6, .001, .3), 0, -1, hp=600, dur=.4),
            L(cut(BLOCKS, 8.391, .9, .001, .4), 0, 0, hp=50, pitch=-7, drive_=1.8),
            L(cut(ROCK, .37, 1.0, .001, .4), .004, -2, hp=150, pitch=-5, drive_=1.6),
            (sub(1.8, 80, 27, .14, 1.4), 0, -2),
            L(cut(QUAKE, 8.34, 2.6, .002, 1.2), 0, -5, hp=30, lp=900, drive_=1.6),
            L(cut(BIGSLIDE, 7.944, 3.0, .002, 1.2), .05, -2, hp=60),
            L(cut(SLIDE, 1.308, 2.6, .005, 1.0), .3, -8, hp=150, pitch=-3),
            L(cut(CONCRETE, .0, 1.2, .001, .5), .19, -6, pitch=-7, hp=150),
            L(cut(BLOCKS, 1.625, .8), .42, -5, pitch=-6, hp=90),
            L(cut(ROCK, 2.658, .8), .71, -8, pitch=-3, hp=300),
            L(cut(BLOCKS, 12.018, .8), 1.02, -9, pitch=-4, hp=90),
            L(cut(ROCKFALL, 7.132, 2.4, .005, .9), .15, -9, pitch=-3, hp=400),
            L(cut(BLOCKS, 14.552, .6), 1.55, -13, pitch=-2, hp=150),
            L(cut(CLACK, .494, .5), 1.85, -17, pitch=-6, hp=500),
            L(cut(GRAVEL, .155, 2.0, .01, 1.0), .9, -15, hp=1000),
            tail=1.9, wet=-13)
    return fade(pad(clear(a, -4, .35), int(3.9 * SR)), 0, 1.0)


@sound(exact=.25, lufs=-22, says='a short dull thud with a slack chain catching: that did not work')
def refused(i):
    a = mix(L(thud(1, -4), 0, 0, hp=90, lp=900, dur=.12, drive_=1.8), L(cut(CLACK, .494, .12, .001, .05), .0, -4, hp=300, lp=2600, pitch=-7, drive_=1.8),
            L(tow(8.52, .2, -8), .03, -7, hp=250, lp=3000), tail=.1, wet=-24)
    return fade(pad(a, int(.25 * SR)), 0, .09)

@sound(lufs=-16, says='a big burrowing animal dying: it slumps into the dirt and lets out one long slow breath through its nose, a claw scrapes, pebbles settle')
def fall_koshen(i):
    sigh = rate(src(SNORT3, .03, 2.4), st(-3))
    a = mix(L(cut(BOAR, .886, .45, .01, .2), 0, -5, pitch=-4, hp=80),
            L(src(DIRTFALL, .42, 1.8), .26, -2, hp=40, lp=5000, drive_=1.4),
            (sub(.4, 85, 36, .05, .32), .26, -6),
            L(sigh, .5, 1, hp=80, trim=False),
            L(rate(src(SNORT4, .6, 1.3), st(-6)), .9, -6, hp=80),
            L(cut(CLAWWOOD, 3.417, .5, .01, .2), 1.15, -7, hp=300, lp=6000, pitch=-4),
            L(cut(SCRAPE, 1.131, .35), 1.22, -9, hp=500, pitch=-5),
            L(cut(GRAVEL2, 1.348, .9, .01, .5), .42, -13, hp=900),
            L(cut(PEBBLES, 5.476, .6), 1.5, -10, hp=700),
            L(cut(PEBBLES, .783, .2), 1.8, -13, hp=700, pitch=-3),
            tail=.8, wet=-16)
    return fade(pad(clear(a, -3, .15), int(2.4 * SR)), 0, .4)


main()
