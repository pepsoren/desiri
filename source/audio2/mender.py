"""Jubal and Pinto (key `mender`): a wet throat and dry quills. The gesture is bristle, then let go.

  . ../audio/env.sh; nice -n 19 $PY mender.py [sound ...]

Pinto is a living animal that somebody loves: small, throaty, never a monster and never funny. Two mouths are the same small
voice twice, a little apart in time and pitch. Spec and lengths: work/sound2/reels/mender/SPEC.md.
"""
from kit import *
import kit
_main = kit.main; kit.main = lambda: None       # world.py builds its sounds when it is imported: not here
import world as W
kit.main = _main; S.clear()

# ---- recordings
SPIT = [(643870, .034, .20), (352405, 1.080, .16), (643871, .004, .17), (352394, 1.080, .075), (237387, 1.985, .15), (352406, 1.592, .16), (643857, .020, .15), (352390, 1.093, .12), (237386, 1.905, .15), (352392, 1.100, .095), (352389, 1.160, .085), (352396, .860, .09)]    # each only as long as no voice sounds in it: with the voice it is a man coughing
HOCK = [(352402, .085, .137), (352406, 1.08, .17), (447928, .11, .15), (447928, .20, .15), (352402, .06, .15), (352406, .93, .15)]   # drawn up out of a throat
GULP = [(712050, .030), (720451, 5.385), (720451, 1.655), (720451, 2.365), (368711, .235), (151234, .092)]
MOUTH = [(761404, 1.175), (761404, 1.855), (761404, 3.85), (761404, 4.475), (879870, 1.50), (879870, 2.25), (879870, 2.57)]
SPLAT = [(495117, .024), (414296, 0), (679391, .370), (445109, .005), (495118, .070), (641046, 0), (414296, .53), (445109, .265)]
SQUASH = [(414296, 0), (414296, .81), (641046, .05), (414296, 1.2), (641046, .2), (414296, 1.5)]
FLESH = [(649977, .40), (649975, .29), (649968, .13), (649978, .40)]
CLOTH = [(395370, .084), (395373, .21), (395370, 1.518), (395373, .429)]
PORCUPINE = 675452                                                   # a real one, bristling
SHAKES = [(543180, t) for t in (.70, 1.62, 2.60, 3.57, 4.55, 5.48, 6.42, 7.38)]    # toothpicks, a whole handful in one jerk
STICKS = [(345003, t) for t in (.295, .465, .625, .775, 2.125, 2.295, 2.455, 2.615)]
SPLINTERS = [(873910, .125), (873910, 1.265), (873910, 2.93), (873910, 1.415), (873910, 3.17)]
SNAPS = [(436666, 0), (162207, 5.49), (162207, 6.0), (162207, 6.16), (162207, 6.60), (86140, .14), (86140, .44), (162207, 6.85)]
STUCK = [(384911, .485), (384913, .108), (384914, .062), (534943, .155), (534944, .270), (534946, .165), (534949, .660), (531877, .105), (531877, .690), (531877, 1.27)]
CLAWS = [(199919, t) for t in (1.09, 1.26, 1.38, 2.23, 2.31, 2.52, 2.74, 2.93, 3.11, 3.28, 3.48, 8.35, 8.56, 8.72, 9.08, 9.29, 9.51, 9.92)]
SCRATCH = [(830466, 1.62), (830466, 2.79), (830466, 3.42)]
GROAN, GROWL1, GROWL2, HUFFS, HOG = 683970, 372531, 372534, 865959, 528177     # a dog's low contented groan, a small dog's growls, a big dog that cannot wait, a hedgehog huffing
BURSTS = [12.05, 14.38, .08, 4.76, 18.24]                            # where the porcupine shakes them all, without a beat
RUMBLE, PIG, SNORT, SNIFF = 875087, 620082, 612679, 618486
PAT, FUR = (321810, .097), 624478
LEATHER, BODY = 338213, (568799, .023)
RUBBLE = [569506, 569507, 569508, 569509]
V = [0, -1.3, .9, -2.2, 1.6, -.7, 2.2, -2.8]

def cut(i, t=0.0, d=None): return src(i, max(0, t), max(0, t) + d if d else None)
def sharp(a, ahead=.003):
    e = follower(np.abs(a), .4, 8); return a[max(0, int(np.argmax(e > e.max() * .7)) - int(ahead * SR)):]
def hit(p, secs, semis=0, hp=60, lp=9000, soft=.001, fout=None, **kw):
    """One blow out of a recording, from its own loudest moment on."""
    return L(sharp(cut(p[0], p[1] - .01, secs * 1.5 + .2)), pitch=semis, hp=hp, lp=lp, dur=secs, fin=soft, fout=fout or secs * .6, **kw)[0]
def of(pool, k, secs, semis=0, **kw): return hit(pool[k % len(pool)], secs, semis, **kw)
def run(i, t, secs, r=1.0, hp=60, lp=9000, over=.12, amount=.5):
    r = np.asarray(r, float); a = cut(i, t, secs * float(r.mean()) * 1.02 + .3)
    return norm(pad(even(band(rate(a, r if r.ndim else float(r)), hp, lp, 2), over, amount), int(secs * SR)))
def ease(a, points): return curve(a, points)

