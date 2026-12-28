"""Anka (a crane's lifting magnet and scrap iron; stone for her left arm, an old engine for her heart).

  . ../audio/env.sh; nice -n 19 $PY anka.py [sound ...]

The gesture is weight: something heavy is taken up, held against its will, and let go. Everything is slow, low and close, with
a dull top; nothing rings for long, because a magnet holds it. Spec and lengths: work/sound2/reels/anka/SPEC.md.
"""
from kit import *

# ---- recordings
YARD, TRANS = 641208, 758195                                         # transformers: at night in a yard, close by, in a big room
SWITCH = 451933                                                      # a breaker's lever
SLABS = [(585575, .11), (321482, .18), (841804, .0), (859154, .0)]    # single slabs of iron: these score as a plate slammed on metal
SCRAP = [(847481, t) for t in (.42, 1.26, 2.67, 3.38, 3.81, 4.93, 6.51, 1.77, 5.57, 7.12, 3.09)]     # dull dropped scrap, one piece each
PILE = [(587443, 10.80, 2.0), (587443, 7.95, 2.4), (587443, 3.30, 1.3), (587443, 2.42, 1.2)]           # a heap of it
CLANKS = [(682150, .0), (682148, .0), (682149, .0), (682151, .38), (178838, .19), (178838, .76)]
DEEP = [(445775, .69), (445775, 2.65), (445775, 4.55)]                                                 # iron so big that only the ground is heard
KNOCK = (638613, .0)
SLEDGE = [(706979, 1.0), (706979, 3.07), (706979, 5.05)]                                               # a sledgehammer on brick
RUBBLE = [(569506, 0), (569507, 0), (569508, 0), (569509, 0)]
MANHOLE, STONES1, STONES2, SLABDOOR = 708772, 738784, 846434, 844329   # an iron cover dragged off its stone seat; stone on stone
TRACTOR, BUG, DIESEL = 637891, 579212, 622829                         # an old tractor coming to life; a tired starter; a cold diesel
KNIGHT = [(770083, t) for t in (2.66, 4.02, 5.24, 6.62, 7.98, 9.24, 10.64, 12.03, 3.40, 4.62, 7.36, 8.62)]   # one step each of men in plate
PLATES = [(770083, t) for t in (2.84, 5.42, 6.84, 8.18, 9.42, 10.84)]                                    # and the plates settling after it
SLOWSWISH, SWISH, LASSO = 475133, 475131, 719638
FLESH = [(649977, .40), (649975, .29), (649968, .13), (649978, .40)]
CLOTH = [(395370, .084), (395373, .21), (395370, 1.518), (395373, .429)]
BONE = [(383862, 11.45), (383862, 6.23)]
LEATHER, HEART = 338213, 688735
BOOT = [(558472, t) for t in (1.87, 3.76, 4.71, 6.51, 7.46, 8.37, 9.29, 11.26, 12.25, 13.21, 14.09, 18.02)]
BODY = (568799, .023)

def cut(i, t=0.0, d=None): return src(i, max(0, t), max(0, t) + d if d else None)
def sharp(a, ahead=.003):
    """From its own loudest moment on: what struck comes first."""
    e = follower(np.abs(a), .4, 8); return a[max(0, int(np.argmax(e > e.max() * .7)) - int(ahead * SR)):]
def hit(p, secs, semis=0, hp=60, lp=6000, decay=None, attack=0, drive_=0, fout=None, soft=.001):
    """One blow out of a recording, cut to its loudest moment and stopped as a magnet or a hand stops it. Iron keeps its own
    speed and its top, or it is no longer iron: only a hint of the asked pitch is used."""
    semis *= .4; lp = lp if lp < 1000 else min(12000, lp * 1.7)
    a = sharp(cut(p[0], p[1] - .01, secs * 1.6 + .25)); return L(a, pitch=semis, hp=hp, lp=lp, dur=secs, decay=decay, attack=attack, drive_=drive_, fin=soft, fout=fout or secs * .6)[0]
def of(pool, k, secs, semis=0, **kw): return hit(pool[k % len(pool)], secs, semis, **kw)
def run(i, t, secs, r=1.0, hp=60, lp=8000, over=.12, amount=.5):
    """So many seconds of something that goes on, at a speed or along a drawn line of speeds."""
    r = np.asarray(r, float); a = cut(i, t, secs * float(r.mean()) * 1.02 + .3)
    return norm(pad(even(band(rate(a, r if r.ndim else float(r)), hp, lp, 2), over, amount), int(secs * SR)))
def hum(secs, r=1.0, lp=4000, t=5.0, hard=0.0, deep=False):
    """The magnet: iron laid tight on a transformer. `hard`: how near it is to all it can carry."""
    a = run(YARD, t, secs, r, 60, 900 if deep else max(lp, 3000), .3, .4); b = run(TRANS, t, secs, r, 45, 900, .3, .4); x = norm(a + .4 * b)
    return norm(drive(x, 1 + 2.2 * hard)) if hard else x
