"""Merjensy, the old lamplighter machine: singing glass, flame, transformer hum. Her gesture is one glass tone
that swells or breaks. One key holds everything she does: D (the beam), its fifth A (healing), and nothing else
except when the light is hostile.

  . ../audio/env.sh; nice -n 19 $PY lamps.py [sound ...]
"""
from kit import *

D5, A5 = 592.0, 888.0


# ---- her three materials
def glass(hz, secs=1.5, i=0, decay=None):
    """A struck wine glass, tuned by tape to `hz`. Three different glasses for three takes."""
    fsid, at, own = [(716905, .671, 692.0), (716907, .704, 658.0), (707797, .264, 946.0)][i % 3]
    a = rate(src(fsid, at, at + secs * hz / own + .3), hz / own)
    a = band(a, max(200, hz * .6), None)[:int(secs * SR)]
    if decay: a = a * np.exp(-6.9 * np.arange(len(a)) / SR / decay)
    return norm(fade(a, .0008, min(.2, secs * .4)))

def singing(hz):
    """A wine glass being rubbed, finger and all (not only its clean ring: that alone is a test tone), tuned to `hz`."""
    a = band(src(447799, 1.0, 3.4), 350, 7000); b = band(src(447785, 2.5, 5.0), 350, 7000)
    n = min(len(a), len(b))
    return norm(rate(norm(a[:n]) + .6 * norm(b[:n]), hz / A5))

def flame(secs, seed=0, lo=250, hi=3200):
    return norm(band(grains(src(435643, .9, 6.9), secs + .2, size=.18, seed=seed), lo, hi))[:int(secs * SR)]

def hum(secs, seed=0, lo=80, hi=500):
    return norm(band(grains(src(648726, .5, 10.4), secs + .2, size=.3, seed=seed, cents=4), lo, hi))[:int(secs * SR)]

def match(i=0):
    return src(423811 if i % 2 == 0 else 423809, .03 if i % 2 == 0 else .12, .9)

def whoomph(i=0, secs=1.2):
    return src(592572, [.0, .84][i % 2], [.0, .84][i % 2] + secs)

def shatter(i):
    return [src(221528, .33, 1.6), src(554566, .012, 1.4), src(757363, .005, 1.6)][i % 3]

def shards(i, secs=.9):
    return src([778594, 778600, 156579][i % 3], [.2, .2, .42][i % 3])[:int(secs * SR)]

# ---- and the current that runs through them
def arc(secs, seed, fsid, a, b, lo, hi, size=.25, level=.03):
    """A living electric arc out of a recording of one: long enough grains to keep its body, levelled so it never ticks."""
    return norm(even(band(grains(src(fsid, a, b), secs, size=size, over=4, seed=seed, cents=8), lo, hi), level, .8))

def weight(secs=.22, r=.7):
    """The push in the chest, from a real blow: only what lies under 160 Hz."""
    a = band(rate(src(348243, 0, secs * r + .05), r), 32, 160)[:int(secs * SR)]
    return norm(fade(a, .006, secs * .6))

def fizz(secs, at=3.095, lo=2500, decay=None):
    """A filament burning itself out."""
    a = band(src(393821, at, at + secs), lo, 12000)
    a = a * np.exp(-6.9 * np.arange(len(a)) / SR / (decay or secs))
    return norm(fade(a, .002, secs * .3))


# ---- the beam
@sound(1, lufs=-18, says='a lamp striking: a crisp glass ping and a high-voltage snap, the flame catching fast and swelling into the beam', exact=.25)
def beam_on(i):
    catch = whoomph(1, .3); catch = catch * np.minimum(np.linspace(0, 3, len(catch)), 1)
    body = arc(.3, 8, 367456, 2.0, 12.0, 300, 5000, .12) * np.linspace(.25, 1.0, int(.3 * SR))
    return mix(L(glass(A5 * 2, .25, 1), hp=900, gain=-5),
               L(glass(D5, .25, 0), gain=0), L(glass(A5, .25, 1), gain=-3),
               L(src(393820, 6.26, 6.4), hp=2500, lp=7000, dur=.06, gain=-2, drive_=2.0),
               L(catch, hp=250, lp=4000, rate_=1.2, gain=-2, dur=.24, fin=.04, fout=.02, trim=False),
               (body, .02, 0), secs=.25)