def two(i, t, secs, semis=0, hp=110, lp=12000, apart=.028, interval=2.2, soft=.015):
    """His voice: the same small noise out of two mouths, one a little later and higher."""
    a = L(cut(i, t, secs * 1.5 + .1), pitch=semis, hp=hp, lp=lp, dur=secs, fin=soft, fout=secs * .4, trim=False)[0]
    b = L(cut(i, t + .012, secs * 1.5 + .1), pitch=semis + interval, hp=hp, lp=lp, dur=secs, fin=soft, fout=secs * .4, trim=False)[0]
    return mix((a, 0, 0), (b, apart, -4))
def held(a, secs, most=8):
    """The body of a blow stays for `secs`: loud for a tenth and gone is a gun."""
    e = follower(np.abs(a), 2, 40) + 1e-4; g = np.minimum((e.max() / e) ** .5, db(most)); return ease(norm(a * g), [(0, 0), (secs, -4), (len(a) / SR, -26)])
def bristle(k, secs, semis=0, hp=500, lp=12000):
    """A handful of quills shaken once."""
    return of(SHAKES, k, secs, semis, hp=hp, lp=lp, soft=.002)
def shiver(t, secs, r=1.0, hp=350, lp=11000):
    """The real animal's quills, trembling."""
    return run(PORCUPINE, t, secs, r, hp, lp, .1, .5)
def rattles(k, secs, r=1.0, hp=350, lp=9000):
    """All his quills shaken hard, as the animal does it: a dense dry rush with no beat in it."""
    return fade(shiver(BURSTS[k % 5], secs, r, hp, lp), .008, secs * .45)
def spray(seed, n, secs, start=.0, top=0, low=-9, bend=1.5, hp=450, lp=11000, semis=(-4, 3), d=.09):
    """Single dry quills, many, each its own snap, thinning out. The porcupine's own rush is dense enough to be heard as wet spray, this is not."""
    R = rng('spray', seed); pool = SHAKES + STICKS + SPLINTERS + SNAPS; q = np.linspace(0, 1, n)
    return [(of(pool, int(R.integers(0, len(pool))), d, R.uniform(*semis), hp=hp, lp=lp, soft=.001), start + secs * u ** bend + R.uniform(0, .01), top + (low - top) * u + R.uniform(-2.5, 1)) for u in q]
def breath(r, d, hp=170, lp=3000):
    """One slow breath out through a nose: the calm of his small noises."""
    return ease(L(cut(SNIFF, 1.74, .5), rate_=r, hp=hp, lp=lp, dur=d, fin=.12, fout=d * .55, trim=False)[0], [(0, 0), (d, -8)])
def climb(secs, gaps, start=-15, rise_=6, seed=0, first=0.0):
    """Quills raised: handful after handful, closer, higher and louder, over one long tremble of the real thing."""
    lay = []; t = first; k = seed
    for g in gaps:
        if t > secs - .015: break
        u = t / secs; lay.append((bristle(k, min(.15, max(.05, g * 2.2)), -2 + rise_ * u, 420, 9000 + 3500 * u), t, start * (1 - u))); lay.append((of(STICKS, k * 3 + 1, .05, -4 + rise_ * u, hp=500, lp=10000), t + g * .45, start * (1 - u) - 5)); t += g; k += 1
    return pad(mix(*lay), int(secs * SR))
def step_(a, secs, dead=.006):
    """Exactly so long, and cut dead."""
    return fade(pad(a, int(secs * SR)), 0, dead)

# ---------------------------------------------------------------- spit
REAR = .133
def _spit(i, own):
    k = i if own else (i * 5 + 3) % 12; v = V[i % 8] * .6; h = HOCK[(i + (0 if own else 2)) % 6]; p = SPIT[k]
    up = ease(L(cut(h[0], h[1], .2), pitch=2 + v * .5, hp=300, lp=9000, dur=REAR, fin=.03, fout=.005, trim=False)[0], [(0, -18), (.06, -9), (.118, 0), (.133, -4)])
    lead = [(0, -7, -6), (-3, -4, -8), (1, -9, -4), (-1, -5, -9), (0, -8, -7), (-4, -6, -4), (1, -5, -6), (-2, -9, -5)][i]; lay = [(up, 0, -8 if own else -11), (of(MOUTH, i, .05, -3 + v, hp=180, lp=5000, soft=.005), REAR - .055, -14), (rattles(i, .13, 1.0, 700, 9000), .01, -18),                             # quills lift, a wet throat, lips
           (bell(hit(p, p[2], .5 + v, hp=150, lp=6000 if k in (0, 2, 6) else 7000, soft=.003, fout=.05), 3600, -5, .9), REAR, lead[0]), (of(SPLAT, i + 2, .12, 1 + v, hp=300, lp=7000, soft=.003), REAR + .002, lead[1] - 2),                         # out it goes, wet
           (of(FLESH, i, .15, v, hp=90, lp=900), REAR, lead[2]), (hit(PAT, .14, 1 + v, hp=80, lp=800), REAR, -5), (bristle(i, .12, -2, 500, 6000), REAR + .012, -14)]                                  # the neck behind it, and what stands on it
    return mix(*lay, tail=.25, wet=-26 if own else -19, secs=.45 if own else .6)
