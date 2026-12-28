"""Korda (magnetic tape and its machine: film flicked, creaked and snapped; levers, felt, reels run up and stopped dead).

  . ../audio/env.sh; nice -n 19 $PY korda.py [sound ...]

The gesture is tension on the tape, and then it lets go. The first side is small, clean and even; the far side is the same
recordings worn: slower, torn, and never quite at one speed (worn()). What the spec says of each: work/sound2/reels/korda/SPEC.md.
"""
from kit import *
import kit
kit.main, _main = lambda: None, kit.main   # world.py builds its sounds when it is imported: not here
import world as W
kit.main = _main; S.clear()

# ---- recordings
CARD = [(841390, t) for t in (14.80, 10.37, 15.70, 8.23, 16.71, 7.15, 22.80, 24.36, 27.91, 20.01, 25.06, 18.84)]   # a stiff thin card flicked
RUSTLE = [(811133, .26), (627832, 1.24), (811133, .84), (627832, 2.68), (811133, 1.09), (627832, 2.07), (811133, 3.12), (627832, .84)]  # tape and recorder in the hands
SPOOL = [(635657, t) for t in (6.47, 9.81, 15.54, 17.69, 25.13, 33.06, 46.62)]                                     # a plastic reel put on its hub
THREAD = [(635710, 27.35), (635710, 12.0), (635710, 32.77), (635709, 15.46), (635710, 30.59), (635709, 7.22)]       # tape threaded through the heads
LEVER = [(635671, .33), (635672, 9.39), (635694, .13), (635693, .17), (635679, 26.54), (635671, 29.33), (635672, 13.31), (635693, 27.80)]  # a big deck's lever
KEY = [(627816, 5.52), (627816, 10.28), (627816, 22.82), (627815, .84), (627813, 15.86)]                          # small keys
BREAKER = [(131599, .32), (139970, 1.38), (404049, 0), (451933, 1.62)]
REWIND, BIGREEL, AIRY = 826896, 635671, 635672
RUNOUT = 411981                                                                                                  # film runs off its reel and slaps round
SHEET = [(637762, t) for t in (9.60, 18.68, 14.60, 12.20)]                                                         # a stiff plastic sheet jerked
HITS = [(637760, t) for t in (3.18, 4.28, 5.55, 7.16)]                                                            # and struck
SNAP = [(621939, .06), (621939, 4.25)]                                                                           # a belt snapped flat
ROD = [(734667, t) for t in (4.75, 8.89, 15.10, 11.56)]
TEARS = [(868377, 4.75), (187338, .17), (868377, 2.20), (245198, .02), (868377, 2.76), (223374, .05)]            # tape torn off a roll
PULL = [(454074, 7.86), (454074, 8.02), (454074, 8.36), (454074, 13.48), (454074, 14.15)]                         # tape drawn off a roll
CREAK, FOIL = 522200, 188220                                                                                     # thick plastic, a transparency
FLAPS = [244976, 244977, 244978, 244979, 244980, 244981, 244982]
SHAKE = [(875401, 14.70), (875401, 11.30)]                                                                       # a vinyl cover shaken out
RUFFLE = 338214
FLESH = [(649977, .40), (649975, .29), (649968, .13), (649978, .40)]
CLOTH = [(395370, .084), (395373, .21), (395370, 1.518), (395373, .429)]
STONES = (504618, .352)
SPLIT = [(383862, 11.45), (383862, 6.23), (686167, .64)]
CROWD, MURMUR = 260123, 480756
BODY, BOOTS = (568799, .023), (400188, 6.937)

def cut(i, t=0.0, d=None): return src(i, t, t + d if d else None)
def of(pool, k, secs, **kw):
    i, t = pool[k % len(pool)]; return L(cut(i, max(0, (t or 0) - .008), secs * 2.2 + .12), dur=secs, **kw)[0]
def bed(i, t, secs, r=1.0, hp=200, lp=9000, over=.08, amount=.4):
    """So many seconds of something that runs, at a speed (or a drawn line of speeds)."""
    r = np.asarray(r, float); m = float(r.mean()); n = int(secs * SR); a = cut(i, t, secs * m + .3)
    return norm(pad(even(band(rate(a, r if r.ndim else float(r)), hp, lp, 2), over, amount), n))
def worn(a, seed=0, deep=.12, hz=5):
    """The far side: a tape that no longer runs at one speed. A real thing, dragged and let go at random."""
    k = max(4, int(len(a) / SR * hz) + 2); r = 1 + rng('worn', seed).uniform(-deep, deep, k); return rate(a, np.interp(np.linspace(0, 1, 60), np.linspace(0, 1, k), r))

# ---- what they are made of
def flick(k, secs=.06, semis=5, hp=420, lp=9000, soft=-5):
    """A strip of film flicked off a finger: a bend and a slap, never a click."""
    return of(CARD, k, secs, pitch=semis, hp=hp, lp=lp, attack=soft, fin=.003, fout=secs * .7)
def brush(k, secs=.1, semis=2, hp=700, lp=10000):
    """Tape running over skin."""
    return of(RUSTLE, k, secs, pitch=semis, hp=hp, lp=lp, attack=-9, fin=.008, fout=secs * .7)
def lever(k, secs=.16, semis=0, hp=60, lp=7000, **kw): return of(LEVER, k, secs, pitch=semis, hp=hp, lp=lp, **kw)
def key(k, secs=.09, semis=0, hp=150, lp=7000, **kw): return of(KEY, k, secs, pitch=semis, hp=hp, lp=lp, **kw)
def flap(k, secs=.16, semis=3, hp=200, lp=7000): return L(cut(FLAPS[k % 7]), pitch=semis, hp=hp, lp=lp, dur=secs, fin=.004, fout=secs * .6)[0]
def drawn(k, secs, r=1.0, hp=500, lp=9000):
    """Tape pulled off its reel under a finger."""
    i, t = PULL[k % 5]; r = np.asarray(r, float); return norm(pad(even(band(rate(cut(i, t, secs * float(r.mean()) + .1), r if r.ndim else float(r)), hp, lp, 2), .05, .5), int(secs * SR)))
def creak(k, secs, r=.7, hp=180, lp=4200):
    """Thick film under strain."""
    r = np.asarray(r, float); a = cut(CREAK, [6.1, 6.95, 1.2, .85, 7.6][k % 5], secs * float(r.mean()) + .1); return norm(pad(band(rate(a, r if r.ndim else float(r)), hp, lp, 2), int(secs * SR)))
def stiff(k, secs=.2, semis=-2, **kw):
    """A stiff sheet struck flat."""
    return of(HITS, k, secs, pitch=semis, hp=kw.pop('hp', 90), lp=kw.pop('lp', 8000), **kw)
def rip(k, secs=.16, semis=-4, hp=350, lp=8000, **kw): return of(TEARS, k, secs, pitch=semis, hp=hp, lp=lp, **kw)
def thump(k=0, secs=.18, semis=0, lp=700): return L(cut(BOOTS[0], BOOTS[1], .5), pitch=semis - k % 3, hp=50, lp=lp, dur=secs, drive_=1.8)[0]
def back(i, t, secs, r=.7, hp=150, lp=2600):
    """People in a room, from an old tape, the wrong way round: nobody can make out a word."""
    r = np.asarray(r, float); return norm(pad(band(rate(cut(i, t, secs * float(r.mean()) + .2)[::-1], r if r.ndim else float(r)), hp, lp, 2), int(secs * SR)))
def up(a, secs, lo=-14, top=None, end=None):
    """Louder until `top`, then held off by `end`."""
    top = top or secs * .9; return curve(pad(a, int(secs * SR)), [(0, lo), (top, 0), (end or secs - .012, 0), (secs, -45)])

