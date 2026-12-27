"""Sella (soft living matter: puffballs, mushroom flesh, coral, gourds, a skin drum; small breaths of air).

  . ../audio/env.sh; nice -n 19 $PY sella.py [sound ...]

The gesture is a small swell and then a soft pop with a puff of breath behind it. Everything is round, damp and close.
Real recordings lead (mushrooms cut and torn, leather wrung, breath, pillows, flour, drums); only the sub is drawn. What once
buzzed was looped rubber and a blown bottle, what sang like a cartoon was a mouth popped and a water drop: keep them out.
"""
from kit import *
import kit
kit.main, _main = lambda: None, kit.main   # world.py builds its sounds when it is imported: not here
import world as W                          # the ground under everybody's feet
kit.main = _main; S.clear()

FLESH = [(360790, t) for t in (.44, 1.16, 1.74, 2.41)]                                   # a knife through mushrooms: soft, thick
TORN = [(360793, t) for t in (.61, 2.21, 3.93, 5.18, 6.49, 7.73)]                        # mushrooms torn
MOUTH = [(325584, t) for t in (3.55, 5.02, 6.51, 9.26, 11.0, 14.85, 16.47, 18.32, 21.87)]  # lips popped
PUFF, BLOWS = 215850, [(432170, t) for t in (.44, 2.32, 4.46, 5.42, 7.53, 8.38, 9.63, 10.68)]   # small breaths
FLOUR = [(382642, t) for t in (.25, 1.76, 3.48, 5.27)]                                  # a bag of flour set down: thud and dust
PILLOW = [(872227, .08), (388031, .38), (728541, .08)]
CLAY, CLOTHFALL, LEATHER = 847272, 768130, [(719963, t) for t in (.38, 3.36, 6.36, 9.37)]
TAUT = 686709                     # leather gripped and wrung: strain without a pitch
AIR = 720067                      # a long breath blown out
FILLED = 760345                   # a balloon filled by breath
SPORE = [885982, 885980]          # low soft living stir
REEF = 830829                     # tiny clicks of a mycelium
FRAME = [345634, 345632, 345620, 345628]   # frame drums, big soft skins
DJEMBE, BALL = 659911, [(264127, t) for t in (.21, 1.14, 1.97, 2.74)]
CLOTHS = [(768130, 1.14), (847272, .04)]          # heavy cloth let fall, clay dropped
WONDER = 333398                   # a small breath drawn in, wondering
SIGH = 364482
BOTTLE = 447746  # breath over a hollow neck
BRELLA = [(472267, 4.88), (472267, 9.52)]
CELERY = [(382043, t) for t in (2.6, 5.64, 6.29, 7.79)]
LETTUCE = [(382042, t) for t in (2.31, 3.08, 3.50, 5.53)]
COAT = [(658410, t) for t in (1.05, 2.70, 3.78, 5.60, 6.20, 8.25)]                      # a nylon raincoat
BARE = [(51145, t) for t in (.57, 1.46, 2.39, 3.29, 4.18, 5.11, 1.90, 2.84)]            # bare feet
WETBARE = [(338106, t) for t in (2.55, 5.57, 8.16, 9.09, 10.76, 12.45)]

def cut(i, t=0.0, d=None): return src(i, t, t + d if d else None)
def of(pool, k, secs, **kw):
    i, t = pool[k % len(pool)]; return L(cut(i, max(0, t - .01), secs * 1.8 + .1), dur=secs, **kw)[0]
def body(a, pts): return curve(a, pts)
def to(a, n): return pad(a, n)

# ---------------------------------------------------------------- what she is made of
def flesh(k, secs=.12, semis=-3, lp=2600):
    """Thick mushroom flesh giving once."""
    return fade(of(FLESH, k, secs, pitch=semis, hp=110, lp=lp, attack=-3, drive_=1.4), .002, secs * .7)

def pup(k, semis=-5, lp=1800, secs=.09):
    """The pop itself: lips let go, only the first instant of it, before it can sing."""
    return fade(of(MOUTH, k, .06, pitch=semis, hp=140, lp=lp), .001, .032 if secs < .12 else .05)

def breath(k, secs=.2, semis=0, lp=3000, hp=160):
    """A small puff of air."""
    a = cut(PUFF, .01, .3) if k % 3 == 0 else cut(*BLOWS[[1, 2, 5, 0, 7, 3][k % 6]], .32)
    return fade(L(a, pitch=semis, hp=hp, lp=lp, dur=secs, trim=False)[0], .012, secs * .7)

def dust(k, secs=.4, semis=-2, hp=1200, lp=9000):
    """Dry spores let go: the powder of a flour bag, all air, no grains."""
    a = of(FLOUR, k, secs, pitch=semis, hp=hp, lp=lp, attack=-14); return norm(fade(a, .015, secs * .8))

def thud(k, secs=.18, semis=-3, lp=500):
    """Something soft with weight in it."""
    return fade(of(PILLOW, k, secs, pitch=semis, hp=55, lp=lp, drive_=1.7), .002, secs * .6)

def skin(k, secs=.8, semis=0, lp=900):
    """A big slack drum skin."""
    return L(cut(FRAME[k % 4], 0, secs * 2 + .2), pitch=semis, hp=38, lp=lp, dur=secs, fout=secs * .6, drive_=1.8)[0]

def stir(k, secs, semis=0, lp=2200, hp=90):
    """Something alive shifting under its own weight."""
    a = cut(SPORE[k % 2], .9 + .37 * (k % 7), secs * st(semis) + .1); return norm(pad(band(rate(a, st(semis)), hp, lp, 2), int(secs * SR)))