@sound(8, lufs=-21.5, says='the creature at your ear rears and spits: a short hock out of a wet throat and one hard snap of spit, a strong small neck behind it')
def mender_spit(i): return _spit(i, True)
@sound(6, lufs=-18.5, says='an animal the size of a dog spits hard at somebody: a hock, a snap, a grunt of effort in its neck')
def mender_spit_near(i): return _spit(i, False)
@sound(4, lufs=-20, says='the same spit a street away: a short dry smack and its echo')
def mender_spit_far(i):
    v = V[i] * .6; k = [0, 5, 2, 8][i]; p = SPIT[k]
    h = HOCK[[0, 1, 4, 5][i]]; up = ease(L(cut(h[0], h[1], .2), pitch=1 + v, hp=250, lp=3000, dur=REAR + .02, fin=.03, fout=.02, trim=False)[0], [(0, -12), (.06, -5), (.12, 0), (.15, -6)])    # the hock is what says animal
    a = mix((up, 0, -5), (hit(p, .2, v, hp=300, lp=4200, soft=.014, fout=.12), REAR - .008, 0), (of(MOUTH, i + 2, .10, -1 + v, hp=250, lp=4000, soft=.006), REAR + .05, -7), (of(SQUASH, i, .24, 2 + v, hp=300, lp=3600, soft=.012), REAR + .03, -5), tail=.4, wet=-17, lp=2600, secs=.65)
    return echo(a, [(.24, -25)], 1500)
@sound(8, lufs=-17, says='the gob lands on a person: a hard wet slap on cloth with a dull push under it, and it runs down')
def mender_spit_hit(i):
    v = V[i] * .7
    return mix((of(SPLAT, i, .36, v * .5, hp=130, lp=9500, soft=.004, fout=.2), 0, 0), (of(SQUASH, i, .22, v, hp=220, lp=6000, soft=.006), .008, -9), (held(of(FLESH, i + 1, .3, -2 + v, hp=80, lp=1800, soft=.005), .12), .002, [-3, -1, 0, -2, -4, -1, -3, 0][i]),
               (held(hit(BODY, .28, v, hp=50, lp=450, soft=.006), .15), .002, -3), (of(CLOTH, i, .2, -1 + v, hp=250, lp=6000, soft=.005), .004, -7), tail=.25, wet=-25, secs=.5)
@sound(6, lufs=-24, says='the gob hits a wall or the street: one thick wet smack, a few drops')
def mender_spit_wall(i):
    v = V[i] * .8
    return mix((of(SPLAT, i + 1, .2, 2 + v * .6, hp=480, lp=11000, soft=.002, fout=.14), 0, 0), (of(SQUASH, i + 2, .24, 3 + v * .5, hp=550, lp=11000, soft=.004), .006, -3), (of(W.STONE, i * 2 + 1, .05, 3 + v, hp=600, lp=6000), 0, -9), *[(of(SPLAT, i + 3 + q, .05, 7 + q, hp=1200, lp=11000), .09 + .055 * q + .012 * (i % 3), -15 - 3 * q) for q in range(3)], tail=.35, wet=-21, secs=.5)
# ---------------------------------------------------------------- quill
PULL = .15
def _quill(i, own):
    k = i + (0 if own else 4); v = V[i] * .7; g = [(-9, -3, 0), (-6, -1, -3), (-11, 0, -1), (-8, -5, 0), (-5, -3, -4), (-9, -1, 0)][i]
    tug = ease(L(cut(LEATHER, [3.0, 6.2, 9.5, 3.4, 6.6, 9.9][i], .3), pitch=-1 + v, hp=180, lp=4000, dur=.11, fin=.03, trim=False)[0], [(0, -12), (.085, 0), (.11, -14)])
    lay = [(tug, 0, -7), (rattles(k, .16, .95 * st(v), 400, 7500), .03, g[1] - 10), (bristle(k, .10, v, 500, 9000), .088, g[1] - 5), (of(SNAPS, k, .08, -1 + v, hp=300, lp=9000), .080, g[0] * .3 + 1), (hit(PAT, .08, 4 + v, hp=120, lp=1200), .080, -10),              # it gives, the others shake
           (of(CLOTH, i, .24, -1 + v, hp=140, lp=8000, soft=.012), PULL - .035, g[2]), (of(CLOTH, i + 2, .2, 1 + v, hp=200, lp=8000, soft=.01), PULL - .01, g[2] - 3), (hit(PAT, .12, 1 + v, hp=80, lp=800), PULL, -8)]        # the long arm goes over
    return mix(*lay, tail=.25, wet=-26 if own else -19, secs=.5)
@sound(6, lufs=-21.5, says='a long quill plucked out of a bristling back and thrown: a tug, the others shake, a long arm in loose cloth')
def mender_quill(i): return _quill(i, True)
@sound(5, lufs=-20, says='somebody plucks a quill and throws it')
def mender_quill_near(i): return _quill(i, False)

@sound(4, lufs=-18.5, says='a quill stands in a friend: one clean dry thk into a coat, then a slow easy breath and something warm settling')
def mender_quill_in(i):
    v = V[i] * .5
    return mix((of(STUCK, [3, 5, 6, 4][i], .09, 3 + v, hp=420, lp=9000, soft=.001, fout=.06), 0, 0), (of(SNAPS, i, .04, 1 + v, hp=600, lp=9000), 0, -8), (of(CLOTH, i, .16, 1 + v, hp=300, lp=6000, soft=.003), .002, -3),
               (breath(.62 * st(v), .62, 160, 2600), .09, -5), (breath(.72 * st(v), .5, 160, 2600), .13, -10), (L(cut(FUR, [.76, 1.16, 1.69, 2.13][i], .4), pitch=-3, hp=200, lp=2500, dur=.34, fin=.08, fout=.2)[0], .14, -9), tail=.3, wet=-25, secs=.85)