def raw(i, t, secs, semis=0, hp=150, lp=12000, fin=.004, fout=None, r=None):
    """A recording left as it is but for its speed. Sharpened, driven or laid on stone, all of these stop being tape.
    So does film in a room: a short echo in the file turns it into coins and stones. The game has the room; these stay dry."""
    r = np.asarray(2 ** (semis / 12) if r is None else r, float); a = cut(i, max(0, t), secs * float(r.mean()) + .05)
    return norm(fade(pad(band(rate(a, r if r.ndim else float(r)), hp, lp, 2), int(secs * SR)), fin, fout or secs * .5))
FILM = [(RUFFLE, 20.9), (RUFFLE, 17.1), (RUFFLE, 21.7), (RUFFLE, 13.1), (RUFFLE, 18.0), (RUFFLE, 22.3), (RUFFLE, 9.0), (RUFFLE, 16.7)]   # thin film flapping
def film(k, secs, semis=0, **kw): i, t = FILM[k % 8]; return raw(i, t, secs, semis, **kw)
def slap(k, secs=.14, semis=0, **kw):
    """One turn of loose film."""
    return raw(FLAPS[[2, 6, 3, 1, 0][k % 5]], 0, secs, semis, **{'hp': 160, 'fin': .003, **kw})
def zipped(k, secs, a=.8, b=1.5, **kw): return raw(FOIL, [5.75, 4.35, 6.35][k % 3], secs, r=np.linspace(a, b, 10), **{'hp': 250, 'fout': .012, **kw})
def peel(k, secs, semis=0, **kw): i, t = [TEARS[1], TEARS[2], TEARS[4]][k % 3]; return raw(i, max(0, t - .01), secs, semis, **{'hp': 200, **kw})
def cloth(k, secs, semis=0, **kw): i, t = [TEARS[5], TEARS[3]][k % 2]; return raw(i, max(0, t - .01), secs, semis, **{'hp': 120, 'fin': .001, **kw})
def press(k, secs=.16, semis=0, **kw): i, t = KEY[k % 5]; return raw(i, t - .01, secs, semis, **{'hp': 70, 'fin': .001, **kw})
def throw_(k, secs=.4, semis=0, **kw):
    """The big deck's lever, whole: the push, the clunk and the reels taking it."""
    i, t = [LEVER[4], LEVER[7], LEVER[0]][k % 3]; return raw(i, max(0, t - .01), secs, semis, **{'hp': 45, 'fin': .001, **kw})

# ---------------------------------------------------------------- first side: Thread
def _needle(i, own):
    s = [0, 1.5, -1, 2.2, .7, -1.6, 2.8, .3][i]; k = i if own else i + 5
    run = curve(even(film(k, .17, 3 + s, hp=330, lp=7000 if own else 6000, fin=.02, fout=.09), .01, .55), [(0, -9), (.03, 0), (.17, -20)])
    end = slap(k, .11, 3 + s, hp=300, lp=4500, fin=.012, fout=.08)
    return mix((run, 0, 0), (end, .02, [-10, -7, -12, -8][k % 4]), tail=.06, wet=-45, stereo=own, pre=.006, secs=.2 if own else .32)
@sound(8, lufs=-27, says='your own: a thin strip of film flicked off a fingertip, dry and soft')
def korda_needle(i): return _needle(i, True)
@sound(5, lufs=-22.5, says='someone else flicking thin strips of film off their fingers')
def korda_needle_near(i): return _needle(i, False)

@sound(6, lufs=-22.5, says='the end of a strip of film slapping a coat: small, flat, soft')
def korda_needle_hit(i):
    s = [0, -2, 1.5, -1, 2.5, -3][i]
    return mix((raw(*(CLOTH + [TEARS[5], TEARS[3]])[i], .1, -2 + s, hp=170, lp=6000, fin=.001), 0, 0), (of(FLESH, i, .09, pitch=-1 + s, hp=170, lp=3500), 0, -2), (slap(i, .08, 4 + s, hp=400, lp=8000), 0, -4), tail=.06, wet=-45, secs=.24)
@sound(4, lufs=-25, says='a strip of film slapping stone and sticking')
def korda_needle_wall(i):
    s = [0, -2, 1.5, 3][i]
    return mix((raw(*CARD[[4, 6, 0, 11][i]], .07, 6 + s, hp=900, lp=12000, fin=.001), 0, 0), (L(cut(*STONES, .2), pitch=11 + s, hp=1800, lp=11000, dur=.04)[0], 0, -3), (slap(i + 1, .1, 5 + s, hp=500), 0, -3), tail=.06, wet=-45, secs=.32)
@sound(4, lufs=-22, says='a thin strip fluttering past your ear')
def korda_needle_by(i):
    past = np.concatenate([np.full(8, 1.9 + .1 * i), np.linspace(1.9 + .1 * i, 1.15, 5), np.full(8, 1.1)])
    a = curve(raw(*FILM[i + 2], .3, r=past, hp=500, lp=10000, fin=.02), [(0, -30), (.09, -16), (.155, 0), (.175, -2), (.23, -16), (.3, -34)])
    return mix((a, 0, 0), (curve(zipped(i, .16, 2.2, 1.3, hp=900), [(0, -20), (.06, 0), (.16, -26)]), .1, -9), tail=.06, wet=-45, secs=.36)

def _tie(i, own):
    s = [0, -1.5, 1.2][i]; go = .16
    pull = curve(raw(*PULL[[1, 3, 0][i]], go, r=np.linspace(.9, 2.0, 8), hp=300, fout=.008), [(0, -10), (go - .01, 0), (go, -30)]); turn = curve(film(i + 1, go, r=np.linspace(1.0, 2.2, 8), hp=350, fout=.008), [(0, -10), (go - .01, 0), (go, -30)])
    lay = [(pull, 0, 0), (turn, 0, -4), (slap(i, .12, 1 + s, fin=.001), go, 0), (peel(1, .12, 2 + s, fin=.001), go, -4), (raw(CREAK, 6.1, .24, 2 + s, hp=300, lp=8000, fout=.1), go + .02, -6)]
    if own: lay += [(raw(CREAK, 6.5, .42, r=np.linspace(.8, 1.4, 6), hp=250, lp=8000, fout=.15), go + .06, 0), (curve(raw(*PULL[2], .16, r=np.linspace(1.0, 1.8, 6), hp=300), [(0, -10), (.15, 0), (.16, -30)]), go + .16, -3)]
    return mix(*lay, tail=.06, wet=-45, stereo=own, secs=.8 if own else .5)
@sound(3, lufs=-17.5, says='the fourth: tape runs round them, zzip, and is jerked tight with a snap and a creak')
def korda_tie(i): return _tie(i, False)
@sound(1, lufs=-14.5, says='it is round YOU: tape jerked tight and creaking as you strain')
def korda_tied(i): return _tie(1, True)
@sound(1, lufs=-23, says='the turns of tape go slack and drop off')
def korda_tie_off(i):
    return mix((slap(0, .12, 3), 0, -2), (curve(raw(*FILM[4], .42, r=np.linspace(1.35, .7, 8), hp=280, lp=8000), [(0, -3), (.1, 0), (.42, -26)]), .03, 0), (slap(3, .1, -2, lp=5000), .26, -10), tail=.06, wet=-45, secs=.5)

