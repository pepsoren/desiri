"""Lejen: an old heavy six-shot revolver, big calibre, brass and worn steel. The gesture is a hammer drawn back, then one stroke.

  . ../audio/env.sh; nice -n 19 $PY lejen.py [sound ...]

His shot is black powder: a blast that stands for a tenth of a second and is dark, under a short hard crack. No wire, no note, no
slide: that is Ines. What follows it is the hammer coming back, which only he himself hears. His boots are heeled and spurred, and
the spur is always the small thing behind the heel. Spec and lengths: work/sound2/reels/lejen/SPEC.md.
"""
from kit import *
import mender as M                              # builds nothing when it is imported
from mender import cut, sharp, hit, of, W, BODY, CLOTH
S.clear()

# ---- recordings, each looked at and scored first
POWDER = [(34708, t) for t in (4.13, 8.03, 11.43, 14.75, 17.62, 20.15)]             # a .44 cap and ball, six shots: long, dark, dirty
MAGNUM = [(49512, t) for t in (.10, 1.56, 3.12, 4.87, 6.24, 7.92)]                    # a .357 outside
CLOSE = [(683186, .04), (541818, 0.0), (541818, 1.0), (541818, 1.94), (541818, 3.92), (541818, 4.95)]     # revolvers from close by: their cracks
SNUB, TAIL = (645316, 0.0), (683175, .08)                                            # a chest full of low end; a street
HAMMER = [(655751, .31), (655762, 1.86), (111676, .35), (655762, .28), (675956, 4.08), (675956, 9.29), (655762, 1.73), (655751, .08)]      # drawn back, the second click
CLICK = [(111676, .11), (655751, .08), (675956, 1.17), (655762, .15), (675956, 10.48), (675956, 6.29)]                                         # and the first
FRAME = [(675956, 5.83), (675956, 7.98), (675956, 12.31), (675956, 6.29)]              # the weight of the thing in a hand: broad steel round 2-3 kHz. Was 501563, a hollow knock at 500 Hz: heard as bubbles
SEAT = [(675956, 5.83), (881371, 14.29), (675956, 7.98), (881371, 4.96), (675956, 12.31), (881371, 12.58), (881371, 6.46)]    # a round going home
BRASS = [(881371, t) for t in (4.90, 6.22, 12.50, 8.96, 14.20, 6.78, 3.31)]             # and sliding in. 508744 is a stapler, 505698 glass
TURN = [(795318, t) for t in (.67, 2.46, 3.45, 4.41, 5.36)]
HOLSTER = [(239959, .71), (767312, 1.99), (767312, 2.94), (767312, 4.52), (767312, 3.54), (239959, 1.05)]
SPUR = [(480613, t) for t in (2.65, 4.47, 5.33, 3.48, 7.17, 8.26, 9.35, 10.29, 6.25)]  # an old boot with a spur, one foot each
HEEL = [(495474, t) for t in (3.14, 4.36, 6.75, 1.93, 5.56, 2.53, 7.95, 10.34)]
ROWEL = [(737539, 3.58), (737539, 9.03), (737539, 9.90), (737539, 26.63), (400593, 2.32), (400593, 1.79)]
LEATHER = 338213
P = [0, -.9, .6, -1.5, 1.0, -.4, -1.9, .3]

# ---- his gun
def crack(i, g=0, secs=.06, hp=1100, semis=0):
    """The edge of it, 3 ms wide."""
    return (hit(CLOSE[i % 6], secs, semis + P[i % 8], hp=hp, lp=11000, attack=5, drive_=1.8), 0, g)
def powder(i, secs, semis=-1.5, hp=48, lp=7000, points=None):
    """The blast itself, from its first moment: it stands, and then it falls."""
    a = L(cut(POWDER[i % 6][0], POWDER[i % 6][1] - .006, secs * 1.3 + .1), pitch=semis + P[i % 8], hp=hp, lp=lp, dur=secs, fin=.0005, fout=secs * .5, drive_=1.5)[0]
    return curve(a, points or [(0, 0), (.1, 0), (.22, -3), (secs, -15)])
