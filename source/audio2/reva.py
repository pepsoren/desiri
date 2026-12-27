"""Reva (a hand-made bent steel blade that turns through the air, a leather-wrapped palm, and something alive in his arms).

  . ../audio/env.sh; nice -n 19 $PY reva.py [sound ...]

The gesture is one arm of the blade going by: "whup". Thrown it goes whup-whup away, and comes back into the hand with a slap.
"""
from kit import *

SWING, PASS, TOY, LASSO, LOWAIR, ROAR = 840716, 877978, 807248, 719638, 475135, 269049
BEND, UNSHEATHE, CLASH = 556714, 320521, [326846, 326850, 326864, 326853]
SLAPS = [1.115, 2.346, 4.154, 6.44, 9.088, 10.54]      # 574145, a belt on a palm
PATS = [3.159, 4.561, 6.193, 8.347, 6.438, .64]        # 734550, a heavy hand on leather
STRETCH, LEATHER, SQUELCH = 676988, 501013, [(649977, .40), (649968, .13), (649975, .29), (649978, .26)]
HEART, PURR, PURR2, GROWL = 872213, 485373, 508687, 804460
GLOVE = [(164534, .055), (164525, .11), (164531, .11), (164527, .375), (164532, .19)]   # balls caught in a leather glove
STONES = [569509, 569508, 569507, 569506]

def cut(i, t=0.0, d=None): return src(i, t, t + d if d else None)
def peak_of(a): return int(np.argmax(follower(np.abs(a), 1, 30))) / SR
def soft(secs): n = int(secs * SR); return np.sin(np.pi * np.linspace(0, 1, n) ** .8) ** 2

def lay(seq, secs):
    """[(samples, middle in seconds, dB), ...] each laid with its middle at a time."""
    out = np.zeros(int(secs * SR))
    for a, at, g in seq:
        i = int(at * SR) - len(a) // 2; j = max(0, -i); a = norm(a)[j:] * db(g); i = max(0, i); a = a[:max(0, len(out) - i)]; out[i:i + len(a)] += a
    return out

def whup(k, width=.12, semis=0.0, edge=-5):
    """One arm of the blade going by: a shove of air with a dull steel edge in it. No onset: it swells and is gone."""
    r = rng('whup', k); p = semis + r.uniform(-1.2, 1.2); w = soft(width); n = len(w)
    def mid(i, at, pitch, lo, hi):
        need = width * st(pitch) + .02; a = rate(cut(i, max(0, at - need / 2), need), st(pitch)); return norm(band(pad(a, n), lo, hi, 2) * w)
    toy = [.049, .43, .771, 1.049, 1.354, 1.664][k % 6] + .05
    body = mid(TOY, toy, -5 + p, 170, 1500)
    push = mid(ROAR, [.85, 1.25, 1.72, 2.10, 2.60, 3.01, 3.50, 3.97][k % 8], 7 + p, 90, 700)
    cuts = mid(*[(SWING, .155), (PASS, .27), (SWING, .17), (PASS, .30)][k % 4], -5 + p, 700, 6500)
    return norm(body + push * db(-1) + cuts * db(edge))

def steel(i, secs=.5, semis=-6, hp=500, lp=7500):
    """The blade itself, struck or let go: flat steel, clamped by leather at one end, so it dies soon. Not a bell."""
    a = L(cut(CLASH[i % 4], 0, .9), pitch=semis - .7 * (i % 3), hp=hp, lp=lp, dur=secs, decay=secs * 1.1, sustain=5)[0]
    b = L(cut(UNSHEATHE, .07 + .02 * i, 1.0), pitch=semis - 3 + .5 * i, hp=hp, lp=lp, dur=secs, decay=secs * 1.3, trim=False)[0]
    return norm(bell(a + b * db(-5), 3600, -4, .8))