def filling(secs, a=1.3, b=2.9, up=(.55, 1.15), lp=3500):
    """A skin blown full: breath only, opening upwards."""
    r = np.linspace(up[0], up[1], 20); x = cut(AIR, .5 + .3 * a, secs * r.mean() + .15); return norm(pad(band(rate(x, r), 180, lp, 2), int(secs * SR)))

def drawn(secs, k=0, up=(.5, .8), lp=2600):
    """Tough damp fibre under strain: leather wrung slowly, faster as it tightens. No pitch in it, no squeak, no buzz."""
    r = np.linspace(up[0], up[1], 20); x = cut(TAUT, [3.24, 7.4, 1.18, 9.3][k % 4], secs * r.mean() + .2)
    return norm(pad(even(band(rate(x, r), 130, lp, 2), .06, .45), int(secs * SR)))

def hollow(secs, line, k=0, lp=1400, start=1.0):
    """Air going through a great gourd: a breath that opens and closes round a note (240 Hz times `line`), hardly a note itself."""
    r = np.asarray(line, float); n = int(secs * SR); a = pad(cut(AIR, .6 + .35 * k, secs + .1), n)
    a = norm(sweep(a, 240 * r, q=2.2)) + .5 * norm(sweep(a, 560 * r, q=2.5))
    b = norm(pad(rate(looped(cut(BOTTLE, start + .4 * k, 2.6), secs * r.mean() + .3, .5), r), n))
    return norm(band(norm(a) + b * db(-17), 60, lp, 2))

def reef(secs, seed=0, semis=-9, many=14, spread=1.0):
    """A reef heard through water: a few tiny clicks, far apart, dulled. Never a rattle: they thin out."""
    r = rng('reef', seed); a = cut(REEF, 0, 26); at = [.33, 1.61, 2.55, 3.18, 3.67, 1.13]; out = np.zeros(int((secs + .1) * SR))
    for k in range(many):
        t = secs * r.uniform(0, 1) ** spread; g = L(a[int((at[r.integers(6)]) * SR):][:int(.05 * SR)], pitch=semis + r.uniform(-4, 4), hp=350, lp=2600, dur=.02)[0] * db(-r.uniform(0, 14)); j = int(t * SR); g = g[:len(out) - j]; out[j:j + len(g)] += g
    return out / (np.abs(out).max() or 1)

def wonder(secs, semis=1, start=.55, lp=5000):
    """A small breath drawn in: hers."""
    a = rate(cut(WONDER, start, secs * st(semis) + .05), st(semis)); return norm(fade(band(a, 330, lp, 2)[:int(secs * SR)], secs * .3, secs * .3))

def coat(k, secs=.25, semis=-3, lp=3200):
    """Her coat, too big for her: dull heavy raincoat cloth."""
    a = of(COAT, k, secs, pitch=semis, hp=170, lp=lp, attack=-8, trim=False); return norm(a * np.sin(np.pi * np.linspace(0, 1, len(a)) ** .7) ** 1.2)

# ---------------------------------------------------------------- the pod
def _toss(i, own):
    go = .085; s = [0, -1.5, 1, -2.5, .5, -.8, 1.8][i]; n = i if own else i + 4
    snap = of(CELERY, n, .05, pitch=-7 + s if own else -4 + s, hp=260, lp=3000 if own else 5000, attack=2)
    lay = [(coat(n, .16, -3, 2600), .0, -10), (flesh(n, .1, -4 + s, 3000), go, 0), (snap, go, -8 if own else -1), (of(TORN, n, .06, pitch=-6 + s if own else -3 + s, hp=300, lp=3200 if own else 5500), go + .004, -8 if own else -2),
           (breath(n, .2, -3 + s, 2600), go - .012, -4), (thud(n, .13, 1 + s, 420), go, -3), (sub(.1, 130, 78, .03, .08), go, -10)]
    return mix(*lay, tail=.3, wet=-24 if own else -17, stereo=own, secs=.42 if own else .6)

@sound(7, lufs=-22, says='your own throw: a sleeve, a small fibrous snap as a fleshy pod leaves its stalk, a puff of air')
def sella_toss(i): return _toss(i, True)

@sound(5, lufs=-18.5, says='someone else lobbing a soft round pod: a small fibrous snap, a pat of flesh, a puff of air')
def sella_toss_near(i): return _toss(i, False)

@sound(4, lufs=-27, says='a soft light ball turning through the air: a low flutter of air going away')
def sella_pod_fly(i):
    a = L(cut([530078][0], [.10, .93, 1.86, .93][i], .4), pitch=1 + i, hp=130, lp=1500, dur=.3, fin=.05, fout=.2, trim=False)[0]
    return mix((a, 0, 0), (breath(i + 1, .28, -4 + i, 1600), .02, -3), tail=.4, wet=-18, secs=.5)

@sound(5, lufs=-20.5, says='a small damp pod landing on stone and holding on: a soft fat pat, and the flesh settling')
def sella_pod_stick(i):
    s = [0, -2, 1.5, -1, 2.5][i]
    return mix((flesh(i, .1, -2 + s, 4200), 0, 0), (of(TORN, i + 1, .05, pitch=-4 + s, hp=400, lp=5000), 0, -4), (thud(i, .1, 3 + s, 700), 0, -3), (L(cut(CLAY, .03, .3), pitch=5 + s, hp=90, lp=1500, dur=.14)[0], 0, -4), (fade(stir(i, .16, 3, 1800), .03, .1), .05, -10), tail=.35, wet=-19, secs=.5)