def chest(i, secs=.24, semis=-2, lp=420):
    return hit(SNUB, secs, semis + P[i % 8] * .6, hp=45, lp=lp, drive_=2.2)
def street(i, secs=.8, semis=-2):
    """What is left of it between the houses: real, from .1 s after the blast."""
    f, t = [(TAIL[0], .19), (POWDER[1][0], POWDER[1][1] + .11), (MAGNUM[2][0], MAGNUM[2][1] + .12)][i % 3]
    return L(cut(f, t, secs * 1.3), pitch=semis + P[i % 8], hp=120, lp=[3400, 2600, 3000][i % 3], dur=secs, fin=.02, fout=secs * .7, trim=False)[0]
HEFT = [(693125, .85), (881371, 6.46)]                                                # steel with a hand and a weight behind it: as much under 300 Hz as over 3 kHz
def heft(i, secs=.11, semis=-2): return hit(HEFT[i % 2], secs, semis, hp=90, lp=9000, attack=3, drive_=1.5)
def frame(i, secs=.12, semis=-3, lp=9000):
    return hit(FRAME[i % 4], secs, max(semis, -4), hp=200, lp=max(lp, 7000), drive_=1.5)
def cocked(i, gap=.075, big=0, semis=-1):
    """A hammer drawn back: a click on the way, and the clack as it stays. The second is the one with weight."""
    p = semis + P[(i + 3) % 8] * .5
    return mix((of(CLICK, i, .05, p + 1, hp=500, lp=14000), 0, -4), (of(HAMMER, i, .09, p, hp=280, lp=14000, attack=4), gap, 0), (frame(i, .13, -3 + p), gap, -4 + big), (heft(i, .12, -2 + p), gap, -3 + big))

def clack(i, semis=-3, secs=.15):
    """A big hammer comes to rest at full cock: ONE hard event, no click before it. Click-clack three times in .6 s is a rattle."""
    return mix((of(HAMMER, [4, 0, 5, 2][i % 4], secs, semis, hp=220, lp=12000, attack=5), 0, 0), (heft(i, secs, semis), 0, 0), (heft(i + 1, secs, semis - 2), 0, -4), (frame(i, secs, semis), .001, -3))

def _shot(i, own=True):
    j = (i * 5 + 2) % 6
    dry = [crack(i, 1 if own else 3), crack(i + 3, -4 if own else -2, .04, 2400, 1), (powder(i, .62), 0, 1), (chest(i, .28), .001, -1), (sub(.3, 115, 50, .045, .26), .001, -5),
           (hit(MAGNUM[j], .22, -3 + P[i % 8], hp=160, lp=5200, drive_=1.6), .001, -5), (street(i, .85 if own else .95), .05, -6)]
    if own: dry.append((cocked(i, [.07, .08, .066, .076][i % 4]), .235 + [0, .02, -.012, .03, .008, -.02, .025, .012][i], -8 - i % 3))
    if own: # hundreds of times: another layer leads in each
        lead = [(0, 0, 0), (-2, 2, 0), (1, -2, 2), (-1, 0, -3), (2, 1, -2), (0, -3, 1), (-3, 1, 2), (1, 2, -1)][i]
        for k, g in ((0, lead[0]), (5, lead[1]), (6, lead[2])): dry[k] = (dry[k][0], dry[k][1], dry[k][2] + g)
    y = mix(*dry); y = bell(bell(y, 330, -3.5, .8), 3200, -2.5, .7)
    if own: y = bell(y, 620, -3, .8)
    y = room(y, .6 if own else .6, -19 if own else -18, stereo=own, hi=.4, seed=31 + i)
    return fade(pad(y, int((.98 if own else 1.15) * SR)), 0, .35)