@sound(1, lufs=-21, says='the beam let go: a sharp relay cut, the glass ringing down, one short puff of the flame snuffed', exact=.42)
def beam_off(i):
    fl = whoomph(0, .2)[::-1]
    fl = fl * np.interp(np.linspace(0, 1, len(fl)), [0, .5, .8, 1], [.2, 1, .3, 0])
    tail = arc(.2, 9, 367456, 2.0, 12.0, 400, 4500, .1)[:int(.09 * SR)] * np.linspace(1, 0, int(.09 * SR)) ** 2
    return mix(L(src(886834, 0, .5), hp=900, lp=8000, rate_=1.3, dur=.06, gain=0, drive_=1.8),
               L(src(393820, 6.26, 6.4), hp=2500, lp=8000, dur=.04, gain=-5),
               (tail, .0, -6),
               (glass(D5, .38, 0, decay=.5), .012, -4), (glass(A5, .3, 1, decay=.35), .014, -11),
               L(fl, hp=300, lp=3000, gain=-5, dur=.2, fin=.02, at=.05, trim=False),
               tail=.5, wet=-20, secs=.42)

def bed(a, seed, db_=1.6, hz=.6):
    return a * db(drift(len(a), seed, hz, db_))

def held(hz, secs, seed, cents=7):
    """The glass held for ever: long grains of the rubbed glass, levelled."""
    return norm(even(grains(singing(hz), secs, size=.55, over=4, seed=seed, cents=cents), .3, .6))

@sound(1, lufs=-26, says='the lantern beam: a living electric arc with a warm body, a softly singing rubbed glass and a gas flame in it', loops=True)
def beam_loop(i):
    n = 17.0
    body = bed(bell(arc(n, 13, 367456, 1.0, 21.0, 220, 3500, .3, .05), 280, -6, .8), 7, 2.0, 1.3)
    coil = bed(arc(n, 14, 881275, 0.0, 3.9, 350, 3000, .35, .06), 8, 3.0, .8)
    spark = bed(arc(n, 15, 393821, .5, 12.0, 2500, 8000, .25, .05), 9, 4.0, 2.2)
    sing = bed(held(D5, n, 11), 1, 2.0, .6)
    low = bed(even(band(grains(singing(D5 / 2), n, size=.7, seed=12, cents=6), 150, 1800), .3, .6), 2, 2.5, .4)
    fl = bed(even(band(grains(src(435643, .9, 6.9), n, size=.5, seed=4), 110, 1600), .3, .7), 4, 2.0, 3.0)
    trafo = bed(even(hum(n, 16, 70, 600), .3, .6), 10, 1.0, .5)
    high = bed(held(A5, n, 17), 3, 3.5, 1.1) # the fifth above: two glasses, so it is a voice and not a tone
    x = mix((body, 0, -2), (coil, 0, -8), (spark, 0, -12), (sing, 0, 4), (high, 0, 0), (low, 0, -10), (fl, 0, 0), (trafo, 0, -10))
    return loop(even(bell(x, 250, -3, .7), .12, .6), 1.6)

@sound(1, lufs=-24, says='burning: flesh searing under the beam, a dry organic hiss with crisp ember and arc crackles', loops=True)
def beam_burn(i):
    n = 13.6
    hiss = arc(n, 21, 237406, 1.7, 8.2, 1400, 9000, .6, .05)
    fat = arc(n, 24, 435643, .9, 6.9, 600, 2600, .5, .05)
    snap = arc(n, 22, 393822, .2, 17.0, 3800, 10000, .12, .012)
    ember = arc(n, 25, 396240, .4, 4.4, 1500, 7000, .2, .015)
    char = arc(n, 23, 237406, 1.7, 8.2, 900, 3000, .14, .012)
    x = mix((bed(hiss, 26, 4.5, 3.0), 0, -4), (bed(fat, 29, 4.0, 1.9), 0, -3), (bed(char, 30, 6.0, 3.4), 0, 0),
            (bed(snap, 27, 5.0, 2.6), 0, -7), (bed(ember, 28, 4.0, 2.4), 0, -4))
    x = bell(bell(band(x, 550, 9000), 3200, -4, .8), 1800, 4, .8)
    return loop(even(np.tanh(norm(x) * 1.6), .02, .7), 1.2)