# ---------------------------------------------------------------- far side: Lash
@sound(3, lufs=-22, exact=.12, says='0.12 s: a stiff strip bent back until it creaks')
def korda_lash_wind(i):
    return mix((up(creak(i, .12, np.linspace(.7, 1.5, 6), 250, 6000), .12, -12, .1), 0, 0), (up(drawn(i + 2, .12, np.linspace(.6, 1.2, 5), 400, 6000), .12, -16, .1), 0, -5), secs=.12)
def _lash(i, own):
    s = [0, -1.3, 1, -2.2][i]; k = i if own else i + 2
    crack = of(SNAP, k, .045, pitch=-4 + s, hp=1300, lp=10000, attack=3, drive_=2)
    rod = of(ROD, k, .09, pitch=-3 + s, hp=250, lp=7000, attack=3, drive_=1.8)
    sheet = of(SHEET, k, .2, pitch=-4 + s, hp=110, lp=6500, attack=2, drive_=1.8)
    flat = stiff(k, .16, -5 + s, lp=5000, attack=3, drive_=2)
    loose = worn(flap(k + 2, .26, -3 + s, 140, 5000), i, .2, 12)
    lay = [(crack, 0, -1), (rod, 0, -1), (sheet, 0, -1), (flat, 0, 0), (loose, .05, -8), (rip(k, .09, -6 + s, 500, 7000), .012, -9), (sub(.16, 118, 48, .03, .13), 0, -2)]
    if not own: lay.append((L(cut(*STONES, .4), pitch=-3 + s, hp=90, lp=2500, dur=.3, drive_=1.6)[0], .003, -3))
    a = mix(*lay, tail=.45 if own else .8, wet=-19 if own else -12, stereo=own, secs=.52 if own else .8)
    return a if own else fade(echo(a, [(.13, -17), (.21, -21)], 1800)[:int(.9 * SR)], 0, .2)
def sharp(a, ahead=.004):
    """The recording from its own loudest moment on: what struck comes first, not what led up to it."""
    return norm(fade(a[max(0, int(np.abs(a).argmax()) - int(ahead * SR)):], .001, .03))
def _lash_other(i):
    s = [0, -1.3, 1, -2.2][i]; k = i + 2
    lay = [(raw(*SNAP[k % 2], .09, -2 + s, hp=250, lp=6500, fin=.001, fout=.05), 0, 3), (of(SHEET, [3, 0, 3, 2][i], .2, pitch=-3 + s, hp=140, lp=8000, attack=2, fout=.12), 0, -5), (slap([0, 2][k % 2], .16, -1 + s, hp=150, fin=.001), 0, 0), (curve(peel(i, .2, -2 + s, fin=.001), [(0, 0), (.04, -3), (.2, -24)]), 0, 1), (worn(film(k, .32, s, hp=250, lp=9000), i, .2, 12), .03, -7)]
    lay = [(sharp(a), t, g) for a, t, g in lay[:4]] + lay[4:]
    return mix(*lay, tail=.06, wet=-45, secs=.45)
@sound(4, lufs=-15.5, says='your own: a stiff black blade of tape whipped flat out of the hand: one hard crack with weight')
def korda_lash(i): return _lash(i, True)
@sound(4, lufs=-16.5, says='someone else lashing out with a stiff blade of tape: a flat heavy crack off the walls')
def korda_lash_near(i): return _lash_other(i)
@sound(4, lufs=-14.5, says='the blade tears a coat and what is under it: crack, a long rip, a wet body')
def korda_lash_hit(i):
    s = [0, -1.5, 1, -2.4][i]
    return mix((slap(i, .1, -2 + s, hp=250, fin=.001), 0, -3), (cloth(i, .32, -4 + s), 0, 1), (raw(*CLOTH[i], .32, -4 + s, hp=140, lp=9000, fin=.001), .004, 0), (of(FLESH, i, .22, pitch=-5 + s, hp=110, lp=5000), .008, 0), (thump(i, .12, -1, 450), 0, -5), tail=.06, wet=-45, secs=.62)
@sound(3, lufs=-18, says='the blade slapping stone flat, grit knocked out, the tape shivering')
def korda_lash_wall(i):
    s = [0, -1.6, 1.3][i]
    return mix((of([SHEET[3], HITS[2], SHEET[0]], i, .15, pitch=-2 + s, hp=170, lp=8000, attack=2), 0, 0), (slap(i, .16, -1 + s), 0, -1), (raw(*SNAP[i % 2], .05, -3 + s, hp=600, lp=9000, fin=.001), 0, -5), (L(cut(*STONES, .4), pitch=2 + s, hp=350, lp=7000, dur=.09)[0], 0, -5), (L(cut(522099, .04, .5), pitch=5 + s, hp=1500, lp=8000, dur=.22)[0], .012, -12), (worn(film(i, .3, -2 + s), i + 5, .2, 12), .04, -7), (sub(.08, 120, 70, .02, .06), 0, -11), tail=.06, wet=-45, secs=.65)
@sound(3, lufs=-19, says='the stiff blade going past your ear: a hard ruffle of plastic')
def korda_lash_by(i):
    b = bed(RUFFLE, [17.5, 4.1, 10.6][i], .4, .8, 250, 7000)
    return mix((curve(b, [(0, -26), (.155, 0), (.2, -3), (.4, -32)]), 0, 0), (flap(i + 3, .22, -1 + i, 150, 5000), .125, 0), (stiff(i, .1, 0, lp=3500, attack=-4), .15, -6), tail=.4, wet=-18, secs=.55)
@sound(2, lufs=-23, says='the tear going on: cloth and skin slowly giving')
def korda_tear(i):
    slow = curve(raw(*TEARS[[5, 3][i]], .5, r=np.linspace(.75, .45, 6), hp=170, lp=6500, fin=.01), [(0, -4), (.06, 0), (.5, -20)])
    return mix((slow, 0, 0), (raw(*CLOTH[[0, 2][i]], .4, r=np.linspace(.7, .45, 6), hp=200, lp=6000, fin=.01), .09, -2), (of(FLESH, i + 2, .2, pitch=-7, hp=150, lp=2500), .06, -11), tail=.06, wet=-45, secs=.7)

# ---------------------------------------------------------------- the tape winds back
@sound(1, lufs=-25, exact=1.4, says='1.4 s: a key goes down and the tape runs back onto its reel, quicker and quicker, film fluttering')
def korda_rewind(i):
    sp = np.concatenate([np.linspace(.45, 1.3, 14), np.linspace(1.3, 1.9, 12)])
    run = curve(bed(REWIND, 36, 1.34, sp, 220, 7000), [(0, -16), (.12, -3), (1.2, 0), (1.31, -2), (1.34, -40)])
    motor = curve(bed(AIRY, 3.2, 1.34, sp * .9, 150, 3000), [(0, -18), (.12, -3), (1.2, 0), (1.34, -40)])
    turns, t = [], .06
    while t < 1.3: turns.append((slap(len(turns), .07, 2 + 3 * t, hp=350, lp=7000), t, -13 + 3 * t)); t += .16 - .085 * t
    return mix((press(0, .12, 1), 0, 0), (run, .03, 0), (motor, .03, -6), *turns, secs=1.4)
@sound(1, lufs=-24, says='the reel caught by its felt and the key springing up: ready')
def korda_rewound(i): return mix((key(2, .1, 1), .0, 0), (of(SPOOL, 5, .08, pitch=1, hp=150, lp=5000, attack=-3), .012, -4), (brush(6, .1, 2), .02, -9), tail=.25, wet=-22, secs=.3)