@sound(8, lufs=-13.2, says='his own old big-calibre revolver, one slow heavy shot: a hard short crack on a dark standing black-powder blast, a push in the chest, then the hammer drawn back click-clack')
def lejen_shot(i): return _shot(i)
@sound(6, lufs=-13.4, says='the same heavy revolver fired by somebody close by: crack and dark blast, more street, no handling')
def lejen_shot_near(i): return _shot(i, False)
def far(i, semis=0, n=1):
    """From down the street: a dry far crack, the dark blast smeared between the houses, no even echoes. Little room: it rang like a drum."""
    late = [0, .045 + .004 * (i % 2), .105 - .006 * (i % 3)]
    front = mix(*[(hit(CLOSE[(i + k) % 6], .06, -2 + semis, hp=800, lp=6500), late[k], 1 - k) for k in range(n)], *[(L(cut(431826 if (i + k) % 2 else 541164, .129 if (i + k) % 2 else [.036, 1.028, 1.303][(i + k) % 3], 1.0), pitch=-2 + semis + P[i + k], hp=130, lp=5500, dur=.8, fout=.5)[0], late[k], -k) for k in range(n)],
                *[(powder(i + k, .3, -2 + semis, 100, 2600), late[k] + .008, -5 - k) for k in range(n)], (sub(.2, 95, 55, .04, .17), .008, -15), (street(i, 1.0, -1 + semis), .1, -5), (street(i + 1, .9, -2 + semis), .26 + .03 * (i % 3), -10))
    return fade(pad(room(band(bell(front, 300, -5, .8), 120, None, 2), .8, -18, hi=.4, seed=51 + i, lp=4000), int(1.45 * SR)), 0, .6)
@sound(4, lufs=-14.4, says='that revolver from far down the street: one dark heavy report rolling off between houses')
def lejen_shot_far(i): return far(i)

def _burst(i, own=True):
    """One of six in a second. It is the same gun: the blast stands as in the slow shot and the next one falls into its end. Cut
    shorter it was heard as a ratchet, whatever was in it."""
    k = i % 6
    y = mix(crack(i + 1, [0, 2, -1, 1][i % 4], .055, 1100, 0), crack(i + 4, -5, .035, 2000, 1), (powder(i + 2, .5, [-1, -2.5, 0, -2][i % 4], 48, 7000, [(0, 0), (.08, 0), (.13, -6), (.17, -11), (.28, -17), (.5, -28)]), 0, 2), (chest(i + 1, .18, -1, 480), .001, -1), (sub(.18, 112, 50, .035, .15), .001, -4),
            (hit(MAGNUM[[0, 3, 5, 1, 4, 2, 5, 0][i]], .18, -2 + P[i % 8], hp=160, lp=5600, drive_=1.6), 0, -4), (street(i, .55), .06, -17), *([(of(HAMMER, i, .05, -1, hp=700, lp=8000), .1 + .004 * (i % 4), -17)] if own else []))
    y = bell(bell(y, 330, -3, .8), 3200, -2.5, .7); y = room(y, .45 if own else .7, -22 if own else -18, stereo=own, hi=.35, seed=71 + i); return fade(pad(y, int((.62 if own else .85) * SR)), 0, .3)
@sound(8, lufs=-13.6, says='one of six shots of a revolver fanned with the palm: crack and thump, gone at once')
def lejen_burst(i): return _burst(i)
@sound(6, lufs=-13.8, says='the same fanned revolver shot, by somebody close by')
def lejen_burst_near(i): return _burst(i, False)
@sound(4, lufs=-15.5, says='the same fanned shot from far off: short, dark')
def lejen_burst_far(i): return fade(pad(far(i, .5) * np.exp(-np.maximum(np.arange(int(1.45 * SR)) / SR - .06, 0) * 14), int(1.0 * SR)), 0, .4)

def _all(i, own=True):
    """Three of them in the same breath: each with its own crack, and a street that takes it badly."""
    a = [0, .02 + .003 * (i % 3), .046 - .004 * (i % 2)]; dry = []
    for k, t in enumerate(a): dry += [(crack(i + 2 * k, 0, .06, 1000, -1)[0], t, 3 - .5 * k), (powder(i + 2 * k, .8, -2.5 - k, 46, 6500, [(0, 0), (.14, 0), (.3, -3), (.8, -16)]), t, 1 - k), (chest(i + k, .3, -3 - k), t, -1)]
    dry += [(sub(.5, 98, 40, .06, .42), .002, -3), (hit(BODY, .3, -4, hp=40, lp=700, drive_=2), .004, -4), (street(i, 1.1, -4), .06, -7), (street(i + 1, 1.0, -3), .09, -10)]
    if own: dry += [(cocked(i + k, .055, 0, -2 - k), .27 + .05 * k + .008 * (i % 3), -10 - k) for k in range(3)]
    y = mix(*dry); y = bell(bell(y, 300, -4, .8), 3200, -2.5, .7); y = room(y, .8, -17, stereo=own, hi=.35, seed=91 + i); return fade(pad(y, int((1.25 if own else 1.4) * SR)), 0, .5)
