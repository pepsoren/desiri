"""Moda: a big old electric motor, heavy cast iron, a big-bore gun, and a huge rough chest.

  . ../audio/env.sh; nice -n 19 $PY moda.py [sound ...]

His gun is a loop (moda_fire): 66 different shots on the game's own beat of 11 a second, six barrels to a
turn. The room rings on through its seam. It starts on a shot; moda_fire_end is the street after the last one.
"""
from kit import *

CAL50, AA12, BLAST, BLAST2, SHOTGUN, CANNON, CANNON2 = 160355, 865991, 523091, 876002, 773873, 187767, 621002
MOTOR, STARTER, BELT, WHIRR = 476943, 541259, 754343, 500198            # an electric motor started and stopped, two more, a gun's drive
IRON, SLAM, DOOR, DUMPSTER, SKIP = 614063, 879268, 570004, 344592, 812063
CRASH, DEBRIS, ROUND = 675906, 703247, 855580
VALVE, HISS, IRONING, SIZZLE = 493558, 398077, 424971, 436470
ROAR, GROWL, MONSTER, CRY, YELL, INHALE = 843333, 469123, 537883, 621341, 714606, 608216
GRUNT, OOF, TICK, TICKS = 547206, 578788, 613135, [.081, .205, .385, .617, .852, 1.04, 1.369, 1.734]
FIELD, SMASH = 486059, 522099           # a shotgun out in the open; concrete breaking
SHOTS, RATE = 66, 11
HEADS = [.634, .728, .821, .898, .969, 1.037, 1.102, 1.166, 1.238, 1.307, 1.374, 1.441, 1.506, 1.573, 1.638, 1.704, 1.771, 1.837, 1.902, 1.966, 2.028, 2.092]


def cut(fsid, at, secs, fin=.002, fout=None):
    a = src(fsid, at, at + secs); return fade(a, fin, fout if fout is not None else secs * .35)

def loud_from(fsid, below=-20):
    """Where a recording's biggest moment begins, seconds."""
    e = follower(np.abs(src(fsid)), 1, 60); p = int(np.argmax(e)); q = np.flatnonzero(e[:p] < e[p] * db(below)); return (q[-1] if len(q) else 0) / SR

def soft(a, gain=-3): return bell(a, 3300, gain, .8)

@functools.lru_cache(maxsize=8)
def motor(secs=4.0, semis=-3.0, seed=0):
    """The motor at full speed, without the workshop it stood in: a hum with weight, a dry whirr on top."""
    hum = grains(rate(even(src(MOTOR, 1.0, 3.4)), st(semis)), secs, .3, 4, seed, 6)
    belt = grains(rate(even(src(BELT, 1.7, 7.4)), st(semis - 2)), secs, .3, 4, seed + 1, 6)
    whirr = grains(rate(src(WHIRR), st(semis - 9)), secs, .12, 4, seed + 2, 12)
    return norm(norm(drive(band(hum, 45, 2600), 1.8)) + norm(band(belt, 50, 900)) * db(-4) + norm(band(whirr, 300, 5000)) * db(-11))


# ======================================================================== THE MINIGUN

@functools.lru_cache(maxsize=80)
def shot(k):
    """One shot: powder first. A twelve-bore's whole blast, a .50 calibre's crack, the push of a cannon. No iron: that rattles. Mono, 0.2 s."""
    r = rng('shot', k); heavy = k % 6 == 0                              # one barrel of the six is the worst
    p = r.uniform(-.8, .8) - (.9 if heavy else 0)
    one, two = [(BLAST2, .105), (AA12, 0), (CANNON2, .004)][k % 3], [(AA12, 0), (BLAST2, .105)][k % 2]
    head = HEADS[k % 22] - .004
    a = mix(L(src(SHOTGUN, .004, .2), 0, -2, pitch=-3 + p, hp=1100, dur=.04 + .008 * (k % 4), attack=5),
            L(src(CAL50, head, head + .062), 0, -3, pitch=-4 + p, hp=250, dur=.075, attack=3, drive_=1.5),
            L(src(*one, one[1] + .3), 0, 0, pitch=-3 + p, hp=60, lp=5000, dur=.15, decay=.26, drive_=2),
            L(src(*two, two[1] + .3), .001, -3, pitch=-1 + p, hp=90, lp=1200, dur=.13, decay=.22, drive_=2.2),
            (sub(.17, 125, 52, .035, .19), 0, 1))
    return bell(pad(norm(a), int(.2 * SR)), 2300, -3, .7) * db(r.uniform(-1.3, .3) + (.9 if heavy else 0))