def dead(a, most=15, times=10):
    """Iron that lies on something does not ring: every single note that stands far out of what is left after the blow is pressed
    down. One such note, 25 dB out, and everybody hears a bell."""
    a = np.asarray(a, float)
    for _ in range(times):
        p = int(np.argmax(np.abs(a))) + int(.05 * SR); x = a[p:p + int(.3 * SR)]
        if len(x) < 3000: break
        P = 20 * np.log10(np.abs(np.fft.rfft(x * np.hanning(len(x)), SR)) + 1e-9); f = np.arange(len(P)); k = int(np.argmax(np.where((f > 220) & (f < 6000), P, -999)))
        out = P[k] - np.median(P[max(0, k - 200):k + 200])
        if out < most: break
        a = bell(a, k, -min(out - most + 6, 20), 9)
    return a
def iron(k, secs, semis=0, hp=60, lp=2600, hold=.16, drive_=1.8):
    """The body of a blow: a slab of iron that goes on for a while after it was struck. Without it a hammer is a gun: loud for
    a tenth of a second and gone."""
    a = pad(sharp(cut(SLABS[k % 4][0], SLABS[k % 4][1] - .01, secs * 1.6 + .3)), int((secs + .4) * SR)); a = band(rate(a, st(semis)), hp, lp, 2)[:int(secs * SR)]
    a = dead(a); e = follower(np.abs(a), 2, 60) + 1e-4; a = a * np.minimum((e.max() / e) ** .55, 40); return fade(curve(norm(drive(norm(a), drive_)), [(0, 0), (hold, -3), (hold * 2.5, -13), (secs, -34)]), .001, .05)
def mass(a, low=4, harsh=-6, grind=-9):
    """As in heavy.py: the belly up, the tin down, and the lowest octave rough enough for small speakers."""
    a = norm(bell(bell(a, 105, low, .7), 3000, harsh, .7)); deep = band(a, 45, 170); return a + norm(band(drive(norm(deep), 5), 110, 700)) * db(grind)
def swell(a, points): return curve(a, points)
def grindy(k, secs, r=1.0, hp=70, lp=5000, amount=.3):
    """Her left arm: stone on stone."""
    i, t = [(STONES1, 8.05), (STONES1, 11.1), (STONES1, 22.05), (STONES1, 16.6), (SLABDOOR, 5.55), (STONES1, 4.55)][k % 6]; return run(i, t, secs, r, hp, lp, .05, amount)
def cover(k, secs, r=1.0, hp=90, lp=5200): return run(MANHOLE, [1.38, .42, 1.9, 2.3][k % 4], secs, r, hp, lp, .06, .4)
def armour(k, secs, semis=0, hp=160, lp=7500, soft=.008):
    i, t = PLATES[k % 6]; return L(cut(i, t, secs * 1.3 + .1), pitch=semis, hp=hp, lp=lp, dur=secs, attack=-5, fin=soft, fout=secs * .6, trim=False)[0]
def ground(k=0, secs=.3, semis=0, lp=260): return hit(DEEP[k % 3], secs, semis, hp=36, lp=lp, soft=.002)
def air(k, secs=.42, r=.55, lp=2400):
    """A block of iron pushed through the air: slow, low, no whistle."""
    a = L(cut(SWISH), rate_=r, hp=110, lp=lp, dur=secs, fin=.02, fout=.2, attack=-6)[0]; b = L(cut(LASSO, [1.44, .27, 1.02, .58, 1.28, .82][k % 6], .5), rate_=.72, hp=70, lp=1500, dur=secs, fin=.05, fout=.22, attack=-6)[0]; return a, b
V = [0, -1.4, .9, -2.3, 1.7, -.7, 2.4, -3.0]

# ---------------------------------------------------------------- the hammer
@sound(5, lufs=-25, exact=.38, says='0.38 s: a great iron hammer drawn back; plates shift, a stone arm grinds, the hum in it rises')
def anka_swing(i):
    up = [(0, -26), (.06, -10), (.16, -4), (.27, 0), (.33, -4), (.38, -26)]; r = st(V[i] * .5)
    return mix((swell(grindy(i, .38, .85 * r, 60, 4500, .5), up), 0, -5), (swell(armour(i, .38, V[i] * .5 - 2, lp=5000, soft=.05), up), 0, -3), (swell(cover(i, .38, .8 * r, 60, 3000), up), 0, -7), secs=.38)

def _sweep(i, own):
    k = i if own else i + 3; v = V[i]; a, b = air(k, .44 + .02 * (i % 3), .54 * st(v * .6), 3200 if own else 6500); w = [(0, -14), (.045, -3), (.1, 0), (.17, -3), (.44, -30)]
    passing = swell(hum(.4, st(v * .3), 900, 6 + i, 0, True), w)
    low = swell(L(cut(SLOWSWISH), rate_=.38 * st(v * .5), hp=45, lp=420, dur=.5, trim=False)[0], [(0, -20), (.1, -4), (.18, 0), (.3, -8), (.5, -30)])
    lay = [(a, 0, [0, -2, 0, -3, -1, 0][i % 6]), (b, 0, [-2, 0, -3, 0, 0, -1][i % 6]), (low, 0, -1 if own else -5), (passing, 0, -12), (armour(k + 2, .3, v * .5 - 1, lp=5000, soft=.06), .10, -11 if own else -8)]
    return mix(*lay, tail=.35, wet=-24 if own else -18, stereo=own, secs=.6)