@sound(6, lufs=-11.6, says='three heavy revolvers fired at once by one man: three cracks almost together on one wide dark blast, a deep push, then three hammers drawn back')
def lejen_all(i): return _all(i)
@sound(4, lufs=-11.8, says='the same three revolvers at once, from somebody close by')
def lejen_all_near(i): return _all(i, False)
@sound(3, lufs=-13, says='three revolvers at once from far down the street: one broad dark report that rolls away')
def lejen_all_far(i): return far(i, -1, 3)

@sound(3, lufs=-15, exact=.133, window=.1, says='.13 s: a palm drags the hammer of a big revolver back, click-clack: it comes now')
def lejen_cock(i): return mix((of(CLICK, i + 1, .05, 0, hp=400, lp=14000), 0, -2), (of(HAMMER, i, .07, -2, hp=250, lp=11000, attack=4), .066, -1), (heft(i, .066, -2), .066, 0), (frame(i, .066, -2), .066, -3))
@sound(3, lufs=-25, window=.05, says='a hammer falls on nothing: one tiny dry click of steel')
def lejen_dry(i): return mix((of(HAMMER, [0, 2, 5][i], .07, -2, hp=250, lp=11000, attack=3), 0, 0), (heft(i, .07, -1), 0, -4), secs=.075)

# ---- loading. A gate on the side, three cartridges out of the other hand, one after the other, and the cylinder turned on by hand
# after each; the last push makes it run. The game says when (ui/ears_lejen.gd), for it goes faster with a card.
def turned(i, g=0, semis=-1): return (hit(TURN[i % 5], .05, semis, hp=250, lp=12000, attack=2), g)
def gate(i, semis=-1.5): return mix((hit((722902, 1.44), .11, semis - 1 - .5 * i, hp=170, lp=10000), 0, 0), (heft(i, .11, -1), .001, -4))
def runs(i, secs=.42):
    """The cylinder runs round by itself and comes to rest: a real one, its last clicks wider apart."""
    a = L(cut(795313, [.86, 2.76][i % 2], .3), pitch=-1.5, hp=250, lp=12000, dur=.23, fin=.002, fout=.02)[0]; q = [turned(i + k, -5 - 2 * k)[0] for k in range(3)]
    return mix((a, 0, 0), (q[0], .255, -5), (q[1], .315, -7), (q[2], .395, -8), secs=secs)
@sound(3, lufs=-20, window=.2, says='the loading gate of an old revolver clicks open, brass cartridges shift in a palm')
def lejen_open(i): return mix((gate(i), 0, 0), (L(cut(693125, .3 + .05 * i, .4), pitch=-2, hp=500, lp=10000, dur=.2, fin=.02, fout=.12, trim=False)[0], .07, -7), (hit(CLOTH[i], .16, -3, hp=200, lp=4000, soft=.02), .02, -13))
@sound(6, lufs=-19, window=.1, says='one fat brass cartridge slid into the cylinder and seated, and the cylinder turned on one click')
def lejen_round(i): return mix((of(BRASS, i, .09, -1.5 + P[i] * .6, hp=300, lp=10000, soft=.006), 0, -5), (of(SEAT, i, .1, -1.5 + P[i] * .6, hp=170, lp=10000, attack=3), .042 + .004 * (i % 3), 0), (heft(i, .1, P[i] * .5), .043 + .004 * (i % 3), -2), (turned(i)[0], .125 + .008 * (i % 3), -10))
@sound(2, lufs=-16.5, window=.2, says='the last push: the cylinder runs round, slows and stops, and the gate snaps shut')
def lejen_shut(i): return mix((heft(i, .12, -3), .186, 0), (runs(i, .16), .02, -4), (gate(i + 1, -3), .185, 0), (hit((693125, .85), .13, -3, hp=140, lp=9000), .187, -4))
@sound(2, lufs=-18, window=.3, says='all at once: the cylinder runs round by itself and stops with a click, full')
def lejen_filled(i): return pad(mix((runs(i, .46), .13, 0), (gate(i, -2), .5, 0), (of(HAMMER, i + 4, .1, -2, hp=250, lp=14000, attack=4), .502, -1), (heft(i, .13, -3), .502, 0), secs=.72), int(.72 * SR)) # behind the shot that killed, or nobody hears it
@sound(1, lufs=-22, exact=1.4, window=.4, says='somebody near loads a revolver: the gate, three cartridges one by one, the cylinder run round, shut')
def lejen_load(i): return fade(mix((lejen_open(0), 0, -5), *[(lejen_round(k + 1), t, -1 - k % 2) for k, t in enumerate((.36, .71, 1.04))], (lejen_shut(0), 1.17, 0), secs=1.4), .001, .05)