@sound(5, lufs=-24, says='a quill that met nobody stands in stone or wood: a dry tock, and it trembles')
def mender_quill_wall(i):
    v = V[i] * .8
    return mix((of(STUCK, [3, 5, 6, 4, 9][i], .32, 1 + v * .5, hp=170, lp=14000, fout=.2), 0, 0), (of(SNAPS, i, .05, v, hp=500, lp=10000), 0, -7), (of(W.STONE, i + 3, .07, 1 + v, hp=200, lp=2600), 0, -9), (ease(bristle(i + 3, .12, 2, 900, 9000), [(0, -3), (.12, -20)]), .025, -8), tail=.35, wet=-20, secs=.45)
@sound(4, lufs=-27, says='the next quill drawn out of his back, into your hand: a small dry pull')
def mender_take(i):
    v = V[i]; p = ease(L(cut(LEATHER, [6.2, 9.5, 3.0, 12.0][i], .4), pitch=v * .6, hp=200, lp=4500, dur=.16, fin=.06, fout=.03, trim=False)[0], [(0, -14), (.13, 0), (.16, -6)])
    return mix((p, 0, -4), (rattles(i, .24, .95, 400, 6500), .05, -5), (of(SNAPS, [1, 4, 2, 7][i], .06, -4 + v, hp=200, lp=5000, soft=.002), .15, -4), (of(CLOTH, i, .16, 0, hp=200, lp=4500, soft=.02), .16, -4), tail=.2, wet=-27, secs=.45)
def bed(secs, seed, parts, lean=2.0, size=1.2):
    """As in anka.py: long grains, each part leaning in and out by itself, no beat anywhere."""
    n = int(secs * SR); out = np.zeros(n)
    for k, (a, r, lo, hi, g) in enumerate(parts):
        a = rate(band(a, lo, hi, 2), r); x = loop(grains(a, secs + 1.5, size, 6, seed + k, 12), 1.5)[:n]; x = norm(even(np.tile(x, 3), .3, .9)[n:2 * n])
        w = drift(n + SR, seed + 20 + k, .3, lean); u = np.linspace(0, 1, SR); w[:SR] = w[:SR] * u + w[n:] * (1 - u); out += x * db(g + w[:n])
    return out
@sound(1, lufs=-31.5, loops=True, says='a quill mending you: a small warm animal asleep against you, its slow breath, in and out')
def mender_mend(i):
    N = int(10 * SR); out = np.zeros(2 * N); R = rng('mend')
    def put(a, t, g): j = int((t % 10) * SR); out[j:j + len(a)] += norm(a) * db(g)
    for k, t in enumerate((0, 2.62, 5.05, 7.6)):                  # four breaths, none like the last
        put(breath(.50 + .03 * R.random(), .95, 150, 2200), t, -4 + R.uniform(-1, 1)); put(breath(.40 + .03 * R.random(), 1.45, 190, 2000), t + 1.02, R.uniform(-1.5, .5)); put(breath(.48, 1.0, 140, 1600), t + 1.35, -5)
        z = [4.35, 7.35, 10.0, 12.6][k]; put(ease(L(cut(461839, z, 1.3), rate_=1.7, hp=160, lp=800, dur=.7, fin=.25, fout=.4, trim=False)[0], [(0, 0), (.7, -6)]), t + 1.05, -5)
    out[:N] += out[N:]; fur = bed(10, 5, [(looped(np.concatenate([cut(FUR, t, .3) for t in (.76, 1.16, 1.69)]), 3, .1), .6, 200, 1600, 0)], 2.4)
    return norm(norm(out[:N]) + norm(fur) * db(-11))

# ---------------------------------------------------------------- leap
@sound(3, lufs=-22, says='a light man hops off the ground with an animal on his arm: a scuff, his scarves, quills lifting')
def mender_leap(i):
    v = V[i]
    return mix((of(W.HIKE, i * 2, .13, 1 + v, hp=170, lp=5000), 0, 0), (hit(PAT, .12, 1 + v, hp=80, lp=700), 0, -5), (of(CLOTH, i, .22, -2 + v, hp=180, lp=7000, soft=.02), .02, 0), (of(CLOTH, i + 2, .2, v, hp=200, lp=7000, soft=.03), .15, -4),
               (bristle(i, .1, 1), .12, -10), (of(W.HIKE, i * 2 + 5, .1, 3 + v, hp=250, lp=5000), .045, -5), (of(GULP, i, .1, -3, hp=120, lp=2500, soft=.01), .03, -13), tail=.25, wet=-24, secs=.42)
