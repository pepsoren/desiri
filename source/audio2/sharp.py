"""Ines (taut steel wire, a hand-built needle rifle) and Morra (sailcloth, rope, wood, a pneumatic knock).

  . ../audio/env.sh; nice -n 19 $PY sharp.py [sound ...]
"""
from kit import *

def cut(i, t=0.0, d=None):
    """A slice picked by hand out of a recording."""
    return src(i, t, t + d if d else None)

def lay(seq, n=None):
    """Grains or hits laid at times: [(samples, at, dB), ...] -> one layer."""
    n = n or max(int(at * SR) + len(a) for a, at, _ in seq); out = np.zeros(n)
    for a, at, g in seq:
        i = int(at * SR); a = a[:n - i]; out[i:i + len(a)] += norm(a) * db(g)
    return out

def soft(a, ms):
    """Rounds the front off: this must swell, not crack."""
    return fade(a, ms / 1000, 0)

# ====================================================================== INES
CRACK = [(712577, 0.0), (828786, 0.0), (712577, 1.49), (410442, 0.02), (712577, 0.0), (828786, 0.0)]
THUMP = [(523091, 0.0, .95), (410442, .02, .72), (523091, 0.0, .86), (712577, 0.0, .70), (523091, 0.0, 1.05), (524738, 0.0, .86)]
WIRE = [(795593, 0.0), (148755, 0.0), (795593, 0.02), (148755, 0.0), (795593, 0.0), (148755, 0.012)]
PLUCK = [1.49, 1.66, 1.97, 2.25, 1.49, 1.97]          # 861827, a wire gate: plucks
BOLT = [(802673, .53), (706404, .645), (802673, 1.076), (706404, .81), (802673, .114), (706404, .218)]

def wire_tchang(i, long=.3):
    """The wire in her shot: a bright metal bite, then one string note that slides down two or three semitones."""
    r = rng('wire', i).uniform(.96, 1.05)
    w, t = WIRE[i % 6]
    note = L(cut(w, t, .8), rate_=[1.62 * r, 1.45 * r, 1.33 * r, 1.27 * r], hp=260, lp=7000, dur=long, fout=long * .7, drive_=1.8, decay=long * 2.4)[0]
    bite = L(cut(861827, PLUCK[i % 6], .2), rate_=[1.2 * r, 1.05 * r, .95 * r], hp=900, lp=9000, dur=.13, fout=.09)[0]
    clash = L(cut(406494, .004 * (i % 3), .2), pitch=-2 + .6 * (i % 4), hp=1800, dur=.05, fout=.035)[0]
    # the slide you can hum: a struck-wire note under the recordings that falls three semitones and rings past the thump
    f = 640 * r * 2 ** ((i % 3 - 1) / 24)
    ring = tone(long * 1.5, [f * 1.7, f * 1.12, f, f * .96, f * .92, f * .88, f * .86, f * .84], ((1, 0), (2.01, -3), (3.03, -8), (4.18, -11), (5.43, -15)), long * 3)
    ring = fade(ring * np.minimum(np.arange(len(ring)) / SR / .004, 1), 0, long * .5)
    return mix((note, 0, 0), (ring, 0, -2), (bite, .002, -3), (clash, 0, -7))

def needle(i, d=.085):
    """The needle leaving: air torn, falling from 8 to 3 kHz."""
    n = noise(d, 40 + i)
    return fade(sweep(n, [9000, 6500, 3800, 2800], q=2.2) * np.exp(-np.arange(len(n)) / SR * 6.9 / (d * 1.2)), .002, d * .5)

def shot_layers(i):
    ci, ct = CRACK[i]; ti, tt, tr = THUMP[i]; r = rng('shot', i).uniform(.96, 1.04)
    crack = L(cut(ci, ct, .25), rate_=r * (1.0 if i < 4 else 1.09), hp=1400, dur=.055, fout=.04, attack=4, drive_=1.7)
    snap_ = L(cut(540127, .14, .2), pitch=-1 + .5 * i, hp=2500, dur=.04, fout=.03)
    body = L(cut(ti, tt, .6), rate_=tr * r, hp=75, lp=520, dur=.38, fout=.28, drive_=2.6, sustain=6)
    punch = L(cut(554916, [.682, .899, 1.103, 1.315, 1.535, 1.723][i], .25), pitch=-7, hp=110, lp=420, dur=.14, fout=.09, drive_=2.0)
    air = L(cut(131304, .226, .2), pitch=-5 + .4 * i, hp=2200, lp=7000, dur=.22, fout=.17, drive_=1.6, sustain=4)
    body = (bell(body[0], 390, -4, 1.1), body[1])
    return crack, snap_, body, punch, air

@sound(6, lufs=-14, says='her needle rifle, your own: a hard crack, a deep compressed-air thump, a taut steel wire going "tchang" and sliding down, a bolt settling, a stone street tail')
def ines_shot(i): return _own_shot(i)

@sound(6, lufs=-14, says='the same own shot fired inside a brick tunnel: no street behind it, a short hard slap off close walls')
def ines_shot_in(i): return _own_shot(i, True)

def _own_shot(i, inside=False):
    crack, snp, body, punch, air = shot_layers(i)
    p = [0, -.7, .5, -1.1, .9, -.3][i]; far = [.036, 1.028, 1.303, .036, 1.028, 1.303][i]
    # a real rifle in a real street carries it: its crack, its chest, its way down the houses
    snap_ = L(cut(431826, .129, .4), pitch=1 + p, hp=1100, lp=11000, dur=.07, fout=.05, attack=5, drive_=1.8)
    chest = L(cut(431826, .129, .7), pitch=-5 + p, hp=75, lp=750, dur=.3, fout=.2, drive_=2.6)
    slam = L(cut(541164, far, .8), pitch=-3 + p, hp=55, lp=420, dur=.32, fout=.2, drive_=2.4)
    # the street answers differently every time: another length of it, another colour
    street = [L(cut(431826, .16, 1.6), pitch=-2 + p, hp=170, lp=5200, dur=1.15, fin=.02, fout=.7, trim=False),
              L(cut(541164, 1.028 + .09, 1.0), pitch=-1 + p, hp=170, lp=3600, dur=.9, fin=.02, fout=.6, trim=False),
              L(cut(431826, .24, 1.6), pitch=-4 + p, hp=150, lp=3800, dur=1.2, fin=.03, fout=.8, trim=False)][i % 3]
    seat = L(cut(554916, [2.143, 2.353, 2.551, 2.761, 2.957, 3.169][i], .2), pitch=-5, hp=120, lp=1600, dur=.08)
    dry = mix((snap_[0], 0, 4), (crack[0], 0, 1), (chest[0], .001, 0), (slam[0], .002, 0), (sub(.34, 118, 44, .045, .3), 0, 1),
              (wire_tchang(i, .34), .03, -5), (snp[0], 0, -9), (seat[0], .125 + .012 * (i % 3), -11), *([] if inside else [(street[0], .03, -7)]))
    a, b = [(.137, .243), (.171, .302), (.112, .268), (.189, .231), (.151, .337), (.126, .214)][i]
    y = room(echo(dry, [(.021, -9), (.047, -12), (.078, -16)], lp=3200), .75, -9, stereo=True, hi=.35, seed=9) if inside else \
        room(echo(dry, [(a, -16 - i % 3), (b, -19 + i % 2)], lp=[2600, 1900, 3200][i % 3]), 1.1, -14, stereo=True, hi=.5, seed=3 + i)
    y = np.stack([bell(y[:, c], 520, -5, .9) for c in (0, 1)], 1)
    return fade(pad(y, int(1.35 * SR)), 0, .45)