def sinew(i, secs, semis=-6, up=3):
    """Wet cord drawn tight under skin: leather stretching, and the wet of it."""
    a = L(rate(cut(STRETCH, [.05, .52, .30, .62][i % 4], .5), np.array([st(semis), st(semis + up)])), hp=140, lp=5000, dur=secs, fin=secs * .15, trim=False)[0]
    s, t = SQUELCH[i % 4]; b = L(cut(s, t, .4), pitch=semis + 1, hp=150, lp=5000, dur=secs, fin=secs * .15, trim=False)[0]
    c = L(cut(LEATHER, .21 + .08 * (i % 4), .5), pitch=semis + 4, hp=110, lp=2000, dur=secs, fin=secs * .15, trim=False)[0]
    n = int(secs * SR); return norm(pad(a, n) + pad(b, n) + pad(c, n) * db(1))

def alive(secs, seed=0, semis=0.0):
    """What lives in his arms: a rough purr in a chest, with a throat over it. Real animals and a real throat, nothing drawn."""
    n = int(secs * SR); long = secs * st(semis + 3) + .3
    a = pad(rate(cut(PURR2, .6 + .3 * (seed % 3), long), st(semis + 2)), n)
    b = pad(rate(cut(PURR, .4 + .6 * (seed % 4), long), st(semis + 3)), n)
    c = pad(rate(cut(GROWL, .28 + .15 * (seed % 3), min(long, 3.5)), st(semis - 5)), n)
    return norm(drive(norm(even(band(a, 70, 1800, 2), .1)) + norm(band(b, 50, 500, 2)) * db(-3) + norm(even(band(c, 140, 3200, 2), .1)) * db(1), 1.8))

def soften(a, secs): return fade(a, secs, 0)

# ---------------------------------------------------------------- the blade
def _throw(i, own):
    go = .12; r = rng('throw', i, own)
    arm = L(sinew(i, .17, -5, 5), 0, -2, trim=False)
    g, t = GLOVE[i % 5]; palm = L(cut(g, t, .3), go - .01, -5, pitch=-5 + .4 * i, hp=110, lp=2600, dur=.09, drive_=1.8)
    grip = L(cut(702583, [3.36, 3.40, 3.44, 3.38, 3.42][i], .16), go - .05, -13, pitch=-5 + .5 * i, hp=300, lp=4500, trim=False, fin=.01, fout=.08)
    flick = L(cut(SWING, .10, .3), go - .035, -5, pitch=-8 + .7 * (i % 3), hp=250, dur=.22, fin=.02, fout=.13, trim=False)
    heave = rate(cut(LOWAIR, .1, .6), st([4, 5, 3, 6, 4.5][i])); heave = L(heave, go - peak_of(heave) + .035, 1, hp=70, lp=1500, trim=False, fin=.03, fout=.2, drive_=1.6)
    sing = L(steel(i, .3, -8, 350, 6000), go, -7, trim=False, fin=.004)
    air = L(cut(UNSHEATHE, .07 + .03 * i, .4), go - .01, -11, pitch=-4 - .4 * i, hp=4500, dur=.2, fin=.01, fout=.17, trim=False)
    gap = .131 + r.uniform(-.006, .006)       # and away it goes: each arm softer and duller than the last
    away = lay([(band(whup(i * 3 + k, .17, -1 - k * .8, -8), None, [5000, 2600, 1500, 900][k], 2), go + .1 + gap * k, [-1, -5, -8, -13][k]) for k in range(4)], .8)
    if not own: # from outside: hardly any hand, a big blade chopping the open air, slower and lower than at your own ear
        chops = lay([(band(whup(i * 3 + k + 5, .2, -3.5 - k * .6, -4), None, [6500, 5200, 3600, 2200][k], 2), .17 + .158 * k, [0, 0, -3, -7][k]) for k in range(4)], .9)
        return mix((soften(palm[0], .008), palm[1] - .06, -13), (heave[0], heave[1] - .06, -4), (chops, 0, 0), (band(sing[0], 300, 3200), go - .05, -10), (sub(.2, 100, 52, .05, .16), .08, -9),
                   tail=.9, wet=-11, secs=.95)
    return mix(arm, palm, grip, flick, air, heave, sing, (away, 0, 0), (sub(.22, 115, 55, .04, .17), go, -4),
               tail=.5, wet=-20, stereo=True, secs=.9)