@sound(1, lufs=-26, says='healing light: a soft rubbed glass chord a fifth apart, breathing, over a low warm current', loops=True)
def beam_heal(i):
    n = 15.4
    breathe = lambda seed: db(3.0 * drift(int(n * SR), seed, .45))
    a = bed(held(A5 / 2, n, 31, 6), 32, 2.0, .5)
    b = bed(held(D5 / 2 * 2.25, n, 33, 6), 34, 3.0, .35)
    air = even(band(grains(src(435643, .9, 6.9), n, size=.6, seed=35), 300, 2500), .3, .7) * breathe(36)
    trafo = bed(even(hum(n, 37, 90, 700), .3, .6), 38, 1.0, .5)
    soft = bed(arc(n, 39, 367456, 1.0, 21.0, 200, 2000, .4, .06), 40, 2.0, .9)
    x = band(mix((a * breathe(37), 0, 0), (b, 0, -9), (air, 0, -8), (trafo, 0, -10), (soft, 0, -13)), None, 3500)
    return loop(x, 1.6)

# ---- lamps
@sound(2, lufs=-19, says='a heavy brass lantern leaving the hand: its frame rattling close, the chimney glass clinking, the flame roaring softly as it spins', window=.4)
def lamp_throw(i):
    n = int(.55 * SR)
    spin = flame(.55, 41 + i, 90, 1600) * (.55 + .45 * np.sin(2 * np.pi * np.cumsum(np.linspace(7, 11, n)) / SR)) * np.sin(np.linspace(0, np.pi, n)) ** .7
    k = [(2.24, .5), (5.12, .5)][i]
    frame = rate(src(411530, k[0], k[0] + k[1]), np.linspace(.82, .68, 100))
    frame = norm(band(frame, 300, 5000)[:n]); frame = frame * np.interp(np.linspace(0, 1, len(frame)), [0, .2, .6, 1], [1, .8, .4, 0])
    return mix(L(src(421132), hp=200, lp=4000, rate_=[.8, .74][i], dur=.14, gain=-4, fin=.004),
               (frame, .0, 0), (spin, .02, -3),
               (glass(D5 * 2 * [1, 1.122][i], .18, i, decay=.15), .03, -9),
               (glass(D5 * 2.4 * [1, 1.122][i], .15, i + 1, decay=.12), .17, -14),
               L(src(624478, 1.9, 2.15), hp=250, lp=2500, dur=.16, gain=-10, fin=.02),
               tail=.6, wet=-17)

@sound(2, lufs=-19, says='a lamp lighting: a spark snaps, the oil flame catches with a warm whumpf, the glass rings softly')
def lamp_on(i):
    fl = whoomph(i, .75); fl = fl * np.minimum(np.linspace(0, 7, len(fl)), 1)
    r = [1, 1.122][i]
    return mix(L(src(393820, [6.26, 2.40][i], [6.26, 2.40][i] + .09), hp=1500, lp=10000, dur=.08, gain=-4),
               L(match(i), hp=900, lp=9000, dur=.22, gain=-9, fout=.15),
               L(fl, at=.012, hp=200, lp=2600, rate_=1.1, gain=0, dur=.65, fin=.008, fout=.4, trim=False),
               L(flame(1.0, 50 + i, 300, 3500), at=.1, gain=-10, fin=.08, fout=.65, trim=False),
               (glass(D5 * r, 1.2, 0, decay=1.1), .005, -1), (glass(A5 * r, 1.0, 1, decay=.9), .09, -5), # two glasses: it is her
               (weight(.25, .8), .05, -10),
               tail=.9, wet=-16)