@sound(6, lufs=-24, says='your hammer goes round: a slow heavy push of air with iron in it, the magnet humming past')
def anka_sweep(i): return _sweep(i, True)
@sound(5, lufs=-22, says='somebody else swings a block of iron: heavy air and a hum going past')
def anka_sweep_near(i): return _sweep(i, False)

@sound(6, lufs=-17, says='a hammer of iron meets a body: one deep blunt blow, cloth and flesh, a rib')
def anka_hit(i):
    v = V[i] * .8
    a = mix((of(CLANKS, [1, 0, 2, 3, 4, 5][i], .05, -3 + v, hp=700, lp=2600), 0, -14), (iron([0, 1, 3, 0, 3, 1][i], .8, -3 + v, 60, 2200), 0, -1), (of(FLESH, [0, 1, 2, 3, 0, 2][i], .3, -3 + v, hp=90, lp=6000, drive_=1.8), .002, 0), (of(CLOTH, i, .2, -3 + v, hp=250, lp=4000), .006, -9),
            (hit(BODY, .17, v, hp=45, lp=600, drive_=2), 0, 0), (of(BONE, i, .1, -4 + v, hp=300, lp=2600), .02, -10), (sub(.3, 98, 46, .05, .26), 0, -5), tail=.6, wet=-19, secs=1.1)
    return mass(a, 1, -3, -6)

@sound(5, lufs=-17.5, says='the hammer driven into a wall or the street: a sledge on stone, the iron stopped dead, grit falling')
def anka_wall(i):
    v = V[i] * .8
    a = mix((of(SLEDGE, i, .3, -3 + v, hp=80, lp=3000, drive_=1.8), 0, 0), (iron([0, 3, 1, 0, 3][i], .8, -4 + v, 60, 1900, .12), 0, -2), (of(RUBBLE, i, .7, v, hp=200, lp=7000), .012, -5), (ground(i + 1, .35, v), 0, -2), (sub(.3, 96, 46, .05, .26), 0, -5), tail=.6, wet=-16, secs=1.1)
    return mass(a, 1, -3, -6)

@sound(4, lufs=-16, says='the hammer into something somebody built: iron on iron, it buckles and pieces come off')
def anka_hit_built(i):
    v = V[i] * .8
    return mix((dead(of(CLANKS, i, .07, -4 + v, hp=600, lp=7000)), 0, -3), (dead(hit(SLABS[[2, 1, 0, 3][i]], .9, v, hp=70, lp=5000, decay=1.3, drive_=1.4)), 0, 0), (of(SCRAP, [3, 5, 0, 1][i], .45, -4 + v, hp=140, lp=5000), .03, -5), (of(SCRAP, i + 6, .3, -2 + v, hp=200, lp=5000), .17 + .02 * i, -12), (of(SLEDGE, i, .12, -4 + v, hp=200, lp=3000), 0, -6), (ground(i, .3, v), 0, -6), (sub(.18, 100, 46, .035, .16), 0, -9), tail=.6, wet=-17, secs=1.2)

# ---------------------------------------------------------------- the magnet
@sound(1, lufs=-18, says='a crane magnet switched on: the breaker goes over, loose iron jumps onto it, the hum takes hold')
def anka_magnet_up(i):
    h = swell(bell(hum(.8, 1.0, 900, 7, 0, True), 360, -10, 6), [(0, -14), (.10, 0), (.45, -3), (.8, -18)])
    return mass(mix((hit((SWITCH, .2), .14, -4, hp=80, lp=5000), 0, -3), (iron(3, .5, -4, 50, 2600, .1), .003, 0), (h, .02, 0), (of(SCRAP, 1, .4, 0, hp=120, lp=7000, decay=.6), .135, -3), (iron(1, .5, 0, 80, 4000, .06), .2, -2), (swell(cover(1, .55, .7, 90, 3000), [(0, -3), (.55, -26)]), .2, -7), tail=.4, wet=-20, secs=.9), 3, -4)

def bed(secs, seed, parts, lean=2.0):
    """Goes on and on without a beat: [recording, from, seconds, speed, hp, lp, dB]. Long grains, each part leaning in and out by itself."""
    n = int(secs * SR); out = np.zeros(n)
    for k, (i, t, d, r, lo, hi, g) in enumerate(parts):
        a = rate(band(cut(i, t, d), lo, hi, 2), r); x = loop(grains(a, secs + 1.5, 1.2, 6, seed + k, 12), 1.5)[:n]; x = norm(even(np.tile(x, 3), .3, .9)[n:2 * n])
        w = drift(n + SR, seed + 20 + k, .3, lean); u = np.linspace(0, 1, SR); w[:SR] = w[:SR] * u + w[n:] * (1 - u); out += x * db(g + w[:n])
    return out
@sound(1, lufs=-23, loops=True, says='the magnet held up: a deep steady hum with iron lying tight on it')
def anka_magnet_hum(i): return bed(12, 3, [(TRANS, 5, 12, 1.0, 45, 900, 0), (YARD, 4, 12, 1.0, 60, 500, -9), (MANHOLE, .3, 4.6, .55, 70, 2600, -5), (SLABDOOR, 5.3, 1.7, .6, 60, 1800, -8)], 2.2)