@sound(5, lufs=-17, says='a puffball bursting on a person: a fat soft thump on the chest, a pop, a puff of powder')
def sella_pod_hit(i):
    s = [0, -1.5, 1, -2.2, .6][i]
    return mix((thud(i, .2, -3 + s, 900), 0, 0), (flesh(i + 1, .12, -3 + s, 4200), .002, 0), (of(TORN, i, .08, pitch=-4 + s, hp=350, lp=5500, attack=2), 0, -2), (pup(i + 2, -8 + s, 1600, .1), 0, -6), (breath(i, .24, -4 + s, 3500), .01, -4), (dust(i, .35, -2 + s, 1000, 7000), .015, -10), (sub(.16, 115, 55, .035, .13), 0, -5), tail=.4, wet=-20, secs=.7)

@sound(3, lufs=-24, says='a pod grown ripe: its skin creaks tight, then it opens a little with a soft pat and a sigh of dry spores')
def sella_pod_ripe(i):
    s = [0, -1.2, 1.1][i]
    return mix((curve(drawn(.34, i, (.45, .7), 1900), [(0, -16), (.26, 0), (.34, -14)]), 0, -3), (flesh(i, .1, -4 + s, 3600), .28, 2), (pup(i, -6 + s, 2200, .1), .28, -1), (L(cut(479249, 0, .5), pitch=-3 + s, hp=90, lp=600, dur=.2)[0], .28, -2),
               (curve(breath(i + 2, .32, -5 + s, 3200), [(0, -8), (.05, 0), (.32, -16)]), .3, -4), (dust(i, .5, -1 + s, 1300, 9000), .31, -9), tail=.5, wet=-16, secs=.95)

@sound(3, lufs=-15, exact=.45, says='0.45 s: it beats, faster and faster, under a skin that creaks tight while air rushes into it. Get away')
def sella_pod_swell(i):
    n = int(.45 * SR); s = [0, -1, 1][i]; up = lambda a, lo: curve(pad(a, n), [(0, lo), (.38, 0), (.425, 0), (.436, -30), (.45, -50)])
    beats = [(L(cut(FRAME[(k + i) % 2], 0, .5), pitch=5 + 2.5 * k + s, hp=95, lp=900 + 250 * k, dur=.12, fout=.08, drive_=1.6)[0], t, g) for k, (t, g) in enumerate(((0, -9), (.15, -7), (.265, -6), (.35, -5)))]
    pats = [(flesh(k + i, .06, -5 + 2 * k, 2800), t, -7) for k, t in enumerate((0, .15, .265, .35))]
    return mix((up(drawn(.45, i, (.45, 1.15), 3600), -11), 0, 0), (up(filling(.45, 1.4 + i, 0, (.6, 1.5), 5200), -13), 0, -2), (up(hollow(.45, np.linspace(1.0, 2.6, 16), i, 2600), -10), 0, -5), *beats, *pats, secs=.45)

def _pop(i, own=0):
    s = [0, -1.6, 1.2, -2.4, .7][i]
    return mix((pup(i, -7 + s, 2200, .1), 0, -1), (flesh(i, .12, -4 + s, 3600), 0, -1), (breath(i, .26, -3 + s, 4000), .004, 0), (thud(i, .16, -1 + s, 600), 0, -3), (dust(i, .4, -1 + s, 1200, 9000), .02, -11), (sub(.13, 120, 62, .03, .1), 0, -8), tail=.45, wet=-18, secs=.7)

@sound(5, lufs=-18, says='a small puffball popping: a soft round pop and a puff of spores')
def sella_pod_pop(i): return _pop(i)

@sound(4, lufs=-13.5, says='a big ripe puffball bursting: a deep fat skin giving at once, a heavy push of air, a long cloud of spores let go')
def sella_pod_pop_big(i):
    s = [0, -1.4, 1, -2.2][i]
    burst = L(cut(878410, 0, .6), pitch=-7 + s, hp=60, lp=3500, dur=.22, drive_=1.8, attack=3)[0]
    air = curve(of(FLOUR, [0, 3, 1, 3][i], .5, pitch=-6 + s, hp=70, lp=2600, attack=-2, drive_=1.5), [(0, 0), (.5, -8)])
    fall = curve(norm(band(rate(cut(FILLED, 2.0 + .1 * i, 1.0), .7), 900, 7000, 2)), [(0, -10), (.06, 0), (.9, -30)])
    return mix((burst, 0, 0), (pup(i, -13 + s, 1500, .16), 0, -2), (flesh(i, .2, -9 + s, 3000), 0, -3), (air, 0, -1), (L(cut(DJEMBE, .0, .9), pitch=-2 + s, hp=45, lp=700, dur=.4)[0], 0, -2), (breath(i, .4, -9 + s, 3000), .01, -3), (fall, .03, -13), (sub(.34, 105, 42, .05, .28), 0, -1), tail=.8, wet=-15, secs=1.35)