# ---- his boots
def flap(k, secs, semis=-5, lp=2600, hp=100):
    """Heavy wool moving air: it swells, it has no edge. From its loudest moment on, as `cloth`, it is a whip."""
    a = fade(L(cut(CLOTH[k % 4][0], max(0, CLOTH[k % 4][1] - .08), secs + .2), pitch=semis, hp=hp, lp=lp, dur=secs, fin=.02, fout=secs * .6, trim=False)[0], .11, secs * .5); return norm(curve(a, [(0, -4), (.12, 0), (secs, -8)]))
def cloth(k, secs, semis=-3, hp=120, lp=5000, soft=.03): return hit(CLOTH[k % 4], secs, semis, hp=hp, lp=lp, soft=soft, fout=secs * .6)
def spur(k, secs=.16, semis=-1, hp=2800, lp=13000): return hit(ROWEL[[0, 2, 4, 5, 2, 0, 5, 4][k % 8]], secs, semis + P[k % 8], hp=hp, lp=lp, soft=.002, fout=secs * .8)
def heel(k, secs, p, hp=70, lp=3500): return bell(of(HEEL, k, secs, p, hp=hp, lp=lp, drive_=1.6, soft=.002), 500 * 2 ** (p / 12), -9, .9)       # alone it is a hollow knock: rubber
def tread(i, surface, big=1.0):
    """One foot, slowly: the heel comes down with all of him, the sole after it, and then the spur."""
    p = [-3.5, -4.4, -2.8, -5, -3.2, -4, -5.4, -3][i % 8]; sole = .085 + .012 * (i % 3)
    l = [(of(SPUR, i, .3, -2.5 + P[i % 8] * .5, hp=70, lp=9000, soft=.001, fout=.2, attack=3), 0, 0), (heel(i, .16, p), 0, -5), (W.weight(.16, .62 + .03 * (i % 4)), 0, -9), (of(W.STONE, i + 3, .16, p + 2, hp=120, lp=7000, soft=.001), 0, -5), (W.grit(i % 6, i % 2, .16, 500, 6000, .8), sole, -13),
         (spur(i, .3), .06 + .014 * (i % 4), [-4, -8, -3, -11, -5, -9, -4, -10][i % 8]), (cloth(i, .2, -4, 150, 3000), .02, -17)]
    if surface == 'wood': l = [(a, t, g - (4 if k in (3, 4) else 0)) for k, (a, t, g) in enumerate(l)] + [(of(W.WOOD, i * 2 + 1, .24, -5 + P[i % 8] * .4, hp=80, lp=4200, drive_=1.4), 0, -1)] + ([(M.run(218163, [8.3, 4.0, 13.1][i % 3] + .9, .3, .9, 200, 2000), .06, -13)] if i % 2 == 0 else [])
    if surface == 'water':
        f, t, r = W.SPLASH['heavy'][i % 6]; l = [(band(a, None, 1200), t_, g - 6) for a, t_, g in l[:3]] + [l[5]] + [(L(cut(f, t, .5), rate_=r, hp=130, lp=9000, dur=.36, fin=.004, fout=.25)[0], 0, 2), (L(cut(322391, .29 + .1 * (i % 3), .4), rate_=.85, hp=70, lp=900, dur=.24, fin=.004)[0], 0, -3)]
    y = bell(mix(*l), 2600, -3, .7); return y