@sound(3, lufs=-15, says='the creature lands on all fours and springs: claws dig into grit, a strong small body jumps with a grunt, dirt flies, and scarves and quills go away through the air')
def mender_bound(i):
    v = V[i] * .6; g = [(GROWL1, 1.19, .24), (GROWL2, .08, .22), (GROWL1, .30, .24)][i]
    dig = lambda k, d: L(W.grit(k % 6, k % 2, d, 220, 4500, .8), dur=d, fin=.006, fout=d * .6)[0]
    return mix((hit(PAT, .16, 1 + v, hp=80, lp=1400, soft=.003), 0, -1), (of(CLAWS, i * 3, .06, -3 + v, hp=280, lp=6000), .002, -5), (hit(PAT, .16, 3 + v, hp=80, lp=1400, soft=.003), .034, -3), (of(CLAWS, i * 3 + 1, .06, -2 + v, hp=280, lp=6000), .036, -6),       # four feet, and claws in it
               (of(CLAWS, i * 3 + 7, .08, -4 + v, hp=250, lp=5500), .075, -4), (of(CLAWS, i * 3 + 9, .08, -5 + v, hp=250, lp=5500), .100, -4), (dig(i + 2, .16), .075, -7),                                                                                                  # they dig
               (held(hit(BODY, .3, 1 + v, hp=48, lp=600, soft=.008), .15), .118, 0), (of(W.HIKE, i * 2, .2, -3 + v, hp=100, lp=4500), .118, -1), (two(g[0], g[1], g[2], 1 + v, 120, 7000, .025, 2.4, .02), .085, 0), (of(CLOTH, i, .3, -4, hp=130, lp=7000, soft=.01), .125, 0),    # and off
               *spray(i, 9, .30, .14, -7, -14), (L(cut(RUBBLE[i], 0, .8), pitch=v, hp=300, lp=5000, dur=.3)[0], .16, -15), (of(CLOTH, i + 1, .3, -3, hp=150, lp=6000, soft=.03), .38, -6), (of(CLOTH, i + 2, .3, -4, hp=150, lp=6000, soft=.03), .56, -11), tail=.4, wet=-21, secs=1.05)
@sound(3, lufs=-18.5, says='he comes down on both feet and slides to a stop, scarves after him, quills settling')
def mender_down(i):
    v = V[i] * .6; slide = ease(L(W.grit(i, 0, .4, 250, 5000, .85), dur=.36, trim=False)[0], [(0, 0), (.1, -2), (.3, -14), (.36, -24)])
    return mix((of(W.STONE, i * 3, .16, -3 + v, hp=85, lp=3000, drive_=1.5), 0, 0), (of(W.STONE, i * 3 + 5, .14, -1 + v, hp=100, lp=3500, drive_=1.3), .062, -1), (hit(BODY, .18, 1 + v, hp=55, lp=600), 0, -3), (hit(PAT, .14, 2 + v, hp=90, lp=1100), .066, -5), (slide, .08, -10), (of(W.HIKE, i, .16, -2, hp=200, lp=4500), .012, -5),
               (of(CLOTH, i, .26, -3 + v, hp=150, lp=6500, soft=.015), .05, -3), *spray(20 + i, 6, .22, .09, -9, -16), tail=.35, wet=-21, secs=.65)

# ---------------------------------------------------------------- fetch
@sound(1, lufs=-13, exact=.5, says='0.5 s warning: every quill on the creature goes up, a dry rattling rush that climbs, two throats growling up under it because he cannot wait; cut dead, and his jaws snap')
def mender_send(i):
    top = .405; u6 = lambda a, b: np.linspace(a, b, 6)
    rush = mix((shiver(BURSTS[0], top, u6(.62, 1.3), 300, 9000), 0, 0), (shiver(BURSTS[1], top, u6(.58, 1.22), 300, 9000), 0, -2)); hands = climb(top, [.105, .085, .066, .05, .04, .032, .026, .02], -9, 7)
    growl = mix((run(GROWL1, .05, top, u6(.85, 1.35), 110, 7000, .12, .7), 0, 0), (run(GROWL1, .09, top, u6(.97, 1.55), 110, 7000, .12, .7), .02, -3)); creak = run(LEATHER, 3.0, top, u6(.6, 1.0), 100, 3500)
    a = ease(pad(mix((rush, 0, -2), (hands, 0, -1), (growl, 0, -1), (creak, 0, -8)), int(.5 * SR)), [(0, -17), (.1, -14), (.2, -9.5), (.3, -4.5), (.395, 0), (.405, -6), (.418, -46), (.5, -46)])
    return step_(mix((a, 0, 0), (of(MOUTH, 2, .06, -3, hp=150, lp=8000), .428, -4), (hit(PAT, .06, 3, hp=100, lp=1200), .428, -5)), .5, .003)
@sound(1, lufs=-13.5, says='he is off: the creature kicks away from the arm, a push through leather and cloth, claws letting go, a short eager growl from two mouths, all his quills streaming after him')
def mender_off(i):
    away = spray(30, 22, .55, .02, -3, -13); scrabble = [(of(CLAWS, 3 + 2 * q, .08, -4 + .5 * q, hp=250, lp=6500), t, g) for q, (t, g) in enumerate(((.004, -3), (.045, -4), (.082, -3), (.125, -5), (.185, -7), (.25, -10)))]
    return mix((held(hit(BODY, .32, 0, hp=48, lp=500, soft=.012), .16), 0, -3), (of(CLOTH, 1, .36, -4, hp=110, lp=8000, soft=.012), 0, 0), (L(cut(LEATHER, 9.5, .5), pitch=-3, hp=110, lp=4000, dur=.3, fin=.01, fout=.2)[0], 0, -4), (of(FLESH, 0, .24, -3, hp=80, lp=1500, soft=.01), .004, -6), *scrabble,
               (two(GROWL2, .06, .36, 1.5, 110, 5500, .03, 2.6, .012), .02, -3), *away, (of(CLOTH, 2, .34, -4, hp=130, lp=6000, soft=.04), .14, -7), tail=.5, wet=-19, secs=1.0)