@sound(6, lufs=-14, says='the same rifle fired by someone else close by: crack, thump and sliding steel wire, more street around it')
def ines_shot_near(i):
    crack, snp, body, punch, air = shot_layers(i)
    dry = mix((crack[0], 0, -3), (snp[0], 0, -11), (body[0], 0, 0), (punch[0], .003, -5), (air[0], .004, -9),
              (sub(.18, 110, 50, .04, .16), 0, -9), (wire_tchang(i, .42), .03, -2), (needle(i), .006, -11))
    return fade(pad(room(dry, 1.2, -9, hi=.5, seed=4), int(1.25 * SR)), 0, .4)

@sound(4, lufs=-14, says='that rifle from far down the street: a dry distant crack and its own echo off the walls')
def ines_shot_far(i):
    crack = L(cut(431826, .129, 1.6), pitch=[0, -1.2, .8, -2][i], hp=140, lp=6500, dur=1.2, fout=.5, drive_=1.3)[0]
    far = L(cut(541164, [.036, 1.028, 1.303, .036][i], 1.2), pitch=[1, 0, 2, -1][i], hp=90, lp=2500, dur=.9, fout=.5)[0]
    snap_ = L(cut(CRACK[i][0], CRACK[i][1], .2), pitch=-2, hp=1500, lp=4500, dur=.03, fout=.02, attack=5)[0]
    wire = L(cut(795593, 0, .5), rate_=[2.1 + .06 * i, 1.9, 1.75], hp=2200, lp=5000, dur=.18, fout=.14)[0]
    y = mix((snap_, 0, -3), (crack, 0, 0), (far, .012, -7), (wire, .03, -25))
    return fade(pad(echo(y, [(.19 + .02 * i, -15), (.37 - .012 * i, -20)], lp=1800), int(1.4 * SR)), 0, .5)

def hum(secs, k, semis=0.0, hp=220):
    """A wire left humming: the long middle of a struck steel string, beating against itself. Nothing made up."""
    a = cut(148743, .25 + .3 * k, secs * st(abs(semis)) + .6)
    x, y = rate(a, st(semis)), rate(a, st(semis + .09))
    n = int(secs * SR)
    return norm(band(pad(x, n) + .8 * pad(y, n), hp, 5000, 2))

@sound(3, lufs=-22, says='a needle that missed stops dead in mid air with a hard dry pin snap and hangs there, a very quiet gritty bowed-steel note', window=.4)
def ines_miss(i):
    arrive = L(cut([789222, 789221, 505238][i], [.07, .016, .59][i], .3), pitch=2, hp=1500, dur=.06, fin=.035, fout=.003, trim=False)
    tick = L(cut(370345, [.85, 1.89, 2.86][i], .12), pitch=3, hp=1100, dur=.05, fout=.03, attack=6, drive_=2.2)
    pin = L(cut(406494, 0, .2), pitch=5 + i, hp=2000, dur=.03, fout=.02, attack=5)
    wood = L(cut(384914, .069, .2), pitch=1 + i, hp=400, dur=.06, fout=.04)
    n = int(.95 * SR)
    bow = pad(L(cut(662228, [3.5, 4.75, 5.4][i], 1.3), pitch=[-7, -5, -9][i], hp=600, lp=3200, dur=.95, fin=.001, trim=False)[0], n)
    grit = pad(band(grains(cut(861827, .3, 2.3), .95, .035, 3, 31 + i, 25), 1200, 5000), n)
    s = fade(curve(mix((bow, 0, -3), (grit, 0, 0)), [(0, -3), (.1, 0), (.4, -8), (.95, -26)]), .03, .25)
    return mix((arrive[0], 0, -10), (tick[0], .06, 0), (pin[0], .06, -4), (wood[0], .061, -5), (s, .085, -15))

@sound(2, lufs=-18, says='a steel wire creaking and ratcheting as it is wound tight, then one hard bright twang as it takes the strain')
def ines_line(i):
    strain = L(cut(861827, [1.49, 1.93][i], .5), rate_=[.9, 1.05, 1.25], hp=350, lp=9000, dur=.3, fin=.02, fout=.02, trim=False)
    clicks = ratchet(2 + i, [0, .08, .15, .21, .26], -12, -4)
    crack = L(cut(337668, 2.486, .4), pitch=2 + i, hp=500, dur=.1, fout=.07, attack=4)
    twang = L(cut(795593, 0, .7), rate_=[st(8 + i), st(6 + i), st(5.5 + i)], hp=300, dur=.55, decay=.6, drive_=1.8, attack=4)
    clash = L(cut(406494, 0, .3), pitch=1, hp=1200, dur=.12, fout=.09)
    lead = L(cut(861827, .2, 1.0), rate_=[.8, 1.1, 1.6], hp=600, lp=8000, dur=.3, fin=.2, fout=.015, trim=False)
    return mix((strain[0], 0, -3), (lead[0], 0, -1), (clicks, 0, -4), (crack[0], .3, 0), (twang[0], .3, 1), (band(clash[0], 2200), .3, -9), tail=.5, wet=-17)

@sound(1, lufs=-20, exact=.6, says='wind-up: a winch ratcheting faster and faster while steel wires creak and climb as they are wound tight')
def ines_recall(i):
    clicks = ratchet(7, [0, .11, .2, .275, .34, .39, .432, .468, .5, .524], -13, 0, 900)
    a = L(cut(861827, 1.45, 1.3), rate_=[.7, .8, 1.0], hp=400, lp=3000, dur=.55, fin=.02, trim=False)[0]
    b = L(cut(676987, .7, 1.4), rate_=[.6, .72, .9], hp=500, lp=3500, dur=.55, fin=.02, trim=False)[0]
    w = L(cut(662228, 3.45, 1.2), rate_=[.55, .65, .85], hp=900, lp=5000, dur=.55, fin=.2, trim=False)[0]
    winch = L(cut(454148, 2.14, .9), rate_=[.55, .65, .85], hp=120, lp=3500, dur=.55, fin=.02, trim=False)[0]
    strain = L(cut(664929, .744, 1.0), rate_=[.6, .75, 1.0], hp=90, lp=2500, dur=.55, fin=.02, trim=False)[0]
    y = mix((pad(clicks, int(.6 * SR)), 0, -3), (a, 0, -5), (b, 0, -9), (winch, 0, 0), (strain, 0, -1)) # wound up, not screaming
    y = bell(y, 2600, -6, .8)
    return curve(pad(y, int(.6 * SR)), [(0, -13), (.3, -7), (.52, 0), (.545, -13), (.6, -16)])

def ratchet(seed, times, lo, hi, hp=700):
    """A winch taking up: dry clicks of a real bolt, one at each of `times`, rising from `lo` to `hi` dB."""
    r = rng('ratchet', seed); seq = []
    for k, t in enumerate(times):
        c = [.107, .391, .85, 1.159, 1.89, 2.239, 2.513, 2.86, 3.612, 4.293][(k * 3 + seed) % 10]
        seq.append((L(cut(370345, c, .09), pitch=r.uniform(-4, 1) + 3 * k / len(times), hp=hp, dur=.04, fout=.02)[0], t, lo + (hi - lo) * k / max(1, len(times) - 1)))
    return lay(seq)

def whizzes(seed, count, spread, start=0.0):
    """Many needles through the air at once."""
    r = rng('whiz', seed); pool = [(505238, .59, .4), (789222, .07, .4), (789221, .016, .3), (886465, .098, .25), (730351, 5.21, .3), (394179, .1, .2)]
    seq = []
    for k in range(count):
        i, t, d = pool[k % len(pool)]
        a = L(cut(i, t, d + .1), pitch=r.uniform(-4, 5), hp=600, dur=d, fin=.012, fout=d * .5)[0]
        seq.append((a, start + r.uniform(0, spread), r.uniform(-7, 0)))
    return lay(seq)