def firing(kind, wet, stereo=False, t60=.8, change=lambda a: a):
    """The whole loop, wrapped round its seam: shots, then the street they ring in."""
    n = SHOTS * SR // RATE; out = np.zeros((n, 2) if stereo else n)
    for k in range(SHOTS):
        i = (int(round(k * SR / RATE)) + np.arange(int(.2 * SR))) % n; a = change(shot(k)); p = .14 * (-1) ** k
        if stereo: hi = band(a, 900); a = np.stack([a - hi * p, a + hi * p], 1)
        out[i] += a
    h = ir(t60, stereo=stereo); h = h if stereo else h
    spec = lambda x: np.fft.rfft(x, axis=0)
    m = out.mean(1)[:, None] if stereo else out
    w = np.fft.irfft(spec(m) * spec(pad(h, n)), n, axis=0)
    # the wet's filters must close on themselves too: run them twice round
    w = band(np.concatenate([w, w]), 130, 6500, 2)[n:]
    return out + w / np.abs(w).max() * np.abs(out).max() * db(wet)

def farther(a):
    """A shot as the streets hand it on."""
    return norm(band(fade(a, .003, .05), 60, 2800, 2)) * np.abs(a).max()

def echoes(a):
    """Walls far off, round the seam."""
    out = a.copy()
    for t, g in ((.137, -9), (.243, -13)): out += np.roll(band(np.concatenate([a, a]), None, 1200, 2)[len(a):], int(t * SR)) * db(g)
    return out

@sound(lufs=-16.5, loops=True, says='his minigun at your own ear: eleven big-bore shots a second, a deep iron hammering with a street behind it')
def moda_fire(i): return soft(firing('own', -15, True))

@sound(lufs=-17.5, loops=True, says='his minigun close by')
def moda_fire_near(i): return soft(firing('near', -11, t60=.9), -4)

@sound(lufs=-18.5, loops=True, says='his minigun streets away: a dull heavy drumming')
def moda_fire_far(i): return echoes(firing('far', -2, t60=1.7, change=farther))

def _after(i, own, far=False):
    """What is left when it stops: the last shots' echo, and the iron settling."""
    ks = [(i * 9 + j) for j in range(5)]; f = farther if far else (lambda a: a); gap = SR / RATE
    dry = np.zeros(int(5 * gap + .2 * SR))
    for j, k in enumerate(ks): dry[int(j * gap):int(j * gap) + int(.2 * SR)] += f(shot(k))
    full = room(dry, 1.5 if far else 1.1, -5 if far else -9, own, hp=90, lp=6000)
    a = full[int(4 * gap + .035 * SR):]; a = fade(pad(a, int((1.5 if far else 1.25) * SR)), .006, .5)
    if far: return a
    iron = L(cut(DOOR, .30 + .07 * i, .7), .05, -11, pitch=-6, hp=120, lp=2200, trim=False)
    return mix((a, 0, 0), iron, L(cut(ROUND, 0, .3), .16 + .03 * i, -20, pitch=-5, hp=300, lp=4000), stereo=own)

@sound(3, lufs=-21, says='your gun stops: the last shot rolls away down the street, hot iron settles')
def moda_fire_end(i): return _after(i, True)

@sound(3, lufs=-22, says='his gun stops, close by')
def moda_fire_end_near(i): return _after(i, False)

@sound(2, lufs=-21, says='his gun stops, streets away')
def moda_fire_end_far(i): return _after(i, False, True)


@sound(exact=.6, lufs=-15, says='0.6 s: an old electric motor thrown on under load, heavy barrels coming up to speed')
def moda_spin_up(i):
    a = rise(motor(4.0, -3), .6, -12, 0, 13, (900, 9000), pulse=(7, 24, .35), gap=0)
    whine = rise(even(src(STARTER, 2.2, 5.0)), .6, -20, -6, 12, (1200, 6000), pulse=None, gap=0)
    return mix((a, 0, 0), L(cut(IRON, 0, .35), 0, -5, pitch=-7, hp=70, lp=2600), L(src(SLAM), .004, -4, pitch=2, hp=45, lp=400, dur=.18), (whine, 0, -8), tail=.4, wet=-20)