@sound(1, lufs=-22, loops=True, says='what the magnet has caught straining on it: the hum gone hard, iron groaning under it')
def anka_magnet_load(i): return bed(11, 40, [(MANHOLE, .3, 4.6, .62, 80, 3500, 0), (TRANS, 9, 12, 1.0, 45, 900, -1), (YARD, 9, 12, 1.0, 60, 500, -6), (STONES1, 8.0, 1.6, .7, 60, 1800, -4), (SLABDOOR, 5.3, 1.7, .6, 60, 1500, -7)], 3.0)

@sound(8, lufs=-22, says='a shot stopped by the magnet: one piece of iron smacked flat onto it and held')
def anka_caught(i):
    v = V[i] * .7; p = [CLANKS[4], SCRAP[2], CLANKS[1], SCRAP[4], CLANKS[5], SCRAP[0], CLANKS[4], SCRAP[2]][i]; q = [SCRAP[5], CLANKS[5], SCRAP[4], CLANKS[1], SCRAP[0], CLANKS[4], SCRAP[2], CLANKS[1]][i]
    return mix((hit(p, .36, v, hp=130, lp=7500, decay=.7), 0, 0), (hit(q, .22, v + 2, hp=300, lp=8000, decay=.4), .004, -5), (iron([3, 1, 3, 1, 3, 3, 1, 1][i], .4, v, 90, 2600, .08, 1.4), 0, -3), (swell(cover(i, .3, 1.0, 150, 4500), [(0, 0), (.3, -24)]), .01, -9), (swell(hum(.3, 1.0, 900, 3 + i, 0, True), [(0, 0), (.3, -26)]), 0, -12), secs=.42)

@sound(1, lufs=-14.5, says='the magnet has all it can hold: a slab slams shut on it, and the hum jams, loud and hard')
def anka_magnet_full(i):
    jam = swell(hum(1.05, 1.0, 900, 7, .5, True), [(0, -8), (.09, 0), (.45, -2), (1.05, -26)])
    a = mix((of(CLANKS, 4, .16, -5, hp=200, lp=7000), 0, -1), (dead(hit(SLABS[2], .6, -2, hp=60, lp=5000, decay=.8, drive_=1.5)), 0, 1), (iron(3, .6, -3, 60, 4000, .14), .15, 0), (of(CLANKS, 5, .14, -4, hp=250, lp=7000), .15, -3), (jam, .05, -5), (swell(cover(2, 1.0, .85, 90, 6000), [(0, 0), (.4, 0), (1.0, -26)]), .16, 1), (swell(grindy(4, 1.0, .7, 70, 3500), [(0, -6), (.3, 0), (1.0, -26)]), .16, -3), (of(SCRAP, 4, .4, 0, hp=120, lp=7000), .15, -4), (ground(0, .35, 0), 0, -6), tail=.6, wet=-19, secs=1.4)
    return mass(a, 3, -2)
def _scrap(i, big):
    v = [0, -1.6, 1.2][i]; pile = L(cut(*PILE[i % 2]), pitch=-1 + v * .4, hp=130, lp=9000, dur=1.2, attack=3, fout=.6)[0]; more = L(cut(*PILE[2 + i % 2]), pitch=v * .4, hp=200, lp=9000, dur=.9, attack=3, fout=.5)[0]
    away = L(cut(LASSO, [1.44, .27, 1.02][i], .6), rate_=.8, hp=200, lp=5000, dur=.5, fin=.005, fout=.35)[0]          # it goes away from her
    if big: lay = [(hit(SLABS[2], .5, -5 + v, hp=60, lp=3000, drive_=2), 0, -3), (swell(pile, [(0, 0), (.3, -2), (1.2, -16)]), .004, 1), (swell(more, [(0, 0), (.25, -1), (.9, -16)]), .03, 0), (away, .01, -4), (swell(air(i, .6, .45, 2500)[0], [(0, 0), (.6, -20)]), .0, -2), (ground(i, .4, 0), 0, -4), (sub(.34, 104, 38, .05, .3), 0, -3)]
    else: lay = [(iron(1, .4, -2 + v, 70, 2000, .05), 0, -5), (away, .01, -4), (swell(air(i, .5, .5, 2500)[0], [(0, 0), (.5, -20)]), 0, -4), (hit(BODY, .17, v, hp=45, lp=600), 0, -4)]
    for k, (t, g) in enumerate([(.46, -11), (.62, -13), (.84, -17)] if big else [(.0, 0), (.045, -1), (.11, -2), (.30, -8), (.47, -12), (.66, -17)]): lay.append((of(SCRAP, 3 * i + k, .4, -2 + v + k * .5, hp=150, lp=6000), t + .012 * i, g))
    return echo(mix(*lay, tail=.9, wet=-15, secs=1.7 if big else 1.3), [(.19, -20), (.33, -25)], 1500)