def needles_in(seed, start, spread, k=7):
    """Needles hammering into timber and iron: arrow strikes, each a little apart, each with its wire ringing."""
    r = rng('in', seed); pool = [(384913, .113), (384914, .069), (205938, .103), (384919, .738)]
    seq = []
    for j in range(k):
        i, t = pool[j % len(pool)]; at = start + spread * j / k + r.uniform(0, .015)
        seq.append((L(cut(i, t, .35), pitch=r.uniform(-3, 2), hp=130, dur=.16, fout=.11, drive_=1.4, attack=4)[0], at, -r.uniform(0, 3)))
        seq.append((L(cut(795593, 0, .4), pitch=r.uniform(3, 9), hp=700, dur=.16, decay=.2)[0], at + .004, -13 - r.uniform(0, 3)))
    return lay(seq)

@sound(1, lufs=-11, says='every hanging needle comes back at once: wire whips and a rush of air, then needle after needle thwacking into wood and iron, ending in one slam')
def ines_volley(i):
    rush = L(cut(449994, .284, 1.0), pitch=3, hp=300, dur=.4, fin=.08, fout=.22, trim=False)
    zips = lay([(L(cut(877978, .193, .6), pitch=p, hp=1500, dur=.3, fin=.04, fout=.15, trim=False)[0], at, g) for p, at, g in [(1, 0, 0), (-3, .06, -3), (3, .11, -5)]])
    whips = lay([(L(cut(337668, 2.486, .4), pitch=p, hp=700, dur=.11, fout=.08, attack=3)[0], at, g) for p, at, g in [(2, 0, 0), (5, .055, -4), (-1, .1, -3)]])
    slam = mix((L(cut(523091, 0, .8), pitch=-3, hp=50, lp=1800, dur=.35, fout=.25, drive_=1.4)[0], 0, 0), (L(cut(384919, .738, .4), pitch=-6, dur=.3, drive_=1.8)[0], 0, -1), (sub(.4, 100, 42, .06, .35), 0, -2))
    fly = bell(bell(mix((whips, 0, -3), (rush[0], 0, -12), (zips, .02, -7), (needles_in(1, .16, .34, 8), 0, -7), secs=1.0), 3000, -6, .8), 6500, -5, .8)
    return mix((fly, 0, -2), (slam, .52, 2), tail=.6, wet=-19, secs=1.1)

@sound(1, lufs=-16, says='a steel hook thrown, biting hard, then a pulley wheel zipping fast and bright along a steel cable with wind rushing past')
def ines_reel(i):
    throw = L(cut(394179, .1, .25), pitch=-4, dur=.2, hp=200)
    pay = L(cut(507099, .2, .6), rate_=[1.0, 1.4, 1.7], hp=900, lp=9000, dur=.3, fin=.03, fout=.03, trim=False)
    bite = mix((L(cut(406494, 0, .4), pitch=-7, hp=150, dur=.35, fout=.24, drive_=2.0, attack=4)[0], 0, 0), (L(cut(384919, .738, .4), pitch=-6, dur=.22, drive_=2.0)[0], 0, 0),
               (L(cut(755987, .401, .5), pitch=-4, hp=200, dur=.2, fout=.14, attack=4, drive_=1.8)[0], .002, -2),
               (sub(.22, 110, 46), 0, -2), (L(cut(337668, .511, .5), pitch=7, hp=200, dur=.3, fout=.2)[0], .01, -4))
    cable = L(cut(196403, 7.74, 2.0), rate_=[1.2, 1.7, 1.8, 1.5], hp=1100, lp=10000, dur=1.0, fin=.03, fout=.3, trim=False)
    wheel = L(cut(507099, 8.171, .95), rate_=[1.0, 1.6, 1.5, 1.1], hp=1400, dur=.85, fin=.03, fout=.3, trim=False)
    t = []; x = .0
    while x < .85: t.append(x); x += .075 - .045 * min(1, x / .35) + .02 * max(0, x - .5)
    teeth = ratchet(11, t, -2, -9, 1500)
    air = L(cut(449994, .284, 1.8), rate_=[.8, 1.1, .9], hp=300, lp=8000, dur=1.0, fin=.15, fout=.4, trim=False)
    ring = curve(band(rate(cut(662228, 3.45, 1.8), [1.0, 1.25, 1.3, 1.15]), 1200, 4000), [(0, -10), (.15, 0), (.7, -3), (1.0, -30)])[:int(1.0 * SR)]
    gust = L(cut(726317, 2.423, 1.4), rate_=[1.0, 1.4, 1.2], hp=150, lp=4000, dur=1.0, fin=.12, fout=.4, trim=False)
    grind = L(cut(454148, 2.14, 1.2), rate_=[.6, .9, .9, .7], hp=200, lp=3000, dur=1.0, fin=.04, fout=.35, trim=False)
    body = L(cut(449989, .404, 1.8), rate_=[.6, .8, .65], hp=90, lp=1200, dur=1.05, fin=.12, fout=.4, trim=False)
    return mix((throw[0], 0, -8), (pay[0], .02, -13), (bite, .345, 2), (bell(cable[0], 3200, -8, .8), .41, -8), (bell(wheel[0], 3200, -8, .8), .41, -12), (teeth, .42, -15), (bell(ring, 2800, -5), .41, -11),
               (grind[0], .41, -4), (air[0], .4, -5), (gust[0], .42, -6), (body[0], .4, -3), tail=.5, wet=-19, secs=1.55)

@sound(1, lufs=-15, exact=2.4, says='ultimate: a huge rifle charging three times, one long climb and then two shorter ones: a winch and creaking steel wires wound tighter and tighter, a breath, and a hard metal clack just before each blast')
def ines_bore_charge(i):
    pool = [(861827, .316), (861827, 1.49), (676987, .12), (861827, 1.97), (676986, .97), (861827, 2.245), (664929, .744), (676988, .023)]
    def one(secs, k):
        """One charge: wires creaking tighter and tighter under a winch, a breath, the sear snapping home, and off."""
        n = int(secs * SR); r = rng('bore', k); held = secs - .175                      # what is wound, then the breath
        up = 1.12 ** k; seq = []; t = .0; j = 3 * k
        while t < held - .05:                                                           # single creaks, closer and closer, higher and higher
            c, at = pool[j % len(pool)]; u = t / held
            seq.append((L(cut(c, at, .6), pitch=-3 + 8 * u + k + r.uniform(-1.5, 1.5), hp=500, dur=.2, fin=.006, fout=.08)[0], t, -10 + 9 * u + r.uniform(-1.5, 1.5)))
            t += .12 * (1 - u) + .03; j += 1
        winch = L(cut(454148, 2.14, 2.6), rate_=[.55 * up, .7 * up, 1.05 * up], hp=110, lp=3800, dur=held, fin=.02, fout=.012, trim=False)[0]
        taut = L(cut(861827, .2, 3.0), rate_=[.45 * up, .62 * up, 1.0 * up], hp=250, lp=7000, dur=held, fin=.04, fout=.012, trim=False)[0]
        cable = L(cut(689251, 6.12, 3.0), rate_=[.45 * up, .62 * up, .95 * up], hp=110, lp=3500, dur=held, fin=.05, fout=.012, trim=False)[0]
        strain = L(cut(664929, .744, 3.0), rate_=[.6 * up, .75 * up, 1.0 * up], hp=90, lp=3000, dur=held, fin=.04, fout=.012, trim=False)[0]
        x = 0.0; times = []
        while x < held - .02: times.append(x); x += .12 * (1 - x / held) + .026
        clicks = pad(ratchet(11 + k, times, -12, 0, 700), n)
        y = mix((winch, 0, -1), (taut, 0, -1), (cable, 0, 0), (strain, 0, -1), (lay(seq), 0, 1), (clicks, 0, -1))
        y = curve(pad(y, n), [(0, -15), (held * .5, -8), (held - .02, -1), (held, -14), (held + .02, -40), (secs, -60)])
        sear = mix((L(cut(706404, .645, .2), pitch=-2, hp=500, dur=.07, fout=.05, attack=6)[0], 0, 0), (L(cut(802673, .53, .2), pitch=-6, hp=150, lp=4500, dur=.06, fout=.04, attack=5)[0], 0, 1))
        at = int((secs - .135) * SR); m = min(len(sear), n - at); sear = bell(norm(sear), 3200, 5, .8); y[at:at + m] += norm(sear)[:m] * db([1, 3, 3][k])
        bolt_ = L(cut(802673, [1.076, .114, .53][k], .3), pitch=-4, hp=150, lp=5000, dur=.12, fout=.08, attack=4)[0]  # a fresh one drawn in
        y[int(.02 * SR):int(.02 * SR) + len(bolt_)] += bolt_ * db(-6)
        return y
    return np.concatenate([one(1.0, 0), one(.7, 1), one(.7, 2)])