@sound(lufs=-19, says='the barrels run down: the motor lets go, the hum sinks, the iron comes to rest')
def moda_spin_down(i):
    n = int(1.1 * SR); a = pad(rate(motor(4.0, -3), np.linspace(1.0, .28, 60) ** 1.2), n)
    ph = 2 * np.pi * np.cumsum(np.linspace(20, 3, n)) / SR
    a = curve(a * (1 - .35 * (.5 + .5 * np.cos(ph))), [(0, 0), (.5, -7), (1.1, -34)])
    return fade(pad(mix((a, 0, 0), L(cut(IRON, .02, .3), .78, -14, pitch=-8, hp=80, lp=1800), tail=.5, wet=-18), int(1.3 * SR)), 0, .3)

@sound(lufs=-23, loops=True, says='six heavy barrels turning on an old motor: a hum with a slow, soft wobble')
def moda_barrels(i):
    n = int(6 * SR); a = pad(looped(motor(6.6, 0, 5), 6.7), int(6.6 * SR)); a = loop(even(a, .2), .6); a = pad(a, n)
    t = np.arange(n) / SR
    return bell(a, 3000, -5, .8) * (1 - .28 * (.5 + .5 * np.sin(2 * np.pi * 11 * t))) * db(drift(n, 4, .6, 1.2))

@sound(lufs=-22, loops=True, says='the barrels glow: the old motor labouring, hot iron ticking and cracking, a little sizzle')
def moda_heat(i):
    n = int(7 * SR); r = rng('heat', 3)
    load = even(looped(rate(src(MOTOR, 1.0, 3.4), st(-5)), 7, .5), .3)                # laid end to end, not chopped: chopping made it wobble
    load = band(load, 45, 1100); brush = band(drive(norm(load), 6), 500, 3500)
    strain = norm(norm(load) + norm(brush) * db(-5)) * db(drift(n, 8, 1.5, 1.2))
    ticks = np.zeros(n); t = .06
    while t < 6.75:                                                                   # iron growing in the heat, never in time
        k = norm(band(rate(cut(TICK, TICKS[r.integers(len(TICKS))], .05, .0005, .035), st(r.uniform(-1, 5))), 1400, 11000)) * db(r.uniform(-10, 0)); at = int(t * SR)
        k = k[:n - at]; ticks[at:at + len(k)] += k; t += r.uniform(.09, .34)
    seethe = norm(band(even(looped(rate(src(SIZZLE, .5, 3.4), st(-5)), 7, .4), .1, .6), 900, 7000))
    return loop(strain * db(-1) + ticks * db(-7) + seethe * db(-15), .5)

@sound(lufs=-15, says='boiled over: the barrels lock with a clunk, the motor chokes, dirty steam roars out')
def moda_overheat(i):
    n = int(.42 * SR); die = pad(rate(motor(4.0, 1), np.linspace(1.15, .3, 40)), n); die = curve(die, [(0, 0), (.25, -3), (.42, -22)])
    jet = curve(rate(src(VALVE, 1.42, 4.4), st(-6)), [(0, 0), (.6, -4), (1.7, -22), (2.6, -40)])
    boil = curve(rate(src(IRONING, 5, 8), st(-7)), [(0, -4), (.3, 0), (1.6, -24), (2.6, -40)])
    return fade(pad(mix((die, 0, -4), L(cut(DUMPSTER, .735, .5), 0, 0, pitch=-6, hp=90, lp=3000, drive_=1.8), L(src(SLAM), 0, 1, hp=40, lp=800, dur=.4), (sub(.4, 90, 40, .05, .3), 0, -2),
        L(cut(IRON, 0, .5), 0, -3, pitch=-8, hp=90, lp=2500), L(jet, .06, -3, hp=140, trim=False, drive_=1.6), L(boil, .06, -4, hp=180, trim=False, drive_=1.8), L(cut(SIZZLE, .13, 2.0, .01, 1.2), .08, -9, trim=False),
        L(cut(DOOR, .069, .9), .30, -7, pitch=-5, hp=70, lp=1800), tail=.8, wet=-15), int(2.1 * SR)), 0, .5)

@sound(lufs=-21, loops=True, says='wet steam boiling off hot iron, heavy and even')
def moda_steam(i):
    a = looped(rate(src(VALVE, 1.9, 5.2), st(-5)), 6.7, .5); b = looped(rate(src(IRONING, 2, 11), st(-7)), 6.7, .5); c = looped(src(SIZZLE, .5, 2.6), 6.7, .4)
    a = norm(band(even(a, .4), 110, 7000, 2)) + norm(band(even(b, .4), 120, 4000, 2)) * db(-2) + norm(band(even(c, .15), 900, None)) * db(-3); return loop(even(a, .4, .8), .7)