@sound(3, lufs=-15, says='a glass lamp smashed: hot glass bursting bright, the filament spitting out, pieces falling')
def lamp_break(i):
    bulb = [src(565638, .0, 1.0), src(565636, .0, .55), src(861043, .05, .6)][i]
    return mix(L(shatter(i), hp=900, rate_=[.95, 1.05, .9][i], gain=-2, dur=1.0, fout=.35, attack=3),
               L(bulb, hp=1200, gain=0, dur=.5, fout=.25, attack=3),
               L(src(848290, .0, .9), hp=2500, rate_=[1.0, .9, 1.1][i], gain=-6, dur=.6, fout=.3),
               L(shatter(i + 1), hp=600, rate_=[.8, .74, .85][i], gain=-8, dur=.6, fout=.25),
               (fizz(.5, [3.095, 7.647, 5.262][i], 3500), .012, -7),
               L(src(393820, [2.40, 4.58, 6.26][i], [2.40, 4.58, 6.26][i] + .12), hp=2500, dur=.09, gain=-8),
               L(src(386228), hp=250, lp=1500, dur=.06, gain=-12),
               (weight(.14, 1.0), 0, -13),
               (glass(D5 * [1, .94, .89][i] * 1.41, .5, i), .004, -12),
               L(shards(i), at=.12 + .02 * i, hp=1500, rate_=.95, gain=-7, fin=.005, fout=.3),
               L(shards(i + 1), at=.34 + .03 * i, hp=2200, rate_=1.1, gain=-12, fin=.005, fout=.4),
               tail=.8, wet=-16)

@sound(1, lufs=-34, says='the quiet hum of an old standing lamp: transformer and a faint ring of glass', loops=True)
def lamp_hum(i):
    n = 11.3
    a = bed(even(hum(n, 61, 90, 900), .3, .6), 62, 1.2, .5)
    g = bed(held(D5, n, 63, 3), 64, 4.0, .4)
    f = bed(flame(n, 65, 500, 2500), 66, 2.0, 1.1)
    return loop(mix((a, 0, 0), (g, 0, -12), (f, 0, -14)), 1.2)


# ---- overload
@sound(1, lufs=-17, says='overload: the lamp glass cracking from heat, its brass housing shuddering, the arc surging in stutters')
def overload_start(i):
    n = int(.95 * SR); u = np.linspace(0, 1, n)
    surge = arc(.95, 17, 393822, .2, 17.0, 800, 8000, .1, .02) + .8 * arc(.95, 19, 367456, 2.0, 12.0, 300, 3000, .15, .05)
    gate = np.clip(np.sin(2 * np.pi * np.cumsum(6 + 12 * u) / SR) * 2.5 + .6, .08, 1)
    surge = norm(surge) * gate * np.interp(u, [0, .1, .85, 1], [.3, .6, 1, 0])
    brass = rate(src(411530, 2.24, 3.2), .8); brass = norm(band(brass, 250, 2500)); brass = brass[:int(.7 * SR)] * np.linspace(.4, 1, len(brass[:int(.7 * SR)]))
    return mix(L(src(886834, 0, 1.0), hp=120, lp=7000, gain=-2, dur=.18),
               L(src(848290, .0, .3), hp=1800, rate_=.85, dur=.09, gain=0),
               L(src(848290, .36, .6), at=.31, hp=2500, rate_=1.1, dur=.07, gain=-5),
               (surge, .04, 0), (brass, .08, -8),
               (glass(D5 * 2 ** (1 / 12), .8, 1), .03, -9),
               (weight(.18, .8), 0, -10),
               tail=.6, wet=-16, secs=1.25)