def _bore(i, near):
    """Her own rifle at three times its size: its crack and wire on top, a field gun underneath."""
    crack, snp, body, punch, air = shot_layers(i)
    p = [0, -1.6, 1.2][i]
    own = L(_own_shot([0, 3, 4][i])[:, 0], pitch=-1.5 + p * .5, hp=700, dur=.5, fout=.35, attack=5, drive_=1.6)  # her own rifle is in it
    whip = L(cut(337668, 2.486, .8), pitch=-2 + p, hp=250, dur=.42, fout=.3, attack=6, drive_=2.2)
    edge = L(cut(712577, .0, .2), pitch=1 + p, hp=1900, dur=.06, fout=.04, attack=6, drive_=2.5)
    snap_ = L(cut(431826, .129, .5), pitch=-3 + p, hp=600, lp=10000, dur=.16, fout=.1, attack=5, drive_=2.2)
    gun = L(cut(523091, [0, .004, .002][i], 1.4), pitch=-6 + p, hp=36, lp=1500, dur=1.1, fout=.7, drive_=2.6)
    gun = (bell(gun[0], 290, -5, .9), 0)
    slam = L(cut(541164, [.036, 1.028, 1.303][i], 1.0), pitch=-6 + p, hp=45, lp=600, dur=.55, fout=.35, drive_=2.6)
    zap = L(cut(877978, .193, .6), pitch=-4 + p, hp=900, dur=.34, fin=.004, fout=.2, trim=False)
    wire = L(cut(148744, .2, 2.4), rate_=[.8 + .03 * i, .66, .58], hp=90, lp=3200, dur=1.3, fout=1.0, drive_=1.8)
    street = L(cut(431826, .16, 1.6), pitch=-5 + p, hp=130, lp=4200, dur=1.4, fin=.02, fout=.9, trim=False)
    rush = L(cut(449989, .404, 1.6), pitch=-1 + p, hp=250, lp=6000, dur=.8, fin=.01, fout=.55)
    razor = L(cut(615761, .055, .3), pitch=1 + p, hp=1500, dur=.12, fout=.08, attack=8, drive_=2.6)
    top = mix((whip[0], 0, 2), (razor[0], 0, 2), (edge[0], 0, 3), (snap_[0], 0, 3), (crack[0], 0, 2), (own[0], 0, 4), (air[0], .003, -2))
    low = mix((gun[0], .006, 0), (slam[0], .006, -1), (body[0], .004, -3), (sub(.7, 105, 34, .07, .5), .006, -2))
    low = curve(low, [(0, 0), (.16, 0), (.34, -7), (.6, -9), (len(low) / SR, -12)])                      # out of the way of the next charge
    dry = mix((drive(top, 1.8), 0, 4), (drive(low, 1.8), 0, -2), (zap[0], .004, -4), (wire_tchang(i, .5), .03, -6), (wire[0], .02, -9), (rush[0], .02, -9), (street[0], .03, -5))
    y = room(echo(dry, [(.153 + .02 * i, -13), (.31 - .015 * i, -17)], lp=2200), 1.4 if near else 1.1, -11 if near else -15, stereo=True, hi=.5, seed=21 + i)
    return fade(pad(y, int(1.9 * SR)), 0, .7)

@sound(3, lufs=-10, says='one blast of the ultimate, your own rifle: an enormous crack and a deep cannon boom, steel wire screaming after it, the street answering')
def ines_bore(i): return _bore(i, False)

@sound(3, lufs=-10, says='the same huge blast fired by someone close by: crack, cannon boom, wires and more street around it')
def ines_bore_near(i): return _bore(i, True)

@sound(2, lufs=-12, says='that huge blast from far down the street: a dull heavy boom with a thin crack before it, rolling away between the houses')
def ines_bore_far(i):
    snap_ = L(cut(431826, .129, 1.6), pitch=-3 - i, hp=200, lp=4500, dur=.9, fout=.5, drive_=1.5)[0]
    whip = L(cut(337668, 2.486, .5), pitch=-3 - i, hp=1200, lp=7000, dur=.12, fout=.09, attack=6, drive_=1.8)[0]
    gun = L(cut(523091, 0, 1.4), pitch=-7 - i, hp=40, lp=900, dur=1.2, fout=.8, drive_=2.2)[0]
    roll = L(cut(541164, [.036, 1.303][i], 1.2), pitch=-6, hp=60, lp=1400, dur=1.1, fin=.01, fout=.7)[0]
    y = mix((whip, 0, 1), (snap_, 0, 1), (gun, .012, -1), (roll, .025, -6), (sub(.6, 80, 36, .09, .4), .012, -6))
    return fade(pad(room(echo(y, [(.21 + .03 * i, -10), (.43, -14)], lp=1300), 1.8, -10, hi=.3, seed=5 + i), int(2.2 * SR)), 0, .9)

@sound(1, lufs=-18, exact=1.8, says='reloading by hand: the bolt drawn open, a fistful of steel needles clicked into the rifle, the bolt slammed home with weight')
def ines_reload(i):
    lift = L(cut(802673, .114, .3), pitch=-3, hp=150, dur=.22)
    draw = L(cut(802673, .53, .4), pitch=-4, hp=150, dur=.34)
    catch = L(cut(554916, 2.957, .2), pitch=-4, hp=150, lp=2500, dur=.1)
    cloth = L(cut(57278, 2.018, .5), hp=200, lp=3500, dur=.3, fin=.08, fout=.15, trim=False)
    needles = [(L(cut(337235, t, .2), pitch=p, hp=900, dur=.12)[0], a, g) for t, p, a, g in [(.015, -5, .60, -5), (.683, -4, .68, -8), (2.866, -7, .79, -3), (.314, -6, .97, -6), (2.182, -5, 1.06, -2)]]
    seats = [(L(cut(674748, t, .2), pitch=-3, hp=250, lp=8000, dur=.1)[0], a, g) for t, a, g in [(3.18, .72, -3), (3.385, .91, -2), (4.985, 1.12, -1)]]
    slide = L(cut(802673, 1.076, .3), pitch=-3, hp=150, dur=.22)
    home = L(cut(802673, 1.481, .3), pitch=-5, dur=.26, attack=3, drive_=1.5)
    clunk = L(cut(554916, 1.535, .25), pitch=-7, hp=90, lp=900, dur=.18, drive_=2.0)
    ring = L(cut(795593, 0, .4), pitch=2, hp=500, dur=.16, decay=.25)
    dry = mix((lift[0], .02, -4), (draw[0], .16, -2), (catch[0], .41, -8), (cloth[0], .36, -16),
              *[(a, t, g - 5) for a, t, g in needles], *[(a, t, g - 3) for a, t, g in seats],
              (slide[0], 1.30, -4), (home[0], 1.47, 0), (clunk[0], 1.472, -2), (sub(.12, 100, 55), 1.47, -9), (ring[0], 1.48, -13))
    dry = bell(band(dry, None, 6500, 2), 3800, -7, .7)
    return fade(pad(room(dry, .45, -19, stereo=True, hi=.6, seed=8), int(1.8 * SR)), 0, .06)