# ======================================================================== THE SHOTGUN

@sound(exact=.25, lufs=-19, says='0.25 s: a breech as thick as a wrist cocks, the motor bites')
def moda_shotgun_wind(i):
    return mix(L(cut(ROUND, 0, .25), 0, -1, pitch=-5, hp=150), L(cut(ROUND, .02, .2), .12, 0, pitch=-8, hp=120, lp=5000, drive_=1.8), L(cut(ROUND, .03, .15), .05, -6, pitch=-2, hp=900),
            (rise(motor(4.0, -3), .25, -18, -4, 9, (500, 6000), pulse=None, gap=.04), 0, -3))

@sound(lufs=-11.5, says='a hand cannon full of scrap: one tearing blast of powder, a push in the chest, the street answering')
def moda_shotgun(i):
    a = mix(L(src(SHOTGUN, .004, .5), 0, 3, dur=.4, attack=6, hp=500), L(src(CAL50, .630, .696), 0, 1, hp=1800, dur=.05, attack=6),
            L(src(BLAST2, .1, 2.5), 0, 0, pitch=-2, hp=70, dur=1.4, attack=3),
            L(src(AA12, 0, 1.0), 0, -3, pitch=-2, hp=60, dur=.5, drive_=1.6),
            L(src(FIELD, .24, 2.6), .004, 0, pitch=0, hp=80, dur=1.4, decay=1.1),
            L(noise(.35, 7, 3), 0, -4, hp=900, dur=.3, decay=.35, drive_=2),       # the scrap tearing the air
            (sub(.5, 110, 40, .06, .4), 0, -2), tail=1.1, wet=-12)
    return fade(pad(bell(a, 2300, -2, .8), int(1.7 * SR)), 0, .5)

# ======================================================================== THE SHIELD

def current(secs, seed=0, semis=0):
    """Old light: mains hum in a coil too big for it."""
    a = grains(rate(even(src(MOTOR, 1.0, 3.4)), st(5 + semis)), secs, .3, 4, 20 + seed, 4)
    return norm(norm(drive(band(a, 90, 1800), 3)) * db(-3) + tone(secs, 100 * st(semis), ((1, 0), (2, -3), (3, -8), (5, -14), (7, -18))) * db(-5))

@sound(exact=.35, lufs=-17, says='0.35 s: a huge man heaves an iron plate up, his motor straining')
def moda_wall_slam(i):
    n = int(.35 * SR); grunt = rate(src(YELL, .22, .9), st(-6)); grunt = curve(pad(grunt, n), [(0, -10), (.22, 0), (.29, -14), (.35, -30)])
    drag = rate(src(DOOR, .5, 1.6), st(3))[::-1][-n:]
    return mix((rise(motor(4.0, -3), .35, -14, 0, 9, (500, 6000), pulse=None, gap=.05), 0, 0), L(grunt, 0, -2, hp=80, lp=3000, trim=False, drive_=1.6), L(pad(drag, n), 0, -5, hp=150, trim=False), L(cut(IRON, .02, .2), 0, -8, pitch=-6, hp=150))

@sound(lufs=-13, says='a slab of cast iron slammed into the street, and old current humming up out of it')
def moda_wall_up(i):
    hum = curve(current(1.7), [(0, -20), (.12, 0), (.5, -5), (1.7, -34)])
    a = mix(L(cut(DUMPSTER, .735, .6), 0, -2, pitch=-5, hp=300, drive_=1.6), L(cut(IRON, 0, .9), 0, 0, pitch=-7, hp=90, drive_=1.8), L(src(SLAM), 0, 0, pitch=-2, hp=38, lp=900),
            L(cut(DOOR, .069, 1.6), .003, -4, pitch=-4, hp=60, lp=1800), L(src(SMASH, 0, 1.2), 0, -2, pitch=-3, hp=60, drive_=1.5), (sub(.6, 88, 36, .07, .5), 0, 2), L(hum, .03, -6, trim=False), tail=1.0, wet=-15)
    return fade(pad(soft(a, -3), int(1.9 * SR)), 0, .6)

