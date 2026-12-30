"""The metro truck of Danton: a heavy pressed-steel works truck on fat rubber tyres, hauled over broken wet asphalt, with a
transformer and a drum of cable on it. Not one splinter of wood in it (world.py has the wooden wagon), no motor: people pull it.
Rubber's low rumble and grit under it, hollow steel sides, a loaded frame that groans, brakes that take hold.

  . ../audio/env.sh; nice -n 19 $PY truck.py [sound ...]
"""
from kit import *

T = lambda secs: np.arange(int(secs * SR)) / SR

def clip(fsid, start, secs, r=1.0, lo=None, hi=None):
    a = rate(src(fsid, start, start + secs * r + .05), r); return band(a, lo, hi)[:int(secs * SR)]

def humped(a, up=.3, down=1.0):
    u = np.linspace(0, 1, len(a)); return a * np.sin(np.pi * np.interp(u, [0, up, 1], [0, .5, 1])) ** down

def weight(secs=.22, r=.7): return norm(fade(clip(348243, 0, secs, r, 32, 160), .006, secs * .6))

def stretch(fsid, a, b, secs, seed, lo, hi, r=1.0):
    x = looped(rate(src(fsid, a, b), r), secs + 6, 1.2); k = int(rng('stretch', seed).uniform(0, 5) * SR)
    return norm(even(band(x[k:k + int(secs * SR)], lo, hi), .8, .7))

def bed_of(fsid, a, b, secs, seed, lo, hi, r=1.0, size=.45):
    return even(band(grains(rate(src(fsid, a, b), r), secs, size=size, over=4, seed=seed, cents=8), lo, hi), .35, .85)

def soft(fsid, a, b, secs, seed, lo, hi, r=1.0): return norm(even(band(grains(rate(src(fsid, a, b), r), secs, size=.9, over=5, seed=seed, cents=12), lo, hi), .12, .8))

def shaped(a, ts, gs): return a * np.interp(T(len(a) / SR)[:len(a)], ts, gs)

@sound(1, lufs=-26, says='a very heavy steel truck on fat rubber tyres being hauled slowly over broken asphalt: deep rumble, hollow steel sides, grit under the tyres', loops=True)
def truck_loop(i):
    n = 17.2
    # in long soft grains, so that nothing knocks like iron rims or hollow planks: rubber carries it
    steel = soft(481113, .5, 16.0, n, 211, 120, 2600, .8); freight = soft(481112, 13.2, 22.5, n, 212, 120, 2200, .8); table = soft(877756, 4.0, 26.0, n, 219, 90, 2200, .75)
    tyres = soft(637987, 1.0, 50.0, n, 213, 45, 300, .8)
    grit = norm(even(band(grains(src(449931, .1, 1.5), n, size=.2, over=4, seed=214, cents=60), 700, 5000), .05, .8)); m = len(steel)
    x = mix((steel * db(drift(m, 215, .5, 1.5)), 0, -2), (freight * db(drift(m, 216, .35, 2.0)), 0, -4), (table * db(drift(m, 220, .45, 2.0)), 0, -1),
            (tyres * db(drift(m, 217, .6, 1.5)), 0, -5), (grit * db(drift(m, 218, 1.3, 2.5)), 0, -7))
    x = bell(bell(band(x, 48, 5500), 380, -6, .9), 170, -4, .8)
    for at, a, secs, r, g in ((3.2, 6.6, 2.2, .62, -8), (10.4, 9.0, 2.3, .55, -9)):          # the loaded frame, long and low, at odd times
        c = humped(clip(625616, a, secs, r, 60, 900), .45); j = int(at * SR); c = c[:len(x) - j]; x[j:j + len(c)] += norm(c) * np.abs(x).max() * db(g)
    x = even(x, .06, .5)          # more of it, and it turns to wind
    return loop(x, 1.4)

# heavy ones only: a smooth sung one and a windy one went out after the listening (30 December)
GROANS = [(496836, 4.4, 2.1, .50), (192170, 6.95, 1.9, .55), (625616, 9.6, 2.2, .48), (192170, 8.9, 2.1, .50)]

@sound(4, lufs=-23, says='one long low groan of a loaded steel frame')
def truck_creak(i):
    fsid, at, secs, r = GROANS[i]
    return mix((humped(clip(fsid, at, secs, r, 80, 2600), .4, .8), 0, 0), (humped(clip(fsid, at, secs, r * .5, 45, 450), .5), 0, -7), tail=.6, wet=-20)

@sound(1, lufs=-21, says='a heavy steel truck on rubber tyres brought to a halt: old brakes take hold with a low squeal, tyres grind, the load leans and settles')
def truck_stop(i):
    t = np.linspace(0, 1, 100)
    squeal = shaped(clip(192170, 6.6, 1.5, .72, 160, 3200), [0, .12, .9, 1.4, 1.5], [.2, 1, .8, 0, 0])
    roll = band(rate(src(481113, 5.0, 8.0), .84 - .4 * t)[:int(1.5 * SR)], 70, 2500); roll = shaped(roll, [0, .1, .9, 1.5], [.7, 1, .5, 0])
    grit = shaped(rate(src(449931, .1, 1.5), .9 - .3 * t)[:int(1.3 * SR)], [0, .1, .9, 1.3], [.3, 1, .6, 0])
    groan = humped(clip(625616, 9.2, 1.6, .55, 45, 1200), .35)
    return mix((squeal, .05, -3), (roll, 0, 0), (band(grit, 600, 5000), 0, -9), (groan, .7, 0), (fade(weight(.6, .45), .08, .4), 1.1, -12), tail=.9, wet=-17, secs=2.5)

@sound(1, lufs=-21, says='a heavy steel truck set moving: the brake lever lets go, a chain comes taut, the steel frame groans, the tyres begin to roll')
def truck_go(i):
    t = np.linspace(0, 1, 100)
    lever = clip(629323, 0, .7, .85, 150, 6000)
    chain = shaped(band(rate(src(791907, .5, 1.8), .65 + .2 * t)[:int(.7 * SR)], 180, 3200), [0, .1, .5, .7], [.3, 1, .7, 0])
    groan = humped(clip(625616, 8.4, 1.5, .62, 60, 1800), .5)
    roll = band(rate(src(481113, 8.0, 11.0), .45 + .39 * t)[:int(1.8 * SR)], 60, 3000); roll = shaped(roll, [0, .5, 1.3, 1.8], [0, 1, .85, 0])
    return mix((lever, 0, -2), (chain, .22, -6), (groan, .3, -3), (fade(weight(.5, .5), .03, .3), .58, -5), (fade(clip(637987, 25.0, .5, .6, 70, 420), .02, .3), .58, -6), (roll, .6, 0), tail=.9, wet=-17, secs=2.6)

main()