@sound(5, lufs=-14, says='a shot going past your head: a fast heavy whip of torn air sweeping by the ear and falling away, frightening')
def near_miss(i):
    by = L(cut([877978, 877978, 877978, 505238, 877978][i], [.193, .193, .193, .59, .193][i], .8), pitch=[-2, -4, 0, -5, -6][i], hp=900, dur=.5, fin=.03, fout=.25, trim=False)
    heavy = L(cut([475131, 451128, 475131, 485277, 451128][i], [.054, 0, .054, .049, 0][i], .7), pitch=[0, -1, 2, -2, 1][i], hp=150, lp=4000, dur=.4, fout=.2)
    whizz = L(cut([789222, 505238, 789221, 789222, 505238][i], [.07, .59, .016, .07, .59][i], .7), pitch=[-4, -3, -5, -6, -2][i], hp=600, dur=.45, fout=.25)
    crack = L(cut(615761, .055, .3), pitch=[-2, 0, -4, 1, -1][i], hp=500, dur=.12, fout=.08)
    # they all reach the ear at the same instant
    def peak(a): return int(np.argmax(follower(np.abs(a), 1, 30))) / SR
    d = .13
    zing = L(cut(789221, .016, .9), rate_=[1.5, 1.35, 1.0, .72, .62], hp=1300, dur=.42, fout=.2)[0]
    zing = curve(zing, [(0, -16), (d - .02, 0), (d + .06, -4), (.42, -20)])
    y = mix((zing, 0, -2), (by[0], d - peak(by[0]), -1), (heavy[0], d - peak(heavy[0]), 0), (whizz[0], d - .03, -5), (crack[0], d - peak(crack[0]), -7),
            (sub(.16, 150, 55, .03, .14), d, -10), tail=.45, wet=-18)
    return fade(pad(y, int(.75 * SR)), .004, .2)

@sound(1, lufs=-16, says='she falls: a body hitting wet stone, then the heavy rifle clattering down beside it')
def fall_ines(i):
    body = L(cut(568799, 3.832, .5), pitch=-3, hp=50, lp=4000, dur=.45, fout=.2, drive_=1.6)
    thud = L(cut(400188, 6.937, .5), pitch=-3, lp=2500, dur=.35, drive_=1.8)
    wet = L(cut(568799, 4.043, .3), dur=.2, lp=4000)
    gun = L(cut(755987, 2.306, 1.0), pitch=-2, hp=150, dur=.7, fout=.3)
    cloth = L(cut(57278, 2.018, .6), hp=300, lp=5000, dur=.35, fin=.04, fout=.2, trim=False)
    wire = L(cut(337668, .511, .9), pitch=4, hp=200, dur=.6, fout=.4)
    grit = L(cut(554148, .022, .4), pitch=-3, hp=900, lp=8000, dur=.2, fout=.14)
    slap = L(cut(57278, 1.397, .6), pitch=-2, hp=200, lp=5000, dur=.3, fout=.2)
    bounce = L(cut(755987, 6.847, .5), pitch=1, hp=250, dur=.3, fout=.15)
    rattle = L(cut(861827, 1.663, .5), pitch=5, hp=800, dur=.35, fout=.25, trim=False)
    splash = L(cut(568799, .185, .4), pitch=-3, hp=300, lp=7000, dur=.22, fout=.15, drive_=1.6)
    steel = L(cut(755987, 4.463, .6), pitch=-6, hp=120, lp=3000, dur=.35, fout=.2, drive_=1.6)
    damp = L(cut(795593, 0, .5), pitch=-7, hp=200, lp=2500, dur=.3, decay=.3)
    return mix((splash[0], .012, -5), (steel[0], .3, -5), (damp[0], .32, -11), (body[0], 0, 0), (thud[0], .004, 0), (sub(.3, 95, 42), 0, -4), (grit[0], .006, -9), (slap[0], .01, -7), (wet[0], .17, -5), (gun[0], .3, -5), (bounce[0], .62, -10),
               (wire[0], .34, -12), (rattle[0], .55, -13), tail=.7, wet=-15, secs=1.4)

# ====================================================================== MORRA
KNOCK = [.682, .899, 1.103, 1.315, 1.723, 2.143]        # 554916, hollow wood

def tube(a, line, back=.86, damp=.25):
    """Blown through a pipe shut at one end: only its odd overtones stay, and it goes along a drawn line of Hz."""
    n = len(a); f = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(line)), line); d = SR / (2 * f); out = np.zeros(n); last = 0.0
    for i in range(n):
        p = i - d[i]; j = int(np.floor(p))
        was = out[j] + (out[j + 1] - out[j]) * (p - j) if j >= 0 and j + 1 < i else 0.0
        last += (1 - damp) * (was - last); out[i] = a[i] - back * last
    return out / (np.abs(out).max() or 1)

def bolt(i, own):
    """Her tool is a blowpipe: a valve clacks, a shut wooden pipe goes TONK and drops, the air hisses out behind the charge."""
    r = rng('bolt', i).uniform(.97, 1.04)
    clack = L(cut(131304, [.226, .543][i % 2], .2), pitch=-1 + .5 * (i % 3), hp=1200, lp=9000, dur=.03, fout=.02, attack=6, drive_=1.8)[0]
    knock = L(cut(554916, KNOCK[i], .3), rate_=[1.0 * r, .85 * r], hp=120, lp=5000, dur=.12, fout=.08, attack=4)[0]
    push = L(cut(131302, [.348, 1.569][i % 2] + .015 * i, .3), hp=150, lp=6000, dur=.14, fin=.001, fout=.1, trim=False)[0]
    blow = pad(mix((knock, 0, 0), (push, 0, -5)), int(.34 * SR))
    tonk = fade(tube(blow, [330 * r, 262 * r, 236 * r, 226 * r, 222 * r], .93), 0, .16)
    rust = band(tonk, 380, 2600) * (1 + .8 * norm(band(noise(len(tonk) / SR, 90 + i)[:len(tonk)], 30, 180)))  # the pipe is old iron: it rattles as it speaks
    tonk = drive(band(tonk, 130, 3000) + .55 * rust, 2.9)
    deep = L(cut(457741, .41, .4), pitch=-1 + .7 * (i % 4), hp=65, lp=300, dur=.16, fout=.11, drive_=2.0)[0]
    n = noise(.26, 60 + i); u = np.linspace(0, 1, len(n))
    psst = norm(sweep(n, [6500, 5200, 3600, 2600], q=1.3)) * np.interp(u, [0, .04, .16, .45, 1], [0, 1, .55, .16, 0])
    air = L(cut(131302, [.348, 1.569][i % 2] + .015 * i, .3), pitch=1 + .5 * (i % 3), hp=2200, lp=9000, dur=.22, fin=.002, fout=.18, trim=False)[0]
    charge = L(cut(524588, .958 + .11 * i, .4), pitch=-3 + (i % 3), hp=2500, lp=9000, dur=.16, fin=.004, fout=.13, trim=False)[0]
    return (clack, 0, -6 if own else -9), (tonk, .003, 0), (deep, .004, -4), (psst, .016, -8 if own else -10), (air, .014, -10 if own else -12), (charge, .04, -14)

@sound(6, lufs=-17, says='her blowpipe, your own: a valve clack, a hollow pitched wooden "tonk" that drops, and a sharp hiss of air behind it')
def bolt_fire(i):
    return fade(pad(room(mix(*bolt(i, True)), .5, -16, stereo=True, hi=.6, seed=9), int(.55 * SR)), 0, .2)