@sound(3, lufs=-18.5, says='the next ripe ones of a whole harvest, each short and round so that they can be counted: a skin giving, a knock of air, hardly a tail')
def sella_pod_pop_run(i):
    s = [0, 3, -2.5][i]
    burst = L(cut(878410, 0, .6), pitch=-4 + s, hp=140, lp=6000, dur=.07, drive_=1.8, attack=4)[0]
    return mix((burst, 0, 0), (pup(i, -9 + s, 2600, .1), 0, 0), (flesh(i, .08, -5 + s, 4500), 0, -1), (of(TORN, i, .05, pitch=-4 + s, hp=400, lp=5500, attack=3), 0, -3), (L(cut(DJEMBE, .0, .9), pitch=1 + s, hp=70, lp=800, dur=.1)[0], 0, -6), (breath(i, .1, -5 + s, 3200), .004, -6), (sub(.09, 120, 60, .02, .07), 0, -10), (dust(i, .3, -1, 1500, 8000), .02, -16), tail=.3, wet=-22, secs=.45)

@sound(3, lufs=-23, says='a pod too old: it shrivels with a dry creak, its last air goes out, and the husk drops in on itself')
def sella_pod_wither(i):
    creak = curve(drawn(.55, i, (.95, .45), 3600), [(0, -10), (.08, 0), (.55, -14)]); bits = [(of(TORN, i + k, .07, pitch=-5 - 2 * k, hp=350, lp=5000), t, g) for k, (t, g) in enumerate(((.05, -3), (.17, -5), (.31, -8)))]
    return mix((creak, 0, 0), *bits, (curve(breath(i + 3, .5, -5, 3000), [(0, -10), (.12, 0), (.5, -20)]), .05, -4), (of(LETTUCE, i, .2, pitch=-8, hp=300, lp=4000), .3, -6), (thud(i, .14, -1, 800), .36, -4), tail=.4, wet=-18, secs=.85)

@sound(4, lufs=-16, says='a pod shot to bits: a crisp fibrous split running through it, brittle coral giving, scraps falling round it, a gasp of powder')
def sella_pod_break(i):
    rip = [(of(TORN, i + k, .13, pitch=-3 - k, hp=300, lp=7500, attack=4), t, g) for k, (t, g) in enumerate(((.03, 0), (.075, 0), (.135, -2), (.21, -4), (.3, -8)))]
    bits = [(of(CELERY, i + k, .07, pitch=-6 + 2 * k, hp=350, lp=6500, attack=4), t, g) for k, (t, g) in enumerate(((.03, 0), (.11, -3), (.18, -6), (.27, -8), (.38, -12)))]
    return mix(*rip, *bits, (of(LETTUCE, i, .3, pitch=-4, hp=300, lp=6000), .04, -1), (flesh(i + 2, .12, -4, 3000), .03, -3), (thud(i + 1, .14, -1, 800), .03, -4), (dust(i + 1, .5, -2, 1000, 8000), .06, -8), tail=.4, wet=-19, secs=.8)

# ---------------------------------------------------------------- her hands
@sound(1, lufs=-18, says='she calls them: a small breath drawn in with wonder, a soft fist closing, a hollow note swelling out over the ground')
def sella_harvest(i):
    return mix((wonder(.34, 2), 0, -6), (L(cut(*LEATHER[1], .3), pitch=2, hp=110, lp=2500, dur=.14)[0], .02, -4), (flesh(1, .12, -6), .02, -3),
               (curve(hollow(.62, np.interp(np.linspace(0, 1, 16), [0, .5, 1], [.6, 1.1, 1.35])), [(0, -20), (.4, 0), (.62, -26)]), .02, 0), (curve(skin(1, .6, 5, 600), [(0, -8), (.05, 0), (.6, -14)]), .02, -4), (curve(stir(3, .5, 0, 1600), [(0, -14), (.35, 0), (.5, -20)]), .05, -6), tail=.7, wet=-14, stereo=True, secs=1.0)

@sound(1, lufs=-25, says='a hand in a leather pouch: the flap, cloth, dry pods settling in it one after another')
def sella_fill(i):
    ls = [(of(FLOUR, k, .09, pitch=3 + k % 3, hp=220, lp=2600, attack=-4), .16 + .17 * k + [.0, .02, -.015, .01, -.02][k], -5 + .5 * k) for k in range(5)]
    return mix((L(cut(*LEATHER[0], .45), pitch=-1, hp=130, lp=3000, dur=.3)[0], 0, -1), (coat(2, .4, -4, 2800), .05, -3), (coat(5, .45, -4, 2600), .55, -5), (curve(drawn(.7, 3, (.5, .6), 2200), [(0, -12), (.3, 0), (.7, -14)]), .25, -9), *ls, tail=.3, wet=-24, stereo=True, secs=1.35)

@sound(1, lufs=-23, says='the pouch is full: its leather flap patted shut')
def sella_full(i):
    return mix((L(cut(*LEATHER[2], .3), pitch=1, hp=140, lp=3400, dur=.14)[0], 0, 0), (thud(0, .1, 3, 800), .005, -4), (of(FLOUR, 2, .1, pitch=2, hp=250, lp=2600, attack=-3), .07, -6), (coat(1, .2, -4, 2600), .03, -5), tail=.3, wet=-22, stereo=True, secs=.45)

# ---------------------------------------------------------------- the mushroom
@sound(1, lufs=-18, exact=.35, says='0.35 s: a hand thrust out of a big sleeve, damp skin drawing tight, a breath in')
def sella_mushroom_cast(i):
    n = int(.35 * SR); up = lambda a, lo: curve(pad(a, n), [(0, lo), (.29, 0), (.325, -4), (.35, -40)])
    return mix((up(drawn(.35, 0, (.55, 1.1), 2200), -14), 0, 0), (up(filling(.35, 1.2, 2, (.5, 1.0), 2600), -14), 0, -3), (coat(3, .24, -3, 2600), 0, -4), (up(hollow(.35, np.linspace(.5, .95, 10)), -16), 0, -4), secs=.35)