@sound(5, lufs=-19, says='your own throw: a wet tendon pulled tight, a bent steel blade leaving a leather palm, whup-whup-whup going away')
def reva_blade_throw(i): return _throw(i, True)

@sound(4, lufs=-18, says='someone else throwing a big spinning steel blade: a short pull, steel let go, air chopped whup-whup')
def reva_blade_throw_near(i): return _throw(i, False)

@sound(3, lufs=-22, says='a spinning blade banking round in the air: two broad soft sweeps, the flat steel groaning under the strain between them')
def reva_blade_turn(i):
    w = lay([(whup(20 + i, .34, -4, -9), .17, -2), (whup(23 + i, .40, -2, -7), .43, 0)], .75)
    flex = L(cut(BEND, [.6, 1.6, 2.6][i], .8), .16, -9, pitch=-7, hp=110, lp=1600, dur=.36, fin=.12, fout=.2, trim=False)
    return mix((w, 0, 0), flex, tail=.8, wet=-14, secs=.95)

@sound(4, lufs=-22, says='the blade coming home: air rushing in, a dull thump into a leather-wrapped palm, the steel choked at once, sinew and leather squeezing shut round it')
def reva_blade_catch(i):
    t = .075; g, a = GLOVE[i]
    come = whup(30 + i, .16, 1, -9); k = np.linspace(0, 1, len(come)); come = norm(come * k ** 1.5)[:int(.1 * SR)]
    return mix(L(come, 0, -2, trim=False, fin=.02, fout=.02),
               L(cut(g, a, .4), t, -2, pitch=-5 - .5 * (i % 2), hp=90, lp=1500, dur=.12, fin=.003, drive_=1.6),
               L(cut(734550, PATS[i], .3), t, 0, pitch=-3 + .5 * (i % 3), hp=90, lp=1100, dur=.16, fin=.003, drive_=1.8),
               (sub(.14, 115, 70, .025, .1), t, -9),
               L(steel(i + 2, .06, -8, 700, 6000), t - .02, -11, trim=False, fin=.012, fout=.025),
               L(sinew(i + 1, .26, -5, -3), t + .06, -4, trim=False), tail=.45, wet=-20, secs=.6)

@sound(4, lufs=-14, says='a heavy spinning blade biting through a body and out again: a chop, wet flesh opening, a dull steel shiver, no bell')
def reva_blade_hit(i):
    t = [.185, 2.749, 4.005, 7.391][i]
    return mix(L(cut(259542, t, .4), 0, 0, pitch=-2 + .5 * i, hp=60, lp=6000, dur=.28, drive_=2, attack=3),
               L(cut([395370, 395373, 395370, 395373][i], [.084, .21, 1.518, .429][i], .3), 0, -2, pitch=-3 - .5 * i, hp=900, dur=.16, attack=4),
               L(src(877025), .002, -3, pitch=-3 - i, hp=150, lp=3500, drive_=2.2),
               L(cut(*[(649977, .40), (649975, .29), (649968, .13), (649978, .40)][i], .35), .05, -6, pitch=-6, hp=180, lp=5000, dur=.25),
               L(whup(40 + i, .13, -1, -3), .06, -7, trim=False),
               L(steel(i, .35, -8), .003, -10, trim=False), (sub(.24, 125, 52, .035, .2), 0, -2), tail=.6, wet=-17, secs=.8)

@sound(4, lufs=-16, says='the thrown blade cracking against stone: stone splitting, a dead flat clank of thick steel, grit falling, the blade shuddering as it is thrown back')
def reva_blade_wall(i):
    buzz = L(cut(BEND, [.6, 1.6, 2.6, 3.4][i], .6), .05, -12, pitch=1, hp=250, lp=3000, dur=.25, fin=.02, fout=.18, trim=False)
    return mix(L(src(STONES[i]), 0, 0, pitch=-3 - .4 * i, hp=90, dur=.7, drive_=2, attack=3),
               L(cut(CLASH[i], 0, .8), 0, -4, pitch=-9 - .8 * i, hp=250, lp=6000, dur=.13, decay=.16, drive_=1.6),
               L(cut(504618, .352, .4), 0, -2, pitch=-1 + .7 * i, hp=90, lp=4000, dur=.2, drive_=2),
               L(cut(522099, .04, .5), .004, -9, pitch=5 + i, hp=1500, dur=.3), buzz,
               (sub(.16, 130, 60, .025, .12), 0, -4),
               L(whup(50 + i, .17, 0, -6), .07, -5, trim=False), L(whup(54 + i, .17, -1, -8), .2, -9, trim=False), tail=.8, wet=-14, secs=.95)