@sound(6, lufs=-17, says='that blowpipe fired by someone near: a hollow pitched "tonk" and a hiss of air')
def bolt_fire_near(i):
    return fade(pad(room(mix(*bolt(i, False)), .6, -14, seed=10), int(.65 * SR)), 0, .25)

@sound(3, lufs=-17, says='that tool far off: a soft hollow wooden knock echoing off walls')
def bolt_fire_far(i):
    clack, tonk, deep, psst, air, charge = bolt(i, False)
    dry = soft(band(mix((tonk[0], 0, 0), (deep[0], 0, -8), (psst[0], .014, -15)), 170, 2800), 5) # the pitch of the pipe carries
    return fade(pad(room(echo(dry, [(.13 + .02 * i, -10), (.28 - .01 * i, -15), (.44, -22)], lp=1300), .8, -18, lp=2000, seed=11), int(.95 * SR)), 0, .35)

@sound(4, lufs=-21, says='the pale charge bursting on something: a dry electric snap, a short hollow pop, a scatter of sparks')
def bolt_hit(i):
    snap_ = L(cut(189630, .016, .17), pitch=1 + 2 * i, hp=1500, lp=9000, dur=.07, fout=.045, attack=8, drive_=2.0)
    pop = tube(pad(L(cut(554916, KNOCK[i + 1], .2), pitch=5, hp=200, dur=.05, fout=.03)[0], int(.16 * SR)), [560 + 40 * i, 400 + 30 * i, 350 + 25 * i], .84)
    spark = L(cut(94128, .0, .2), pitch=-1 + 2 * i, hp=2500, lp=9000, dur=.09, fout=.06, attack=4)
    crackle = L(cut(524588, [.958, 1.823, 1.2, 2.1][i], .4), pitch=0, hp=2500, lp=9000, dur=.2, fin=.004, fout=.16, trim=False)
    thump = L(cut([244976, 244982, 428336, 244976][i], [.035, .09, .104, .263][i], .3), pitch=-2 + .5 * i, hp=90, lp=1500, dur=.1, fout=.07, drive_=1.6)
    return mix((snap_[0], 0, -1), (fade(pop, 0, .08), .001, 0), (spark[0], 0, -5), (thump[0], .002, -4), (crackle[0], .01, -5), tail=.4, wet=-19, secs=.5)

@sound(1, lufs=-16, exact=.6, says='wind-up: a thick rope and heavy timber creaking under strain as a great stake is heaved up')
def stake_windup(i):
    rope = L(cut(676986, 1.73, 1.0), rate_=[.55, .62, .75], hp=200, lp=9000, dur=.6, fin=.02)[0]
    wood = L(cut(664929, .744, 1.0), rate_=[.7, .8, .95], hp=100, lp=5000, dur=.6, fin=.02)[0]
    heave = L(cut(57278, .919, .8), pitch=-3, lp=3000, dur=.6, fin=.15)[0]
    fibre = L(cut(676987, .72, 1.2), rate_=[.8, .95, 1.25], hp=1500, dur=.6, fin=.02, trim=False)[0]
    y = mix((rope, 0, 0), (wood, 0, -2), (heave, 0, -10), (fibre, 0, 1))
    return curve(pad(y, int(.6 * SR)), [(0, -20), (.2, -15), (.38, -8), (.525, 2), (.548, -12), (.6, -16)])

@sound(1, lufs=-12, says='a great wooden stake driven into stone: a huge timber blow and cracking stone, then a rope snapping whip-tight and creaking as it holds')
def stake_in(i):
    log = L(cut(584891, 3.915, 1.0), pitch=-3, hp=45, lp=2500, dur=.7, fout=.4, drive_=2.8, sustain=3)
    hard = L(cut(386228, .0, .4), pitch=-6, hp=150, lp=5000, dur=.22, fout=.14, attack=5, drive_=1.8)
    knock = L(cut(554916, 1.932, .3), pitch=-10, hp=80, lp=1500, dur=.25, fout=.17, drive_=2.2)
    stone = L(cut(858891, 2.514, .5), pitch=-4, hp=200, dur=.25, fout=.17, drive_=2.0)
    splinter = L(cut(873248, 4.747, .35), pitch=-5, hp=400, dur=.16, fout=.1)
    grit = L(cut(554148, .612, 1.0), pitch=-3, hp=900, dur=.5, fin=.02, fout=.35, trim=False)
    mass = L(cut(529396, .982, .6), pitch=-4, hp=40, lp=900, dur=.35, fout=.2, drive_=2.0)
    crunch = L(cut(554148, .022, .5), pitch=-4, hp=350, lp=8000, dur=.2, fout=.13, drive_=1.8)
    blow = mix((log[0], 0, 0), (mass[0], 0, 0), (crunch[0], .004, -4), (hard[0], 0, -2), (knock[0], .002, -4), (stone[0], 0, -3), (splinter[0], .006, -8), (sub(.42, 100, 36, .06, .38), 0, -1), (grit[0], .05, -10))
    blow = curve(blow, [(0, 0), (.13, -3), (.2, -15), (.45, -20), (1.2, -34)])      # it gets out of the rope's way
    whip = L(cut(615761, .055, .4), pitch=-3, hp=400, dur=.14, fout=.1, attack=8, drive_=2.0)[0]
    twang = L(cut(337668, 2.486, .6), pitch=-4, hp=300, lp=9000, dur=.3, fout=.22, attack=5)[0]
    thrum = L(cut(795593, 0, .9), pitch=-12, hp=90, lp=1500, dur=.55, decay=.6, drive_=1.8)[0]
    creak = L(cut(676986, .283, 1.4), pitch=-4, hp=400, lp=9000, dur=.75, fin=.02, fout=.35)[0]
    fibre = L(cut(676987, 1.741, .8), pitch=-3, hp=700, dur=.3, fout=.2, attack=4)[0]
    return mix((blow, 0, 0), (whip, .2, -2), (twang, .202, -10), (fibre, .2, -3), (thrum, .204, -11), (creak, .3, -3), tail=1.0, wet=-15, secs=1.7)

@sound(1, lufs=-18, says='the great stake wrenched out of the stone: a long grinding scrape, grit falling, the rope dropping slack')
def stake_out(i):
    grind = L(cut(669465, 2.589, 1.0), pitch=-9, hp=80, lp=5000, dur=.4, fin=.04, fout=.04, drive_=1.5)
    grit = L(cut(554148, 1.168, .8), pitch=-4, hp=700, dur=.55, fin=.02, fout=.35)
    creak = L(cut(664929, 1.775, .7), pitch=-4, lp=4000, dur=.4, fin=.03, fout=.1)
    knock = L(cut(584891, 11.069, .6), pitch=-2, lp=1200, dur=.3, fout=.2)
    slack = L(cut(568799, .023, .4), pitch=3, hp=200, lp=2500, dur=.25, fout=.18)
    strain = L(cut(664929, .744, 1.2), pitch=-9, hp=60, lp=1800, dur=.45, fin=.02, fout=.1, drive_=1.8)
    groan = L(cut(676986, 1.73, .9), pitch=-9, hp=80, lp=2500, dur=.45, fin=.03, fout=.1)
    return mix((bell(band(grind[0], None, 4000), 2200, -5), 0, -1), (strain[0], 0, 0), (groan[0], .02, -3), (creak[0], 0, -8), (grit[0], .25, -13), (knock[0], .42, -2), (sub(.2, 90, 45), .42, -8), (L(cut(244976, .035, .3), pitch=1, hp=400, lp=7000, dur=.08, fout=.05, attack=6)[0], .6, 0), (L(cut(244976, .263, .3), pitch=2, hp=400, lp=7000, dur=.08, fout=.05, attack=6)[0], .75, -3), (slack[0], .52, -3), (L(cut(615761, .055, .3), pitch=-8, hp=200, lp=3500, dur=.12, fout=.09)[0], .55, -5),
               (L(cut(676988, .338, .5), pitch=-6, hp=200, dur=.3, fout=.2)[0], .62, -8), tail=.6, wet=-16, secs=1.25)