@sound(4, lufs=-20, says='a bullet smacks into thick cast iron: a hard bite, a deep clonk, a short dark ring')
def moda_wall_hit(i):
    p = [0, -1.2, .9, -2][i]; h = HEADS[3 + 4 * i] - .004
    return mix(L(src(CAL50, h, h + .06), 0, 2, hp=1600, dur=.03, attack=6), L(cut(SMASH, .05 * i, .2), .003, -6, pitch=2, hp=1500, dur=.09), L(cut(IRON, .012 * i, .4), 0, -2, pitch=-8 + p, hp=120, lp=2200, dur=.17, drive_=1.5),
               L(cut(DUMPSTER, .735 + .004 * i, .4), 0, -4, pitch=-5 + p, hp=250, lp=2600, dur=.18), L(src(SLAM), 0, 0, pitch=4 + p, hp=70, lp=500, dur=.14),
               L(curve(current(.3, i), [(0, 0), (.3, -26)]), .004, -14, hp=90, lp=2200, trim=False), tail=.4, wet=-16)

@sound(lufs=-12, says='the iron gives: a great plate torn through and thrown down in pieces, the current dying')
def moda_wall_break(i):
    t = loud_from(CRASH); u = loud_from(DEBRIS)
    die = curve(rate(current(2.4), np.linspace(1.3, .35, 40)), [(0, 0), (.4, -6), (1.2, -34)])
    a = mix(L(cut(CRASH, t, 1.5), 0, 0, pitch=-3, hp=120, drive_=1.6), L(cut(IRON, 0, .8), 0, 0, pitch=-4, hp=150, drive_=1.6), L(cut(DUMPSTER, .735, .6), .07, -4, pitch=-7, hp=120),
            L(src(SLAM), 0, -2, pitch=-3, hp=38, lp=700), (sub(.7, 95, 34, .07, .55), 0, -4), L(cut(DEBRIS, u, 2.0), .1, -7, pitch=-4, hp=250), L(cut(DUMPSTER, .735, .5), .58, -5, pitch=-4, hp=130), L(cut(IRON, .05, .6), .86, -8, pitch=-8, hp=130), L(die, .02, -9, trim=False),
            L(cut(DOOR, .069, 1.2), .33, -6, pitch=-2, hp=80), tail=1.1, wet=-14)
    return fade(pad(soft(a), int(2.3 * SR)), 0, .7)

@sound(lufs=-19, says='the shield is spent: a latch lets go, air sighs out, the iron plate folds down into the street')
def moda_wall_gone(i):
    die = curve(rate(current(2.4), np.linspace(1.0, .4, 40)), [(0, -4), (.1, 0), (.5, -10), (1.0, -36)])
    return fade(pad(mix(L(cut(ROUND, 0, .3), 0, -2, pitch=-6, hp=200), L(cut(IRON, .02, .3), .01, -4, pitch=-4, hp=200, dur=.2), L(die, 0, -5, trim=False), L(curve(rate(src(VALVE, 1.42, 2.4), st(-3)), [(0, 0), (.4, -9), (1, -40)]), .05, -7, hp=300, trim=False),
        L(curve(rate(src(DOOR, .4, 1.4), st(-3)), [(0, -20), (.3, 0), (.42, -30)]), .06, -3, hp=150, lp=3500, trim=False), L(cut(IRON, 0, .3), .44, -5, pitch=-10, hp=90, lp=1400, dur=.16), L(cut(SMASH, 0, .5), .44, -4, pitch=-3, hp=120), L(cut(DUMPSTER, .735, .3), .442, -3, pitch=-8, hp=100, lp=2000, dur=.2), L(src(SLAM), .44, 0, hp=45, lp=500), tail=.7, wet=-16), int(1.6 * SR)), 0, .5)

# ======================================================================== RALLY