@sound(3, lufs=-11.5, says='the magnet lets go of all of it at once: a load of scrap iron blown out over the street')
def anka_blast_full(i): return _scrap(i, True)
@sound(3, lufs=-14.5, says='a few pieces of iron thrown off the magnet')
def anka_blast(i): return _scrap(i, False)
@sound(1, lufs=-24, says='nothing was on it: the switch goes off, the hum drops out, a little dust is blown off')
def anka_puff(i):
    return mix((iron(3, .45, -4, 60, 3200, .09), 0, 0), (hit((SWITCH, 1.62), .16, -5, hp=80, lp=4500), 0, -3), (swell(hum(.35, 1.0, 900, 5, 0, True), [(0, 0), (.12, -3), (.16, -40), (.35, -50)]), 0, -4), (of(SCRAP, 4, .4, 0, hp=150, lp=4000), .06, -10), (L(cut(SLOWSWISH), rate_=.6, hp=100, lp=1400, dur=.4, attack=-8, fin=.03, fout=.25)[0], .0, -5), tail=.45, wet=-19, secs=.7)

@sound(1, lufs=-17, says='the magnet dies under its load, and all the scrap drops in a heap')
def anka_dropped(i):
    return mix((swell(hum(.4, 1.0, 4000), [(0, 0), (.13, -3), (.16, -40), (.4, -50)]), 0, -5), (hit((SWITCH, 1.62), .1, -5, hp=100, lp=4500), 0, -4), (L(cut(*PILE[0]), pitch=-1.5, hp=90, lp=9000, dur=1.3, fout=.6)[0], .13, 0), (of(SCRAP, 0, .4, -5, hp=100, lp=4000), .12, -2), (of(SCRAP, 5, .4, -6, hp=100, lp=4000), .3, -5), (of(SCRAP, 2, .35, -4, hp=120, lp=3800), .52, -9), (ground(1, .3, 1), .13, -4), tail=.5, wet=-18, secs=1.6)
@sound(2, lufs=-23, says='the magnet is not ready: its switch falls back, dead')
def anka_magnet_dead(i): return mix((iron([3, 1][i], .34, -5, 70, 2600, .07), 0, 0), (hit((SWITCH, [1.62, .2][i]), .14, -6, hp=90, lp=3500), 0, -5), (of(CLANKS, 4 + i, .16, -6, hp=120, lp=2600), .002, -5), secs=.4)

# ---------------------------------------------------------------- the charge
@sound(1, lufs=-18, exact=.3, says='0.3 s: she lowers her shoulder: a boot dug in, the stone arm grinding up, all her plates')
def anka_charge_wind(i):
    up = [(0, -12), (.05, -4), (.2, 0), (.27, 0), (.3, -26)]
    return mix((fade(of(BOOT, 4, .22, -9, hp=50, lp=1400, drive_=1.8), .02, .05), 0, 0), (swell(grindy(2, .3, 1.0, 80, 7000), up), 0, 0), (swell(cover(0, .3, 1.0, 90, 7000), up), 0, -1), (armour(1, .26, -3, lp=5000), .03, -8), (fade(iron(3, .28, -6, 50, 1200, .12), .025, .05), .0, -2), (swell(L(cut(LEATHER, 3.0, .6), dur=.3, hp=200, lp=5000)[0], up), 0, -12), secs=.3)
def tread(k, semis=0, plates=-2):
    """One foot of somebody very big in steel."""
    return mix((of(BOOT, k, .2, -8 + semis, hp=60, lp=2400, attack=-2, drive_=2), 0, 0), (hit(BODY, .16, -2 + semis, hp=45, lp=420), 0, -1), (of(KNIGHT, k, .24, semis, hp=150, lp=6000, attack=-3, soft=.004), .004, plates), secs=.3)
@sound(1, lufs=-15, exact=.74, says='0.73 s: she runs, all of her: heavy boots and steel plates in one rush, nearer and faster')
def anka_charge(i):
    lay = [(mass(mix((fade(tread(k, [0, -1, .6, -.6, 1][k], -9), .006, .05), 0, 0), (iron(3, .28, -6 + k * .4, 50, 900, .1), 0, -4), (sub(.2, 88, 46, .04, .17), 0, -3), secs=.3), 2, -5), t, g) for k, (t, g) in enumerate([(0, -3), (.165, -2), (.32, -1), (.465, 0), (.60, 0)])]
    rush = [(0, -10), (.3, -4), (.62, 0), (.74, -14)]
    return mix(*lay, (swell(cover(1, .74, .8, 80, 4500), rush), 0, -3), (swell(run(SLABDOOR, 5.3, .74, .5, 45, 1500, .1, .5), rush), 0, 0), (swell(grindy(1, .74, .9, 70, 2200), rush), 0, -5), (swell(L(looped(cut(SWISH, .06, .16), .9), rate_=.6, hp=80, lp=1800, dur=.74)[0], rush), 0, -3), tail=.3, wet=-22, secs=.74)

@sound(1, lufs=-20, says='nobody and nothing met: she brakes, boots skidding on wet stone, plates settling')
def anka_charge_stop(i):
    skid = swell(run(STONES2, 2.2, .34, np.linspace(1.25, .7, 6), 150, 4200, .05, .5), [(0, -3), (.05, 0), (.34, -26)])
    return mix((tread(2, -1), 0, 0), (skid, .01, -4), (swell(run(MANHOLE, 1.38, .5, np.linspace(1.0, .55, 6), 70, 3500, .05, .5), [(0, -6), (.06, 0), (.5, -28)]), .0, 0), (tread(7, -1.5, -8), .30, -1), (iron(3, .4, -6, 50, 1400, .1), .30, -4), tail=.35, wet=-20, secs=.85)