def _treads(surface, n):
    def f(i):
        """Two feet of a slow stride, the first with all of him in it (1.34 strides a second: motion/styles.gd LEJEN at the pace of the walk)."""
        gap = .373 + [0, .014, -.01, .02, -.016, .006, -.02, .01][i % 8]; second = tread(i + 5, surface)
        return fade(room(mix((tread(i, surface), 0, 0), (second, gap, -6 + [0, -2, .5, -1, -3, 0, -1.5, 1][i % 8])), .35, -22, hi=.4), .001, .12)
    f.__name__ = f'lejen_tread_{surface}'; sound(n, lufs=-16.5 if surface != 'water' else -17.5, window=.2, says=f'one slow stride of a tall heavy man in heeled boots, the spur after the heel, on {surface}')(f)
for s_, n_ in (('stone', 8), ('wood', 6), ('water', 6)): _treads(s_, n_)
def _strides(surface):
    def f(i):
        out = []
        for k, (at, g) in enumerate(((0, 0), (.235 + [-.02, .012, -.006, .028, 0, -.03][i], -7 + [0, -2, 1, -1, 1.5, -2.5][i]))):
            j = i * 2 + k; l = [(of(SPUR, j + 2, .16, -1.5, hp=120, lp=7000, soft=.002), 0, 0), (heel(j, .12, -1.5 + P[j % 8] * .5, 85, 2600), 0, -5), (of(W.HIKE, j, .13, -2, hp=200, lp=5000, soft=.004), .05, -7), (W.grit(j % 6, k, .14, 500, 5000, .8), .05, -13), (W.weight(.12, .55), 0, -12), (cloth(j, .16, -4, 150, 2600), .01, -16)] if surface != 'water' else [(of(HEEL, j, .12, -1.5 + P[j % 8] * .5, hp=85, lp=2200, soft=.004), 0, 0), (of(SPUR, j + 2, .16, -1, hp=180, lp=3800, soft=.004), 0, -5), (of(W.HIKE, j, .13, -2, hp=200, lp=2600, soft=.008), .05, -8), (cloth(j, .16, -4, 150, 2600), .01, -14)]
            if k == 0 and i % 3 == 0: l.append((spur(i, .1, hp=1500, lp=12000), .05, -20))
            if surface == 'water': l = [(band(a, None, 800), t, q - 5) for a, t, q in l]
            y = mix(*(l + W.floor_of('boots', surface, i, k))); y = band(bell(y, 2100, -5, .8), 70, 6500 if surface == 'water' else 7500, 2)
            if surface == 'wood': y = norm(mix((y, 0, -2), (of(W.WOOD, j * 2 + 1, .2, -3 + P[j % 8] * .4, hp=90, lp=4000), 0, 0)))
            n = int(.006 * SR); y[:n] *= np.linspace(0, 1, n); out.append((norm(y) * db(g), at))
        return mix(*out, tail=.3, wet=-23, lp=6000 if surface == 'water' else 4500)
    f.__name__ = f'step_spurs_{surface}'; sound(6, lufs=-22, says=f'one long unhurried stride of a tall man in heeled boots, hardly a spur, on {surface}')(f)
for s_ in ('stone', 'wood', 'water'): _strides(s_)
@sound(3, lufs=-19, says='a tall man in heeled boots and a long coat lands from a jump, a spur knocks once')
def land_spurs(i):
    boots = mix((heel(i + 1, .18, -4, 60, 2500), 0, -1), (heel(i + 4, .16, -3, 70, 2500), .04 + .01 * i, -4), (band(tread(i + 1, 'stone'), None, 2600), 0, 0), (band(tread(i + 4, 'stone'), None, 2600), .045 + .01 * i, -4), (W.weight(.16, .7), .01, -10))
    return mix((boots, 0, 0), (flap(i, .4, -2, 5000), .08, -8), (spur(i, .25), .14, -14), tail=.25, wet=-24)