@sound(1, lufs=-17, exact=.5, says='wind-up: a kite filling with wind, dry canvas cracks coming faster and harder and a wooden spar creaking as it flexes')
def ride_windup(i):
    snaps = lay([(L(cut(c, t, .3), pitch=p, hp=250, dur=d, fout=d * .65, attack=5, drive_=1.6)[0], at, g) for c, t, p, d, at, g in
                 [(428336, .104, 3, .09, .02, -9), (244976, .035, 4, .08, .14, -7), (428337, .233, 2, .09, .24, -4), (428336, .104, 5, .07, .32, -2), (428337, .233, 4, .09, .39, 0)]], int(.5 * SR))
    spar = L(cut(664929, 2.287, .8), rate_=[.8, 1.0, 1.35], hp=150, lp=5000, dur=.5, fin=.02, trim=False)[0]
    flex = L(cut(676988, .023, .7), rate_=[.7, .85, 1.1], hp=400, dur=.5, fin=.02, trim=False)[0]
    flag = L(cut(448975, 17.6, 1.0), rate_=[.9, 1.1, 1.35], hp=150, lp=8000, dur=.5, fin=.02)[0]
    wind = L(cut(449989, .15, 1.0), rate_=[.8, 1.0, 1.4], hp=120, lp=7000, dur=.5, fin=.1, trim=False)[0]
    y = mix((snaps, 0, 0), (spar, 0, -4), (flex, 0, -8), (flag, 0, -8), (wind, 0, -11))
    return curve(pad(y, int(.5 * SR)), [(0, -8), (.2, -5), (.43, 0), (.452, -12), (.5, -15)])

@sound(1, lufs=-15, says='the kite takes the wind and yanks her up: a canvas snap, a deep swoosh of air, cloth flogging and the rope singing tight')
def ride_up(i):
    snap_ = L(cut(428337, .233, .6), pitch=-4, dur=.4, fout=.25, drive_=1.5)
    para = L(cut(620310, .396, 1.2), pitch=-4, hp=100, lp=7000, dur=.6, fout=.35)
    air = L(cut(449989, .404, 1.8), pitch=-1, hp=80, dur=1.15, fin=.02, fout=.6)
    swish = L(cut(475134, .032, .9), pitch=2, hp=100, dur=.6, fout=.35)
    flag = L(cut(448975, 18.6, 1.2), rate_=[1.25, 1.1, .9], hp=150, lp=8000, dur=.95, fin=.05, fout=.5, trim=False)
    creak = L(cut(676987, 1.254, .8), pitch=-3, dur=.5, fout=.3)
    return mix((snap_[0], 0, 0), (para[0], .01, -4), (sub(.3, 80, 42, .08, .3), 0, -8), (air[0], .02, -3), (swish[0], .05, -5), (flag[0], .18, -5), (creak[0], .1, -10), tail=.7, wet=-17, secs=1.4)

@sound(1, lufs=-18, says='a kite launched: sailcloth rattling open, one crisp snap as it catches the wind, then fluttering as the line runs out')
def kite_up(i):
    rattle = L(cut(448975, 20.0, .8), hp=100, lp=9000, dur=.42, fin=.02, fout=.05, trim=False)
    catch = L(cut(428336, .104, .5), pitch=-1, dur=.3, fout=.2)
    catch2 = L(cut(589127, 1.94, .6), hp=800, dur=.25, fout=.18)
    air = L(cut(683096, .351, 1.2), pitch=-2, hp=100, lp=8000, dur=.8, fin=.1, fout=.45, trim=False)
    flutter = L(cut(448975, 8.08, .9), rate_=1.15, hp=120, lp=8000, dur=.65, fin=.03, fout=.4, trim=False)
    pay = L(cut(507099, 8.171, .9), pitch=-6, hp=400, lp=6000, dur=.55, fin=.05, fout=.35, trim=False)
    wood = L(cut(554916, 3.372, .2), pitch=1, lp=3000, dur=.08)
    first = L(cut(428337, .233, .4), pitch=2, hp=150, dur=.16, fout=.1, attack=5, drive_=1.6)
    twang = L(cut(337668, 2.486, .3), pitch=-2, hp=800, dur=.08, fout=.05)
    return mix((first[0], 0, -1), (twang[0], 0, -5), (rattle[0], .02, -6), (catch[0], .4, 0), (catch2[0], .4, -7), (wood[0], .4, -10), (air[0], .12, -7), (flutter[0], .48, -6), (pay[0], .45, -16), tail=.5, wet=-18, secs=1.25)

@sound(1, lufs=-13, says='a kite destroyed: light wooden spars snapping, canvas ripping apart, the torn rag flapping down')
def kite_snap(i):
    crack = L(cut(873248, .681, .5), pitch=-1, dur=.3, fout=.2, attack=4, drive_=1.6)
    spar = L(cut(873248, 10.086, .3), pitch=1, hp=200, dur=.18)
    spar2 = L(cut(873248, 8.185, .3), pitch=-2, hp=200, dur=.2)
    rip = L(cut(591525, .62, 1.0), pitch=-6, hp=250, lp=9000, dur=.65, fin=.004, fout=.3)
    flag = L(cut(448975, 3.856, 1.2), pitch=-3, hp=80, lp=6000, dur=.9, fin=.05, fout=.55, trim=False)
    clatter = L(cut(326299, .108, .6), pitch=-1, hp=300, dur=.45, fout=.25)
    fall = lay([(L(cut(c, t, .3), pitch=p, hp=70, lp=4000, dur=.2)[0], at, g) for c, t, p, at, g in [(244976, .035, -4, 0, 0), (244982, .09, -5, .22, -4), (244976, .263, -3, .45, -8)]])
    return mix((crack[0], 0, 0), (spar[0], .03, -3), (spar2[0], .11, -5), (rip[0], .06, 0), (flag[0], .35, -7), (clatter[0], .3, -11), (fall, .45, -8), tail=.6, wet=-18, secs=1.7)

@sound(1, lufs=-24, says='a kite standing in the wind overhead: its rope strung tight and humming one low swaying note, canvas rumbling and rippling, wood and rope creaking', loops=True)
def sail_hum(i):
    n = 13.0; m = int((n + 1.6) * SR); gust = drift(m, 91, .35)                       # one wind moves all of it
    def rope(hz, seed, g):                                                             # wind bowing a strung rope: it sings, and sways with the gusts
        bend = 1 + .018 * gust + .004 * drift(m, seed, 3.0); ph = 2 * np.pi * np.cumsum(hz * bend) / SR; swell = drift(m, seed + 1, .8)
        a = sum(db(l + 3 * k * .35 * swell) * np.sin(ph * (k + 1) * (1 + .0007 * k * k) + 1.3 * k) for k, l in enumerate([-3, -3, -2, -4, -5, -8, -10, -14, -19]))
        return norm(a * (1 + .25 * drift(m, seed + 2, 7.0))) * db(g)
    hum_ = drive(rope(98, 200, 0) + rope(147.6, 210, -6), 2.2)
    fibre = even(band(grains(src(676986, .3, 2.6), n + 1.6, size=.22, seed=220, cents=60), 500, 4500), .1, .8) * db(5 * gust) # the grain in the note
    flag = even(rate(grains(src(448975, 17.6, 20.4), (n + 1.6) * .8, size=.9, seed=221), .8)[:m], .5, .7)
    flag = band(pad(flag, m), 60, 5000) * db(4 * gust)
    air = even(band(grains(src(449989, .4, 2.6), n + 1.6, size=.7, seed=222), 200, 3500), .3, .7) * db(5 * gust)
    bits = np.zeros(m); r = rng('sail'); t = .5                                        # never evenly, or it ticks
    while t < n + .6:
        if r.random() < .55: a = L(cut(*[(676986, .283, 1.2), (676986, 1.73, .9), (676988, .338, .6), (664929, 1.775, .7)][r.integers(4)]), pitch=r.uniform(-8, -3), hp=200, lp=5000, dur=.6, fin=.06, fout=.35)[0] * db(-4)
        else: a = soft(L(cut(*[(244976, .035, .5), (244982, .09, .5), (66774, .08, .5)][r.integers(3)]), pitch=r.uniform(-7, -3), hp=60, lp=2200, dur=.4, fout=.3)[0], 25)
        j = int(t * SR); bits[j:j + len(a)] += a[:m - j] * db(r.uniform(-5, 0)); t += r.uniform(.7, 2.3)
    return loop(mix((hum_ * db(2.5 * gust), 0, 0), (fibre, 0, -13), (flag, 0, -3), (air, 0, -13), (bits, 0, -4)), 1.6)