@sound(1, lufs=-17, exact=.5, says='0.5 s: thick mushroom flesh pushing up out of the ground, creaking, swelling, faster and faster')
def sella_mushroom_grow(i):
    n = int(.5 * SR); up = lambda a, lo: curve(pad(a, n), [(0, lo), (.44, 0), (.5, -3)])
    return mix((up(drawn(.5, 1, (.4, 1.0), 2400), -12), 0, 0), (up(stir(1, .5, 4, 2600), -8), 0, -3), (up(hollow(.5, np.linspace(.35, .8, 12), 1), -12), 0, -5), (up(filling(.5, 1.5, 2.4, (.4, .9), 2400), -14), 0, -4), *[(flesh(k, .1, -8 + 2 * k, 2000), t, g) for k, (t, g) in enumerate(((.03, -10), (.17, -8), (.29, -6), (.38, -5)))], tail=.2, wet=-24, secs=.5)

@sound(1, lufs=-15, says='the cap stands open: a broad soft fwump of a great skin, spores shaken off it')
def sella_mushroom_up(i):
    return mix((skin(2, .6, 1, 1100), 0, 0), (of(BRELLA, 0, .3, pitch=-5, hp=70, lp=2200), 0, -3), (thud(2, .3, -4, 900), 0, -1), (flesh(0, .2, -9, 2600), 0, -5), (breath(3, .35, -7, 2600), .01, -4), (dust(3, .5, -2, 1000, 7000), .03, -13), (sub(.25, 105, 52, .05, .2), 0, -4), tail=.7, wet=-15, secs=1.0)

@sound(4, lufs=-14, says='a big soft cap takes a weight, sinks, and flings it up: a short press, a stretched skin letting go, a rush of air rising away')
def sella_bounce(i):
    s = [0, -.8, .9, -1.5][i]; n = int(.7 * SR); t = np.linspace(0, 1, 40)
    sink = L(cut(FRAME[i % 2], 0, .8), pitch=1 + s, hp=50, lp=700, dur=.13, fout=.09, drive_=2)[0]                      # the weight goes in
    lift = np.interp(t, [0, .25, 1], [.8, 1.3, 2.3]) * st(s)                                                            # and is flung out
    skin_ = curve(L(rate(cut(FRAME[2 + i % 2], 0, 1.8), lift), hp=70, lp=1300, dur=.42, fout=.25, drive_=1.8)[0], [(0, -16), (.07, 0), (.42, -14)])
    x = [(532881, 2.2), (563013, 3.85), (532881, 14.05), (563013, 3.07)][i]; bed = curve(L(rate(cut(*x, .5), np.linspace(.75, 1.25, 10)), hp=110, lp=2600, dur=.34, fout=.2)[0], [(0, -6), (.06, 0), (.34, -16)])
    air = curve(norm(sweep(pad(cut(AIR, .6 + .4 * i, .75), n), np.interp(np.linspace(0, 1, 24), [0, .45, 1], [320, 1300, 2400]) * st(s), q=1.1)), [(0, -26), (.16, 0), (.3, -4), (.7, -34)])
    flap = coat(i + 1, .3, -2, 3600)
    return mix((sink, 0, -3), (flesh(i, .1, -7 + s, 2000), 0, -5), (thud(i, .1, -2 + s, 500), 0, -4), (skin_, .075, 0), (bed, .07, -1), (curve(drawn(.2, i, (.5, 1.1), 2600), [(0, -14), (.12, 0), (.2, -12)]), .0, -6), (air, .06, 0), (flap, .18, -9), (sub(.16, 80, 52, .05, .12), 0, -7), tail=.5, wet=-18, secs=1.0)

@sound(4, lufs=-20, says='a shot going into a thick soft cap: a dull spongy thwap with fibres giving')
def sella_mushroom_hit(i):
    s = [0, -1.5, 1.2, -2.6][i]
    return mix((thud(i, .16, -3 + s, 1100), 0, 0), (of(TORN, i, .1, pitch=-6 + s, hp=220, lp=4200), 0, -2), (flesh(i, .1, -7 + s, 1800), 0, -4), (of(CLOTHS, i, .14, pitch=-4 + s, hp=90, lp=1800, attack=-3), .002, -3), (breath(i, .2, -5 + s, 2400), .012, -9), tail=.35, wet=-19, secs=.5)

@sound(1, lufs=-15, says='the great mushroom shot down: its flesh tears, the cap flops wet and heavy on the stone, a sigh of spores')
def sella_mushroom_break(i):
    tears = [(of(TORN, k, .16, pitch=-8 + k % 3, hp=180, lp=5500, attack=2), t, g) for k, (t, g) in enumerate(((0, 0), (.06, -1), (.13, -1), (.2, -2), (.29, -4), (.40, -7), (.54, -11)))]
    crumble = [(of(CELERY, k, .06, pitch=-10 + k, hp=250, lp=3800), t, g) for k, (t, g) in enumerate(((.03, -4), (.17, -5), (.36, -8), (.47, -11)))]
    return mix(*tears, *crumble, (of(LETTUCE, 2, .4, pitch=-7, hp=200, lp=4500), .02, 0), (of(LETTUCE, 0, .4, pitch=-9, hp=200, lp=4000), .2, -2), (thud(1, .3, -6, 900), .26, -1), (L(cut(CLAY, .03, .6), pitch=-3, hp=60, lp=2000, dur=.35)[0], .27, -1), (breath(4, .55, -8, 3000), .3, -4), (dust(0, .8, -3, 900, 8000), .28, -8), (sub(.25, 90, 46), .26, -6), tail=.7, wet=-16, secs=1.5)