@sound(2, lufs=-14.5, says='she runs into somebody and takes them with her: a body against steel, the wind knocked out')
def anka_grab(i):
    v = [0, -1.5][i]
    return mass(mix((of(FLESH, i, .26, -5 + v, hp=90, lp=5000), 0, 0), (of(KNIGHT, i * 5 + 4, .4, -2 + v, hp=180, lp=9000), 0, 2), (hit(SLABS[0], .16, -5 + v, hp=80, lp=1500, decay=.2), 0, -4), (of(CLOTH, i, .26, -2, hp=250, lp=9000), .01, 0), (swell(cover(i, .5, .8, 120, 4500), [(0, 0), (.15, -4), (.5, -24)]), .03, -5), (hit(BODY, .17, -2 + v, hp=45, lp=700, drive_=1.6), 0, -1), (iron([3, 1][i], .5, -4, 60, 1600, .12), 0, -3), (sub(.26, 98, 46, .05, .22), 0, -7), tail=.4, wet=-19, secs=.75), 0, 0, -6)
@sound(2, lufs=-11.8, says='her hardest blow: somebody crushed between her and a wall: iron, bone and stone, and the wall coming down on them')
def anka_slam(i):
    v = [0, -1.3][i]
    return echo(mix((of(SLEDGE, i, .1, -3 + v, hp=700, lp=7000, drive_=2), 0, -2), (hit(SLABS[2 - 2 * i], 1.2, v, hp=55, lp=5000, decay=1.8, drive_=1.6), 0, 0), (hit(SLABS[3 * i], .9, v, hp=60, lp=5000, decay=1.2), .004, -1), (of(SLEDGE, i + 1, .35, -6 + v, hp=80, lp=4000, drive_=2), 0, -1), (of(FLESH, i + 1, .3, -6 + v, hp=90, lp=5000), .004, -2), (of(BONE, i, .14, -5 + v, hp=300, lp=5000), .02, -5), (of(KNIGHT, i, .4, -4 + v, hp=140, lp=5500), .01, -5),
                    (L(cut(*PILE[1 - i]), pitch=-.5, hp=150, lp=7000, dur=.8, fout=.5)[0], .02, -7), (of(RUBBLE, i, .7, -4, hp=250, lp=6000), .16, -9), (of(RUBBLE, i + 2, .7, -2, hp=300, lp=6000), .42, -14), (ground(i, .45, -1), 0, -4), (sub(.34, 108, 36, .05, .3), 0, -5), tail=1.0, wet=-14, secs=1.8), [(.18, -20), (.31, -25)], 1400)
@sound(2, lufs=-15.8, says='she runs into a wall with nobody in between: stone cracks, her steel rings dull, plates shaken')
def anka_slam_bare(i):
    v = [0, -1.5][i]
    return mix((of(SLEDGE, i + 1, .3, -4 + v, hp=90, lp=5500, drive_=1.8), 0, 0), (dead(hit(SLABS[[0, 3][i]], .9, v, hp=70, lp=4500, decay=1.2, drive_=1.8)), 0, 0), (of(KNIGHT, i + 6, .45, -3 + v, hp=150, lp=6000), .006, -2), (of(RUBBLE, i, .8, 0, hp=150, lp=5500), .01, -7), (ground(i, .35, 0), 0, -6), (sub(.2, 104, 44, .04, .18), 0, -8), (armour(4, .4, -3), .3, -11), tail=.7, wet=-17, secs=1.2)
@sound(3, lufs=-18, says='somebody brushed aside by a steel shoulder')
def anka_aside(i):
    v = V[i]; return mass(mix((of(KNIGHT, i + 8, .4, -1 + v, hp=180, lp=9000), 0, 3), (armour(i + 1, .4, -1, hp=250, lp=9000), .05, -3), (of(FLESH, i + 1, .16, -3 + v, hp=130, lp=3000), 0, -7), (of(CLOTH, i, .3, -1 + v, hp=250, lp=9000), .012, 1), (hit(BODY, .16, v - 1, hp=50, lp=600, drive_=2), 0, 0), (of(SLEDGE, i, .15, -3, hp=90, lp=2500), 0, -7), tail=.35, wet=-20, secs=.6), 0, 0, -8)
# ---------------------------------------------------------------- Restart
def beat(semis=0, second=.24):
    """Her heart: a heavy valve that shuts, and one that opens. Iron, not flesh, with blood behind it."""
    a = mix((hit((HEART, .02), .22, semis, hp=38, lp=300, soft=.004), 0, 0), (sub(.18, 74, 48, .04, .15), 0, -6), (iron(3, .2, -8 + semis, 60, 500, .05), .004, -9), secs=.24)
    b = mix((hit((HEART, .02), .2, semis + 2, hp=45, lp=350, soft=.004), 0, -3), (swell(L(cut(TRACTOR, 3.08, .3), pitch=-7 + semis, hp=50, lp=900, dur=.22, fin=.02, fout=.12)[0], [(0, 0), (.22, -18)]), 0, 0), secs=.26); return a, b, second