@sound(1, lufs=-17, loops=True, says='he runs: the feet of a dog-sized animal galloping, heavy pads first and claws only behind them, its breath, its quills shaking with every bound')
def mender_run(i):
    beat, n = .277, 24; R = rng('run'); T = beat * n; N = int(T * SR); out = np.zeros(N * 2)
    def put(a, t, g):
        a = norm(a) * db(g); j = int((t % T) * SR); out[j:j + len(a)] += a
    for b in range(n):                                           # two feet close together, two more, and then he is in the air
        push = [0, -2, -1, -3][b % 4]
        for f, at in enumerate((0, .036, .098, .128)):
            t = b * beat + at + R.uniform(-.008, .008); k = int(R.integers(0, 18)); g = [0, -4, -1, -5][f] + push + R.uniform(-1.5, .5)
            put(hit(PAT, .15, -3 + f * .8 + R.uniform(-1.5, 1.5), hp=65, lp=1100, soft=.004), t, g); put(of(W.HIKE, k + f, .13, -2 + R.uniform(-2, 2), hp=130, lp=3800, soft=.004), t, g - 4); put(of(CLAWS, k, .06, -5 + R.uniform(-1.5, 1.5), hp=280, lp=4200, soft=.002), t + .004, g - 14)
        put(ease(rattles(b, .26, .9 + R.uniform(-.08, .08), 350, 7000), [(0, -14), (.09, 0), (.26, -18)]), b * beat + .02, -8 + push + R.uniform(-2, 1))
        put(L(cut(HUFFS, [.33, .62, .92, 1.23, 1.55, 1.84, 2.12, 2.38][b % 8], .3), pitch=-4 + R.uniform(-1, 1), hp=200, lp=3500, dur=.2, fin=.04, fout=.09, trim=False)[0], b * beat + .11, -9 + R.uniform(-3, 0))
    out[:N] += out[N:]; return norm(out[:N])
CUE = .255
@sound(1, lufs=-13, exact=.4, says='0.4 s, he is in the air over you: his quills and his growl rush up, dead still, two jaws snap shut, and then it comes')
def mender_pounce(i):
    top = .235; u5 = lambda a, b: np.linspace(a, b, 5)
    growl = mix((run(GROWL1, .20, top, u5(1.05, 1.6), 120, 8000, .12, .7), 0, 0), (run(GROWL1, .24, top, u5(1.2, 1.85), 120, 8000, .12, .7), .018, -3))
    up = ease(pad(mix((shiver(BURSTS[1], top, u5(.8, 1.6), 320, 10000), 0, -1), (climb(top, [.05, .042, .034, .027, .021, .017, .014, .012], -9, 8, 2), 0, -4), (growl, 0, 0)), int(top * SR)), [(0, -14), (.08, -9), (.16, -4), (.215, 0), (.222, -4), (.232, -46)])
    return step_(mix((up, 0, 0), (of(MOUTH, 2, .06, -3, hp=140, lp=8000), CUE, 0), (of(MOUTH, 0, .05, -1, hp=140, lp=8000), CUE + .012, -4), (hit(PAT, .07, 2, hp=90, lp=1200), CUE, -2)), .4)
@sound(2, lufs=-11.5, says='he lets go of all of them at once: a hard dry tearing rattle of hundreds of quills with a heavy body landing in it, and quills standing thk, thk, thk into walls and ground all round')
def mender_burst(i):
    R = rng('burst', i); j = i * 2; lay = []
    for k in range(34):                                          # not one crack but hundreds within a twentieth of a second: one crack is a gun
        t = .055 * (k / 34) ** 1.4; pool = [SPLINTERS, SHAKES, STICKS, SHAKES][k % 4]
        lay.append((of(pool, int(R.integers(0, 8)), [.2, .26, .08, .26][k % 4], R.uniform(-5, 1), hp=230, lp=8500, soft=.0015), t, -1 - 7 * k / 34 + R.uniform(-2, 1)))
    crack = norm(mix(*lay)); loose = spray(40 + i, 90, .62, .045, -1, -14, 1.5, 420, 12000, (-5, 3), .11)
    stuck = [(of([STUCK[q] for q in (0, 3, 5, 7, 8, 9)], int(R.integers(0, 6)), .2, R.uniform(-2, 3), hp=150, lp=8000, soft=.001), .10 + .55 * u ** 1.2 + R.uniform(-.015, .015), -6 - 11 * u + R.uniform(-3, 1)) for u in np.linspace(0, 1, 13)]
    low = held(mix((hit(BODY, .5, -3, hp=42, lp=420, soft=.012), 0, 0), (hit(PAT, .4, -7, hp=45, lp=600, soft=.01), .02, -2)), .22, 14)
    shout = two(GROWL2, .04, .45, -1 - i, 90, 6000, .025, 2.4, .01)
    return mix((crack, 0, 2), (rattles(j, .7, np.linspace(1.15, .8, 5), 400, 9000), .02, -13), (low, .004, -4), (shout, 0, -17), (of(CLOTH, i, .4, -5, hp=120, lp=5000, soft=.02), .02, -8), *loose, *stuck, (L(cut(RUBBLE[(j + 1) % 4], 0, 1), pitch=-1, hp=250, lp=6000, dur=.7)[0], .05, -11), tail=.6, wet=-20, secs=1.6)