@sound(1, lufs=-20, says='the mushroom grown old: its stalk creaks and shrivels, the cap slumps in on itself, a soft breath out')
def sella_mushroom_wither(i):
    creak = curve(drawn(.95, 1, (.85, .35), 3200), [(0, -10), (.1, 0), (.45, -3), (.95, -18)]); fibres = [(of(TORN, k, .1, pitch=-8 - k, hp=220, lp=4500), t, g) for k, (t, g) in enumerate(((.08, -3), (.24, -4), (.41, -3), (.56, -5)))]
    return mix((creak, 0, 0), *fibres, (curve(norm(band(rate(cut(SIGH, 1.55, 1.2), np.linspace(.8, .5, 8)), 120, 1500, 2)), [(0, -14), (.3, 0), (1.1, -28)]), .1, -8), (thud(2, .3, -6, 800), .58, 1), (flesh(1, .2, -10, 2200), .58, -2), (of(LETTUCE, 1, .35, pitch=-10, hp=180, lp=3200), .56, -3), (thud(0, .22, -4, 600), .78, -5), (dust(2, .5, -3, 900, 6000), .6, -12), tail=.6, wet=-16, secs=1.5)

# ---------------------------------------------------------------- the seed head
@sound(1, lufs=-13, exact=1.0, says='1.0 s warning: a great soft thing wakes: a deep skin beating faster and faster, thick fibre creaking tight, a huge breath drawn in')
def sella_seed_windup(i):
    n = SR; up = lambda a, lo, cu=.9: curve(pad(a, n), [(0, lo), (.5, lo * .45), (cu, 0), (.955, 0), (.975, -30), (1.0, -50)])
    mouth = up(hollow(1.0, np.interp(np.linspace(0, 1, 30), [0, .5, 1], [1.0, 1.4, 2.4]), 0, 2400), -16); air = up(filling(1.0, .75, 0, (.8, 1.8), 5500), -16)
    fibre = up(drawn(1.0, 0, (.65, 1.2), 3400), -9); throb = up(stir(2, 1.0, 1, 1500, 80), -9)
    beats = [(L(cut(FRAME[k % 2], 0, .9), pitch=8 + 1.6 * k, hp=105, lp=1000 + 150 * k, dur=.17 - .015 * k, fout=.1, drive_=1.2)[0], t, g - 3) for k, (t, g) in enumerate(((0, -8), (.27, -7), (.49, -6), (.67, -4), (.81, -3)))]
    pats = [(flesh(k, .1, -9 + 1.5 * k, 2200), t, -5) for k, t in enumerate((0, .27, .49, .67, .81))]
    return mix((mouth, 0, -8), (air, 0, 0), (fibre, 0, -2), (throb, 0, -6), *beats, *pats, (up(wonder(.6, 1), -6), .33, -9), secs=1.0)

@sound(1, lufs=-13, says='a giant seed head opening over her: a deep soft bloom of skin and air that lifts, petals of wet flesh unfolding, a hollow note let go')
def sella_seed_open(i):
    folds = [(of(BRELLA, k, .25, pitch=-7 + 2 * k, hp=80, lp=2200, attack=-6), t, g) for k, (t, g) in enumerate(((0, 0), (.09, -3), (.19, -6)))]
    lift = curve(norm(band(rate(cut(FILLED, 1.4, 1.6), np.linspace(.75, 1.3, 12)), 180, 4000, 2)), [(0, -14), (.25, 0), (1.3, -28)])
    note = curve(hollow(1.6, np.interp(np.linspace(0, 1, 20), [0, .3, 1], [1.0, 1.5, 1.56]), 1, 2000), [(0, -10), (.2, 0), (1.6, -26)])
    return mix((skin(0, .9, -1, 900), 0, 0), (L(cut(DJEMBE, 0, .9), pitch=-5, hp=40, lp=900, dur=.5)[0], 0, -2), *folds, (pup(2, -14, 1200, .2), 0, -4), (lift, .02, -2), (note, .04, -11), (curve(stir(5, 1.0, 1, 2200), [(0, 0), (1, -20)]), .05, -7), (dust(3, .8, -3, 900, 7500), .06, -14), (sub(.45, 95, 40, .07, .4), 0, -2), tail=1.1, wet=-14, secs=2.1)

@sound(1, lufs=-24, loops=True, says='what holds her up: a slow wide breath through a great gourd, soft living skin moving in it')
def sella_seed_hum(i):
    secs = 14.4; n = int(secs * SR); g = lambda a, size, seed, cents: loop(grains(a, secs + 1.2, size, 4, seed, cents), 1.2)[:n]
    neck = cut(BOTTLE, .9, 4.0); a = g(rate(neck, .62), .7, 1, 5); b = g(rate(neck, .93), .8, 2, 6); air = g(band(rate(cut(AIR, .7, 3.0), .6), 200, 2600, 2), .4, 3, 40); life = g(rate(cut(SPORE[0], 1.0, 5), .7), .5, 4, 30)
    m = min(map(len, (a, b, air, life))); a, b, air, life = [norm(even(x[:m], .3, .9)) for x in (a, b, air, life)]; mv = lambda s, much, hz=.5: db(drift(m, s, hz, much))
    bed = band(a, 60, 900, 2) * mv(11, 2.5) * db(-7) + band(b, 90, 1400, 2) * mv(12, 3) * db(-13) + band(air, 200, 2600, 2) * mv(13, 3, .9) + band(even(life, .08, .9), 70, 700, 2) * mv(14, 2) * db(-10)
    return bed