@sound(1, lufs=-25, says='a faint heartbeat of iron, for her alone: twice, and a rest')
def anka_beat(i): a, b, s = beat(); return mix((a, 0, 0), (b, s, 0), secs=.6)

@sound(1, lufs=-22, says='her heart is charged: the engine in her chest takes hold, two deep beats')
def anka_ready(i):
    a, b, s = beat(1); idle = swell(run(TRACTOR, 5.2, 1.5, .8, 40, 5000, .2, .4), [(0, -10), (.06, -2), (.7, 0), (1.1, -4), (1.5, -30)])
    return mass(mix((iron(3, .5, -4, 60, 2200, .08), 0, -8), (chuff(0, .34, -4, 40, 5000), 0, 0), (idle, .14, 3), tail=.35, wet=-22, secs=1.6), 3, -5)

@sound(2, lufs=-22, says='a dead starter button under a thick thumb: one dull click')
def anka_click(i): return mix((hit((HEART, .02), .16, -2, hp=45, lp=300, soft=.003), 0, -2), (iron([1, 3][i], .3, -8, 60, 1500, .06), 0, 0), (hit((SWITCH, [.2, 1.62][i]), .12, -8, hp=80, lp=2400), .002, -7), secs=.34)

def chuff(k, secs, semis=0, hp=45, lp=6000):
    """One stroke of the old tractor as it comes to life."""
    t = [2.86, 3.08, 3.28, 3.50, 3.71, 3.90][k % 6]; return L(cut(TRACTOR, t, secs * 1.6 + .1), pitch=semis, hp=hp, lp=lp, dur=secs, attack=2, fin=.003, fout=secs * .5, drive_=1.6)[0]
@sound(1, lufs=-12, exact=2.0, says='2 s: a dead engine turned over: once, and it dies; again, longer; the third time it fires, faster and faster, and a breech shuts')
def anka_restart(i):
    a, b, s = beat(-1); lay = [(hit((SWITCH, .2), .16, -5, hp=60, lp=6000), 0, -7), (iron(3, .5, -5, 60, 2200, .1), 0, -7), (a, 0, -8)]
    # the starter dragging the engine round: slower than it wants, three pulls
    for t, d, r, g in ((.05, .42, np.linspace(.95, .7, 6), -3), (.56, .5, np.linspace(.85, .95, 6), -2), (1.12, .7, np.linspace(.95, 1.35, 8), 0)):
        lay.append((swell(run(BUG, .05 if t < .5 else 2.45, d, r, 45, 9000, .05, .3), [(0, -5), (.05, 0), (d - .12, 0), (d, -26)]), t, g - 4))
    # its strokes: closer, higher, louder
    t, k = .10, 0
    gaps = [.17, .19, .22, .17, .155, .14, .125, .12, .105, .095, .085, .075, .065, .06, .05, .05, .045]
    for g in gaps:
        u = t / 1.82
        if t > 1.79: break
        lay.append((mix((fade(chuff(k, max(.17, g * 1.5), -7 + 6 * u, 40, 3200 + 3800 * u), .006, .07), 0, 1), (swell(run(TRACTOR, 2.9 + .1 * (k % 6), max(.2, g * 1.6), .78 + .25 * u, 60, 2800 + 2500 * u, .05, .4), [(0, -8), (.03, 0), (max(.2, g * 1.6), -24)]), 0, -1), (sub(.16, 84 + 30 * u, 48, .04, .14), 0, -8)), t, -10 + 12 * u - (4 if .40 < t < .56 or .98 < t < 1.12 else 0))); t += g; k += 1
    x = bell(mass(mix(*lay, tail=.35, wet=-20), 1, -2), 700, 3, .6); x = pad(x, 2 * SR); x = swell(x, [(0, 0), (1.80, 0), (1.835, -40), (2.0, -46)])
    return mix((x, 0, 0), (of(CLANKS, 4, .11, -5, hp=120, lp=6000), 1.862, -2), (hit((SWITCH, .2), .1, -4, hp=120, lp=7000), 1.862, -4), (hit(KNOCK, .1, -2, hp=70, lp=700), 1.862, -3), secs=2.0)
@sound(1, lufs=-10, says='it catches: the engine roars, and she stands up into it with a blow that throws iron and people off her')
def anka_rise(i):
    roar = swell(run(TRACTOR, 3.7, 1.9, np.concatenate([[1.0, 1.1], np.linspace(1.1, .85, 9)]), 45, 9000, .1, .4), [(0, -30), (.004, -2), (.06, 0), (.7, -2), (1.3, -9), (1.9, -28)])
    return echo(mix((hit(SLABS[2], .6, -4, hp=60, lp=4500, drive_=1.6), 0, -1), (roar, 0, 9), (chuff(1, .3, -4, 45, 5000), .0, 5), (of(RUBBLE, 1, .8, 0, hp=100, lp=6000), .01, -8), (hit(SLABS[0], 1.0, 0, hp=60, lp=5000, decay=1.4), .003, -1), (swell(L(cut(*PILE[0]), pitch=-1, hp=150, lp=7000, dur=1.2, fout=.6)[0], [(0, 0), (1.2, -12)]), .02, -6), (ground(0, .5, -2), 0, -6), (sub(.34, 104, 40, .05, .3), 0, -5),
                    (tread(5, -2, 2), .42, 0), (of(KNIGHT, 7, .5, -3, hp=120, lp=6000), .43, 0), (armour(2, .5, -3), .55, -4), tail=.9, wet=-16, secs=2.4), [(.2, -18), (.36, -23)], 1300)