# ---------------------------------------------------------------- Flip
@sound(1, lufs=-18.5, exact=.2, says='0.2 s: running reels braked dead, and a heavy lever thrown over')
def korda_flip_wind(i):
    run = curve(bed(AIRY, 3.2, .1, np.concatenate([np.full(3, 1.5), np.linspace(1.4, .3, 7)]), 120, 4500), [(0, 0), (.06, 0), (.09, -10), (.1, -40)])
    return mix((fade(run, .004, .003), 0, 0), (curve(raw(*KEY[2], .095, -1, hp=70, fin=.002), [(0, 0), (.06, -6), (.09, -40)]), .104, 2), secs=.2)
@sound(1, lufs=-16, says='the FAR side: a worn tape lurches into play, low, dragging and uneven, as torn strips lash out all round')
def korda_flip_far(i):
    n = 1.1; sp = np.interp(np.linspace(0, 1, 40), [0, .1, .24, .36, .5, .66, .84, 1], [.8, 1.6, 1.0, 1.5, .95, 1.4, 1.05, 1.1])
    reel = curve(bed(REWIND, 36, n, sp, 150, 7000), [(0, -10), (.09, 0), (.75, -4), (1.1, -30)])
    tape = worn(peel(1, .7, r=np.linspace(.95, .6, 6), hp=150), 4, .25, 9)[:int(.8 * SR)]
    return mix((raw(*KEY[4], .3, -1, hp=50, fin=.001), 0, 4), (raw(*LEVER[6], .4, 0, hp=50, fin=.001), .05, 2), (reel, .07, -5), (curve(tape, [(0, 0), (.3, -4), (.8, -30)]), .14, -2), tail=.06, wet=-45, secs=1.3)
@sound(1, lufs=-19, says='the FIRST side: a clean latch, reels running light and even, loose tape gathered in neatly')
def korda_flip_first(i):
    run = curve(bed(REWIND, 38, .6, np.concatenate([np.linspace(1.0, 1.7, 4), np.full(20, 1.7)]), 350, 7000, .05, .9), [(0, -14), (.06, 0), (.3, -4), (.6, -32)])
    return mix((press(0, .14, 3, hp=180), 0, 1), (raw(*KEY[3], .1, 5, hp=300, fin=.001), .07, -5), (run, .08, -8), tail=.06, wet=-45, secs=.75)
# ---------------------------------------------------------------- the Loop
@sound(1, lufs=-17, exact=.3, says='0.3 s: a small machine swung off the hip by its handle, its reels knocking')
def korda_loop_throw(i):
    return mix((curve(film(6, .28, r=np.linspace(.8, 1.5, 6), hp=170, lp=7000, fin=.02), [(0, -12), (.14, 0), (.28, -24)]), .02, 1), (raw(*CLOTH[1], .2, -3, hp=170, lp=5000, fin=.02), .01, -3), (raw(*SPOOL[4], .12, 0, hp=100), .0, 0), (raw(*SPOOL[3], .1, 0, hp=120, lp=7000, fout=.03), .19, -5), secs=.3)
@sound(1, lufs=-16.5, says='a small tape machine landing on stone: a solid plastic case, its reels jolting')
def korda_loop_land(i):
    return mix((of(SPOOL, 3, .14, pitch=-6, hp=80, lp=6000, attack=3, drive_=1.8), 0, 0), (L(cut(*STONES, .4), pitch=0, hp=80, lp=4000, dur=.16, drive_=1.8)[0], 0, -1), (thump(0, .18, 1, 700), 0, 0), (of(BREAKER, 3, .08, pitch=-3, hp=200, lp=4500), .002, -7), (of(SPOOL, 4, .1, pitch=-3, hp=120, lp=5000), .085, -7), (of(SPOOL, 0, .08, pitch=-1, hp=150, lp=5000), .16, -12), (sub(.12, 115, 60, .025, .1), 0, -5), tail=.5, wet=-17, secs=.6)
@sound(1, lufs=-19, exact=.6, says='0.6 s: its reels run up to speed, the tape drawing tighter')
def korda_loop_wind(i):
    run = curve(bed(REWIND, 38, .6, np.linspace(.35, 2.5, 20) , 200, 9000), [(0, -10), (.5, 0), (.57, 0), (.6, -30)])
    turns = [(of(SPOOL, k, .05, pitch=-2 + 1.3 * k, hp=250, lp=6000, attack=-2), t, -9 + 1.2 * k) for k, t in enumerate((.02, .16, .275, .37, .445, .505, .55))]
    return mix((run, 0, 0), (up(creak(4, .6, np.linspace(.5, 1.2, 8), 250, 5000), .6, -16, .56), 0, -6), *turns, secs=.6)
@sound(1, lufs=-16.5, says='its play key goes down, the tape takes hold, and it plays: a clear round start')
def korda_loop_start(i):
    run = curve(bed(REWIND, 26, .7, 1.7, 300, 8000, .05, .9), [(0, -8), (.06, 0), (.7, -26)])
    return mix((lever(4, .16, 1, 90, 7500, attack=3), 0, 0), (key(1, .08, 0), .001, -3), (run, .02, -4), (flap(5, .22, -1, 150, 5000), .01, -4), (thump(1, .16, 1, 600), 0, -3), tail=.6, wet=-15, secs=.85)