@sound(1, lufs=-19, says='she comes down: the hollow note sinks, the air goes softly out of the great skin')
def sella_seed_down(i):
    return mix((curve(hollow(1.3, np.linspace(1.0, .45, 16), 1, 1100), [(0, -8), (.12, 0), (1.3, -26)]), 0, 0), (curve(norm(band(rate(cut(FILLED, 1.8, 1.2), np.linspace(1.0, .5, 10)), 180, 2800, 2)), [(0, -8), (.15, 0), (1.3, -26)]), 0, -2), (of(BRELLA, 0, .25, pitch=-6, hp=70, lp=1500, attack=-6), 0, -4), (curve(drawn(1.0, 2, (.7, .4), 1500), [(0, -10), (.2, 0), (1, -24)]), .05, -6), tail=.8, wet=-15, secs=1.6)

@sound(1, lufs=-12, says='the seed head torn down: thick stalks cracking and fibre ripping from end to end, then the whole wet weight of it falling in')
def sella_seed_tear(i):
    rips = [(of(TORN, k, .2, pitch=-6 + k % 3 - .5 * k, hp=200, lp=8000, drive_=1.6, attack=5), t, g) for k, (t, g) in enumerate(((0, 1), (.05, 0), (.11, 1), (.18, 0), (.26, -1), (.36, -3), (.47, -5)))]
    crack = [(of(CELERY, k, .12, pitch=-10 + k, hp=160, lp=6500, attack=5, drive_=1.5), t, g) for k, (t, g) in enumerate(((0, 1), (.07, -1), (.15, -1), (.27, -4), (.40, -7)))]
    leaf = [(of(LETTUCE, k, .45, pitch=-7 + k, hp=200, lp=6500), t, g) for k, (t, g) in enumerate(((0, 0), (.17, -1), (.5, -3)))]
    out = curve(norm(band(rate(cut(AIR, .7, 1.8), np.linspace(1.1, .4, 12)), 120, 2600, 2)), [(0, -10), (.12, 0), (.4, -10), (.8, -34)])
    folds = [(of(PILLOW, k, .35, pitch=-5 - k, hp=50, lp=1100, drive_=1.8), t, g) for k, (t, g) in enumerate(((.42, 1), (.6, -3), (.85, -6)))]
    return mix(*rips, *crack, *leaf, (thud(1, .3, -5, 900), 0, 0), (L(cut(DJEMBE, 0, .6), pitch=-4, hp=55, lp=900, dur=.2)[0], 0, -1), (out, .03, -11), *folds, *[(of(TORN, k + 2, .09, pitch=-7 - k, hp=220, lp=5000), t, g) for k, (t, g) in enumerate(((.62, -3), (.78, -5), (.97, -8), (1.2, -12)))], (of(LETTUCE, 1, .4, pitch=-9, hp=180, lp=4500), .8, -5), (L(cut(CLAY, .03, .7), pitch=-5, hp=60, lp=2000, dur=.4)[0], .42, -1), (dust(1, .9, -3, 900, 8000), .1, -10), (coat(2, .5, -8, 1800), .45, -6), (sub(.35, 100, 40, .05, .28), 0, -3), (sub(.3, 85, 42), .42, -4), tail=1.0, wet=-15, secs=1.9)

@sound(1, lufs=-20, says='a light child set down on stone: a bare foot, a boot, the big coat settling, one last puff')
def sella_seed_land(i):
    return mix((thud(0, .16, 1, 800), 0, 0), (of(BARE, 1, .1, pitch=0, hp=110, lp=3500), 0, -2), (W.shot_of(W.HIKE, 2, .2), .07, -5), (coat(4, .4, -4, 2600), .06, -4), (breath(5, .4, -7, 2200), .02, -5), (dust(1, .4, -2, 900, 6000), .05, -14), tail=.5, wet=-17, secs=.8)

@sound(5, lufs=-27, says='one pod let fall from the seed head: a tiny damp pip and a breath of air')
def sella_rain_pod(i):
    s = [0, 1.5, -1.5, 2.5, -.7][i]
    return mix((pup(i, -4 + s, 1600, .07), 0, -2), (breath(i, .22, -4 + s, 1700), .005, 0), (flesh(i, .06, -2 + s, 1500), 0, -5), tail=.4, wet=-15, secs=.4)

@sound(7, lufs=-16, says='a pod falling from above and bursting: a heavy dry whump, fibres giving, a push of spores')
def sella_rain_pop(i):
    s = [0, -1.2, .8, -2, .5, -.7, 1.3][i]
    return mix((thud(i, .24, -6 + s, 800), 0, 0), (curve(of(FLOUR, i, .3, pitch=-6 + s, hp=70, lp=3000, attack=0, drive_=1.5), [(0, 0), (.3, -8)]), 0, 0), (of(TORN, i, .09, pitch=-7 + s, hp=250, lp=4000), 0, -5), (flesh(i, .1, -9 + s, 1800), 0, -5), (breath(i, .32, -7 + s, 2800), .006, -2), (dust(i, .45, -3 + s, 900, 6500), .02, -9), (sub(.22, 88, 42, .04, .17), 0, -3), tail=.5, wet=-17, secs=.8)