@sound(1, lufs=-14, exact=1.5, says='ultimate wind-up: a huge sail unfurling in a rising wind, heavy canvas flogging harder and faster, spars creaking')
def sail_crack(i):
    flog = L(cut(448975, 17.45, 2.2), rate_=[.55, .65, .8, .95], hp=60, lp=8000, dur=1.5, fin=.05, trim=False)[0]
    tarp = L(cut(589127, .485, 2.6), rate_=[.7, .85, 1.1], hp=200, dur=1.5, fin=.3, trim=False)[0]
    flaps = []; t = .0; k = 0
    pool = [(244976, .035), (428336, .104), (244982, .09), (428337, .233), (244976, .263), (66774, .486)]
    while t < 1.38:
        c, at = pool[k % len(pool)]; u = t / 1.5
        flaps.append((soft(L(cut(c, at, .5), pitch=-8 + 4 * u + (k % 3), hp=60, lp=4000 + 4000 * u, dur=.24, fout=.15, attack=4)[0], 5), t, -5 + 5 * u))
        t += .22 * (1 - u) + .1; k += 1
    spar = L(cut(664929, .744, 2.0), rate_=[.55, .65, .8], hp=80, lp=3000, dur=1.5, fin=.4, trim=False)[0]
    wind = L(cut(449989, .15, 3.0), rate_=[.45, .6, .9], hp=70, lp=5000, dur=1.5, fin=.5, trim=False)[0]
    rig = lay([(L(cut(c, t, .6), pitch=p, hp=300, dur=.3, fin=.01, fout=.15)[0], at, g) for c, t, p, at, g in
               [(676986, .283, -5, .05, -6), (676987, .12, -6, .4, -4), (676986, .969, -4, .75, -2), (676986, 1.731, -3, 1.05, 0)]], int(1.5 * SR))
    swell = L(cut(449994, .284, 1.2), rate_=[.6, .8, 1.1], hp=90, lp=6000, dur=.55, fin=.45, trim=False)[0]
    y = mix((flog, 0, -3), (tarp, 0, -11), (pad(lay(flaps), int(1.5 * SR)), 0, -2), (rig, 0, 1), (spar, 0, -5), (wind, 0, -14), (swell, .92, -4))
    return curve(pad(y, int(1.5 * SR)), [(0, -12), (.7, -8), (1.1, -5), (1.415, 1), (1.442, -12), (1.5, -15)])

@sound(1, lufs=-10, says='ultimate: a sail as big as a house fills with wind in one deep soft WHUMP of canvas, then stands there, cloth rumbling and rippling in the wind', window=.4)
def sail_open(i):
    whump = soft(L(cut(428337, .233, .8), pitch=-12, hp=35, lp=900, dur=.8, fout=.55, drive_=1.4, sustain=5)[0], 160)
    taut = L(cut(428336, .104, .6), pitch=-4, hp=150, lp=6000, dur=.3, fout=.2, attack=3)[0]
    rig = lay([(L(cut(676986, t, 1.2), pitch=p, hp=250, lp=7000, dur=.75, fin=.04, fout=.35)[0], at, g) for t, p, at, g in [(.283, -6, .0, 0), (1.73, -7, .7, -1), (.969, -8, 1.45, -3)]])
    belly = soft(L(cut(475135, .166, 1.0), pitch=-6, hp=30, lp=1500, dur=1.0, fout=.6, trim=False)[0], 130)
    fill = soft(L(cut(596522, .459, 1.2), pitch=-7, hp=80, lp=3000, dur=.8, fout=.5)[0], 110)
    cloth = soft(L(cut(620310, 2.388, 1.6), pitch=-6, hp=400, lp=7000, dur=.8, fout=.55)[0], 45)
    ripple = L(cut(448975, 17.6, 2.0), rate_=[.55, .5, .45], hp=50, lp=5000, dur=2.4, fin=.25, fout=1.2, trim=False)[0]
    air = L(cut(449989, .404, 3.0), rate_=[.6, .5], hp=200, lp=7000, dur=2.2, fin=.05, fout=1.2)[0]
    stand = lay([(soft(L(cut(c, t, .6), pitch=p, hp=50, lp=1500, dur=.45, fout=.3)[0], 35), at, g) for c, t, p, at, g in
                 [(244976, .035, -9, .75, 0), (66774, .08, -10, 1.35, -4), (244982, .09, -11, 1.9, -8)]])
    spar = L(cut(664929, 1.528, 1.2), pitch=-8, hp=100, lp=1800, dur=.8, fin=.15, fout=.5)[0]
    return mix((whump, 0, 0), (belly, 0, -3), (soft(sub(.9, 75, 36, .12, .8), 220), 0, -13), (taut, .2, -5), (rig, .4, -15), (fill, .02, -7), (cloth, .05, -10), (ripple, .35, -8), (air, .1, -11),
               (stand, 0, -7), (spar, .9, -18), tail=1.4, wet=-15, secs=2.9)

@sound(1, lufs=-16, says='she falls: a light body thudding onto wet stone, sailcloth collapsing over it, a few light wooden spars tapping down')
def fall_morra(i):
    body = L(cut(568799, .023, .5), pitch=-2, hp=50, lp=4000, dur=.4, drive_=1.6)
    thud = L(cut(400188, 4.619, .5), pitch=-3, lp=2000, dur=.3, drive_=1.8)
    cloth = L(cut(448975, .898, 1.0), pitch=-3, hp=90, lp=6000, dur=.7, fin=.02, fout=.45, trim=False)
    drop = L(cut(57278, 1.397, .9), pitch=-4, lp=4000, dur=.6, fin=.02, fout=.4)
    wood = L(cut(554916, 3.169, .3), pitch=-1, hp=200, dur=.14)
    wood2 = L(cut(326299, .108, .7), pitch=1, hp=300, lp=5000, dur=.3, fout=.15)
    heap = L(cut(448975, 3.856, 1.3), pitch=-4, hp=90, lp=5000, dur=.85, fin=.06, fout=.5, trim=False)
    last = L(cut(244976, .035, .5), pitch=-6, lp=2500, dur=.3, fout=.2)
    return mix((body[0], 0, 0), (thud[0], .004, 0), (sub(.25, 90, 45), 0, -5), (drop[0], .09, -3), (cloth[0], .16, -5), (wood[0], .34, -11), (wood2[0], .42, -13), (heap[0], .5, -5), (last[0], .72, -8), tail=.7, wet=-15, secs=1.6)

if __name__ == '__main__':
    main()