@sound(1, lufs=-24, loops=True, says='a big bent steel blade turning through the air: one long soft rush that swells and sinks, fwoom, fwoom, with a cold edge')
def reva_blade_loop(i):
    # one unbroken rush of real air that only leans in and out: anything that stops between two arms is a helicopter
    n, gap = 16, .4; N = int(n * gap * SR); t = np.arange(N) / SR; secs = n * gap + .6
    air = lambda k, a: norm(even(pad(loop(grains(a, secs, .4, 8, k, 40), .6), N), .06, 1.0))
    raw = np.concatenate([cut(449989, .5, 1.2), cut(449994, .35, .7), rate(cut(LOWAIR, .12, .35), st(3))])
    lean = .5 - .5 * np.cos(2 * np.pi * (t / gap + .1 * drift(N, 3, .5)))
    low, mid = air(5, band(raw, 90, 500, 2)), air(6, band(raw, 400, 2200, 2))
    edge = air(7, band(rate(cut(UNSHEATHE, .1, .9), st(-3)), 5000, 10000, 2))
    return low * db(-6 + 6 * lean) + mid * db(-13 + 9 * lean) + edge * db(-29 + 5 * lean)

# ---------------------------------------------------------------- his arms and legs
@sound(1, lufs=-17, says='a man flung eight metres by his own arms: sinew snapping taut with a thump, wet cloth tearing through the air, a boot planted and skidding on wet stone')
def reva_dash(i):
    snap = L(cut(704771, 2.95, .2), .0, -4, pitch=-5, hp=250, lp=6000, dur=.09, drive_=2)
    launch = L(cut(348243, 0, .4), 0, 1, pitch=-5, hp=60, lp=1400, dur=.2, drive_=2)
    flap = [L(cut(624478, t, .3), .02 + .045 * k, 3 - (k % 2) * 2, pitch=-1 + k, hp=180, dur=.15, fin=.015, fout=.07, trim=False) for k, t in enumerate([4.60, 4.72, 2.30, 2.48])]
    low = rate(cut(LOWAIR, .06, .7), st(3)); low = L(low, .0, 0, hp=60, lp=1200, dur=.36, fin=.01, fout=.15, trim=False)
    tear = L(rate(cut(UNSHEATHE, .07, .5), np.array([.5, .8, .55])), .02, -6, hp=1200, lp=7000, dur=.2, fin=.08, fout=.12, trim=False)
    foot = L(cut(400188, 6.937, .3), .235, -4, hp=60, lp=1600, dur=.16, drive_=2.2)
    skid = L(cut(449931, .3, .6), .27, -7, pitch=-1, hp=250, lp=7000, dur=.3, fin=.01, fout=.2, trim=False)
    return mix(snap, launch, L(sinew(0, .2, -4, 7), 0, 0, trim=False), low, tear, *flap, foot, (sub(.14, 105, 55, .03, .11), .235, -9), skid, L(alive(.35, 1, 4), 0, -8, trim=False, fin=.01, fout=.2),
               (sub(.2, 115, 52, .05, .16), 0, -6), tail=.6, wet=-17, secs=1.0)