@sound(1, lufs=-15, says='a lamp about to burst: glass and transformer climbing in a strained pitch, arcs spitting, the flame roaring up', exact=.8)
def overload_whine(i):
    roar = rise(norm(band(src(435643, 1, 3.5), 300, 7000)), .8, -18, -4, semis=7, opens=(500, 8000), pulse=(8, 24, .3))
    h = rise(norm(np.tanh(norm(src(648726, 1, 4)) * 2.5)), .8, -12, -1, semis=14, opens=(600, 5000), pulse=(10, 28, .4))
    rub = rise(norm(looped(singing(D5), 1.6)) + .7 * norm(looped(singing(D5 * 1.059), 1.6)), .8, -14, 0, semis=9, opens=None, pulse=(11, 30, .35))
    e = rise(norm(band(src(393820, 4.55, 5.9), 900, 9000)), .8, -12, 0, semis=3, opens=(2000, 11000), pulse=None)
    strain = rise(norm(band(np.concatenate([shards(0), shards(1)]), 1200, 9000)), .8, -20, -4, semis=3, opens=None, pulse=None)
    s_ = norm(band(src(524307, 2.5, 3.6), 30, 160))[:int(.8 * SR)]; s_ = s_ * np.linspace(0, 1, len(s_)) ** 2
    ring = rise(norm(glass(D5 * 2, 1.6, 0, decay=6.0)) , .8, -16, 0, semis=7, opens=None, pulse=(14, 36, .5))
    crk = arc(.8, 18, 393822, .2, 17.0, 2500, 11000, .06, .012) * np.linspace(0, 1, int(.8 * SR)) ** 1.6
    return mix((roar, 0, -4), (h, 0, -3), (rub, 0, 0), (ring, 0, -9), (e, 0, -2), (crk, 0, -1), (strain, 0, -9), (s_, 0, -10), secs=.8)

@sound(2, lufs=-11, says='a lamp bursting: a concussive thump, a violent eruption of flame, glass blown apart and raining down')
def overload_burst(i):
    return solid(_burst(i), 4)

def solid(a, d):
    t = np.abs(a).max() * db(-d); k = .7 * t; m = np.abs(a)
    return np.where(m > k, np.sign(a) * (k + (t - k) * np.tanh((m - k) / (t - k))), a)

def _burst(i):
    fl = whoomph(i, 1.5)
    zap = src(393820, [2.40, 4.58][i], [2.40, 4.58][i] + .35)
    ring = norm(band(rate(src(406490, 0, 1.6), D5 * [1, .944][i] / 1062), 200, 6000))
    ring = ring * np.exp(-6.9 * np.arange(len(ring)) / SR / 1.3)
    roar = band(src(435643, 1.0, 2.4), 150, 4500); roar = roar * np.interp(np.linspace(0, 1, len(roar)), [0, .08, .3, 1], [0, 1, .6, 0])
    return mix((np.tanh(norm(roar) * 2.2), .03, -2), (weight(.6, [.5, .45][i]), 0, -1),
               L(src(348243, 0, .6), rate_=.55, hp=40, lp=1400, gain=1, dur=.4, drive_=2.5),
               L(src(276600, .2, .7), hp=50, lp=900, rate_=.7, gain=-3, dur=.3, drive_=2.0),
               L(fl, hp=60, lp=3500, rate_=.95, gain=1, dur=1.4, fout=.8, drive_=2.5, attack=2),
               L(flame(1.3, 75 + i, 150, 5000), at=.03, gain=-3, dur=1.2, fin=.02, fout=.8, trim=False),
               L(shatter([1, 2][i]), at=.02, hp=900, gain=2, dur=.8, attack=3, fout=.3, drive_=1.8),
               L(src(682115, .05, .5), hp=500, lp=9000, rate_=.75, gain=-2, dur=.12, drive_=2.0),
               L(zap, at=.012, hp=1200, lp=10000, gain=-10, fout=.2),
               L(shatter(0), hp=300, lp=5000, rate_=.62, gain=-9, dur=1.0, fout=.6),
               (ring, .005, -10),
               (glass(D5 * [1, .944][i] * 1.5, 1.4, i), .02, -12),
               L(shards(i, 1.2), at=.09, hp=1200, rate_=.85, gain=-11, fout=.4),
               L(shards(i + 1, 1.2), at=.45 + .08 * i, hp=1800, rate_=1.05, gain=-15, fout=.4),
               tail=1.5, wet=-12, secs=2.6)