@sound(4, lufs=-19, says='a shot into the great seed head: a taut thick skin struck, a small gasp of air out of it')
def sella_seed_hit(i):
    s = [0, -1.5, 1.4, -2.4][i]
    return mix((skin(i, .3, 9 + s, 1400), 0, 0), (L(cut(878410, 0, .4), pitch=-4 + s, hp=90, lp=2800, dur=.14)[0], 0, -2), (flesh(i, .1, -4 + s, 3000), 0, -4), (breath(i, .22, -3 + s, 2800), .01, -6), tail=.45, wet=-17, secs=.6)

# ---------------------------------------------------------------- herself
@sound(1, lufs=-14.5, says='a small child in a big coat goes down for good: a knee, then all of her weight on the stone, bag and boot after it, the coral on her head crumbling, a puff of spores')
def fall_sella(i):
    crumbs = [(of(CELERY, k, .06, pitch=-7 + k, hp=300, lp=5000, attack=3), t, g) for k, (t, g) in enumerate(((.45, -2), (.50, -4), (.58, -4), (.68, -7), (.80, -10), (.97, -14)))]
    return mix((coat(0, .35, -2, 4200), 0, -4), (thud(1, .16, 0, 1200), .13, -4), (of(BARE, 2, .1, pitch=-1, hp=140, lp=4000), .13, -6),
               (thud(1, .32, -6, 1100), .42, 2), (thud(2, .3, -4, 1300), .425, 1), (L(cut(CLOTHFALL, 1.14, .7), pitch=-2, hp=70, lp=3500, dur=.4)[0], .42, 1), (W.shot_of(BOOT, 1, .2), .47, -4), (coat(3, .5, -3, 4000), .40, -2), (L(cut(*LEATHER[1], .4), pitch=-3, hp=100, lp=3200, dur=.22)[0], .66, -3), (thud(0, .16, -1, 900), .66, -4),
               (of(TORN, 1, .14, pitch=-5, hp=250, lp=5500), .44, -3), *crumbs, (curve(breath(1, .5, -4, 3500), [(0, -8), (.08, 0), (.5, -14)]), .75, -8), (dust(2, .9, -2, 1000, 8000), .7, -9), (sub(.24, 95, 42, .05, .2), .42, -2), tail=.7, wet=-16, secs=1.9)

@sound(3, lufs=-24, says='a coat too big for its child thrown up and falling round her: one dull flap')
def sella_coat(i):
    return mix((coat(i, .34, -3, 2600), 0, 0), (coat(i + 3, .3, -5, 1800), .16, -5), secs=.5)

BOOT = W.HIKE
def _child(i, k, surface='stone'):
    """k 0: the bare foot, a soft small slap of skin. k 1: a boot too big for her, dull rubber."""
    j = [0, 3, 5, 1, 4, 2][i % 6]
    if surface == 'water':
        w = L(cut(*WETBARE[j], .3), pitch=1, hp=250, lp=6000, dur=.2, fin=.003, fout=.15)[0]; f = W.floor_of('thin', 'water', i, k); own = [(a, t, g - 1) for a, t, g in f] + ([(w, 0, -4)] if k == 0 else [])
    elif surface == 'wood': own = [(a, t, g - 5) for a, t, g in W.floor_of('boots', 'wood', i, k)]
    else: own = [(W.grit(i, k, .11, 500, 5200), .004, -7)]
    if k == 0: return own + [(of(BARE, j, .09, pitch=2, hp=150, lp=4200, attack=1), 0, 0 if surface != 'water' else -7), (of(WETBARE, j, .05, pitch=0, hp=700, lp=4500, attack=-3), .002, -13)]
    return own + [(W.lay(W.shot_of(BOOT, i + 1, .2), 0, rate_=1.12, hp=130, lp=2600, dur=.12, attack=-4)[0], 0, 0 if surface != 'water' else -7), (thud(i, .09, 4, 500), 0, -7), (coat(i, .16, -3, 2400), .035, -14)]

def stride(i, surface, second=-3.0, gap=.17, wet=-22):
    out = []; gap += [-.015, .012, -.008, .02, 0, -.02][i % 6]; second += [0, -1.5, 1, -1, 1.5, -2][i % 6]
    for k, (at, g) in enumerate(((0.0, 0.0), (gap, second))):
        one = band(mix(*_child(i, k, surface)), 95, 5200, 2); a = int(.006 * SR); one[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2; out.append((norm(one) * db(g), at))
    return mix(*out, tail=.3, wet=wet, lp=4500)

@sound(6, lufs=-22, says='one stride of a light child on stone: a small bare foot, then a loose rubber boot')
def step_child_stone(i): return stride(i, 'stone')
@sound(6, lufs=-22, says='one stride of a light child on planks: a small bare foot, then a loose rubber boot')
def step_child_wood(i): return stride(i, 'wood')
@sound(6, lufs=-22, says='one stride of a light child in shallow water: a small bare foot, then a loose rubber boot')
def step_child_water(i): return stride(i, 'water')
@sound(3, lufs=-20, says='a light child landing after a jump: a bare foot and a boot together, the coat coming down after')
def land_child(i):
    return mix((stride(i, 'stone', -1, .035), 0, 0), (thud(i, .14, 1, 600), .004, -3), (coat(i + 1, .3, -4, 2600), .05, -6), tail=.4, wet=-20, secs=.6)

if __name__ == '__main__':
    main()