@sound(4, lufs=-18, says='quills standing in somebody: a spray of short dry stabs into a coat and what is under it')
def mender_pierced(i):
    R = rng('pierced', i); v = V[i] * .6
    return mix((of(CLOTH, i, .26, -2 + v, hp=160, lp=7000, soft=.003), 0, 0), (held(of(FLESH, i, .28, -2 + v, hp=75, lp=1800, soft=.004), .13), 0, 1), (hit(BODY, .2, 1 + v, hp=60, lp=450, soft=.005), 0, -4), *[(of(STUCK, [7, 3, 9, 8, 0, 5][(i + k) % 6], .2, 1 + v * .5 + k * .7, hp=450, lp=8000, soft=.002), .026 * k + R.uniform(-.006, .006) + .006, -4 - 1.5 * k) for k in range(5)],
               (of(SQUASH, i, .16, 0, hp=250, lp=5000, soft=.01), .02, -8), *spray(50 + i, 8, .22, .03, -5, -14), tail=.3, wet=-22, secs=.55)
@sound(1, lufs=-14.5, says='they are in you: a spray of stabs through your own coat into flesh, breath knocked short, they stand there rattling as you move, and your own blood beats in your ear. You are open')
def mender_opened(i):
    tremble = ease(rattles(3, .9, .85, 300, 6500), [(0, -8), (.08, 0), (.35, -7), (.55, -2), (.9, -26)])
    return mix((held(of(FLESH, 1, .3, -1, hp=60, lp=2500, soft=.004), .14), 0, -4), (of(CLOTH, 1, .3, -1, hp=200, lp=9000, soft=.002), 0, -1), *[(of([STUCK, SNAPS, SPLINTERS][k % 3], [3, 1, 0, 5, 4, 2, 6, 6, 4, 4, 0, 1][k], .10, 2 + (k * 5 % 4) * .8, hp=600, lp=11000, soft=.001), .021 * k + .003 * (k % 3), -1 - .7 * k) for k in range(12)], (of(SQUASH, 3, .2, 1, hp=500, lp=9000, soft=.004), .012, -5), (L(cut(414296, .85, .5), pitch=-1, hp=300, lp=7000, dur=.32, fin=.02)[0], .03, -7), *spray(60, 12, .6, .28, -11, -17), (tremble, .05, -17),
               (hit(PAT, .24, -9, hp=40, lp=260, soft=.012), .40, -9), (hit(PAT, .22, -10, hp=40, lp=220, soft=.012), .56, -12), (hit(PAT, .24, -9, hp=40, lp=260, soft=.012), .92, -13), tail=.3, wet=-25, secs=1.2)
@sound(2, lufs=-19, says='he is back: claws and light feet up a sleeve, a coat shifted under his weight, quills laid flat, and then he breathes out, at ease')
def mender_home(i):
    v = V[i] * .5; climbs = [(of(CLAWS, i * 5 + q, .05, -2 + q, hp=400, lp=6500), t, g) for q, (t, g) in enumerate(((.0, -7), (.055, -9), (.10, -6), (.16, -10), (.22, -9)))]
    return mix(*climbs, (hit(PAT, .10, 4 + v, hp=130, lp=1500, soft=.004), .0, -5), (hit(PAT, .10, 5 + v, hp=130, lp=1500, soft=.004), .10, -5), (hit(PAT, .12, 3 + v, hp=110, lp=1300, soft=.004), .22, -4), (of(CLOTH, i, .28, -1, hp=200, lp=7000, soft=.02), .01, 0), (of(CLOTH, i + 2, .26, -2, hp=180, lp=6000, soft=.03), .20, -2),
               (L(cut(LEATHER, [6.2, 9.5][i], .5), pitch=-1, hp=160, lp=4500, dur=.3, fin=.04)[0], .10, -7), *spray(70 + i, 7, .3, .22, -12, -18, 1.0), (L(cut(118965, [1.22, .20][i], .4), pitch=-2, hp=250, lp=5000, dur=.22, fin=.05, fout=.1, trim=False)[0], .38, -7), (breath(.55, .72), .62, -2), (breath(.64, .62), .69, -6), tail=.3, wet=-23, secs=1.4)
# ---------------------------------------------------------------- the two of them
@sound(8, lufs=-30, says='the creature on his shoulder, small, content or curious: a low groan, a breath through the nose, a sigh, quills shaken straight')
def mender_idle(i):
    sniff = lambda t, d, p, g=0: (L(cut(118965, t, d * 1.3 + .1), pitch=p, hp=250, lp=6000, dur=d, fin=.05, fout=d * .5, trim=False)[0], 0, g)
    shake = lambda k, d: ease(rattles(k, d, np.linspace(.8, 1.0, 5), 300, 7000), [(0, -18), (d * .3, 0), (d * .6, -4), (d, -26)]); cloth = lambda k: of(CLOTH, k, .24, -3, hp=180, lp=4000, soft=.03)
    sigh = lambda r, d: ease(L(cut(SNIFF, 1.74, .5), rate_=r, hp=170, lp=3000, dur=d, fin=.12, fout=d * .55, trim=False)[0], [(0, 0), (d, -8)])
    if i == 0: a = [(two(GROAN, .16, .95, 1, 100, 8000, .04, 2.0, .05), 0, 0)]
    if i == 1: a = [(sniff(.20, .26, -2)[0], 0, 0), (sniff(1.22, .26, -1)[0], .34, -3), (cloth(0), .62, -10)]
    if i == 2: a = [(shake(1, .7), 0, 0), (cloth(1), .05, -4)]
    if i == 3: a = [(sigh(.60, .62), 0, 0), (sigh(.70, .55), .07, -4), (shake(2, .35), .60, -10)]
    if i == 4: a = [(two(RUMBLE, .05, .82, 0, 100, 9000, .035, 2.0, .03), 0, 0), (cloth(2), .20, -8)]
    if i == 5: a = [(two(GROAN, .70, .68, 3, 100, 8000, .04, 2.0, .06), 0, 0), (sigh(.72, .5), .42, -4)]
    if i == 6: a = [(shake(3, .5), 0, 0), (sniff(1.22, .24, -3)[0], .46, -3)]
    if i == 7: a = [(two(827669, .01, .42, 1.5, 100, 8000, .03, 2.0, .02), 0, 0), (cloth(3), .22, -8)]
    return mix(*a, tail=.25, wet=-26)