# ---- every light
CHORD = [D5 / 2, A5 / 2, D5, A5, D5 * 2, A5 * 2]

@sound(1, lufs=-14, says='every lamp in a city waking: old switches clunking faster and faster, transformers and flames swelling into one roar', exact=1.5)
def every_light_buzz(i):
    clunk = src(886834, 0, .3)
    layers = []
    for k, at in enumerate([0.0, .36, .65, .88, 1.06, 1.2, 1.3]):
        layers.append(L(clunk, at=at, hp=100, lp=1800 + 500 * k, rate_=.8 + .06 * k, gain=-9 + 1.0 * k, dur=.2))
        puff = whoomph(k % 2, .25); puff = puff * np.minimum(np.linspace(0, 6, len(puff)), 1)
        layers.append(L(puff, at=at + .01, hp=120, lp=900 + 500 * k, rate_=1.3, gain=-13 + 1.2 * k, dur=.2, trim=False))
    h = rise(norm(src(648726, 1, 5)), 1.5, -18, -3, semis=12, opens=(300, 4000), pulse=(4, 16, .3))
    h = h + .7 * rise(norm(rate(src(648726, 3, 8), 1.5)), 1.5, -24, -4, semis=7, opens=(600, 5000), pulse=(5, 19, .35))
    h = h + .5 * rise(norm(rate(src(648726, 2, 6), .66)), 1.5, -20, -5, semis=9, opens=None, pulse=(3, 11, .3))
    for k, at in enumerate([.12, .27, .49, .58, .77, .93, .99, 1.14]):      # relays far across the city
        c = band(src(886834, 0, .14), 700, 2600)
        layers.append((echo(c, [(.07, -8), (.15, -14)], lp=1800), at, -17 + k))
    g = rise(norm(glass(A5, 2.2, 2, decay=8.0)) + norm(glass(D5 * 2, 2.2, 0, decay=8.0)), 1.5, -30, -6, semis=2, opens=None, pulse=(6, 18, .4))
    layers.append((g, 0, -9))
    fl = rise(norm(band(src(435643, 1, 6), 90, 9000)), 1.5, -20, 0, semis=6, opens=(400, 10000), pulse=None)
    rub = rise(norm(looped(singing(D5), 2.2)) + .7 * norm(looped(singing(A5 * .995), 2.2)), 1.5, -24, -6, semis=1.5, opens=None, pulse=(3, 12, .25), gap=.08)
    s = norm(band(src(524307, 2.5, 4.6), 30, 150))[:int(1.5 * SR)]; s = s * np.linspace(0, 1, len(s)) ** 2
    return mix(*layers, (h, 0, -4), (fl, 0, -2), (rub, 0, -7), (s, 0, -9), secs=1.5)

@sound(1, lufs=-12, says='every lamp switching fully on at once: a breaker slams, a city-deep ignition blooms and a great glass chord opens')
def every_light_on(i):
    chord = sum(glass(hz, 2.6, k, decay=3.2) * db(g) for k, (hz, g) in enumerate([(D5 / 2, -3), (A5 / 2, -5), (D5, 0), (A5, -3), (D5 * 2, -8), (A5 * 2, -14)]))
    clunk = src(886834, 0, .35)
    bloom = whoomph(1, 1.8); bloom = bloom * np.minimum(np.linspace(0, 6, len(bloom)), 1)
    layers = [(norm(chord), .03, -3),
              L(clunk, hp=60, lp=4000, rate_=.62, gain=0, dur=.4, drive_=2.0),
              L(src(213124, .53, 1.0), hp=50, lp=3500, rate_=.7, gain=-2, dur=.45, drive_=1.6),
              L(src(682115, .05, .4), hp=600, lp=10000, rate_=.8, gain=-7, dur=.1),
              (weight(.9, .4), 0, 0),
              L(bloom, at=.02, hp=35, lp=900, rate_=.6, gain=0, dur=1.9, fout=1.4, drive_=2.0, trim=False),
              L(whoomph(0, 1.6), at=.02, hp=200, lp=3000, gain=-3, dur=1.4, fout=1.0, drive_=1.8),
              L(flame(2.4, 71, 500, 8000), at=.03, gain=-6, fin=.03, fout=1.8, trim=False)]
    for k, (at, hz, g) in enumerate([(.17, A5, -13), (.31, D5 * 2, -15), (.49, D5, -17), (.72, A5 * 2, -20)]):
        layers += [(glass(hz, .9, k + 1), at, g), L(clunk, at=at, hp=150, lp=1800, rate_=.8 + .1 * k, gain=g - 3, dur=.2)]
    return solid(mix(*layers, tail=2.0, wet=-13, lp=8000, secs=3.2), 3)