# ---------------------------------------------------------------- her steps, her steel, her fall
import kit
_mine = dict(S); kit.main, _main = lambda: None, kit.main   # world.py builds its sounds when it is imported: not here
import world as W
kit.main = _main; S.clear(); S.update(_mine)

def _step(i, surface):
    """The same great boot as the other big ones, and over it her steel: two feet, no two alike, and never the chain (that is Sunday's)."""
    out = []; gap = .205 + [-.02, .015, -.01, .03, 0, -.03][i]; second = -8.5 + [0, -2, 1.5, -1, 2, -3][i]
    for k, (at, g) in enumerate(((0.0, 0.0), (gap, second))):
        foot = W.heavy_foot(0 if i == 1 else 3 if i == 4 else i, k)
        if surface != 'stone': foot = [(band(a, None, 700) if surface == 'water' else a, t, q - 4) for a, t, q in foot]
        steel = of(KNIGHT, i * 2 + k, .26, [-3, -4, -2, -5, -3.5, -2.5][i], hp=300, lp=5200, attack=-4, soft=.01)
        one = mix(*(foot + W.floor_of('heavy', surface, i, k)), (steel, .006, [-7, -9, -6, -8, -7, -10][i] - (12 if surface == 'water' else 0)), (armour(i + k, .22, -4, lp=4200), .05, -13 if surface != 'water' else -26))
        one = band(bell(one, 2100, -4, .8), 42, 6000, 2); a = int(.02 * SR); one[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2; out.append((norm(one) * db(g), at))
    return mix(*out, tail=.3, wet=-22, lp=4000)
def _steps(surface, lufs):
    def f(i): return _step(i, surface)
    f.__name__ = f'step_plate_{surface}'; sound(6, lufs=lufs, says=f'one stride of a very big woman in steel plate, on {surface}')(f)
for s_, l_ in (('stone', -24), ('wood', -24), ('water', -24)): _steps(s_, l_)
@sound(3, lufs=-17.5, says='landing after a jump: both boots, all her weight, every plate')
def land_plate(i):
    return mix((tread(i * 2, -1 + i * .5, -3), 0, 0), (tread(i * 2 + 5, -2, -2), .014, -2), (hit(SLABS[0], .14, -6, hp=70, lp=900, decay=.2), .004, -7), (of(KNIGHT, i * 3 + 1, .4, -3, hp=140, lp=6500), .075, -3), (armour(i, .4, -3, lp=7000), .09, -5), (of(RUBBLE, i, .3, -3, hp=300, lp=3500), .02, -16), (sub(.16, 96, 46, .03, .14), 0, -7), tail=.45, wet=-19)
@sound(3, lufs=-27, says='her armour as she moves up: straps and plates')
def anka_coat(i): return mix((swell(of(KNIGHT, i * 3 + 2, .36, -3, hp=110, lp=5000, attack=-8, soft=.03), [(0, -4), (.06, 0), (.36, -14)]), 0, 0), (armour(i + 3, .42, 0, lp=8000, soft=.015), .03, 2), (L(cut(LEATHER, [3.0, 6.2, 9.5][i], .5), pitch=-3, hp=120, lp=4500, dur=.34, fin=.03, attack=-4)[0], .02, -3), tail=.3, wet=-24, secs=.46)

@sound(1, lufs=-13.5, says='Anka falls: her knees in steel, then all of her on the stones, the hammer after her; its hum goes out')
def fall_anka(i):
    return mix((tread(3, -2, -1), 0, -4), (hit(BODY, .3, -4, hp=40, lp=900, drive_=1.8), .30, 0), (of(KNIGHT, 5, .5, -4, hp=120, lp=5500), .30, 0), (hit(SLABS[3], .35, 0, hp=80, lp=4000, decay=.5), .30, -4), (of(KNIGHT, 2, .5, -5, hp=120, lp=5500), .345, -5), (sub(.26, 100, 40, .05, .24), .30, -4), (of(FLESH, 1, .2, -5, hp=90, lp=2500), .30, -6),
               (hit(SLABS[3], .6, -3, hp=50, lp=3500, decay=.8), .66, -3), (of(SCRAP, 2, .4, -5, hp=90, lp=3500), .66, -6), (of(SLEDGE, 1, .16, -4, hp=150, lp=4000), .66, -9), (of(CLANKS, 4, .3, -5, hp=120, lp=2600), .86, -10), (ground(2, .4, 0), .66, -8),
               (swell(band(hum(1.5, 1.0, 900, 5, 0, True), 40, 420), [(0, -9), (.3, -3), (.6, -6), (1.0, -24), (1.5, -40)]), .3, -11), (armour(4, .45, -4), .95, -16), tail=.6, wet=-19, secs=2.0)

if __name__ == '__main__': main()