@sound(3, lufs=-28, says='scarves and dark cloth thrown up as he jumps, a rustle of quills')
def mender_coat(i): return mix((of(CLOTH, i, .32, -5, hp=110, lp=5500, soft=.015), 0, 0), (of(CLOTH, i + 1, .28, -4, hp=110, lp=5000, soft=.02), .13, -3), tail=.25, wet=-25, secs=.42)

def rag_foot(i, k):
    """A lean man on wrapped soles: the ball of the foot, cloth, a little grit. No creak, no steel."""
    r = [1.06, 1.12, 1.0, 1.16, 1.08, .97][i]
    return [W.lay(W.shot_of(W.HIKE, i * 2 + k + [0, 3, 1, 4, 2, 5][i], .2), 0, rate_=r, hp=190, lp=3200, dur=.12, attack=-7), W.lay(W.shot_of(W.STONE, i * 2 + k + 1, .2), -5, hp=110, lp=1100, rate_=r, dur=.10, attack=-6),
            W.lay(cut(FUR, [.76, 1.16, 1.69, 2.13, 2.68, 4.6][(i + k) % 6], .2), -8, rate_=.85, hp=250, lp=3500, dur=.15, attack=-6, fin=.02)]
def rag_stride(i, surface, second=-8.0, gap=.17, wet=-22):
    out = []; gap += [-.02, .014, -.008, .026, 0, -.03][i % 6]; second += [0, -2, 1.5, -1, 2, -3][i % 6]
    for k, (at, g) in enumerate(((0.0, 0.0), (gap, second))):
        foot = rag_foot(i, k)
        if surface == 'water': foot = [(band(a, None, 900), t, q - 4) for a, t, q in foot]
        one = mix(*(foot + W.floor_of('boots', surface, i, k)), (of(CLOTH, i + k, .16, [-2, 0, -4, -1, -3, 1][i], hp=250, lp=5000, soft=.03), .03, -10 if (i + k) % 2 else -14))
        if surface != 'water': one = bell(one, 2100, -4, .8)
        one = band(one, 80, 6500 if surface == 'water' else 5200, 2); a = int(.02 * SR); one[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2; out.append((norm(one) * db(g), at))
    return mix(*out, tail=.3, wet=wet, lp=6000 if surface == 'water' else 3500)
def _steps(surface):
    def f(i): return rag_stride(i, surface)
    f.__name__ = f'step_rags_{surface}'; sound(6, lufs=-23, says=f'one quick stride of a lean man in wrapped soles and loose cloth, on {surface}')(f)
for s_ in ('stone', 'wood', 'water'): _steps(s_)
@sound(3, lufs=-20, says='a lean man landing after a jump: both feet, his scarves, quills shaken')
def land_rags(i): return mix((rag_stride(i, 'stone', -3, .05, -18), 0, 0), (rag_stride(i + 3, 'stone', -5, .08, -18), .012, -3), (hit(BODY, .12, 3, hp=70, lp=400), .004, -9), (of(CLOTH, i, .24, -3, hp=160, lp=6000, soft=.012), .025, -4), (bristle(i, .1, 0), .045, -11), tail=.4, wet=-19)

@sound(1, lufs=-15, says='they fall together: his knees, then his long side on the stones, the creature under his arm; its quills rattle out and lie down, one last small breath from two mouths')
def fall_mender(i):
    out = ease(rattles(1, 1.5, np.linspace(1.05, .75, 5)), [(0, -3), (.15, 0), (.5, -9), (1.0, -17), (1.5, -34)])
    return mix((of(W.STONE, 3, .16, -4, hp=80, lp=2500), 0, -6), (of(CLOTH, 0, .24, -4, hp=140, lp=5000), .01, -9), (hit(BODY, .3, -3, hp=42, lp=900, drive_=1.6), .30, 0), (of(FLESH, 1, .24, -4, hp=80, lp=3000), .30, -4), (of(CLOTH, 2, .3, -5, hp=130, lp=5000), .31, -4), (sub(.24, 100, 42, .05, .2), .30, -6), (hit(PAT, .2, -1, hp=80, lp=1400), .56, -2), (of(CLAWS, 4, .08, -3, hp=280, lp=5000), .58, -9), (hit(PAT, .16, 1, hp=80, lp=1200), .67, -7), *spray(80, 16, .7, .55, -5, -17), (out, .56, -16), (L(cut(HUFFS, .62, .3), pitch=-3, hp=200, lp=3500, dur=.14, fin=.02, fout=.03, trim=False)[0], .50, -9),
               (breath(.6, .7, 150, 2600), 1.12, -9), tail=.5, wet=-20, secs=2.1)

if __name__ == '__main__': main()