@sound(1, lufs=-13, says='somebody has marked you: two dry taps on thin glass, the second higher and left ringing thinly over a held breath of low pressure')
def seen_through(i):
    def side(det):
        n = int(1.1 * SR); u = np.linspace(0, 1, n)
        low = hum(1.1, 55, 45, 220) * np.interp(u, [0, .05, .5, 1], [0, 1, .8, 0])
        a = lambda hz, at, g: [(glass(hz * det, .5, 0, decay=.45), at, g), (glass(hz * 1.5 * det, .3, 1, decay=.2), at, g - 7),
                               L(src(393820, 6.26, 6.4), at=at, hp=1800, lp=8000, gain=g - 4, dur=.03, fout=.02, drive_=2), L(src(386228), at=at, hp=500, lp=4000, rate_=1.7, gain=g - 5, dur=.03, fout=.02)]
        return mix(*a(D5 * 2, 0, -2), *a(D5 * 2 * 1.4142, .16, 0), (low, 0, -8), # a tritone up: nothing in this world is tuned so
                   (glass(D5 * 2 * 1.4142 * 1.006 * det, .9, 1, decay=.8), .16, -6), secs=1.1)
    a, b = side(1.0), side(1.004)
    return shave(room(np.stack([a, b], 1), .5, -22, True, hp=200, lp=7000), 2)

def shave(a, d):
    t = np.abs(a).max() * db(-d); k = .7 * t; m = np.abs(a)
    return np.where(m > k, np.sign(a) * (k + (t - k) * np.tanh((m - k) / (t - k))), a)

@sound(1, lufs=-17, says='a tall old lamp-bearing machine collapsing: glass cracking, thin metal clattering down, its transformer sighing out and the filament fizzling')
def fall_merjensy(i):
    t = np.linspace(0, 1, 100)
    die = rate(norm(src(648726, 2, 7.0)), 1.2 - .85 * t)
    die = die[:int(1.6 * SR)]; die = die * np.interp(np.arange(len(die)) / SR, [0, .15, .8, 1.6], [0, 1, .6, 0])
    return mix(L(shatter(0), hp=800, rate_=.8, gain=-5, dur=.5),
               L(src(213124, .53, .85), hp=90, lp=4500, rate_=.8, gain=-2, dur=.35),
               L(src(421134), at=.16, hp=120, lp=4000, rate_=.75, gain=-3),
               L(src(411530, 2.24, 2.65), at=.22, hp=400, lp=8000, rate_=.7, gain=-7),
               L(src(276600, .2, .8), at=.36, hp=60, lp=900, rate_=.8, gain=0, dur=.35),
               (weight(.3, .6), .36, -1),
               L(src(669693, .072, .9), at=.36, hp=50, lp=900, rate_=.75, gain=-1, dur=.6, drive_=1.6),
               L(src(244983, 0, .7), at=.37, hp=60, lp=700, rate_=.6, gain=-3, dur=.6),
               L(src(421132), at=.40, hp=120, lp=3500, rate_=.68, gain=-4),
               L(shards(1, .7), at=.42, hp=2000, gain=-15, fout=.3),
               (die, .1, -7),
               (fizz(.6, 3.825, 2500), .95, -13),
               L(src(682869, .6, 1.2), at=1.3, hp=150, lp=1500, gain=-12, dur=.35, fin=.02),
               (glass(D5 * .94, .9, 1, decay=.8), .38, -14),
               tail=1.0, wet=-15)

main()