@functools.lru_cache(maxsize=2)
def _roar():
    """2.1 s out of one chest: breath in, then a roar that opens. Its peak lies at 1.2 s, where the rally lands."""
    n = int(2.1 * SR)
    def lay(a, at, g): out = np.zeros(n); a = norm(a)[:n - int(at * SR)]; out[int(at * SR):int(at * SR) + len(a)] = a; return out * db(g)
    man = src(ROAR, .97, 2.42); second = src(ROAR, 4.38, 5.6)
    big = rate(man, st(-2) * np.linspace(.95, 1.03, 20)); low = rate(man, st(-5) * np.linspace(.96, 1.03, 20)); other = rate(second, st(-5))
    grit = uniform_filter1d(noise(2.2, 5)[:n], int(SR / 70)); rough = 1 + .2 * np.clip(grit / grit.std(), -1.5, 1.5)    # a throat flutters, it does not hum
    chest = lay(drive(band(low, 60, 2500), 1.4), .2, -3) * rough
    a = lay(big, .2, 0) + chest + lay(band(other, 120, None), .33, -4) + lay(band(src(GROWL, .5, 2.4), 45, 2500), .18, -2) * rough \
        + lay(band(rate(src(MONSTER, .14, 1.8), st(-3)), 100, 4000), .24, -7) + lay(band(rate(src(CRY, .55, 2.0), st(-6)), 500, 12000), .24, -9)
    a = curve(bell(norm(a), 3000, 5, .6), [(0, -20), (.22, -11), (.7, -5), (1.2, 0), (1.45, -3), (2.1, -30)])
    breath = lay(band(rate(src(INHALE), st(-6)), 150, 9000), 0, -9); breath[int(.3 * SR):] *= np.exp(-np.arange(n - int(.3 * SR)) / SR / .03)
    air = lay(band(rate(src(INHALE), st(-8))[::-1], 300, 9000), .45, -15)                 # and wind out of it
    return a + breath + air

@sound(exact=1.2, lufs=-12.5, says='1.2 s: a chest like a barrel fills and roars, louder and louder, more beast than man')
def moda_rally_roar(i):
    spin = rise(motor(4.0, -5), 1.2, -26, -8, 10, (400, 4000), pulse=(4, 14, .3), gap=0)
    return room(_roar() , .9, -15)[:int(1.2 * SR)] + spin * .5

@sound(lufs=-11, says='the roar breaks over everyone: its last breath, a blow on a great iron drum, the motor surging')
def moda_rally_on(i):
    rest = _roar()[int(1.2 * SR):]; surge = curve(rate(motor(4.0, -3), np.linspace(1.25, .7, 40)), [(0, 0), (.5, -6), (1.6, -34)])
    a = mix((fade(rest, .003, .3), 0, 0), L(src(SKIP), 0, 1, pitch=-2, hp=38, lp=900, drive_=2.2), L(cut(IRON, 0, 1.0), 0, -5, pitch=-9, hp=110, lp=2500, drive_=1.8), L(cut(DOOR, .069, 2.0), .002, -6, pitch=-6, hp=60, lp=1600), L(src(SMASH, 0, 1.2), 0, 0, pitch=-4, hp=50, drive_=1.5),
            (sub(.8, 82, 34, .08, .7), 0, 0), (surge, 0, -7), tail=1.4, wet=-12)
    return fade(pad(soft(a, -2), int(2.5 * SR)), 0, .8)


@sound(lufs=-14.5, says='Moda falls: the wind knocked out of him in one rough grunt as a huge armoured body meets stone, then the iron arm, the motor running out')
def fall_moda(i):
    die = curve(rate(motor(4.0, 0), np.linspace(1.0, .22, 60)), [(0, -3), (.6, -6), (1.4, -18), (2.2, -40)]); hit = .13
    grunt = L(src(GRUNT), 0, 0, pitch=-5, hp=80, lp=5000, drive_=2.2, fout=.08); chest = L(src(OOF, 0, .5), .03, -5, pitch=-6, hp=60, lp=1500, drive_=2, dur=.3, fout=.12)
    wind = L(curve(rate(src(INHALE), st(-7))[::-1][:int(.45 * SR)], [(0, -12), (.1, 0), (.45, -30)]), .04, -8, hp=250, trim=False, fin=.02)
    a = mix(grunt, chest, wind, (die, 0, -12),
            L(src(SLAM), hit, 2, pitch=-3, hp=38, lp=1200), L(src(SMASH, 0, 1.0), hit, -2, pitch=-3, hp=80), (sub(.6, 84, 34, .07, .5), hit, 1),
            L(cut(DUMPSTER, .735, .9), hit + .03, 0, pitch=-7, hp=90, lp=4000, drive_=1.6), L(cut(DOOR, .069, 1.4), hit + .035, -4, pitch=-6, hp=60, lp=1800),
            L(cut(DUMPSTER, .735, .5), .52, -4, pitch=-4, hp=110, lp=3500, drive_=1.4), L(cut(IRON, .05, .5), .53, -5, pitch=-9, hp=90, lp=2500), L(cut(IRON, .05, .3), .82, -13, pitch=-7, hp=120, lp=2500), tail=.9, wet=-15)
    return fade(pad(soft(a), int(2.1 * SR)), 0, .7)

if __name__ == '__main__': main()