def running(secs, seed, parts, top=1.0):
    """Something that runs and runs, with no beat in it: each part [recording, from, seconds, speed, hp, lp, dB, sway dB]."""
    n = int(secs * SR); out = np.zeros(n)
    for k, (i, t, d, r, lo, hi, g, sway) in enumerate(parts):
        a = cut(i, t, d); a = a[::-1] if r < 0 else a; a = rate(band(a, lo, hi, 2), abs(r))
        x = loop(grains(a, secs + 1.2, .9, 6, seed + k, 25), 1.2)[:n]; x = np.tile(x, 3); x = norm(np.tanh(norm(even(even(shape(x, -8), .03, .8), .25, .8)) * 2.2)[n:2 * n]); w = drift(n + SR, seed + 20 + k, .45, sway); u = np.linspace(0, 1, SR); w[:SR] = w[:SR] * u + w[n:] * (1 - u); out += x * db(g + w[:n]) # the sway closes too
    # kit's last high-pass starts from nothing at the first sample: begin where that leaves no step
    def step(k): y = band(np.roll(out, -k), 32, None, 2); return abs(y[0] - y[-1])
    return np.roll(out, -min(range(0, n, n // 80), key=step))
@sound(1, lufs=-36, loops=True, says='a small tape machine playing on: reels running light over felt, film brushing')
def korda_loop_play(i):
    return running(12, 3, [(REWIND, 24, 14, 1.25, 500, 4200, 0, 3), (RUFFLE, 16.6, 5.5, .8, 900, 6000, -7, 4), (AIRY, 2.6, 4.5, 1.9, 700, 3500, -9, 3)])
@sound(1, lufs=-17, exact=.5, says='0.5 s: its reels run down and the key springs up')
def korda_loop_end(i):
    run = curve(bed(REWIND, 38, .4, np.linspace(1.6, .25, 14), 200, 6000), [(0, 0), (.25, -4), (.4, -30)])
    return mix((run, 0, 0), (press(4, .15, 1, hp=90), .345, 4), secs=.5)
@sound(3, lufs=-19, says='a shot into the small machine: its case cracks, the reels jump')
def korda_loop_hit(i):
    s = [0, -1.6, 1.4][i]
    return mix((raw(*SPOOL[[3, 4, 3][i]], .18, 1 + s, hp=90, fin=.001), 0, 0), (raw(*SPLIT[[1, 2, 1][i]], .08, 2 + s, hp=500, lp=9000, fin=.001), 0, -5), (slap(i, .12, 1 + s), .01, -5), (curve(bed(AIRY, 3.3 + .4 * i, .2, np.linspace(.8, 1.5, 6), 250, 6000), [(0, 0), (.2, -26)]), .03, -5), tail=.06, wet=-45, secs=.36)
@sound(1, lufs=-14.5, says='the small machine shot to pieces: the case splits, a reel falls out, its tape runs off in a flutter')
def korda_loop_break(i):
    die = curve(bed(REWIND, 38, .45, np.linspace(2.2, 1.4, 8), 300, 8000), [(0, -6), (.05, 0), (.3, -4), (.45, -30)])
    spill = [(slap([0, 2][k % 2], .13, 3 - k), .22 + [0, .12, .28, .47][k], -5 - 2 * k) for k in range(4)]
    return mix((raw(*KEY[4], .2, 0, hp=80, fin=.001), 0, 3), (raw(*SPOOL[3], .2, 1, hp=90, fin=.001), .002, 0), (raw(*SPLIT[1], .1, 5, hp=900, fin=.001), 0, -7), (raw(*SPOOL[4], .16, 3, hp=120), .1, -1), (die, .12, -6), *spill, (raw(*SPOOL[6], .12, 4, hp=150), .3, -5), tail=.06, wet=-45, secs=1.05)
@sound(2, lufs=-16, says='tape whipping round a body three times, each turn tighter, and holding with a creak')
def korda_caught(i):
    go = .235; zips = [(curve(zipped(2 if k % 2 else 0, .1, 1.0 + .25 * k, 1.6 + .35 * k), [(0, -8), (.08, 0), (.1, -26)]), t, g) for k, (t, g) in enumerate(((0, -4), (.08, -2), (.15, 0)))]
    return mix(*zips, (curve(peel(1, go, r=np.linspace(.9, 1.7, 6), fout=.01), [(0, -8), (go - .01, 0), (go, -30)]), 0, 0), (zipped(2, .07, 2.0, 2.6, fin=.001), go, 1), (peel(1, .16, 3 - i, hp=260, fin=.001), go, 2), (raw(*SNAP[i], .05, 0, hp=400, fin=.001), go, -4), (raw(CREAK, [6.1, 6.5][i], .42, r=np.linspace(1.5, 1.0, 6), hp=350, lp=9000, fout=.15), go + .01, -9), tail=.06, wet=-45, secs=.78)
# ---------------------------------------------------------------- Playback and the echo
@sound(1, lufs=-19, exact=.3, says='0.3 s: a long strip drawn hard off a worn reel, stretching')
def korda_playback_wind(i):
    return mix((up(peel(1, .3, r=np.linspace(.6, 1.35, 8), fout=.01), .3, -9, .27), 0, 0), (up(raw(*PULL[1], .3, r=np.linspace(.6, 1.2, 8), fout=.01), .3, -9, .27), 0, -2), (up(bed(AIRY, 3.3, .3, np.linspace(.5, 1.7, 10), 150, 6000), .3, -12, .27), 0, -6), secs=.3)
@sound(2, lufs=-17.5, says='a long loose strip of tape flung away from the hand, streaming out')
def korda_playback(i):
    return mix((peel(i, .3, 1, fin=.002), 0, -1), (curve(raw(*PULL[[1, 3][i]], .55, r=np.linspace(1.2, 1.7, 6), hp=300, fin=.002), [(0, 0), (.3, -4), (.55, -26)]), 0, 1), (curve(film(i, .5, r=np.linspace(1.6, 1.0, 6), hp=300), [(0, -8), (.12, 0), (.5, -24)]), .02, -4), tail=.06, wet=-45, secs=.62)
@sound(2, lufs=-22, says='a strip of tape slapping flat on stone and sliding off')
def korda_playback_wall(i):
    return mix((slap(i, .2, -3, hp=110, fin=.001), 0, 2), (of([SHEET[3], SHEET[0]], i, .16, pitch=-2, hp=130, lp=9000, attack=1), 0, 0), (slap(i + 2, .14, 0, fin=.001), .002, -3), tail=.06, wet=-45, secs=.4)
@sound(1, lufs=-14.5, says='YOU are on the tape: a record key pressed down close by, a worn reel taking hold and dragging')
def korda_marked(i):
    drag = curve(bed(AIRY, 3.4, .7, np.interp(np.linspace(0, 1, 20), [0, .15, .35, .6, 1], [.25, 1.05, .75, .95, .7]), 130, 3500), [(0, -14), (.12, 0), (.7, -26)])
    return mix((press(0, .11, 1), 0, -2), (raw(*KEY[4], .26, -5, hp=45, fin=.001), .09, 4), (raw(*SPOOL[4], .22, -4, hp=50, fin=.001), .09, 1), (drag, .13, -6), (sub(.09, 100, 62, .02, .07), .09, -9), tail=.06, wet=-45, secs=.85)
@sound(1, lufs=-17, says='an old worn recording starts beside you: a lever, the reel dragging up to speed, somebody murmuring backwards')
def korda_echo_on(i):
    m = curve(worn(back(CROWD, 9.2, 1.05, np.interp(np.linspace(0, 1, 12), [0, .25, .5, 1], [.3, .85, .6, .7]), 180, 3000), 4, .14, 6), [(0, -20), (.3, 0), (.9, -22)])
    drag = curve(bed(AIRY, 3.2, .9, np.interp(np.linspace(0, 1, 16), [0, .2, .4, .6, 1], [.2, 1.0, .65, .85, .7]), 120, 6000), [(0, -10), (.15, 0), (.9, -24)])
    return mix((press(1, .2, -1), 0, 1), (throw_(1, .4, -1), 0, -1), (drag, .05, -2), (m, .06, -5), (worn(film(2, .5, -5), 2, .2, 8), .06, -7), tail=.06, wet=-45, secs=1.1)
@sound(1, lufs=-31, loops=True, says='a worn recording running on in one spot: dull reel, tape brushing, a far room backwards')
def korda_echo_hum(i):
    return running(12, 40, [(REWIND, 24, 14, 1.0, 400, 4500, 0, 4), (CROWD, 2, 18, -1.0, 350, 2600, -8, 5)])
@sound(4, lufs=-17.5, says='a shot into the echo: tight film punched through, a hollow flutter')
def korda_echo_hit(i):
    s = [0, -1.6, 1.3, -2.6][i]; skip = np.interp(np.linspace(0, 1, 16), [0, .2, .35, .5, .7, 1], [1.9, .6, 1.8, .6, 1.5, .7])
    return mix((slap(i, .16, -1 + s, fin=.001), 0, 0), (peel(i, .16, s, fin=.001), 0, 0), (curve(raw(*FILM[i], .32, r=skip * 2 ** (s / 12), hp=250, lp=8000), [(0, 0), (.32, -22)]), .02, 0), (thump(i, .09, 2, 450), 0, -9), tail=.06, wet=-45, secs=.45)
@sound(3, lufs=-16, says='the blow carried along the tape and landing in the marked one: a jerk of tape, then a thud in the chest')
def korda_echo_sent(i):
    s = [0, -1.4, 1.2][i]; go = .06
    return mix((curve(peel(i, go + .01, r=np.linspace(1.1, 2.0, 5), fout=.008), [(0, -10), (go, 0), (go + .01, -30)]), 0, -5), (of(FLESH, i, .22, pitch=-1 + s, hp=110, lp=7000), go, 3), (raw(*CLOTH[i], .14, -2 + s, hp=170, lp=8000, fin=.001), go, 0), (thump(i, .12, s, 500), go, -7), tail=.06, wet=-45, secs=.45)
@sound(1, lufs=-19, says='the recording runs out: the tape end comes off its reel and slaps round, slower, and stops')
def korda_echo_off(i):
    slaps = [(slap([0, 2, 0, 3, 2][k], .15, 1 - .7 * k, hp=200, fin=.002), t, -1.5 * k) for k, t in enumerate((0, .115, .25, .41, .61))]
    run = curve(bed(REWIND, 38, .7, np.linspace(1.4, .3, 12), 250, 5000), [(0, 0), (.4, -5), (.7, -28)])
    return mix(*slaps, (run, 0, -8), (press(0, .12, 0), .74, -4), tail=.06, wet=-45, secs=.9)
# ---------------------------------------------------------------- the guard
@sound(1, lufs=-16, says='soft turns of tape laid round them, snug: three quick wraps and a pat')
def korda_guard(i):
    w = [(curve(film(k + 1, .24, r=np.linspace(.9, 1.5, 5) * (1 + .1 * k), hp=200, fin=.02), [(0, -10), (.11, 0), (.24, -22)]), .12 * k, -2 + k) for k in range(3)]
    p = [(curve(raw(*PULL[[1, 3, 0][k]], .13, r=np.linspace(.8, 1.3, 5), hp=300), [(0, -12), (.1, 0), (.13, -24)]), .12 * k + .02, -5 + k) for k in range(3)]
    return mix(*w, *p, (slap(2, .14, -4, hp=110, lp=6000), .42, 0), (raw(CREAK, 6.1, .3, 0, hp=200, lp=6000), .43, -4), tail=.06, wet=-45, stereo=True, secs=.78)
@sound(3, lufs=-20, says='a blow taken by a thick roll of tape: a dense dull slap')
def korda_guard_hit(i):
    s = [0, -1.5, 1.5][i]
    return mix((slap(i + 1, .13, -3 + s, lp=7000, fin=.001), 0, 0), (raw(CREAK, [12.7, 13.3, 5.6][i], .16, r=np.linspace(1.5, .8, 5) * 2 ** (s / 12), hp=160, lp=6000, fin=.001), 0, 0), (raw(*CARD[[8, 3, 1][i]], .09, -5 + s, hp=90, lp=2500, fin=.001), 0, -5), tail=.06, wet=-45, secs=.32)
@sound(1, lufs=-15, says='the turns of tape snap loose and fall away')
def korda_guard_off(i):
    fall = [(slap([0, 2, 0][k], .14, 3 - k, hp=260), t, g) for k, (t, g) in enumerate(((.3, -5), (.46, -7), (.6, -9)))]
    return mix((peel(1, .34, 1, hp=260, fin=.001), 0, 2), (peel(0, .2, 2, hp=260, fin=.001), .004, 1), (slap(0, .14, 3, hp=260, fin=.001), .0, -2), (curve(film(0, .62, r=np.linspace(1.5, 1.0, 6), hp=350), [(0, -4), (.12, 0), (.62, -24)]), .08, 0), *fall, tail=.06, wet=-45, secs=.8)
# ---------------------------------------------------------------- Last reel
@sound(1, lufs=-12.5, exact=1.5, says='1.5 s warning: great reels running backwards faster and faster under straining tape, cut dead, one hard clank')
def korda_reel_wind(i):
    stop, cue = 1.265, 1.365
    dead = lambda a, lo=-18: curve(pad(a, int(stop * SR) + 480), [(0, lo * .8), (.12, lo * .8), (.75, lo * .5), (1.22, 0), (stop, 0), (stop + .009, -60)])
    motor = bed(REWIND, 24, 1.34, np.geomspace(.7, 2.8, 40), 120, 8000, .1, .9); run = bed(REWIND, 34, 1.34, np.geomspace(.6, 3.0, 40), 250, 9000, .1, .9)
    strain = norm(even(raw(CREAK, 6.0, 1.34, r=np.geomspace(.45, 1.5, 20), hp=180, lp=7000, fout=.01), .08, .7))
    at, ev = 0.0, []
    while at < stop - .02:                                                      # the loose end slapping round with the reel: closer, higher, louder
        ev.append(at); u = at / stop; at += .21 * (.036 / .21) ** (u ** .8) * (1 + .1 * rng('spoke', len(ev)).uniform(-1, 1))
    turns = [(slap([0, 2, 3][k % 3], .13 - .08 * t / stop, -5 + 11 * t / stop, hp=200, lp=6000 + 3000 * t / stop, fin=.002), t, -11 + 9 * t / stop) for k, t in enumerate(ev)]
    turns = [(a[:max(400, int((stop - t) * SR))], t, g) for a, t, g in turns]
    clank = lambda a: curve(a, [(0, 0), (.08, -9), (.13, -40)])
    return mix((dead(motor, -13), 0, 0), (dead(run, -13), 0, 2), (dead(strain, -20), 0, -7), *turns, (raw(*KEY[4], .2, -1, hp=60, fin=.004), 0, -9),
               (clank(raw(*KEY[4], .135, -1, hp=55, fin=.001, fout=.02)), cue, 13), (clank(raw(*SPOOL[4], .135, -1, hp=60, fin=.001, fout=.02)), cue, 11), secs=1.5)
@sound(1, lufs=-11.5, says='a whole day let go at once: a great lever, a wall of torn tape thrown up and over, a low blow, a falling house dragged backwards')
def korda_reel_open(i):
    n = 1.8; sp = np.interp(np.linspace(0, 1, 30), [0, .08, .25, .45, .7, 1], [2.2, .9, 1.3, .9, 1.0, .75]); hold = lambda a, n: curve(a, [(0, 0), (n * .5, -3), (n * .8, -11), (n, -34)])
    pull = hold(raw(*TEARS[1], .9, r=np.linspace(1.0, .7, 8), hp=130, fin=.001), .9); second = hold(raw(*TEARS[2], .7, r=np.linspace(.95, .7, 8), hp=150, fin=.001), .7)
    long = hold(raw(*PULL[3], 1.3, r=np.linspace(1.3, .8, 8), hp=200, fin=.004), 1.3)
    crowd = curve(back(487142, 3.0, 1.9, np.linspace(1.1, .7, 10), 200, 4500), [(0, -14), (.2, 0), (1.2, -3), (1.9, -30)])
    reel = hold(bed(REWIND, 38, n, sp, 120, 8000), n)
    return mix((raw(*KEY[4], .3, -2, hp=40, fin=.001), 0, 6), (raw(*LEVER[6], .5, -1, hp=40, fin=.001), .003, 4), (pull, 0, 3), (second, .16, 0), (long, .05, 1), (crowd, .06, -3), (reel, .02, 3), (sub(.18, 80, 48, .05, .14), 0, -8), tail=.06, wet=-45, secs=1.95)
# what is on the tape: a home coming down round whoever recorded it. No people on it. The man is only what Korda hears in it, so he has a file
# of his own (korda_reel_man), and the game plays it to those who stand inside the dome. Both begin with the dome and run beside each other:
# seconds of      hello      name lost     leaving      crumbling    we should have  cut
REEL = dict(hello=.55, name=2.02, leaving=2.72, crumbling=5.12, known=6.55, end=7.62)
HOUSE, TIMBER, SHOP, PIPES, GIRDER, WINDOW, PLATES, SPOONS, BOOM = 487142, 675900, 721600, 51097, 543675, 648134, 329557, 51117, 719865
def tired(a, deep=.03, seed=9, lp=5200):
    """Played back from an old tape: the pitch sways, the top is worn off."""
    k = int(len(a) / SR * 2.2) + 3; r = 1 + rng('tired', seed).uniform(-deep, deep, k); return band(rate(a, np.interp(np.linspace(0, 1, 200), np.linspace(0, 1, k), r)), 70, lp, 2)
@sound(1, lufs=-22.5, loops=True, says='8.4 s: a home coming down on an old tape: plates shaking, pipes and girders groaning, a wall and the windows going, worse and worse until it is cut')
def korda_reel_play(i):
    n = 8.4; R = REEL
    low = curve(running(n, 81, [(HOUSE, .2, 5.5, .62, 55, 700, 0, 4), (TIMBER, .3, 4, .7, 90, 1600, -5, 5)]), [(0, -9), (1.5, -7), (4.5, -3), (7.4, 0), (R['end'], -1), (R['end'] + .06, -30), (n, -40)])
    shake = lambda t, s, g0: (curve(raw(SPOONS, t, s, hp=350, lp=6500, fin=.15, fout=.5), [(0, -8), (s * .5, 0), (s, -12)]), 0, g0)
    ev = [(low, 0, 1), (*shake(2.0, 1.9, 0)[:1], .05, -9), (raw(PLATES, 4.6, 1.6, hp=300, lp=6500, fin=.1, fout=.5), 3.0, -9), (raw(SPOONS, 3.4, 1.7, -2, hp=300, lp=6000, fin=.1, fout=.4), 5.5, -9),
          (raw(PIPES, .8, 2.2, -2, hp=90, lp=3000, fin=.3, fout=.8), .1, -5), (raw(GIRDER, 0, 1.6, -3, hp=90, lp=3500, fin=.12, fout=.8), 3.7, -6), (raw(PIPES, 3.9, 1.8, -3, hp=80, lp=3000, fin=.2, fout=.6), 5.9, -4),
          # the crash that takes the name
          (raw(HOUSE, 1.05, 1.5, -1, hp=60, lp=7500, fin=.02, fout=.9), R['name'] - .06, 5), (raw(WINDOW, 0, .9, -1, hp=500, lp=7500, fin=.002, fout=.7), R['name'] + .05, 0), (raw(BOOM, 1.05, 1.2, 0, hp=40, lp=400, fin=.03, fout=.8), R['name'], 1),
          # worse: something upstairs, then a wall between his sentences
          (raw(TIMBER, 1.0, 1.3, -2, hp=90, lp=5500, fin=.05, fout=.8), 3.55, -4), (raw(HOUSE, 3.2, 1.3, 0, hp=70, lp=6500, fin=.03, fout=.8), R['crumbling'] - .32, 1), (raw(SHOP, 1.6, 1.2, -1, hp=80, lp=6500, fin=.05, fout=.7), 6.05, -3),
          # and the end of it, cut by the lever
          (curve(raw(HOUSE, 5.0, 1.0, -2, hp=50, lp=8000, fin=.01, fout=.05), [(0, -12), (.55, 0), (1, 0)]), R['end'] - .62, 5), (raw(WINDOW, 0, .5, 0, hp=500, lp=8000, fin=.002, fout=.1), R['end'] - .24, 1), (raw(BOOM, 1.05, .5, 1, hp=40, lp=400, fin=.02, fout=.05), R['end'] - .3, 3)]
    a = tired(pad(mix(*ev, secs=n), int(n * SR)), .022); a = pad(a, int(n * SR)); return curve(even(a, .35, .45), [(0, -14), (.12, 0), (R['end'], 0), (R['end'] + .03, -26), (7.9, -34), (n, -60)])
MAN = os.environ.get('MAN', '1')                                                # which of the three voices in voice/
CUTS = {'1': ((0, 1.50), (3.50, 5.68), (7.46, 8.68), (9.10, 9.93)), '2': ((0, 1.58), (3.43, 5.82), (7.47, 8.81), (9.15, 10.02)), '3': ((0, 1.45), (3.54, 5.92), (7.67, 9.08), (9.39, 10.22))}
OLD = float(os.environ.get('OLD', '1'))                                          # how old the machine he comes out of is: 0 none, 1 as voice 2 came, 2 worse
def voice_file(n): return np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', os.path.join(HERE, 'voice', f'tape-man-{n}.mp3'), '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout, np.float32).astype(float)
def machine(x, old):
    """Voice 2 came out thin and boxy like a small old player, and the designer wants voice 1 to sound like that: the balance of 2 laid over it, a worn small speaker, drive and hiss."""
    from scipy.signal import welch, firwin2, fftconvolve
    spec = lambda v: welch(v, SR, nperseg=4096); f, a = spec(x); _, b = spec(voice_file('2')); mids = (f > 300) & (f < 3500)
    sm = lambda p: np.array([np.mean(p[(f >= c / 1.19) & (f <= c * 1.19)]) if c > 40 else p[:5].mean() for c in f]); g = 10 * np.log10((sm(b) / b[mids].mean()) / (sm(a) / a[mids].mean()) + 1e-9)
    g = np.clip(g, -26, 12) * min(1, old); h = firwin2(2047, f / (SR / 2), 10 ** (g / 20)); y = norm(fftconvolve(x, h, 'same'))
    y = np.tanh(y * (1 + 1.6 * old)); y = band(y, 180 + 130 * old, 5200 - 900 * old, 2)
    hiss = band(rng('hiss', 5).standard_normal(len(y)), 700, 5000, 1); loud = np.sqrt((y ** 2).mean()); return norm(y + hiss * loud / hiss.std() * 10 ** ((-34 + 5 * old) / 20))
def breathed(x, seed=0, voice=0.0):
    """The same words with the voice taken out: the shape of the mouth (LPC) blown through with air. A real whisper of that very recording."""
    from scipy.linalg import solve_toeplitz
    n, hop, order = 1024, 256, 40; w = np.hanning(n); air = rng('breath', seed).standard_normal(len(x) + n); x = pad(x, len(x) + n); out = np.zeros(len(x) + n)
    x = np.append(x[0], x[1:] - .9 * x[:-1])
    for i in range(0, len(x) - n, hop):
        f = x[i:i + n] * w; r = np.correlate(f, f, 'full')[n - 1:n + order]; e = r[0]
        if e < 1e-7: continue
        r[0] *= 1.0005; k = solve_toeplitz(r[:order], r[1:order + 1]); left = max(r[0] - k @ r[1:order + 1], 0)
        y = signal.lfilter([1], np.append(1, -k), air[i:i + n] * w * np.sqrt(left / n) * 1.6); out[i:i + n] += y * w
    return norm(out[:len(x) - n]) * (1 - voice) + norm(x[:len(x) - n]) * voice
def said(v='1'):
    """His four pieces, each cut out alone."""
    x = voice_file(v); return {k: norm(fade(x[int(s * SR):int(e * SR)], .008, .03)) for (s, e), k in zip(CUTS[v], ('hello', 'leaving', 'crumbling', 'known'))}
RISE = float(os.environ.get('RISE', '12'))                                        # dB it grows by from the first whisper to the end
@sound(1, lufs=-16.5, loops=True, says='8.4 s, stereo, played once through in step with the dome (8 s): one or two whispers of the last message, then more and more of them, all saying the same, out of step, coming and going, closer, deeper, the man himself among them, until they fill your ears; cut dead')
def korda_reel_man(i):
    N = int(8.4 * SR); END = 8.0; few = np.zeros((N + SR, 2)); r = rng('crowd', 3); v = said(MAN); names = ('hello', 'leaving', 'crumbling', 'known')
    air = {k: breathed(a, j) for j, (k, a) in enumerate(v.items())}; old = {k: machine(a, OLD) for k, a in v.items()}
    def lay(a, at, pan, g, slow=1.0):
        """A little late and dull in the far ear: he stands beside you, not between the speakers."""
        a = rate(a, slow); a = fade(a, min(.12, len(a) / SR / 3), .2); k = int(at * SR); a = a[:max(0, len(few) - k - 40)]; n = len(a); late = int(abs(pan) * .0006 * SR); far = band(a, None, 2600, 1)
        l_, r_ = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        few[k + (late if pan > 0 else 0):][:n, 0] += (far if pan > 0 else a) * l_ * db(g); few[k + (late if pan < 0 else 0):][:n, 1] += (r_ * db(g)) * (far if pan < 0 else a)
    # whispers: the gap between two starts shrinks from most of a second to under a tenth
    t, k = .05, 0
    while t < END - .25:
        x = t / END; pan = float(np.clip((-1) ** k * r.uniform(.4, 1), -1, 1)); lay(air[names[k % 4 if x < .4 else r.integers(4)]], t, pan, -9 + r.uniform(-4, 2), r.uniform(.94, 1.07) * (r.choice([.78, .84, 1.1, 1]) if x > .35 else 1)); t += np.interp(x, [0, .3, .7, 1], [.85, .42, .16, .085]) * r.uniform(.75, 1.25); k += 1
    # himself, worn: from a third of the way on, first alone and dim, then over himself from both sides
    t, k = 2.3, 1
    while t < END - .4:
        x = t / END; pan = float((-1) ** k * r.uniform(.1, .9)); a = curve(old[names[k % 4]], [(0, -14), (.35, 0), (3, 0)]); lay(tired(a, .02 + .03 * x, k, 3400 + 1400 * x), t, pan, np.interp(x, [.28, .6, 1], [-11, -8, -4.5]), r.uniform(.95, 1.03)); t += np.interp(x, [.28, .7, 1], [1.5, .55, .24]) * r.uniform(.8, 1.2); k += 1
    # the weight that shuts you in: the same words an octave and less under him, only in the second half
    for t, w, p, sl in ((4.1, 'crumbling', -.5, .6), (5.0, 'leaving', .5, .56), (5.9, 'known', -.3, .5), (6.3, 'crumbling', .4, .58), (6.8, 'hello', 0, .5), (7.0, 'leaving', -.4, .62)): lay(band(norm(v[w]), 90, 1500, 2), t, p, np.interp(t, [4, 8], [-9, -3]), sl)
    x = band(few, 230, None, 1) * .6 + band(few, 90, 6500, 1) * .6
    room = np.zeros_like(x)                                                        # the walls of his head: short unclear echoes, crossed over
    for d, g in ((.061, -9), (.097, -11), (.149, -13), (.223, -16), (.331, -19)): k = int(d * SR); room[k:] += band(x, None, 2600, 1)[:-k, ::-1] * db(g)
    out = even((x + room)[:N], .12, .7); T = np.arange(N) / SR; q = np.clip(T / END, 0, 1)
    # it comes and goes, each side on its own; the higher it climbs the less it lets go. The whole of it opens up as it grows.
    dark = band(out, 300, 2600, 1); open_ = (np.clip(q * 1.35, 0, 1) ** .8)[:, None]; out = np.tanh(norm(dark * (1 - open_) + out * open_) * 1.8)
    for c, (a_, b_) in enumerate(((.6, 2.1), (2.6, .3))): out[:, c] *= db((1 - q ** 1.5) * (-5 + 5 * np.sin(2 * np.pi * T / 2.9 + a_) + 2.5 * np.sin(2 * np.pi * T / 1.9 + b_)))
    out *= db(-RISE * (1 - q) ** 1.1)[:, None]; out[int((END - .02) * SR):] = 0; out[:int(.05 * SR)] *= np.linspace(0, 1, int(.05 * SR))[:, None]; out[int((END - .03) * SR):int((END - .02) * SR)] *= np.linspace(1, 0, int((END - .02) * SR) - int((END - .03) * SR))[:, None]
    return out
@sound(1, lufs=-14.5, exact=.66, says='0.66 s: it runs down: reel dragging slower and lower until the lever drops')
def korda_reel_end(i):
    down = np.geomspace(1.9, .45, 16)
    reel = curve(bed(REWIND, 38, .52, down, 150, 8000), [(0, -2), (.03, 0), (.42, -4), (.52, -26)])
    turns = [(slap([0, 2, 0][k], .13, 2 - k, hp=260), t, -7) for k, t in enumerate((.09, .2, .35))]
    return fade(mix((reel, 0, 2), *turns, (curve(raw(*KEY[4], .16, -1, hp=60, fin=.001), [(0, 0), (.1, -8), (.16, -40)]), .495, 5), secs=.66), .004, .004)
@sound(1, lufs=-15.5, exact=1.0, says='1.0 s: the world smears round you: tape pressed over the ears, a room dragged backwards, then it lets go')
def korda_grey(i):
    down = np.interp(np.linspace(0, 1, 20), [0, .1, .75, 1], [1.8, 1.6, .75, .65])
    c = curve(back(487142, 1.0, 1.0, down, 250, 5000), [(0, -14), (.12, 0), (.65, -3), (1.0, -40)])
    d = curve(bed(REWIND, 38, 1.0, down, 250, 7000), [(0, -8), (.08, 0), (.6, -3), (1.0, -40)])
    shut = np.linspace(0, 1, SR) ** .7; a = pad(mix((d, 0, 1), (c, 0, -5), secs=1.0), SR)
    return fade(a * (1 - shut) + band(a, None, 1500, 2) * shut * 1.3, .02, .004)
# ---------------------------------------------------------------- themselves
@sound(1, lufs=-14.5, says='Korda goes down: knees, then the whole weight with the machine on the back cracking on stone; a reel runs on alone, slower, and its loose end slaps to a stop')
def fall_korda(i):
    go = .34; run = curve(bed(REWIND, 34, 1.15, np.linspace(1.7, .2, 20), 200, 6000), [(0, -10), (.1, 0), (.7, -9), (1.15, -34)])
    ends = [(flick(k + 2, .08, -1 - k, 220, 6000, 0), t, g) for k, (t, g) in enumerate(((.62, -6), (.74, -7), (.90, -8), (1.11, -10), (1.37, -13)))]
    return mix((thump(1, .16, 1, 700), 0, -5), (flap(1, .25, -4, 130, 4000), .0, -7), (L(cut(*BODY, .5), pitch=-1, hp=50, lp=3500, dur=.36, drive_=1.8)[0], go, 1), (thump(0, .28, -2, 900), go, 0),
               (of(SPOOL, 3, .16, pitch=-8, hp=70, lp=5500, drive_=2, attack=3), go + .012, 0), (of(SPLIT, 1, .12, pitch=-6, hp=110, lp=6500), go + .015, -3), (lever(3, .18, -5, 60, 5000), go + .012, -2), (of(SPOOL, 4, .12, pitch=-5, hp=100, lp=4500), go + .13, -8),
               (run, go + .05, -7), *ends, (flap(4, .25, -3, 130, 4500), go + .2, -8), (sub(.26, 95, 44, .04, .2), go, -2), tail=.7, wet=-16, secs=1.8)
@sound(3, lufs=-24, says='a hooded coat of hanging strips thrown up: one soft flap, tape ends flicking')
def korda_coat(i):
    a = curve(even(film([0, 4, 5][i], .42, r=np.linspace(1.0, 1.35, 6) * [1.05, .95, 1.15][i], hp=330, lp=9000, fin=.04), .02, .7), [(0, -14), (.1, 0), (.2, -3), (.42, -28)])
    return mix((a, 0, 0), tail=.06, wet=-45, secs=.45)
if __name__ == '__main__':
    main()