@sound(3, lufs=-16, says='a man running full tilt into a stone wall and coming off it: shoulder and palms slapping stone with a deep thump, leather and wet cloth crushed, breath knocked out, grit falling')
def reva_bump(i):
    g, t = GLOVE[i]
    body = L(cut(348243, 0, .4), 0, 0, pitch=-7 - i, hp=50, lp=1200, dur=.2, drive_=2.2, attack=4)
    palm = L(cut(574145, SLAPS[i], .3), .002, -3, pitch=-5 + .6 * i, hp=180, lp=6000, dur=.12, drive_=1.8)
    second = L(cut(g, t, .3), .055, -5, pitch=-6 + .5 * i, hp=90, lp=2400, dur=.12, drive_=1.8)
    cloth = L(cut(624478, [4.60, 2.30, 4.72][i], .3), .01, -4, pitch=-3, hp=150, lp=6000, dur=.15, fin=.005, fout=.09, trim=False)
    stone = L(src(STONES[i]), .004, -9, pitch=-2 - .5 * i, hp=250, lp=7000, dur=.5, drive_=1.5)
    oof = L(cut(717167, 1.89, .5), .07, -8, pitch=-4 - .5 * i, hp=200, lp=3500, dur=.22, fin=.01, fout=.14, trim=False)
    blade = L(steel(i, .16, -9, 400, 5000), .03, -13, trim=False)
    return mix(body, palm, second, cloth, stone, oof, blade, (sub(.2, 110, 48, .03, .16), 0, -2), tail=.5, wet=-17, secs=.75)

def beats(times, wet=-5):
    """A heart: lub, dub, with the wet of the valves, in a chest that small speakers can hear too."""
    out = np.zeros(int((max(t for t, _ in times) + .6) * SR))
    for k, (t, g) in enumerate(times):
        for at, much, p in ((0, 0, 0), (.15, -3, 2)):
            b = mix(L(cut(688735, [1.255, 1.565][at > 0], .2), 0, 0, pitch=2 + p, hp=45, dur=.13, drive_=2.6), L(cut(626405, .16, .2), 0, -3, pitch=-3 + p, hp=70, lp=900, dur=.1, drive_=2),
                    L(cut(*[(649977, .42), (649968, .14)][at > 0], .15), .006, wet, pitch=-5 + p, hp=250, lp=3500, dur=.07))
            i = int((t + at) * SR); b = b[:len(out) - i]; out[i:i + len(b)] += norm(b) * db(g + much)
    return out

@sound(1, lufs=-18, says='his blood set going: two hard wet heartbeats, tendons winding tight, a low throaty growl, and a sharp breath as he runs')
def reva_rush(i):
    cords = [L(sinew(k, .2, -6 + 2 * k, 4), .06 + .14 * k, -5 + k, trim=False) for k in range(3)]
    grow = curve(alive(.8, 2, 1), [(0, -16), (.3, -2), (.5, 0), (.8, -20)])
    gasp = L(cut(717167, 1.89, .6), .46, -3, pitch=-1, hp=250, dur=.42, fin=.02, fout=.25, trim=False)
    air = L(cut(449994, .284, 1.2), .46, -9, hp=180, lp=6000, dur=.55, fin=.12, fout=.35, trim=False)
    return mix((beats([(0, 0), (.33, 0)]), 0, 0), *cords, (grow, .03, -5), gasp, air, tail=.5, wet=-20, secs=1.15)

@sound(1, lufs=-23, says='it lets go of him: one slow wet heartbeat, tendons slackening, a long breath out')
def reva_rush_end(i):
    return mix((beats([(0, 0)]), 0, 0), L(sinew(3, .4, -3, -7), .1, -4, trim=False), L(curve(alive(.6, 3, -1), [(0, -4), (.6, -24)]), .05, -10, trim=False),
               L(cut(615047, 1.72, 1.0), .26, -3, pitch=-2, hp=200, lp=5000, dur=.65, fin=.06, fout=.45, trim=False), tail=.5, wet=-20, secs=1.0)