@sound(3, lufs=-24, says='a heavy patched wool coat thrown up as he jumps: one dull flap')
def lejen_coat(i): return mix((flap(i, .4, -1, 6500, 260), 0, 0), (flap(i + 1, .32, -3, 5000, 260), .1 + .015 * i, -4))

# ---- the walk
@sound(2, lufs=-14.5, says='he stops running: a heavy heel set down, the coat thrown back, a revolver cocked, and a second heel, harder, with its spur. He is coming')
def lejen_walk(i):
    foot = lambda k: mix((band(tread(k, 'stone'), None, 4200), 0, 0), (heel(k, .2, -5, 55, 1800), 0, -3), (W.weight(.22, .6), 0, -7))
    return mix((foot(2 * i), 0, -3), (spur(2 + i, .28, -2), .07, -13), (flap(i, .4, -4, 3500), .1, -12), (clack(i, -3), .34, -3), (foot(2 - 2 * i), .68, 0), (spur(4 - 2 * i, .34, -2), .75, -11), tail=.45, wet=-20, hi=.5)
@sound(2, lufs=-19, says='the walk is over: the coat falls shut, a last scuff of the boot, the spur')
def lejen_walk_end(i): return mix((flap(i + 1, .55, -3, 4500, 160), 0, 0), (flap(i + 2, .4, -4, 3500, 160), .22, -4), (band(heel(3 + i, .2, -5, 60, 1500), None, 1500), .24, -4), (L(cut(LEATHER, 3.1 + .4 * i, .6), pitch=-3, hp=200, lp=4500, dur=.4, fin=.06, fout=.25, trim=False)[0], .16, -7), (spur(i, .2), .31, -19), tail=.25, wet=-24)

# ---- All hands
@sound(1, lufs=-13.5, exact=.6, window=.3, says='.6 s, heard everywhere: guns out of leather, then three heavy hammers drawn back one after the other, each harder, closer and higher: three guns are up')
def lejen_hands(i):
    lay = [(clack(k, [-5, -3, -1][k], .16), t, g) for k, (t, g) in enumerate(((.045, -3), (.245, -1.5), (.445, 0)))]       # one, two, three: gaps as wide as .6 s allows
    return fade(pad(room(mix(*lay), .3, -17, hi=.5, seed=7), int(.6 * SR)), 0, .025)
@sound(2, lufs=-19, says='two guns go back into leather under the coat, one after the other')
def lejen_hands_end(i): return mix((of(HAMMER, i + 1, .05, -4, hp=300, lp=6500), 0, -7), (hit(HOLSTER[4], .2, -3 - i, hp=100, lp=4500, soft=.004), .05, 0), (hit(HOLSTER[5], .16, -3, hp=120, lp=5000, soft=.004), .24 + .03 * i, -3), (frame(i, .12, -4, 1200), .25 + .03 * i, -8), (cloth(i, .36, -4, 110, 4500), .28, -3), tail=.3, wet=-22)

@sound(1, lufs=-15.5, says='he falls: his knees, then all of a tall man in a heavy coat, the spurs, the big revolver on the stones beside him')
def fall_lejen(i):
    return mix((hit(BODY, .2, 1, hp=55, lp=3000), 0, -3), (heel(1, .14, -2), 0, -8), (spur(0, .2, -2, 1500, 12000), .03, -12), (flap(1, .5, -4), .05, -9), (hit(BODY, .42, -4, hp=38, lp=3000, drive_=1.6), .4, 0), (hit((400188, 6.937), .3, -3, hp=50, lp=2600), .402, -1), (sub(.3, 90, 40), .4, -5), (flap(3, .5, -5), .38, -7), (spur(1, .22, -3, 1500, 12000), .5, -11),
               (hit((107794, .05), .6, -1, hp=200, lp=12000), .72, -3), (frame(0, .2, -3), .72, -4), (hit((755987, 6.847), .4, -1, hp=250, lp=12000), .722, -7), (hit((755987, 2.31), .3, 0, hp=300, lp=12000), .93, -13), tail=.6, wet=-19, secs=1.8)

if __name__ == '__main__': main()