@sound(1, lufs=-13, exact=.5, says='0.5 s warning of an ultimate: something alive in his arms growls up out of a throat, wet tendons creaking tighter and tighter, all air drawn in, and cut dead')
def reva_unseen_windup(i):
    n = int(.5 * SR); up = lambda a, lo: curve(pad(a, n), [(0, lo * .45), (.12, lo * .5), (.45, 0), (.478, 0), (.488, -45), (.5, -60)])
    growl = up(rate(alive(1.1, 4, 0), np.linspace(.7, 1.7, 12)), -7)
    throat = up(rate(cut(GROWL, .30, 1.0), np.linspace(.6, 1.35, 12)), -8); throat = drive(band(throat, 130, 5000, 2), 2.2)
    cords = up(lay([(sinew(k, .17, -3 + 3 * k, 5), .05 + .11 * k, -2 + k) for k in range(4)], .5), -4); cords = bell(cords, 2300, 6, .8)
    gasp = up(L(cut(717167, .13, .6), hp=250, pitch=-2, dur=.5, fin=.05, trim=False)[0], -12)
    suck = rate(cut(LOWAIR, .1, .6)[::-1], st(4))[-int(.48 * SR):]; suck = up(suck, -12)
    return mix((growl, 0, 0), (throat, 0, -3), (L(sinew(2, .12, 0, 4), 0, 0, hp=250, trim=False)[0], 0, -3), (cords, 0, 3), (gasp, 0, 1), (suck, 0, 2), (fade(sub(.45, 60, 88, .2, 1.4), .15, .01), 0, -7), secs=.5)

@sound(1, lufs=-15, says='he is there again: air clapping shut round him, hard and wet, a throaty growl dropping away, wet cloth and flat steel settling')
def reva_unseen_end(i):
    down = curve(rate(alive(1.2, 0, 3), np.array([1.7, 1.35, 1.2])), [(0, 0), (.14, -3), (.42, -26), (1, -60)]); down = band(down, 160, 3800, 2)
    cloth = [L(cut(624478, t, .3), at, g, pitch=-3, hp=120, lp=6000, dur=.16, fin=.02, fout=.1, trim=False) for t, at, g in ((4.60, .13, -2), (2.30, .25, -5), (6.18, .38, -9))]
    return mix(L(cut(574145, SLAPS[2], .2), 0, 1, pitch=-6, hp=150, dur=.12, drive_=2.2, attack=4), L(cut(504618, .352, .3), 0, -9, pitch=-1, hp=70, lp=2500, dur=.16, drive_=2),
               L(src(626405, .16, .5), 0, 0, pitch=1, hp=55, lp=2500, dur=.24, drive_=2.4), L(cut(649975, .29, .5), .003, 1, pitch=-3, hp=200, dur=.3),
               (down, .01, -1), *cloth, L(steel(1, .11, -13, 180, 1500), .17, -9, trim=False, fin=.004), (sub(.18, 125, 60, .04, .13), 0, -7), tail=.6, wet=-18, secs=1.05)

@sound(1, lufs=-16, says='a slim man falling dead on wet stone with a last breath, and his heavy bent blade dropping flat beside him, rocking quicker and quicker on its edge until it lies still')
def fall_reva(i):
    rock = [L(cut(CLASH[k % 2], 0, .5), t, g, pitch=-11 + .3 * k, hp=180, lp=2000, dur=.12, decay=.16) for k, (t, g) in enumerate([(.42, -3), (.72, -9), (.90, -12), (1.02, -15), (1.10, -18), (1.155, -21)])]
    knock = [L(cut(504618, .352, .3), t, g, pitch=p, hp=110, lp=2600, dur=.12) for t, g, p in ((.42, -2, 0), (.72, -10, 3), (.90, -14, 4), (1.02, -17, 5))]
    return mix(L(cut(568799, .023, .5), 0, 0, pitch=-1, hp=50, lp=3500, dur=.4, drive_=1.8), L(cut(400188, 6.937, .5), .004, 0, pitch=-2, lp=1800, dur=.3, drive_=1.8),
               (sub(.28, 95, 44), 0, -3), L(src(626405, .16, .4), .0, -4, hp=80, lp=2500, dur=.2), L(cut(734550, PATS[3], .4), .14, -5, pitch=-3, hp=90, lp=2000, dur=.25),
               L(sinew(2, .4, -4, -7), .12, -8, trim=False), L(cut(615047, 1.72, 1.0), .2, -9, pitch=-2, hp=220, lp=4000, dur=.7, fin=.06, fout=.5, trim=False), *rock, *knock, tail=.8, wet=-15, secs=1.7)

if __name__ == '__main__':
    main()
