"""The heroes' sounds, and everybody's, layered from real CC0 recordings. See kitlib.py for the ways of treating them.

  . ./env.sh; $PY heroes.py [name ...]           builds; with --tries=N it makes N versions of each and keeps the
                                                 one CLAP finds furthest from what it must not be; --keep reuses the
                                                 versions chosen before (built/heroes.json)
Writes work/join/sounds/sounds/*.ogg (or $SOUNDS) and built/heroes.json (sources, levels, choice).

Every hero has materials of their own and nobody else's: Sunday cracked bronze and chain. Ines an old bolt
rifle and steel line. Koshen claws, breath, earth and stone. Merjensy a transformer, glass and a thin steel leg.
Morra rope, sailcloth and a dry pneumatic knock.
"""
import fcntl, json, os, sys, tempfile
import numpy as np, soundfile as sf
import build as B
import kitlib as K
from build import SR, mix, filt, rate, glide, fade, norm, seamless, db
from kitlib import Pick, H, L, low, long, rise, bed, glue, end, ticks, quicken, steady, snap

OUT = os.environ.get('SOUNDS', '~/projects/hero-shooter/work/join/sounds/sounds')
S = {}


def cue(variants, target, says, nots='', window=0.2, exact=None, loop=False, lead=False):
    """variants; loudness; what a listener should say it is; what it must not be; exact: its length is part of the game."""
    def put(fn):
        S[fn.__name__] = dict(fn=fn, n=variants, target=target, says=says, nots=[n for n in nots.split('|') if n], window=window, exact=exact, loop=loop)
        return fn
    return put


# ------------------------------------------------------------ Sunday: a cracked bell from a drowned city

BRONZE = dict(att_max=25, ring_min=0.35)

def bell(t, r=0.8, dur=2.0, gain=0.0, at=0.0, lp=5200, n=0, fout=None):
    """His bell: always the same few recordings, low, with a crack rattling in it."""
    a = t.c('bell_big', top=5, n=n, ring_min=2.2)
    return H(a, at=at, gain=gain, dur=dur, r=r, lp=lp, fout=fout or dur * 0.75)

@cue(4, -17, 'a thick heavy iron chain swung hard and pulled taut', 'a sword swish|a jingling of keys|coins')
def swing(t):
    k = t.wob(0.05)
    if t.i == 3: t.i, k = 2, k * 1.08              # the fourth chain only fell: the third again, lighter
    return end(glue(mix(
        L(t.c('rush', top=4), at=0.0, gain=0, dur=0.32, lp=480, r=0.7 * k, fin=0.02, fout=0.16),
        L(t.v('chain_iron', top=6), at=0.0, gain=-1, dur=0.24, lp=2600, r=0.62 * k, fin=0.004, fout=0.1),
        H(t.v('chain_link', top=4), at=0.17, gain=0, dur=0.15, lp=2800, r=0.6 * k),
        H(t.c('iron_knock', top=5), at=0.175, gain=-7, dur=0.14, lp=900, r=0.7 * k)), 1.8, 0.05, lp=3400), 0.35, 0.1)

@cue(4, -14, 'a heavy lump of cast iron crunching into flesh and armour, tight and dead', 'a gong|a small bell ringing|a frying pan|a drum|a pipe')
def swing_hit(t):
    k = t.wob(0.035)
    return end(glue(mix(
        H(t.c('iron_knock', top=5), gain=0, dur=0.17, r=0.72 * k, lp=2600),
        H(t.v('m:flesh', top=4), gain=-1, dur=0.18, lp=3400, r=0.85 * k),
        H(t.v('m:bone', top=6, att_max=70), at=0.006, gain=-5, dur=0.12, lp=3800, r=0.8),
        bell(t, 0.95 * k, 0.24, -9, lp=1500, fout=0.2),
        H(t.v('chain_link', top=4), at=0.05, gain=-9, dur=0.16, lp=2600, r=0.65)), 2.3, 0.05, hp=60), 0.36, 0.2)

@cue(1, -17, 'a heavy iron chain whirled round faster and faster, thick links, air throbbing', 'a sword fight|coins|keys', window=0.4, exact=0.5)
def ring_windup(t):
    links = snap(t.c('chain_link', top=4)); a = t.c('chain_iron', top=6); air = snap(t.c('rush', top=4)); ts = [0.0, 0.19, 0.33, 0.43]
    return end(glue(mix((rise(filt(a, 3000, 'low'), 0.5, -20, 1.0, 0.55, 0.95), 0),
        *[L(air, at=max(0, x - 0.01), gain=-9 + 3 * i, dur=0.16, r=0.7 + 0.14 * i, lp=420 + 90 * i, fin=0.03, fout=0.07) for i, x in enumerate(ts)],
        *[L(links, at=x, gain=-11 + 3.4 * i, dur=0.13, r=0.56 + 0.07 * i, lp=2600 + 250 * i, fout=0.07) for i, x in enumerate(ts)]), 1.8, 0.04), 0.5, 0.015)

@cue(1, -16, 'one strike of a big old bell, humming on', 'a doorbell|a small bell', window=0.4, exact=2.0)
def ring_up(t):
    hum = long(t.c('bell_hum', secs_min=2, top=4), 1.95, 0.3)
    return end(glue(mix(bell(t, 1.05, 1.9, 0, lp=3600), H(t.c('chain_heavy'), gain=-8, dur=0.4, lp=4500, r=0.85),
        bed(hum, 0.05, -13, fin=0.2, fout=0.7, lp=1500), low(gain=-6)), 1.4, 0.10, 0.25), 2.0, 0.8)

@cue(4, -16, 'a bullet slapping into a thick cast bronze bell, a dry crack and a short dark clang', 'a coin|a small bell|a glass|a brass cup')
def ring_hit(t):
    k = t.wob(0.05)
    return end(glue(mix(H(t.v('bullet_hit', top=4, att_max=12), gain=0, dur=0.07, lp=7500, r=0.9 * k), H(t.c('rifle_old', top=6, att_max=30), gain=-9, dur=0.03, lp=6500, r=1.2),
        bell(t, 1.12 * k, 0.32, -2, lp=2300, fout=0.27), H(t.c('iron_knock', top=5), gain=-4, dur=0.13, lp=2200, r=0.85 * k)), 2.1, 0.05), 0.34, 0.2)

@cue(1, -19, 'a heavy chain dropping slack onto stone', 'keys|coins')
def ring_down(t):
    return end(glue(mix(L(t.c('chain_heavy', secs_min=0.4), gain=0, dur=0.55, r=0.8, lp=4500, fout=0.3), H(t.c('iron_drop', att_max=30), at=0.12, gain=-6, dur=0.3, lp=1500, r=0.8),
        H(t.c('bell_dull'), at=0.02, gain=-14, dur=0.5, r=0.6, lp=1400)), 1.3, 0.1), 0.65, 0.35)

@cue(1, -16, 'a thick iron chain hauled taut and a huge bronze bell dragged up and heaved', 'a sword|cloth|cardboard', window=0.4, exact=0.7)
def bell_throw(t):
    a = t.c('chain_iron', top=6); link = snap(t.c('chain_link', top=4)); g = t.c('strain metal_groan', top=5)
    return end(glue(mix(L(link, gain=-3, dur=0.2, r=0.6, lp=2800), (rise(filt(a, 2800, 'low'), 0.5, -9, 0.9, 0.6, 0.8), 0),
        (rise(filt(g, 1500, 'low'), 0.55, -14, 1.0, 0.45, 0.62), 0), bell(t, 0.7, 0.45, -8, at=0.16, lp=900, fout=0.3),
        L(link, at=0.44, gain=0, dur=0.2, r=0.55, lp=2800), H(t.c('iron_knock', top=5), at=0.45, gain=-2, dur=0.24, r=0.6, lp=1400),
        L(t.c('rush', top=4), at=0.42, gain=1, dur=0.28, lp=420, r=0.6, fin=0.05, fout=0.06)), 1.9, 0.05), 0.7, 0.03)

@cue(1, -15, 'a huge bronze bell falling, air roaring round it, chain trailing, louder and louder', 'a jet plane|a bomb whistle|a light breeze', window=0.2, exact=0.4)
def bell_fall(t):
    a = t.c('rush', top=5); q = t.c('quake m:earth_rumble', top=5, secs_min=0.8)
    return end(glue(mix((rise(filt(a, 900, 'low'), 0.4, -17, 1.1, 0.95, 0.6), 0), (rise(filt(q, 240, 'low'), 0.4, -15, 1.2, 1.1, 0.8) * 0.8, 0),
        (rise(filt(t.c('bell_big', top=2, secs_min=3)[int(0.5 * SR):], 1200, 'low'), 0.4, -18, 1.2, 1.0, 0.72) * 0.75, 0), (rise(filt(t.c('chain_iron', top=6), 2800, 'low'), 0.4, -16, 1.3, 0.6, 0.85) * 0.6, 0)), 2.0, 0.04), 0.4, 0.012)

@cue(1, -13, 'a giant bell crashing down onto stone', 'a gong|a car crash|an explosion', window=0.4)
def bell_land(t):
    return end(glue(mix(bell(t, 0.72, 2.1, -1, lp=3800), H(t.c('iron_drop', att_max=30), gain=0, dur=0.7, r=0.7, lp=4000), low(gain=0, r=0.6, dur=0.4),
        H(t.c('stone_smash', att_max=40), at=0.01, gain=-6, dur=0.5, lp=4500, r=0.8), H(t.c('rubble_fall', secs_min=0.6), at=0.12, gain=-16, dur=0.9, lp=4000, fout=0.6)), 2.0, 0.13, 0.35), 2.1, 1.0)

@cue(4, -16, 'striking a big hollow iron bell with a hard object', 'a small bell|a glass')
def bell_hit(t):
    return end(glue(mix(bell(t, 1.15 * t.wob(0.05), 0.5, -1, lp=3400, fout=0.4), H(t.v('bell_dull iron_drop', top=5, att_max=20), gain=-4, dur=0.3, r=0.9, lp=4500), low(gain=-9, dur=0.15)), 1.7, 0.08), 0.5, 0.3)

@cue(1, -13, 'a thick cast bronze bell snapping and breaking, big heavy pieces falling, a choked bell', 'glass breaking|a car crash|cutlery|sheet metal|tin cans', window=0.4)
def bell_break(t):
    k = t.c('iron_knock', top=5)
    return end(glue(mix(H(t.c('rock_crack', att_max=60), gain=-2, dur=0.2, r=0.8, lp=5000), H(k, gain=0, dur=0.45, r=0.62, lp=3200), low(gain=0, r=0.6, dur=0.32),
        bell(t, 0.82, 0.55, 0, lp=2600, fout=0.42), bell(t, 0.775, 0.5, -4, at=0.006, lp=2200, n=1, fout=0.4),
        H(k, at=0.2, gain=-4, dur=0.3, r=0.8, lp=1900), H(t.c('bell_dull', top=4), at=0.33, gain=-4, dur=0.35, r=0.68, lp=1700), H(k, at=0.47, gain=-8, dur=0.35, r=0.7, lp=1500),
        H(t.c('stone_smash'), at=0.21, gain=-10, dur=0.3, r=0.7, lp=2600), L(t.c('chain_iron', top=6), at=0.4, gain=-12, dur=0.6, lp=2400, r=0.6, fout=0.4)), 2.2, 0.12, 0.3), 1.15, 0.55)

@cue(1, -14, 'a huge cracked bronze bell hauled back on a thick iron chain, its hum swelling louder and louder', 'a choir|a synthesizer|knocking|hammering', window=0.4, exact=1.5)
def toll_windup(t):
    c = t.c('chain_iron', top=6, secs_min=0.6); big = t.c('bell_big', top=2, secs_min=3)[int(0.3 * SR):]; other = t.c('bell_big', top=5, n=1, secs_min=3)[int(0.3 * SR):]
    pull = []
    for i, (x, d) in enumerate([(0.0, 0.52), (0.48, 0.5), (0.94, 0.56)]):        # three long hauls, not knocks
        pull.append(bed(rise(filt(c, 2600, 'low'), d, -9, 0.8, 0.5 + 0.05 * i, 0.68 + 0.06 * i, fout=0.05), x, -3 + 1.5 * i, fin=0.02, fout=0.05))
        pull.append(bed(rise(filt(t.c('metal_groan', top=6, secs_min=0.6), 700, 'low'), d, -8, 0.8, 0.5, 0.62, fout=0.06), x, -5 + i, fin=0.03, fout=0.06))
    return end(glue(mix((rise(filt(big, 1700, 'low'), 1.5, -13, 1.0, 0.56, 0.74) * 1.5, 0), (rise(filt(other, 1500, 'low'), 1.5, -15, 1.1, 0.59, 0.785) * 0.9, 0), (rise(filt(t.c('quake m:earth_rumble', secs_min=0.8), 160, 'low'), 1.5, -14, 1.2) * 0.5, 0),
        H(t.c('iron_knock', top=5), gain=-6, dur=0.3, r=0.58, lp=1300), *pull), 2.2, 0.18, 0.8), 1.5, 0.02)

@cue(1, -12, 'one enormous deep church bell toll', 'a gong|a doorbell|a small bell', window=0.4)
def toll(t):
    return end(glue(mix(bell(t, 0.62, 4.4, 0, lp=5000, fout=3.6), bell(t, 0.62, 4.0, -7, at=0.012, n=1, lp=2500, fout=3.2), H(t.c('iron_drop'), gain=-3, dur=0.5, r=0.6, lp=2500),
        low(gain=0, r=0.5, dur=0.5), H(t.c('quake m:earth_rumble', secs_min=0.8), at=0.03, gain=-9, dur=1.4, lp=140)), 1.8, 0.14, 0.6), 4.5, 2.8)

@cue(1, -14, 'an enormous church bell heard muffled by stunned ears after a crushing blow', 'a synthesizer|a phone|a rubber band|a drum', window=0.4)
def staggered(t):
    b = toll(Pick('toll', 7, 0)); far = b                                      # the finished toll (its chosen take), heard through stunned ears
    for _ in range(2): far = filt(far, 1250, 'low')
    ring = filt(filt(b[int(0.04 * SR):], 1700, 'high'), 5000, 'low')
    x = norm(far[:int(1.4 * SR)]); k = np.linspace(0, 1, len(x)); x = x * (1 - 0.35 * k)
    blow = filt(mix(low(gain=2, r=0.5, dur=0.32, lp=170), H(t.c('iron_drop', att_max=30), gain=0, dur=0.3, r=0.55, lp=1300), H(t.c('stone_smash', top=5, att_max=40), gain=-4, dur=0.16, r=0.6, lp=1800)), 38, 'high')
    return end(np.tanh(mix((x, 0), (norm(blow, 1), 0), bed(ring[:int(1.3 * SR)], 0.04, -13, fin=0.05, fout=0.9)) * 1.25), 1.4, 0.75)


# ------------------------------------------------------------ Ines: the gun that wastes no bullet, and steel line

RIFLE = dict(att_max=40)

def crack(t, r=1.0, gain=0.0, dur=0.34, lp=9000, n=0): return H(t.c('rifle_old', top=6, n=n, **RIFLE), gain=gain, dur=dur, r=r, lp=lp, fout=dur * 0.75)

@cue(4, -13, 'one powerful shot of an old bolt action rifle', 'a pistol|a firework|a snare drum|a door slam')
def ines_shot(t):
    r = t.wob(0.025); bolt = t.v('bolt_action', top=5, secs_min=0.2)
    return end(glue(mix(crack(t, 0.92 * r, 0, 0.36), low(gain=-1, r=0.62 * r, lp=190, dur=0.3), H(t.c('rifle_tail'), at=0.03, gain=-15, dur=0.7, lp=2600, r=0.9),
        H(t.c('m:iron_bolt', att_max=25), at=0.012, gain=-15, dur=0.08, lp=5000),
        L(bolt, at=0.34, gain=-15, dur=0.36, lp=5200, r=0.95 * r, fout=0.1)), 2.6, 0.11, 0.22), 0.82, 0.25)

@cue(3, -15, 'a rifle shot far away in the open, a dry crack and a short low echo', 'thunder|a firework|a drum|a pistol')
def ines_shot_far(t):
    k = t.wob(0.03); s = t.c('shot_open', top=4)
    echo = [H(s, at=x + 0.01 * t.i, gain=-13 - 4 * i, dur=0.3, lp=1100 - 250 * i, r=0.88 * k) for i, x in enumerate([0.13, 0.27, 0.45])]
    a = mix(H(s, gain=0, dur=0.6, lp=3600, hp=130, r=0.94 * k), H(t.c('rifle_old', top=6, att_max=30), gain=-6, dur=0.08, lp=4200, hp=500, r=0.95 * k), low(gain=-9, r=0.75 * k, lp=300, dur=0.2), *echo)
    return end(B.room(np.tanh(norm(filt(a, 90, 'high')) * 1.8), 0.45, 0.12, lp=1500), 1.0, 0.5)

@cue(3, -17, 'a bullet caught dead in the air by a taut steel wire, a tight dry snag', 'a coin|a video game laser|a ricochet|a guitar')
def ines_miss(t):
    k = t.wob(0.05)
    return end(glue(mix(L(t.v('bullet_by', top=5), gain=-8, dur=0.06, lp=5000, r=0.9, fin=0.001, fout=0.012), H(t.c('cable', top=1), at=0.045, gain=0, dur=0.13, lp=3600, r=0.62 * k, fout=0.08), H(t.c('m:iron_bolt', att_max=25), at=0.045, gain=-6, dur=0.05, lp=2400, r=0.8 * k),
        H(t.c('strain', top=5), at=0.05, gain=-7, dur=0.17, lp=2400, r=1.1 * k, fout=0.1), low(at=0.045, gain=-6, dur=0.08, lp=300)), 2.0, 0.04), 0.24, 0.07)

@cue(1, -16, 'long steel wires pulled tighter and tighter until they hum', 'a guitar|a zipper|a clock|a squeaky door|brakes squealing', window=0.4, exact=0.6)
def ines_recall(t):
    a = filt(K._wavof('49706_1'), 2300, 'low'); b = filt(K._wavof('840471_1'), 2400, 'low'); p = snap(t.c('pluck', top=2)); ts = quicken(0.14, 0.055, 0.6)
    return end(glue(mix((rise(a, 0.6, -12, 1.0, 0.6, 1.05), 0), (rise(b, 0.6, -13, 1.1, 0.42, 0.75), 0), (rise(filt(t.c('m:bow_draw_creak', top=5, secs_min=0.3), 1600, 'low'), 0.6, -16, 1.0, 0.5, 0.7) * 0.6, 0),
        *ticks(p, ts, np.linspace(-9, -3, len(ts)), 0.45, 0.16, 0.8, lp=3200), low(gain=-7, dur=0.15, r=0.9)), 2.0, 0.07, 0.3), 0.6, 0.02)

@cue(2, -18, 'a thin steel wire snapping tight past the ear', 'a laser|a guitar')
def ines_line(t):
    return end(glue(mix(H(t.v('bullet_by m:whip_flick', top=6), gain=-2, dur=0.2, lp=6000, r=0.95), H(t.v('cable_tight', top=4), gain=-4, dur=0.22, lp=5000, r=1.1 * t.wob())), 1.3, 0.05), 0.26, 0.14)

@cue(1, -15, 'bullets whipping past on steel wires and slamming home into iron', 'a laser|a zipper|a machine gun', window=0.4)
def ines_volley(t):
    return end(glue(mix(H(t.c('m:whip_crack', att_max=60), gain=-2, dur=0.2, lp=5500, r=0.85), H(t.c('bullet_by', n=1), at=0.02, gain=-3, dur=0.3, lp=6000), H(t.c('bullet_by', n=2), at=0.11, gain=-5, dur=0.3, lp=6000, r=0.9),
        L(t.c('winch', secs_min=0.5), gain=-9, dur=0.5, lp=5000, r=1.3, fout=0.2), H(t.c('m:iron_bolt', att_max=30), at=0.3, gain=-5, dur=0.14, lp=5000), H(t.c('m:iron_bolt', n=1, att_max=30), at=0.41, gain=-3, dur=0.2, lp=4500, r=0.85), low(at=0.41, gain=-6, dur=0.18)), 1.6, 0.09), 0.75, 0.3)

@cue(1, -16, 'a steel hook latching, then a wheel racing down a taut steel cable', 'a zipper|a sewing machine|a bicycle bell|a fishing reel|a train', window=0.4)
def ines_reel(t):
    z = filt(t.c('zipline', top=2), 4200, 'low'); a = filt(K._wavof('49706_1'), 2300, 'low'); c = t.c('m:cloth_big m:cloth_heavy_swish', top=5)
    return end(glue(mix(H(t.c('m:iron_bolt', att_max=60), gain=0, dur=0.12, lp=4500, r=0.8), H(t.c('iron_knock', top=5), gain=-5, dur=0.14, lp=1500, r=0.85), H(t.c('pluck', top=2), gain=-3, dur=0.2, lp=3500, r=0.55),
        (rise(a, 0.36, -9, 0.9, 0.6, 1.0, fout=0.03) * 0.9, 0), H(t.c('m:iron_bolt', n=2, att_max=40), at=0.33, gain=-2, dur=0.1, lp=4000, r=0.75), low(at=0.335, gain=-3, dur=0.14, r=0.8), H(t.c('pluck', top=2), at=0.33, gain=-1, dur=0.22, lp=4000, r=0.75),
        bed(glide(steady(long(z, 1.8, 0.2), 0.12, 0.8), 0.85, 1.5)[:int(0.92 * SR)], 0.31, 1, fin=0.03, fout=0.32), bed(glide(steady(long(a, 1.8, 0.2), 0.12, 0.8), 1.0, 1.7)[:int(0.9 * SR)], 0.32, -7, fin=0.02, fout=0.35),
        bed(long(c, 0.8, 0.1), 0.38, -8, fin=0.1, fout=0.35, lp=1800)), 1.9, 0.06), 1.22, 0.3)

@cue(1, -14, 'dozens of long steel wires pulled taut one after another, humming louder and higher together', 'a synthesizer|a choir|a guitar|a zipper|a squeaky door|brakes squealing', window=0.4, exact=1.5)
def ines_ult(t):
    a = K._wavof('49706_1'); b = K._wavof('840471_1'); l = []
    at = [0.0, 0.22, 0.42, 0.6, 0.76, 0.9, 1.03, 1.14, 1.24, 1.33, 1.41]
    for i, x in enumerate(at):                               # each line is caught (a dull twang) and from then on hums, all of them climbing
        r0 = [0.34, 0.5, 0.42, 0.62, 0.38, 0.72, 0.55, 0.8, 0.46, 0.66, 0.9][i]; p = t.c('pluck', top=2, n=i % 2)
        l.append(H(p, at=x, gain=-6 + 0.3 * i, dur=0.3, lp=2600 + 120 * i, r=0.38 + 0.045 * i))
        if i < 8: l.append(bed(rise(filt(a if i % 2 == 0 else b, 1500 + 130 * i, 'low'), 1.5 - x, -11, 1.0, r0, r0 * 1.65, fout=0.025), x, -3 - (i % 3), fin=0.03, fout=0.025))
    return end(glue(mix(*l, low(gain=-5, dur=0.3, r=0.6), (rise(filt(t.c('quake m:earth_rumble', secs_min=0.8), 150, 'low'), 1.5, -14, 1.2) * 0.45, 0)), 2.2, 0.17, 0.7), 1.5, 0.025)

@cue(1, -12, 'a massive crack and dozens of steel wires ripping through the air at once, heavy iron recoil', 'fireworks|a laser|thunder|a whip', window=0.4)
def ines_ult_go(t):
    l = []
    for i in range(12):
        x = 0.02 + 0.042 * i
        l.append(H(t.c('bullet_by', top=10, n=i), at=x, gain=-7 - i % 3, dur=0.3, lp=5000, r=0.62 + 0.07 * (i % 5)))
        if i % 2 == 0: l.append(H(t.c('cable', top=1 if i % 4 else 3, n=i), at=x + 0.015, gain=-6, dur=0.2, lp=4500, r=0.55 + 0.05 * i))
    k = t.c('iron_knock', top=5)
    return end(glue(mix(crack(t, 0.72, 0, 0.5, lp=7000), low(gain=3, r=0.5, dur=0.5), low(at=0.05, gain=-1, r=0.7, dur=0.3, lp=420), H(k, gain=-1, dur=0.4, r=0.55, lp=2200), *l,
        bed(glide(filt(t.c('strain', top=5), 3000, 'low'), 1.5, 0.6)[:int(0.5 * SR)], 0.03, -7, fin=0.01, fout=0.3),
        H(k, at=0.56, gain=-3, dur=0.35, r=0.62, lp=2000), H(t.c('m:iron_bolt'), at=0.56, gain=-5, dur=0.2, r=0.7, lp=4000), H(t.c('shot_open', top=3), at=0.05, gain=-9, dur=1.4, lp=2000, r=0.7)), 2.4, 0.13, 0.45), 1.5, 0.7)

@cue(1, -19, 'an old bolt action rifle being loaded by hand, bolt opened, cartridges pushed in, bolt closed', 'typing|a door', window=0.4, exact=1.8)
def ines_reload(t):
    bolt = t.c('bolt_action', secs_min=0.25, top=5); load = t.c('rifle_load', top=4)
    return end(glue(mix(H(bolt, at=0.004, gain=-2, dur=0.3, lp=5500, r=0.92), H(t.c('m:iron_bolt', att_max=30), at=0.02, gain=-10, dur=0.12, lp=2000, r=0.7),
        *[H(load, at=x, gain=-5 - i % 2, dur=0.16, lp=5000, r=0.9 + 0.03 * i) for i, x in enumerate([0.52, 0.76, 1.0, 1.2])],
        L(t.c('m:cloth', top=4), at=0.4, gain=-20, dur=0.5, lp=3000), H(t.c('bolt_action', n=3, secs_min=0.2, top=5), at=1.45, gain=0, dur=0.32, lp=5500, r=0.88), H(t.c('m:iron_bolt', n=1), at=1.6, gain=-4, dur=0.18, lp=2600, r=0.75)), 1.4, 0.05), 1.8, 0.05)


# ------------------------------------------------------------ Koshen: claws, breath, earth and stone

def huff(t, at=0.0, gain=0.0, dur=0.4, r=0.85, n=0): return L(t.c('beast_breath m:animal_growl', top=5, n=n), at=at, gain=gain, dur=dur, r=r, lp=3200, fin=0.01, fout=dur * 0.5)

@cue(4, -17, 'a big animal swiping its claws, short fast air and a grunt', 'a sword|a person talking')
def claw_swing(t):
    return end(glue(mix(L(t.v('m:whoosh_light m:cloth_heavy_swish', top=6), gain=-1, dur=0.22, lp=2600, r=0.85 * t.wob(), fin=0.01, fout=0.1), L(t.v('beast_breath', top=5), at=0.0, gain=-3, dur=0.2, lp=2600, r=0.9 * t.wob(), fout=0.1),
        L(t.v('claw_scrape', top=6), at=0.09, gain=-11, dur=0.12, lp=5000, hp=600)), 1.4, 0.04), 0.27, 0.1)

@cue(4, -14, 'claws ripping into flesh, a heavy thud', 'a punch in a cartoon|a sword|paper tearing')
def claw_hit(t):
    return end(glue(mix(H(t.v('m:flesh m:cleaver_meat', top=6, att_max=30), gain=0, dur=0.2, lp=4200, r=0.85), H(t.v('m:cloth_rip_tear big_rip', top=6), at=0.004, gain=-4, dur=0.17, lp=5500, r=0.85), H(t.c('thud_dull', att_max=30), gain=-1, dur=0.22, lp=420, r=0.9),
        H(t.v('claw_scrape', top=6), at=0.02, gain=-9, dur=0.14, hp=900, lp=6000)), 2.0, 0.06), 0.32, 0.16)

@cue(3, -18, 'stones scooped up out of rubble by claws', 'coins|a bag of chips', exact=0.3)
def rubble_lift(t):
    return end(glue(mix(H(t.v('dig_dirt', top=6), gain=-1, dur=0.24, lp=5000, r=0.85), H(t.v('m:stone_slide rubble_fall', top=5), at=0.05, gain=-3, dur=0.25, lp=4500, r=0.85), huff(t, 0.04, -12, 0.22)), 1.4, 0.05), 0.3, 0.05)

@cue(3, -16, 'a big beast heaving a boulder, a low grunt and rock scraping off rock', 'a sword|a person talking|a puff of air')
def rubble_throw(t):
    k = t.wob(0.05)
    return end(glue(mix(L(t.c('beast_breath m:animal_growl', top=5), gain=0, dur=0.26, lp=1700, r=0.62 * k, fin=0.004, fout=0.12), H(t.v('m:stone_slide', top=6), gain=-1, dur=0.2, lp=3800, r=0.8 * k), H(t.v('stone_smash', top=5, att_max=35), at=0.09, gain=-3, dur=0.14, lp=3600, r=0.8 * k),
        H(t.c('thud_dull', att_max=30), at=0.09, gain=0, dur=0.2, lp=480, r=0.8), low(at=0.09, gain=-3, dur=0.18, lp=260), H(t.v('rubble_fall', top=8), at=0.14, gain=-11, dur=0.18, lp=3500)), 2.0, 0.05), 0.36, 0.14)

@cue(4, -14, 'a heavy rock smashing to pieces against a wall', 'glass breaking|an explosion|a snare drum')
def rubble_hit(t):
    return end(glue(mix(H(t.v('stone_smash', top=8, att_max=30), gain=0, dur=0.4, lp=5500, r=0.8 * t.wob()), H(t.c('thud_dull', att_max=30), gain=-2, dur=0.2, lp=400), H(t.v('rubble_fall', top=8), at=0.09, gain=-9, dur=0.4, lp=5000, r=0.95)), 2.0, 0.09), 0.55, 0.28)

def dig(t, secs, times, gains, r=0.9):
    rows = [H(t.c('dig_dirt', top=9, n=i % 4), at=x, gain=g, dur=0.2, lp=5500, r=r * (0.94 + 0.04 * (i % 4))) for i, (x, g) in enumerate(zip(times, gains))]
    rows += [H(t.c('claw_scrape', top=6, n=i % 3), at=x + 0.02, gain=g - 5, dur=0.14, hp=300, lp=5000, r=0.8) for i, (x, g) in enumerate(zip(times, gains))]
    return rows

def rip(t, x, g, i, r=0.7, dur=0.26):
    """One stroke of both claws through a stone floor."""
    return [L(t.c('claw_scrape', top=6, n=i % 2), at=x, gain=g - 3, dur=dur, hp=120, lp=3400, r=0.6 * r / 0.7, fin=0.004, fout=0.1), H(t.c('rock_crack stone_smash', top=5, n=i, att_max=60), at=x + 0.05, gain=g - 1, dur=dur, lp=3200, r=r),
            H(t.c('dig_dirt', top=5, n=i), at=x + 0.06, gain=g - 4, dur=dur, lp=3000, r=r), H(t.c('thud_dull', att_max=30), at=x + 0.05, gain=g, dur=0.2, lp=380, r=0.8)]

@cue(1, -15, 'huge claws ripping a stone floor open in three heavy strokes, a beast straining', 'a zipper|typing|a small animal scratching', window=0.4, exact=0.9)
def dig_scrape(t):
    return end(glue(mix(*rip(t, 0.0, -4, 0), *rip(t, 0.33, -2, 1), *rip(t, 0.62, 0, 2), huff(t, 0.02, -4, 0.34, 0.6), huff(t, 0.55, -2, 0.35, 0.58, n=1),
        (rise(filt(t.c('quake m:earth_rumble', secs_min=0.7), 200, 'low'), 0.9, -12, 1.0) * 0.45, 0)), 2.1, 0.06), 0.9, 0.03)

@cue(1, -16, 'something heavy grinding and digging up through the ground below, muffled earth and stone', 'a heartbeat|knocking at a door|a drum', window=0.4, exact=0.9)
def dig_under(t):
    d = filt(mix(*rip(t, 0.0, -5, 0, 0.62, 0.3), *rip(t, 0.36, -3, 1, 0.58, 0.28), *rip(t, 0.62, 0, 2, 0.62, 0.28)), 900, 'low')
    return end(glue(mix((norm(d), 0), (rise(filt(t.c('quake m:earth_rumble', secs_min=0.7), 260, 'low'), 0.9, -12, 1.0, 0.9, 1.2) * 0.7, 0), (rise(filt(t.c('m:stone_slide', top=6), 1100, 'low'), 0.9, -10, 1.0, 0.6, 0.8) * 0.8, 0),
        H(t.c('rubble_fall'), at=0.66, gain=-12, dur=0.24, lp=3500)), 2.0, 0.07), 0.9, 0.03)

@cue(1, -14, 'the ground breaking open, stones and dirt falling into a hole', 'an explosion|glass', window=0.4)
def hole_open(t):
    return end(glue(mix(H(t.c('rock_crack', att_max=60), gain=-2, dur=0.35, lp=5000, r=0.8), H(t.c('stone_smash'), at=0.01, gain=-1, dur=0.45, lp=4500, r=0.75), low(gain=-2, r=0.6, dur=0.3), L(t.c('rubble_fall', secs_min=0.7), at=0.08, gain=-6, dur=0.9, lp=4500, r=0.8, fout=0.5)), 1.9, 0.09, 0.25), 1.05, 0.5)

@cue(2, -15, 'two heavy knocks from under a stone floor', 'a door knock|a heartbeat|a drum')
def hole_knock(t):
    r = t.wob(0.04); k = t.c('under_thump thud_dull m:wood_thud_low', top=5, att_max=40)
    return end(glue(mix(H(k, gain=-2, dur=0.16, lp=900, r=0.8 * r), H(k, at=0.19, gain=0, dur=0.2, lp=1100, r=0.76 * r), H(t.v('stone_smash', top=6), at=0.19, gain=-10, dur=0.15, lp=3500), H(t.v('rubble_fall', top=6), at=0.22, gain=-15, dur=0.25, lp=5000)), 1.7, 0.08), 0.46, 0.18)

@cue(1, -16, 'a heavy beast sliding over a gravel edge and landing with a thud in a pit', 'a splash|a drum|a puff')
def hole_in(t):
    g = t.c('m:gravel_drag rubble_fall', top=6, secs_min=0.3)
    return end(glue(mix(bed(glide(long(g, 0.5, 0.05), 1.05, 0.6)[:int(0.26 * SR)], 0, -1, fin=0.002, fout=0.08, lp=4200), H(t.c('dig_dirt', top=5), gain=-3, dur=0.15, lp=3500, r=0.8), H(t.c('body_fall', att_max=60), at=0.2, gain=1, dur=0.3, lp=800, r=0.7), low(at=0.205, gain=1, dur=0.25, r=0.7),
        H(t.c('thud_dull', att_max=30), at=0.2, gain=0, dur=0.25, lp=500, r=0.7), huff(t, 0.22, -9, 0.25, 0.6), L(t.c('rubble_fall', top=5), at=0.28, gain=-13, dur=0.3, lp=1800, r=0.8)), 2.0, 0.13, 0.25), 0.62, 0.25)

@cue(1, -16, 'a big beast bursting up out of the ground, stones scattering', 'an explosion|a splash')
def hole_out(t):
    return end(glue(mix(H(t.c('dig_dirt', top=6), gain=-1, dur=0.3, lp=5000, r=0.8), H(t.c('stone_smash', n=1), gain=-3, dur=0.3, lp=4500, r=0.85), huff(t, 0.03, -3, 0.4), low(gain=-4, dur=0.2), L(t.c('rubble_fall', secs_min=0.5), at=0.12, gain=-9, dur=0.5, lp=5000, fout=0.3)), 1.8, 0.08), 0.7, 0.3)

@cue(1, -16, 'a flat metal sign rammed upright into stone, wobbling', 'a gong|a cymbal|a sword', window=0.2, exact=0.4)
def listen_plant(t):
    return end(glue(mix(L(t.c('sheet_metal', top=5), gain=-9, dur=0.3, lp=3500, r=0.8, fin=0.03, fout=0.1), H(t.c('sheet_metal', n=1, top=5, att_max=40), at=0.26, gain=-1, dur=0.14, lp=4200, r=0.75, fout=0.03), H(t.c('stone_smash'), at=0.26, gain=-3, dur=0.14, lp=3000, fout=0.03), huff(t, 0.0, -13, 0.25)), 1.7, 0.04), 0.4, 0.03)

@cue(1, -17, 'a single dull ping of a metal plate humming into the ground, then silence', 'a sonar beep|a bell|a synthesizer', window=0.4)
def listen_ping(t):
    return end(glue(mix(H(t.c('sheet_metal', top=6, ring_min=0.25), gain=0, dur=0.9, lp=1900, r=0.7, fout=0.75), H(t.c('thud_dull'), gain=-2, dur=0.3, lp=300, r=0.8), H(t.c('m:metal_plate', top=5), gain=-10, dur=0.5, lp=2600, r=0.6)), 1.4, 0.12, 0.3), 0.95, 0.6)

@cue(3, -18, 'a soft deep thump felt through the ground', 'a kick drum|a door')
def ripple(t):
    return end(glue(mix(H(t.v('under_thump paw_step', top=6, att_max=40), gain=0, dur=0.18, lp=700, r=0.85 * t.wob()), H(t.v('dig_dirt', top=6), at=0.01, gain=-14, dur=0.1, lp=4000)), 1.5, 0.06), 0.24, 0.12)

@cue(1, -14, 'solid rock cracking open under your feet', 'thunder|a gunshot|glass', window=0.4)
def cave_start(t):
    return end(glue(mix(H(t.c('rock_crack', att_max=80), gain=0, dur=0.6, lp=5500, r=0.7), H(t.c('rock_crack', n=1), at=0.18, gain=-3, dur=0.5, lp=5000, r=0.8), H(t.c('rock_crack', n=2), at=0.42, gain=-6, dur=0.5, lp=5000, r=0.9), low(gain=-1, r=0.5, dur=0.4), H(t.c('rubble_fall'), at=0.3, gain=-12, dur=0.7, lp=4500)), 1.9, 0.11, 0.35), 1.1, 0.5)

@cue(1, -15, 'the ground shaking and rumbling more and more, stones rattling', 'thunder|an engine|a plane', window=0.4, exact=2.0)
def cave_rumble(t):
    return end(glue(mix((rise(filt(t.c('quake', secs_min=1.2), 420, 'low'), 2.0, -13, 1.2, 0.8, 1.1), 0), (rise(t.c('rubble_fall', secs_min=0.8), 2.0, -22, 1.2, 0.8, 1.0) * 0.7, 0), (rise(t.c('collapse', secs_min=1.2), 2.0, -26, 1.6, 0.8, 0.9) * 0.6, 0),
        *[H(t.c('rock_crack', n=i), at=x, gain=-10 + i, dur=0.4, lp=4500, r=0.8) for i, x in enumerate([0.75, 1.2, 1.55, 1.8])]), 1.9, 0.06), 2.0, 0.03)

@cue(1, -12, 'the ground giving way, tons of rock crashing down into a pit', 'an explosion|thunder|glass', window=0.4)
def cave_drop(t):
    return end(glue(mix(H(t.c('collapse', secs_min=1.5), gain=0, dur=2.6, lp=5500, r=0.8, fout=1.5), H(t.c('stone_smash'), gain=-2, dur=0.6, lp=5000, r=0.6), low(gain=1, r=0.42, dur=0.6), low(at=0.17, gain=-3, r=0.55, dur=0.4), H(t.c('stone_smash', n=1), at=0.17, gain=-4, dur=0.5, r=0.7, lp=4500),
        L(t.c('rubble_fall', secs_min=1.0), at=0.5, gain=-8, dur=1.8, lp=4500, r=0.85, fout=1.2)), 2.0, 0.12, 0.45), 2.7, 1.5)

@cue(1, -15, 'a heavy stone slab clamping shut and grinding tight, close and dry', 'a footstep|coins|gravel|an explosion|a drum', window=0.2)
def held(t):
    g = t.c('m:stone_slide', top=7, secs_min=0.4); g2 = t.c('claw_scrape', top=4, secs_min=0.3)
    grind = glide(steady(long(filt(filt(g, 3200, 'low'), 160, 'high'), 1.4), 0.08, 0.7), 0.72, 0.5)[:int(0.55 * SR)]
    return end(glue(mix(H(t.c('stone_smash', top=5, att_max=40), gain=1, dur=0.16, lp=3600, r=0.66), H(t.c('rock_crack', top=5, att_max=60), gain=-3, dur=0.12, lp=4000, r=0.75), H(t.c('thud_dull', att_max=30), gain=-1, dur=0.12, lp=480, r=0.85),
        bed(grind, 0.03, 0, fin=0.02, fout=0.2), bed(glide(steady(long(filt(g2, 2400, 'low'), 1.2), 0.08, 0.7), 0.5, 0.38)[:int(0.5 * SR)], 0.06, -5, fin=0.03, fout=0.2),
        H(t.c('stone_smash', top=5, n=1), at=0.3, gain=-4, dur=0.14, lp=2600, r=0.6), H(t.c('stone_smash', top=5, n=2), at=0.45, gain=-8, dur=0.12, lp=2400, r=0.62)), 2.1, 0.02, hp=75), 0.65, 0.2)


# ------------------------------------------------------------ Merjensy: a transformer, glass and a thin steel leg

def lampwork(t):
    """Her one lamp: the same arc and the same transformer in everything the beam does."""
    b = Pick('beam_loop', 9, 0)      # try 9: an arc welder and a deep old mains buzz
    return b.c('arc_buzz', top=6, secs_min=1.5), b.c('mains_hum', top=6, secs_min=1.5, cent_max=1200)

@cue(1, -16, 'a steel relay snapping shut and an electric arc catching', 'a computer mouse|a synthesizer')
def beam_on(t):
    arc, hum = lampwork(t)
    return end(glue(mix(H(t.c('breaker', att_max=30), gain=0, dur=0.12, lp=7000, r=1.05), H(t.c('spark', att_max=20), at=0.008, gain=-3, dur=0.09, lp=6500), bed(glide(long(arc, 0.5), 0.75, 1.0)[:int(0.24 * SR)], 0.015, -6, fin=0.02, fout=0.14, lp=4200),
        bed(glide(long(hum, 0.5), 0.6, 1.0)[:int(0.26 * SR)], 0.012, -3, fin=0.02, fout=0.14, lp=1200)), 1.7, 0.04), 0.27, 0.13)

@cue(1, -19, 'a relay clacking open and an electric hum dying', 'a computer mouse|a synthesizer')
def beam_off(t):
    arc, hum = lampwork(t)
    return end(glue(mix(H(t.c('breaker', n=1, att_max=30), gain=0, dur=0.12, lp=5000, r=0.9), bed(glide(long(hum, 0.5), 1.0, 0.45)[:int(0.26 * SR)], 0.01, -5, fin=0.005, fout=0.2, lp=1500), bed(glide(long(arc, 0.4), 1.0, 0.6)[:int(0.12 * SR)], 0.0, -10, fin=0.002, fout=0.1, lp=3500)), 1.5, 0.05), 0.29, 0.15)

@cue(1, -20, 'the deep steady electric hum and crackle of a powerful old transformer lamp', 'a bee|a synthesizer|an engine|rain|static', window=None, loop=True)
def beam_loop(t):
    n = 3.4; arc, hum = lampwork(t)
    a = steady(norm(long(arc, n, 0.4)), 0.12, 0.85); h = steady(norm(long(hum, n, 0.4)), 0.12, 0.85); body = steady(norm(filt(filt(h, 260, 'low'), 80, 'high')), 0.12, 0.8)
    x = np.tanh((norm(filt(filt(a, 4200, 'low'), 250, 'high')) * 0.5 + norm(filt(h, 1300, 'low')) * 0.7 + body * 0.75) * 1.6)
    return seamless(x, 0.5)

@cue(2, -17, 'a steel lantern tossed, its handle rattling and clinking', 'coins|keys|a wooden tap')
def lamp_throw(t):
    k = t.v('lantern_clank', top=3); m = t.v('m:lantern_latch m:cage_latch m:buckle_rattle', top=4)
    return end(glue(mix(L(t.v('m:cloth_gesture m:cloth_heavy_swish m:whoosh_light', top=4), gain=-3, dur=0.32, lp=2200, r=0.85, fin=0.02, fout=0.16), L(k, gain=-1, dur=0.36, lp=5500, r=0.95 * t.wob(), fout=0.16), H(m, at=0.09, gain=-4, dur=0.16, lp=6000), H(m, at=0.2, gain=-9, dur=0.14, lp=5500, r=1.06)), 1.4, 0.06), 0.42, 0.18)

@cue(2, -16, 'a lantern set down and flickering on with an electric tick and hum', 'a camera|a synthesizer|a bell', window=0.4)
def lamp_on(t):
    return end(glue(mix(H(t.c('lantern_clank', att_max=40), gain=-3, dur=0.25, lp=4500, r=0.85), H(t.v('contactor', top=5, att_max=30), at=0.05, gain=-2, dur=0.14, lp=5000), L(t.v('tube_flicker', top=6), at=0.07, gain=-4, dur=0.35, lp=5500, fout=0.15),
        bed(long(t.c('mains_hum', secs_min=0.6), 0.6), 0.1, -8, fin=0.12, fout=0.3, lp=1800)), 1.5, 0.06), 0.7, 0.3)

@cue(1, -26, 'the quiet hum of an old electric lamp', 'a bee|a synthesizer|wind', window=None, loop=True)
def lamp_hum(t):
    a = steady(norm(long(t.c('mains_hum', top=5, secs_min=1.8, cent_max=1500), 4.4, 0.5)), 0.2, 0.8)
    return seamless(filt(a, 1500, 'low'), 0.7)

@cue(2, -15, 'a glass lamp smashed with an electric pop', 'a bottle in a bin|cutlery')
def lamp_break(t):
    return end(glue(mix(H(t.v('glass_break', top=5, att_max=60), gain=0, dur=0.6, lp=7500, r=0.85), H(t.v('spark', top=5, att_max=20), gain=-2, dur=0.12, lp=6500), H(t.c('lantern_clank'), at=0.03, gain=-6, dur=0.3, lp=3500, r=0.8), H(t.c('thud_dull'), gain=-6, dur=0.15, lp=400)), 1.7, 0.07), 0.7, 0.35)

@cue(1, -17, 'a heavy electrical switch slammed over', 'a gun|a computer mouse')
def overload_start(t):
    return end(glue(mix(H(t.c('contactor', att_max=30), gain=0, dur=0.2, lp=4500, r=0.75), H(t.c('lever', att_max=60), gain=-3, dur=0.25, lp=3000, r=0.85), H(t.c('spark'), at=0.03, gain=-7, dur=0.1, lp=7000)), 1.6, 0.05), 0.3, 0.15)

@cue(1, -15, 'an old transformer straining, crackling and rattling its steel and glass, about to burst', 'a synthesizer|a siren|a kettle|a camera', window=0.4, exact=0.8)
def overload_whine(t):
    f = snap(t.c('spark', att_max=30)); g = snap(t.c('m:glass_shimmer lantern_clank', top=6)); ts = quicken(0.15, 0.04, 0.8); arc, hum = lampwork(t)
    return end(glue(mix((rise(filt(arc, 3800, 'low'), 0.8, -12, 1.0, 0.7, 1.5) * 0.7, 0), (rise(hum, 0.8, -8, 1.0, 0.8, 1.9), 0), (rise(t.c('metal_groan', secs_min=0.6), 0.8, -12, 1.1, 0.8, 1.5) * 0.7, 0),
        *ticks(f, ts, np.linspace(-12, -3, len(ts)), 0.85, 0.05, 1.1, lp=5500), *ticks(g, [x + 0.05 for x in ts[:-1]], np.linspace(-16, -6, len(ts) - 1), 0.9, 0.06, 1.1, lp=6500)), 2.0, 0.05), 0.8, 0.015)

@cue(2, -12, 'an electric lamp bursting, a transformer blowing with a bang and falling glass', 'a firework|a gunshot|a video game explosion', window=0.4)
def overload_burst(t):
    return end(glue(mix(H(t.v('spark_shower', top=6, att_max=60), gain=0, dur=0.7, lp=7000, r=0.85), H(t.v('spark', top=5, att_max=20), gain=-1, dur=0.2, lp=7500, r=0.8), low(gain=1, r=0.6, dur=0.35, which=[182051, 163460][t.i % 2]), H(t.v('glass_break', top=5), at=0.05, gain=-6, dur=0.7, lp=7000, r=0.9),
        L(t.c('arc_buzz', secs_min=0.5), at=0.08, gain=-12, dur=0.5, lp=5000, r=0.8, fout=0.4)), 2.1, 0.09, 0.25), 1.0, 0.5)

@cue(1, -15, 'huge old electric lights surging and stuttering on, relays clacking, transformers swelling', 'a synthesizer|a bee|a siren|a machine gun', window=0.4, exact=1.5)
def every_light_buzz(t):
    arc, hum = lampwork(t); at = [0.0, 0.34, 0.63, 0.88, 1.09, 1.26, 1.39]; l = []
    for i, x in enumerate(at):                                    # each bank: its relay, its ballast, and the swell it leaves on
        g = -7 + i; left = 1.5 - x
        l += [H(t.c('breaker contactor', n=i % 3, top=5, att_max=30), at=x, gain=g, dur=0.22, lp=5000, r=0.7 + 0.03 * i), H(t.c('tube_flicker', n=i % 4, top=6), at=x + 0.02, gain=g - 4, dur=0.24, lp=5000, r=0.85),
              bed(rise(hum, left, -7, 1.0, 0.72 + 0.05 * i, 0.8 + 0.05 * i, fout=0.01), x, g - 5, fin=0.03, fout=0.01, lp=1800)]
    return end(glue(mix((rise(hum, 1.5, -12, 1.0, 0.7, 1.05), 0), (rise(filt(arc, 3500, 'low'), 1.5, -20, 1.3, 0.7, 1.1) * 0.7, 0), low(gain=-6, r=0.6, dur=0.3), *l), 2.0, 0.12, 0.4), 1.5, 0.02)

@cue(1, -13, 'huge banks of stadium lights slamming on one after another, then humming', 'a gun|a synthesizer|a drum', window=0.4)
def every_light_on(t):
    k = t.c('contactor', att_max=30, top=5); k2 = t.c('lever', att_max=60, top=5)
    b = [H(k, at=x, gain=-i * 2.5, dur=0.35, lp=4500, r=0.65 + 0.04 * i) for i, x in enumerate([0.0, 0.2, 0.38, 0.54])] + [H(k2, at=x + 0.004, gain=-2 - i * 2.5, dur=0.35, lp=2600, r=0.65) for i, x in enumerate([0.0, 0.2, 0.38, 0.54])]
    return end(glue(mix(*b, low(gain=-1, r=0.55, dur=0.4), low(at=0.2, gain=-5, r=0.6, dur=0.3), H(t.c('spark_shower spark', top=4), gain=-7, dur=0.4, lp=6500, r=0.85), bed(long(t.c('mains_hum', secs_min=1.2, n=1), 1.9), 0.02, -5, fin=0.03, fout=1.2, lp=2600)), 1.9, 0.16, 0.5), 2.0, 1.0)

@cue(1, -19, 'an old fluorescent tube ticking on and crackling thin and cold close to the ear', 'a camera|a synthesizer|a doorbell|a coin|a horn|a bee', window=0.4)
def seen_through(t):
    tube = t.c('tube_flicker', top=6, secs_min=0.3); arc = filt(filt(lampwork(t)[0], 1400, 'high'), 7000, 'low'); gl = t.c('m:glass_shimmer', top=6)
    return end(glue(mix(H(t.c('spark', att_max=15), gain=-3, dur=0.03, lp=8000, hp=900), H(t.c('m:glass_shimmer lantern_clank', top=4, att_max=30), gain=-2, dur=0.12, lp=8000, hp=1200, r=1.1), H(tube, at=0.004, gain=0, dur=0.3, lp=7500, hp=700),
        bed(long(arc, 1.1, 0.2)[:int(0.85 * SR)], 0.03, -8, fin=0.02, fout=0.6), H(tube, at=0.2, gain=-5, dur=0.3, lp=7000, hp=800, r=1.06), H(tube, at=0.45, gain=-9, dur=0.3, lp=6500, hp=800), L(gl, at=0.05, gain=-9, dur=0.7, lp=6500, hp=1400, r=0.85, fout=0.55)), 1.3, 0.05, 0.2, hp=350), 0.9, 0.5)


# ------------------------------------------------------------ Morra: rope, sailcloth and a dry pneumatic knock

@cue(4, -14, 'an old electromagnetic machine firing one short charge, a dry hard knock with an electric snap', 'a video game laser|a pistol|a snare drum|a synthesizer')
def bolt_fire(t):
    r = t.wob(0.03)
    return end(glue(mix(H(t.c('coil_shot', top=6, att_max=25), gain=0, dur=0.2, lp=6000, r=0.85 * r), H(t.c('spark', top=6, att_max=15), gain=-6, dur=0.05, lp=7500, r=1.1 * r), low(gain=-2, r=0.95 * r, dur=0.14, lp=260), H(t.c('m:iron_bolt lever', top=5, att_max=40), at=0.055, gain=-11, dur=0.1, lp=4000, r=1.1 * r),
        H(t.c('mains_hum', secs_min=0.3), at=0.01, gain=-13, dur=0.2, lp=1500, r=1.4)), 2.0, 0.07), 0.3, 0.14)

@cue(4, -16, 'a sharp electric crack hitting stone and fizzling out', 'a video game laser|a coin|a gunshot')
def bolt_hit(t):
    return end(glue(mix(H(t.v('spark', top=8, att_max=20), gain=-1, dur=0.12, lp=7000, r=0.85 * t.wob()), H(t.v('bullet_hit', top=6, att_max=25), gain=-2, dur=0.12, lp=4500, r=0.85), H(t.c('thud_dull', att_max=30), gain=-4, dur=0.14, lp=450), L(t.v('spark_shower arc_buzz', top=5), at=0.03, gain=-13, dur=0.2, hp=800, lp=6500, fout=0.15)), 1.7, 0.06), 0.32, 0.18)

@cue(1, -17, 'a thick rope straining tighter and tighter, then something heavy lifted', 'a door creak|a zipper', window=0.4, exact=0.6)
def stake_windup(t):
    r = t.c('rope_tight m:rope_creak', top=6)
    return end(glue(mix((rise(r, 0.6, -13, 0.9, 0.75, 1.35), 0), (rise(t.c('m:leather_creak m:rope_creak', top=4), 0.6, -24, 1.0, 0.8, 1.2) * 0.7, 0), H(t.c('m:chain_hook lever', top=5), at=0.3, gain=-9, dur=0.14, lp=3000, r=0.8), (rise(filt(t.c('m:whoosh_heavy', cent_max=1500), 900, 'low'), 0.32, -16, 1.0, 0.8, 1.0), 0.28)), 1.6, 0.04), 0.6, 0.02)

@cue(1, -14, 'an iron peg hammered hard into stone, rope thrumming tight', 'a gunshot|a drum|a bell', window=0.4)
def stake_in(t):
    return end(glue(mix(H(t.c('m:stake_mallet lever', top=5, att_max=60), gain=0, dur=0.25, lp=3500, r=0.8), H(t.c('p:anvil m:iron_bolt', top=5, att_max=25), gain=-4, dur=0.2, lp=3800, r=0.7), H(t.c('stone_smash', att_max=40), gain=-5, dur=0.25, lp=4000, r=0.85), low(gain=-3, r=0.7, dur=0.2),
        L(t.c('rope_tight m:rope_creak', top=6), at=0.09, gain=-7, dur=0.5, lp=3500, r=0.8, fout=0.3)), 1.9, 0.09), 0.75, 0.4)

@cue(1, -18, 'a peg pulled out of gritty earth with a pop, then a thick rope dropping slack', 'a zipper|a cork|a tool dropped')
def stake_out(t):
    return end(glue(mix(L(t.c('dig_dirt m:gravel_drag claw_scrape', top=4), gain=-3, dur=0.18, lp=3500, r=0.8, fout=0.05), H(t.c('thud_dull', att_max=30), at=0.13, gain=-1, dur=0.16, lp=700, r=1.2), H(t.c('dig_dirt', n=1, top=5), at=0.13, gain=-3, dur=0.16, lp=4000, r=0.8), H(t.c('m:cloth_drop m:rope_drag m:leather_flap', top=4), at=0.3, gain=-3, dur=0.3, lp=1800, r=0.8)), 1.6, 0.07), 0.6, 0.28)

@cue(1, -17, 'a rope wound tight on a winch, ratchet clicking, straining', 'a zipper|a clock', window=0.4, exact=0.5)
def ride_windup(t):
    c = snap(t.c('m:ratchet_click pulley', top=6)); ts = quicken(0.1, 0.05, 0.5)
    return end(glue(mix((rise(t.c('rope_tight', top=6), 0.5, -10, 1.0, 0.8, 1.2), 0), *ticks(c, ts, np.linspace(-7, -2, len(ts)), 0.75, 0.07, 0.95, lp=4500), H(t.c('m:buckle_rattle m:leather_strap', top=4), gain=-7, dur=0.2, lp=4500)), 1.5, 0.05), 0.5, 0.02)

@cue(1, -15, 'a heavy body hauled up fast on a tight rope through a pulley, cloth rushing in the wind', 'a zipper|a car|a skateboard|beads', window=0.4)
def ride_up(t):
    p = filt(t.c('pulley2', top=3, secs_min=0.5), 3200, 'low'); w = t.c('sail', top=4, secs_min=0.4)
    return end(glue(mix(H(t.c('rope_tight m:rope_snap', top=5), gain=-3, dur=0.25, lp=3000, r=0.75), low(gain=-4, dur=0.2, r=0.7), bed(glide(steady(long(p, 1.6), 0.08, 0.6), 1.1, 0.75)[:int(1.0 * SR)], 0.01, -1, fin=0.02, fout=0.45), bed(glide(long(w, 1.4), 1.2, 0.8)[:int(1.0 * SR)], 0.04, -3, fin=0.06, fout=0.5, lp=2600), bed(long(filt(t.c('rope_tight', n=1, top=4), 2200, 'low'), 0.8), 0.05, -8, fin=0.05, fout=0.4)), 1.8, 0.07), 1.05, 0.5)

@cue(1, -15, 'a huge sail straining and flapping harder and harder in the wind, ropes creaking', 'a bird flapping|thunder|applause', window=0.4, exact=1.5)
def sail_crack(t):
    fl = [H(t.c('sail_snap m:canvas_snap sail', top=4, n=i), at=x, gain=-8 + i * 1.0, dur=0.2, lp=4500, r=0.65 + 0.03 * i) for i, x in enumerate([0.0, 0.32, 0.6, 0.85, 1.06, 1.24, 1.38])]
    return end(glue(mix((rise(t.c('sail', secs_min=0.8, top=6), 1.5, -14, 1.0, 0.7, 1.15), 0), (rise(t.c('rope_tight', top=5), 1.5, -12, 1.1, 0.6, 0.95) * 0.8, 0), *fl), 1.8, 0.08, 0.25), 1.5, 0.02)

@cue(1, -12, 'an enormous sail cracking open full of wind', 'a gunshot|thunder|a whip|an explosion', window=0.4)
def sail_open(t):
    return end(glue(mix(H(t.c('sail_snap m:canvas_snap', top=5, att_max=120), gain=0, dur=0.5, lp=5000, r=0.55), H(t.c('sail_snap', n=1, top=5), at=0.02, gain=-3, dur=0.5, lp=5500, r=0.75), low(gain=0, r=0.55, dur=0.4), L(t.c('sail', secs_min=0.8, top=6), at=0.15, gain=-6, dur=1.5, lp=3200, r=0.6, fin=0.03, fout=1.0),
        H(t.c('rope_tight', top=5), at=0.1, gain=-8, dur=0.7, lp=3000, r=0.7)), 2.0, 0.16, 0.5), 1.8, 0.9)

@cue(4, -21, 'a big cloth sail flapping once, lazily, in the wind', 'a bird flapping|paper|a zipper')
def cloth_flap(t):
    return end(glue(mix(L(t.v('sail', top=8), gain=0, dur=0.45, lp=2800, r=0.75 * t.wob(0.08), fin=0.03, fout=0.25), L(t.v('m:cloth_big m:leather_flap', top=5), at=0.03, gain=-6, dur=0.35, lp=2400, r=0.75, fin=0.02, fout=0.2)), 1.2, 0.03), 0.5, 0.25)

@cue(1, -14, 'a canvas kite tearing and its rope snapping', 'paper tearing|a gunshot|a zipper', window=0.4)
def kite_snap(t):
    return end(glue(mix(H(t.c('m:rope_snap m:whip_crack', top=5, att_max=60), gain=0, dur=0.25, lp=5500, r=0.8), H(t.c('big_rip', top=6), at=0.02, gain=-1, dur=0.6, lp=6000, r=0.75), low(gain=-5, dur=0.2), L(t.c('sail', top=5), at=0.3, gain=-5, dur=0.7, lp=3000, r=0.8, fout=0.45), H(t.c('m:stake_mallet lever', top=4), at=0.05, gain=-8, dur=0.2, lp=2500)), 1.8, 0.10, 0.25), 1.05, 0.5)

@cue(1, -15, 'a huge canvas sail snapped open, catching the wind, its rope pulled tight', 'a bird|paper|a zipper|a door', window=0.4)
def kite_up(t):
    return end(glue(mix(L(t.c('sail', top=4, secs_min=0.4), gain=-6, dur=0.4, lp=4500, r=0.9, fin=0.02, fout=0.1), H(t.c('m:canvas_snap sail_snap', top=5, cent_min=700), at=0.26, gain=0, dur=0.3, lp=6500, r=0.8), H(t.c('m:whip_crack', top=4), at=0.262, gain=-9, dur=0.12, lp=5000, r=0.6), low(at=0.26, gain=-5, dur=0.2, r=0.8), H(t.c('rope_tight m:rope_creak', top=5), at=0.36, gain=-6, dur=0.3, lp=3500, r=0.85), L(t.c('sail', n=1, top=4), at=0.32, gain=-6, dur=0.7, lp=3200, r=0.75, fout=0.4)), 1.7, 0.09, 0.25), 1.05, 0.5)


# ------------------------------------------------------------ everybody

def body(t, at=0.0, gain=0.0, r=0.9): return [H(t.c('body_fall', top=5, att_max=80), at=at, gain=gain, dur=0.5, lp=2600, r=r), H(t.c('thud_dull', att_max=30), at=at + 0.004, gain=gain - 4, dur=0.25, lp=380, r=r)]

@cue(1, -15, 'a giant falling dead with an iron chain and a bell clanking down', 'keys|a car crash', window=0.4)
def fall_sunday(t):
    return end(glue(mix(*body(t, 0.0, 0, 0.7), L(t.c('chain_heavy', secs_min=0.4), at=0.06, gain=-5, dur=0.8, lp=4500, r=0.8, fout=0.4), H(t.c('bell_dull', att_max=30), at=0.2, gain=-5, dur=0.9, r=0.65, lp=2200)), 1.7, 0.1), 1.2, 0.6)

@cue(1, -16, 'a person falling dead and a heavy rifle clattering onto stone', 'a chair falling|cutlery', window=0.4)
def fall_ines(t):
    return end(glue(mix(*body(t), H(t.c('gear_fall lever', top=5), at=0.15, gain=-3, dur=0.5, lp=4000, r=0.85), H(t.c('bolt_action'), at=0.2, gain=-8, dur=0.25, lp=4500, r=0.85)), 1.6, 0.09), 0.85, 0.4)

@cue(1, -16, 'a big beast collapsing with a last breath, a metal sign clattering down', 'a person talking|a cymbal', window=0.4)
def fall_koshen(t):
    return end(glue(mix(huff(t, 0.0, -4, 0.45, 0.75), *body(t, 0.12, 0, 0.78), H(t.c('sheet_metal', att_max=60), at=0.3, gain=-6, dur=0.7, lp=3500, r=0.75)), 1.6, 0.09), 1.1, 0.5)

@cue(1, -16, 'a thin steel frame folding up in a heap, lantern glass breaking, a relay clacking dead', 'cutlery|a car crash|a synthesizer|a whistle', window=0.4)
def fall_merjensy(t):
    hum = lampwork(t)[1]
    return end(glue(mix(bed(long(hum, 0.3), 0.0, -7, fin=0.002, fout=0.1, lp=900), H(t.c('breaker', n=1, att_max=30), at=0.13, gain=-1, dur=0.12, lp=4500, r=0.75), H(t.c('gear_fall thin_metal_step', top=5), at=0.0, gain=-3, dur=0.35, lp=4000, r=0.85),
        H(t.c('metal_break', top=5, att_max=40), at=0.2, gain=0, dur=0.6, lp=4500, r=0.8), H(t.c('glass_break', top=5, att_max=60), at=0.22, gain=-4, dur=0.6, lp=6500, r=0.85), H(t.c('thud_dull', att_max=30), at=0.2, gain=0, dur=0.25, lp=450, r=0.8),
        H(t.c('thin_metal_step', top=6, att_max=40), at=0.46, gain=-5, dur=0.2, lp=4500, r=0.8), H(t.c('thin_metal_step', top=6, n=1, att_max=40), at=0.62, gain=-9, dur=0.2, lp=4500, r=0.9)), 1.8, 0.09), 1.1, 0.5)

@cue(1, -16, 'a person falling dead with packs, rope and buckles', 'a chair falling|cutlery', window=0.4)
def fall_morra(t):
    return end(glue(mix(*body(t), H(t.c('gear_fall', top=5), at=0.1, gain=-5, dur=0.5, lp=3800), L(t.c('m:cloth_drop m:cloth_big', top=5), at=0.02, gain=-6, dur=0.4, lp=3000), H(t.c('m:buckle_rattle', top=4), at=0.2, gain=-12, dur=0.25, lp=5000)), 1.5, 0.08), 0.8, 0.4)

@cue(1, -16, 'a person falling dead onto stone and a gun dropping', 'a chair falling|cutlery', window=0.4)
def fall_gun(t):
    return end(glue(mix(*body(t), H(t.c('gear_fall', top=5, n=1), at=0.17, gain=-6, dur=0.4, lp=4000)), 1.5, 0.09), 0.75, 0.35)

@cue(3, -16, 'a short dull hit on meat and bone with a small iron bite', 'a drum|a beep|a door')
def hit(t):
    return end(glue(mix(H(t.v('m:flesh m:bone', top=5, att_max=15), gain=0, dur=0.08, lp=3800), H(t.c('m:iron_bolt bullet_hit', top=5, att_max=15), gain=-5, dur=0.05, lp=5500, r=0.9 * t.wob()), low(gain=-6, dur=0.07, r=1.2, lp=350)), 1.8, 0), 0.1, 0.05)

@cue(3, -20, 'a small dry tick, like a fingernail on bone', 'a beep|a drip|a computer mouse')
def hit_small(t):
    return end(glue(mix(H(t.v('m:bone m:ui_stone_tick', top=5, att_max=15), gain=0, dur=0.05, lp=4200, r=0.9 * t.wob()), H(t.c('m:flesh', att_max=20), gain=-7, dur=0.05, lp=2500)), 1.3, 0), 0.075, 0.045)

@cue(1, -14, 'a heavy iron deadbolt slamming shut, dark and final', 'a bell|a frying pan|a pipe|a coin')
def kill(t):
    return end(glue(mix(H(t.c('lever m:iron_bolt', top=6, att_max=40), gain=0, dur=0.22, lp=3200, r=0.72), H(t.c('thud_dull', att_max=20), gain=-1, dur=0.28, lp=420, r=0.8), low(gain=-2, r=0.7, dur=0.25), H(t.c('m:iron_bolt', top=6, n=1, att_max=30), at=0.085, gain=-3, dur=0.2, lp=2800, r=0.68), H(t.c('m:bone m:flesh', top=5), gain=-7, dur=0.1, lp=4000)), 2.0, 0.07), 0.4, 0.2)

@cue(3, -14, 'a hard blow to the body through leather and gear', 'a pillow|a drum|a punch in a cartoon')
def hurt(t):
    return end(glue(mix(H(t.v('m:flesh', top=6, att_max=25), gain=0, dur=0.18, lp=3600), H(t.v('m:leather_strap m:glove_slap', top=5, att_max=40), gain=-4, dur=0.14, lp=4500, r=0.8), H(t.v('m:iron_bolt lever', top=5, att_max=25), gain=-6, dur=0.09, lp=3500, r=0.75), H(t.c('thud_dull', att_max=20), gain=-1, dur=0.2, lp=450)), 1.9, 0.04), 0.27, 0.13)

@cue(3, -19, 'a light slap on leather', 'a drum|a hand clap')
def hurt_small(t):
    return end(glue(mix(H(t.v('m:leather_strap m:glove_slap m:palm_slap', top=4, att_max=30), gain=0, dur=0.09, lp=3500, r=0.85), H(t.v('m:flesh', top=6, att_max=25), gain=-3, dur=0.09, lp=2000)), 1.4, 0), 0.12, 0.06)

@cue(4, -17, 'a bullet whizzing close past the ear', 'a laser|a car|a bird')
def near_miss(t):
    return end(glue(mix(H(t.v('bullet_by', top=8), gain=0, dur=0.26, lp=7000, r=0.95 * t.wob(0.06)), H(t.v('m:whip_flick', top=5, att_max=40), gain=-7, dur=0.06, lp=7000)), 1.4, 0.05), 0.3, 0.15)

@cue(1, -16, 'a heavy iron latch cocked close by with one short dark iron ring', 'a bell|a synthesizer|a beep|a door|a gun reloading', window=0.4)
def ult_ready(t):
    h = t.c('horn_low', top=3); h = steady(norm(h[int(0.2 * SR):]), 0.3, 0.8); h = filt(rate(long(h, 1.0, 0.25), 0.66), 900, 'low')[:int(0.85 * SR)]
    return end(glue(mix(H(t.c('m:iron_bolt', top=5, att_max=25), gain=0, dur=0.1, lp=5000, r=0.78), H(t.c('iron_knock', top=5), gain=0, dur=0.4, lp=2400, r=0.62), H(t.c('m:ratchet_click', top=6), at=0.0, gain=-4, dur=0.06, lp=5000, r=0.7), H(t.c('m:iron_bolt', top=5, n=1, att_max=25), at=0.075, gain=-1, dur=0.12, lp=3800, r=0.65), low(at=0.075, gain=-2, r=0.7, dur=0.3),
        H(t.c('sheet_metal', top=6, ring_min=0.3), at=0.075, gain=-9, dur=0.8, lp=1100, r=0.5, fout=0.65), bed(h, 0.02, -5, fin=0.03, fout=0.6)), 2.1, 0.09, 0.35), 0.95, 0.5)

@cue(1, -20, 'a slow heavy heartbeat', 'a kick drum|knocking', window=None, loop=True)
def low_health(t):
    n = int(1.05 * SR); x = np.zeros(n * 2)
    a = snap(t.c('m:heartbeat', top=8, att_max=120)); a = fade(norm(filt(a, 260, 'low'))[:int(0.26 * SR)], 0.004, 0.16)
    for k in range(2):
        for at, g, r in [(0.02, 0, 1.0), (0.32, -4, 0.9)]:
            b = rate(a, r) * db(g); i = k * n + int(at * SR); x[i:i + len(b)] += b[:len(x) - i]
    return np.tanh(norm(x) * 1.8)

SURE = 'a drum|a door|typing|a hand clap'

def stepping(name, says, make, variants, target=-20):
    for surface, words in dict(stone='on stone', wood='on hollow wooden planks', water='splashing in shallow water').items():
        def fn(t, surface=surface): return make(t, surface)
        fn.__name__ = f'step_{name}_{surface}'
        cue(variants, target, f'{says} {words}', SURE)(fn)

def ground(t, surface, gain, r=1.0, dur=0.2):
    """What the floor adds, whoever walks."""
    if surface == 'stone': return [H(t.v('boot_stone p:step_stone', top=6, att_max=40), gain=gain - 7, dur=dur * 0.7, hp=500, lp=5000, r=r)]
    if surface == 'wood': return [H(t.v('boot_wood p:step_wood', top=6, att_max=40), gain=gain, dur=dur, lp=2600, r=r * 0.85), H(t.c('m:wood_thud_low', top=5, att_max=40), gain=gain - 3, dur=dur, lp=600, r=r * t.wob())]
    return [H(t.v('boot_water p:step_water', top=8), gain=gain + 1, dur=dur * 1.5, hp=120, lp=5200, r=r * 0.85 * t.wob())]

def heavy(t, s):
    return end(glue(mix(H(t.v('boot_heavy', top=6, att_max=50), gain=0, dur=0.28, lp=2600, r=0.75 * t.wob()), H(t.c('thud_dull', att_max=30), gain=-1, dur=0.24, lp=260, r=0.75), *ground(t, s, -4, 0.8, 0.26),
        L(t.v('m:chain_jingle m:chain_rattle chain_heavy', top=5), at=0.05, gain=-11, dur=0.22, lp=4800, r=0.85, fout=0.12)), 1.6, 0.06), 0.38, 0.16)
def boots(t, s):
    if s == 'stone': l = [H(t.v('p:step_stone boot_stone', top=5, att_max=40), gain=0, dur=0.2, lp=5000, r=0.95 * t.wob()), H(t.v('boot_stone', top=6, att_max=50), gain=-6, dur=0.16, hp=400, lp=5000)]
    else: l = ground(t, s, 0) + [H(t.v('p:step_stone', top=5, att_max=40), gain=-9, dur=0.14, lp=1200)]
    return end(glue(mix(*l, H(t.c('thud_dull', att_max=30), gain=-9, dur=0.12, lp=300, r=1.1)), 1.4, 0.05), 0.3 if s == 'water' else 0.24, 0.12)
def paws(t, s):
    """Claws first, then the wide soft pad and the weight: the ticks are what tells it from a boot."""
    dry = s == 'stone'; k = t.wob(0.06); g = {'stone': 0, 'wood': -1, 'water': -3}[s]
    claws = [H(t.v('claw_tick', top=4, n=i), at=x, gain=g - y, dur=0.03, hp=900, lp=7000 if dry else 5200, r=q * k) for i, (x, y, q) in enumerate([(0.0, 1, 0.72), (0.013, 3, 0.62), (0.03, 5, 0.8)])]
    drag = H(t.v('claw_drag', top=3), at=0.03, gain=g - 7 + (3 if s == 'wood' else 0), dur=0.07, hp=700, lp=5000, r=0.85 * k)
    return end(glue(mix(*claws, drag, H(t.v('paw_step m:foot_push', top=6, att_max=60), at=0.02, gain=-1, dur=0.2, lp=1300, r=0.62 * k), H(t.c('thud_dull m:weight', top=4, att_max=40), at=0.02, gain=-2, dur=0.2, lp=280, r=0.8),
        *([H(t.v('m:flesh', top=4), at=0.018, gain=-5, dur=0.14, lp=1800, r=0.7)] if s == 'water' else []), *[(a, at + 0.018) for a, at in ground(t, s, -7 if s != 'water' else -4, 0.7)]), 1.5, 0.05), 0.34 if s == 'water' else 0.27, 0.13)
def thin(t, s):
    return end(glue(mix(H(t.v('thin_metal_step', top=6, att_max=40), gain=0, dur=0.16, lp=5000, hp=250, r=0.95 * t.wob()), H(t.v('servo', top=5), at=0.03, gain=-13, dur=0.12, lp=4500), *ground(t, s, -6, 1.2, 0.15)), 1.4, 0.05), 0.3 if s == 'water' else 0.22, 0.1)

stepping('heavy', 'a giant in heavy boots stomping once with a chain rattling,', heavy, 3)
stepping('boots', 'one boot footstep', boots, 4)
stepping('paws', 'one heavy step of a big clawed beast, claws clicking', paws, 3)
stepping('thin', 'one light mechanical metal footstep of a thin robot', thin, 3)

def landing(name, says, make):
    def fn(t):
        a = make(t, 'stone'); b = make(Pick(t.name, t.g, t.i + 1), 'stone')
        return end(glue(mix((norm(a), 0), (norm(b, -5), 0.045), H(t.c('p:jump_land m:weight', top=4, att_max=60), gain=-2, dur=0.24, lp=900), H(t.v('m:cloth', top=5), at=0.01, gain=-16, dur=0.2, lp=3500)), 1.5, 0.07), 0.45, 0.2)
    fn.__name__ = f'land_{name}'; cue(2, -17, says, SURE)(fn)
landing('heavy', 'a giant landing hard with chains rattling', heavy); landing('boots', 'boots landing hard on stone after a jump', boots)
landing('paws', 'a big barefoot beast landing on stone', paws); landing('thin', 'a thin metal robot landing on stone', thin)


# ------------------------------------------------------------ the plain gun and the match

@cue(4, -13, 'one shot of a heavy old pistol, loud and close', 'a snare drum|a firework|a door|paper')
def shot(t):
    r = t.wob(0.03)
    return end(glue(mix(H(t.c('p:gun_shot', top=6, att_max=20), gain=0, dur=0.2, lp=8000, r=0.9 * r), low(gain=0, r=0.8 * r, lp=240, dur=0.2), H(t.v('m:iron_bolt bolt_action', top=5, att_max=30), at=0.05, gain=-12, dur=0.1, lp=4500), H(t.c('rifle_tail'), at=0.03, gain=-17, dur=0.4, lp=2200)), 2.6, 0.12, 0.2), 0.45, 0.24)

@cue(3, -16, 'a gunshot a long way off outdoors, dull, with a long dark echo off stone', 'thunder|a drum|a firework|a cannon|a door')
def shot_far(t):
    k = [0.86, 1.0, 0.93][t.i % 3]; s = [K._wavof('337241_1'), t.c('p:gun_shot', top=8, att_max=20), K._wavof('337241_1')][t.i % 3]; o = t.c('shot_open', top=3)
    ech = [H(s, at=x * (1 + 0.12 * t.i), gain=g, dur=0.4, lp=lp, r=k * 0.96) for x, g, lp in [(0.11, -9, 1300), (0.25, -13, 900), (0.44, -17, 650)]]
    a = mix(H(s, gain=0, dur=0.4, lp=1900, hp=140, r=k), H(o, gain=-4, dur=0.9, lp=1300, r=k, fout=0.7), low(gain=-9, r=0.9 * k, lp=300, dur=0.18), *ech)
    a = filt(a, 2300, 'low'); a[:int(0.004 * SR)] *= np.linspace(0, 1, int(0.004 * SR))
    return end(B.room(np.tanh(norm(filt(a, 90, 'high')) * 1.5), 0.7, 0.26, lp=1300), 1.15, 0.6)

@cue(1, -18, 'a heavy gun reloaded, magazine out, magazine in, slide home', 'typing|a door|cutlery', window=0.4, exact=1.5)
def reload(t):
    return end(glue(mix(H(t.c('p:reload', top=6), at=0.01, gain=-4, dur=0.18, lp=4500, r=0.8), H(t.c('p:reload', top=6, n=1), at=0.7, gain=-1, dur=0.22, lp=4000, r=0.75), H(t.c('m:iron_bolt', att_max=30), at=0.71, gain=-6, dur=0.14, lp=1800, r=0.7),
        H(t.c('bolt_action', top=5, secs_min=0.2), at=1.18, gain=0, dur=0.28, lp=4800, r=0.85), L(t.c('m:cloth', top=4), at=0.3, gain=-19, dur=0.35, lp=2600)), 1.5, 0.05), 1.5, 0.05)

@cue(1, -20, 'the dry heavy click of an empty gun', 'a computer mouse|a pen|a door')
def empty(t):
    return end(glue(mix(H(t.c('p:dryfire m:trigger_click', top=5, att_max=30), gain=0, dur=0.1, lp=4500, r=0.8), H(t.c('m:iron_bolt', att_max=30), at=0.004, gain=-5, dur=0.09, lp=2500, r=0.8)), 1.5, 0.03), 0.16, 0.07)

@cue(2, -19, 'boots pushing off stone, clothes and gear', 'a zipper|paper')
def jump(t):
    return end(glue(mix(H(t.v('p:step_stone boot_stone', top=5, att_max=50), gain=0, dur=0.12, lp=3500, r=1.05), L(t.v('m:cloth', top=6), at=0.02, gain=-5, dur=0.2, lp=3200, fout=0.12), H(t.v('m:leather_creak m:leather_strap', top=5), at=0.01, gain=-8, dur=0.14, lp=4000)), 1.4, 0.04), 0.25, 0.12)

HALL = dict(wet=0.13, size=0.55)

def drum(t, at, gain=0.0, r=0.8, n=0, dur=0.9): return H(t.c('m:drum_low m:bass_drum', top=6, n=n, att_max=50), at=at, gain=gain, dur=dur, lp=900, r=r)
def slam(t, at, gain=0.0, r=0.8, n=0, dur=0.7): return H(t.c('lever iron_drop', top=5, n=n, att_max=40), at=at, gain=gain, dur=dur, lp=3000, r=r)
def lowhorn(t, at, gain, r, dur, r1=None, n=0):
    a = t.c('low_horn m:horn_low', top=5, n=n, secs_min=1.0); a = long(steady(norm(a), 0.3, 0.6), dur * max(r, r1 or r) + 0.3, 0.3)
    return bed(glide(a, r, r1 or r)[:int(dur * SR)], at, gain, fin=0.07, fout=dur * 0.5, lp=1500)
def crank(t, secs, r0, r1): return glide(long(steady(norm(t.c('dynamo', top=6, secs_min=1.0)), 0.3, 0.6), secs * max(r0, r1) + 0.3, 0.25), r0, r1)[:int(secs * SR)]

@cue(1, -15, 'heavy iron machinery catching and starting up with two iron blows and a low horn', 'a bell|a car|a train horn', window=0.4)
def captured_us(t):
    return end(glue(mix(slam(t, 0.0, -2, 0.75), drum(t, 0.0, -2), slam(t, 0.28, 0, 0.9), drum(t, 0.28, 0, 0.95), bed(crank(t, 1.5, 0.6, 1.15), 0.05, -6, fin=0.1, fout=0.6, lp=2600), lowhorn(t, 0.3, -5, 1.0, 1.5)), 1.8, **HALL), 1.9, 0.7)

@cue(1, -15, 'an iron door booming shut and a machine grinding to a halt', 'a bell|a car|thunder', window=0.4)
def captured_them(t):
    return end(glue(mix(H(t.c('p:door', top=3), gain=0, dur=1.2, lp=1800, r=0.8), drum(t, 0.0, -1, 0.65), bed(crank(t, 1.4, 0.95, 0.3), 0.05, -6, fin=0.02, fout=0.7, lp=2000), lowhorn(t, 0.25, -7, 0.8, 1.5, 0.66)), 1.8, **HALL), 1.9, 0.8)

def horn(t, at, gain, r, dur, r1=None, n=0, fin=0.03, bend=0.45):
    """One raw low horn, bent once from r to r1 and held there: a call, never a tune."""
    a = t.c('horn_low', top=3, n=n); top = max(r, r1 or r); a = long(steady(norm(a[int(0.12 * SR):]), 0.3, 0.7), dur * top + 0.4, 0.3)
    k = np.concatenate([r + ((r1 or r) - r) * (0.5 - 0.5 * np.cos(np.linspace(0, np.pi, int(bend * SR)))), np.full(int(dur * SR), r1 or r)])[:int(dur * SR)]
    x = np.interp(np.cumsum(k), np.arange(len(a)), a)
    return bed(x, at, gain, fin=fin, fout=dur * 0.5, lp=1500)

def blow(t, at=0.0, gain=0.0, r=0.75, dur=1.0):
    """The blow that all the calls begin with: the war drum, iron and the ground, as one."""
    return [H(t.c('war_drum', top=3), at=at, gain=gain, dur=dur, lp=1000, r=r), H(t.c('iron_knock', top=5), at=at, gain=gain - 2, dur=dur * 0.7, lp=2600, r=r), low(at=at, gain=gain - 2, r=0.6, dur=0.35)]

@cue(1, -14, 'one heavy iron and drum blow with a chain and a bold low horn rising', 'keys|a car crash|a bell|a sad trombone', window=0.4)
def stolen_us(t):
    return end(glue(mix(*blow(t, 0, 0, 0.8), L(t.c('chain_iron', top=6), at=0.0, gain=-6, dur=0.5, lp=3000, r=0.7, fout=0.3), horn(t, 0.02, 1, 0.78, 1.6, 1.12, bend=0.38)), 2.0, **HALL), 1.8, 0.8)

@cue(1, -14, 'one heavy iron and drum blow with a chain and a dark low horn sinking', 'keys|a car crash|a bell|a sad trombone|a cow', window=0.4)
def stolen_them(t):
    return end(glue(mix(*blow(t, 0, 0, 0.62), L(t.c('chain_iron', top=6), at=0.0, gain=-7, dur=0.6, lp=2400, r=0.55, fout=0.35), horn(t, 0.02, 0, 0.82, 1.7, 0.56, bend=1.1)), 2.0, **HALL), 1.9, 0.85)

@cue(1, -17, 'a massive old iron gate grinding open on chains, ending in a thud', 'a car|a train|a scream', window=0.4)
def tunnels(t):
    g = t.c('p:gate', top=3, secs_min=1.0)
    return end(glue(mix(L(g, gain=0, dur=1.7, lp=2800, r=0.7, fin=0.05, fout=0.35), bed(long(t.c('chain_heavy m:gate_chain', top=5, secs_min=0.4), 1.6, 0.2), 0.05, -9, fin=0.1, fout=0.2, lp=3500), slam(t, 1.66, -1, 0.7), drum(t, 1.66, -2, 0.7)), 1.7, **HALL), 2.4, 0.6)

@cue(1, -14, 'two war drum blows with iron and one long deep horn', 'a bell|a train horn|a ship leaving', window=0.4)
def round_won(t):
    return end(glue(mix(drum(t, 0, 0, 0.8), slam(t, 0, -2, 0.75), drum(t, 0.36, 0, 0.95), slam(t, 0.36, -2, 0.85), lowhorn(t, 0.38, -2, 1.0, 1.8, 1.0)), 1.8, **HALL), 2.3, 0.9)

@cue(1, -14, 'a deep horn sinking and a heavy iron door shutting', 'a bell|a car|a cow', window=0.4)
def round_lost(t):
    return end(glue(mix(H(t.c('p:door', top=3), gain=0, dur=1.1, lp=1600, r=0.75), drum(t, 0, 0, 0.6), lowhorn(t, 0.15, -2, 0.8, 1.9, 0.6), L(t.c('metal_groan', secs_min=0.6), at=0.5, gain=-10, dur=1.2, lp=1800, r=0.6, fout=0.7)), 1.8, **HALL), 2.3, 1.0)

@cue(1, -15, 'a huge iron bolt shutting with a drum under it and one flat low horn that dies away', 'a bell|a car door|a gun|a footstep', window=0.4)
def round_none(t):
    return end(glue(mix(*blow(t, 0, 0, 0.68), H(t.c('m:iron_bolt', att_max=30), at=0.004, gain=-4, dur=0.2, lp=3000, r=0.6), H(t.c('iron_slam', top=5, att_max=30), at=0.0, gain=-3, dur=0.5, lp=2000, r=0.65), horn(t, 0.02, -3, 0.72, 1.5)), 2.0, **HALL), 1.7, 0.9)

@cue(1, -13, 'one massive iron and drum blow and a raw deep horn swelling upward in triumph', 'a bell|a train horn|a car|a brass band|a melody', window=0.4)
def match_won(t):
    a = horn(t, 0.02, 2, 0.62, 3.4, 0.98, bend=1.0); b = horn(t, 0.05, -5, 0.31, 3.3, 0.49, bend=1.0)
    return end(glue(mix(*blow(t, 0, 2, 0.66, 1.6), L(t.c('chain_iron', top=6), at=0.0, gain=-5, dur=0.9, lp=2800, r=0.6, fout=0.6), a, b, H(t.c('quake m:earth_rumble', secs_min=0.8), at=0.02, gain=-8, dur=1.8, lp=150)), 2.1, 0.17, 0.7), 3.6, 1.6)

@cue(1, -13, 'one crushing iron and drum blow and a deep horn sinking into nothing', 'a bell|a cow|a car|a melody', window=0.4)
def match_lost(t):
    return end(glue(mix(*blow(t, 0, 2, 0.5, 1.9), H(t.c('p:door', top=3), gain=-2, dur=1.2, lp=1300, r=0.62), horn(t, 0.02, 1, 0.72, 3.6, 0.4, bend=2.2), horn(t, 0.05, -6, 0.36, 3.4, 0.2, bend=2.2),
        L(t.c('metal_groan', secs_min=0.6), at=0.6, gain=-13, dur=1.6, lp=1200, r=0.5, fin=0.3, fout=1.0)), 2.1, 0.17, 0.7), 3.7, 1.8)

@cue(1, -18, 'a very heavy old cart rolling slowly on stone, axles groaning', 'a car|a train|a washing machine', window=None, loop=True)
def cart_loop(t):
    n = 8.0
    def lay(a, secs=n): return steady(norm(long(a, secs, 0.5)), 0.5, 0.6)
    roll = lay(filt(rate(B.cut(437085, 12.0, n * 0.62), 0.6), 900, 'low')); grit = lay(filt(filt(rate(B.cut(437085, 25.0, n * 0.75), 0.72), 200, 'high'), 3000, 'low'))
    x = roll * 0.9 + grit * 0.35 + lay(filt(t.c('rubble_fall quake', top=5, secs_min=1.0), 1500, 'low')) * 0.25
    for i, at in enumerate([0.4, 2.35, 4.3, 6.2]):       # the axle groans once a turn, the ropes give
        for a, _ in [L(t.c('metal_groan', n=i % 2, secs_min=0.5), gain=-6, dur=1.2, r=0.55, lp=1500, fin=0.15, fout=0.5), L(t.c('m:rope_creak rope_tight', n=i % 2, top=4), gain=-12, dur=0.5, r=0.8, lp=2500, fin=0.05, fout=0.2)]:
            k = int(at * SR); x[k:k + len(a)] += a[:len(x) - k]
    return seamless(np.tanh(norm(filt(x, 40, 'high')) * 1.9), 0.4)

@cue(1, -20, 'a slow iron ratchet and stone gears turned by hand, ropes creaking', 'a chainsaw|an engine|a clock|a sewing machine', window=None, loop=True)
def capture_loop(t):
    n = 4.0; x = np.zeros(int(n * SR)); c = t.c('m:ratchet_click lever', top=6, att_max=120); d = t.c('m:iron_bolt lever', top=5, n=1, att_max=40)
    bedd = steady(norm(long(filt(t.c('m:stone_slide m:gravel_drag', top=5, secs_min=0.3), 1100, 'low'), n, 0.12)), 0.4, 0.8); x += bedd[:len(x)] * 0.22
    def put(l):
        a, at = l; k = int(at * SR)
        idx = (np.arange(len(a)) + k) % len(x); np.add.at(x, idx, a)
    for i in range(8):                                    # two teeth a second, every fourth one heavier
        put(H(c, at=0.02 + i * 0.5, gain=-3 if i % 4 else 0, dur=0.14, lp=3800, r=0.72 + 0.02 * (i % 3)))
        put(H(d, at=0.05 + i * 0.5, gain=-8 if i % 4 else -3, dur=0.2, lp=1800, r=0.7))
    put(L(t.c('rope_tight m:rope_creak', top=5), at=0.7, gain=-8, dur=0.7, lp=2600, r=0.75, fin=0.05, fout=0.3)); put(L(t.c('rope_tight', n=1, top=5), at=2.7, gain=-9, dur=0.7, lp=2600, r=0.7, fin=0.05, fout=0.3))
    return np.tanh(norm(x) * 1.7)

@cue(1, -34, 'the low quiet air of a huge stone ruin, something creaking far off', 'a waterfall|a vacuum cleaner|a plane|a whistle|howling wind', window=None, loop=True)
def ambient(t):
    n = 32.0; out = np.zeros((int(n * SR), 2))
    for ch, (w, s) in enumerate([(4.0, 1.0), (10.5, 11.0)]):
        air = B.cut(527281, w, n)
        for _ in range(3): air = filt(air, 190, 'low')
        air = steady(norm(filt(air, 42, 'high')), 1.2, 0.95); water = steady(norm(filt(B.cut(506299, s, n), 1100, 'low')), 1.5, 0.85)
        out[:, ch] = norm(np.resize(air, len(out))) * 0.75 + norm(np.resize(water, len(out))) * 0.2
    far = [('metal_groan', 0, 3.0, .45, .2, -11), ('m:stone_slide', 0, 7.5, .6, .75, -13), ('rope_tight', 0, 12.0, .6, .6, -14), ('metal_groan', 1, 17.0, .4, .85, -12), ('rubble_fall', 0, 22.0, .8, .35, -14), ('chain_iron', 0, 26.5, .6, .1, -15)]
    for cat, k, at, r, pan, g in far:
        a, _ = L(t.c(cat, n=k, top=5), r=r, lp=900, fin=0.1, fout=0.8, dur=2.5); a = norm(B.room(a, 1.8, 0.7, lp=800), g); i = int(at * SR); a = a[:len(out) - i]
        out[i:i + len(a), 0] += a * np.sqrt(1 - pan); out[i:i + len(a), 1] += a * np.sqrt(pan)
    return seamless(out, 2.0)


# ------------------------------------------------------------ making them

BAD = ['a synthesized electronic beep', 'an arcade video game jingle', 'a magical sparkle chime', 'a cartoon sound effect', 'a video transition swoosh', 'a musical melody']


def files(name): return [f'{name}_{i + 1}' for i in range(S[name]['n'])] if S[name]['n'] > 1 else [name]


def make(name, g, v):
    """One finished take, levelled: (samples, sources)."""
    s = S[name]; B.used.clear(); B.rng = np.random.default_rng(abs(hash((g, v))) % 1000)
    a = s['fn'](Pick(name, g, v))
    if not s['loop']:
        nz = np.flatnonzero(np.abs(a) > 0.012 * np.abs(a).max())
        if not s['exact']: a = a[max(0, nz[0] - int(0.001 * SR)):nz[-1] + 1]
        a = fade(a, 0.001, 0.008 if len(a) > 0.1 * SR else 0.02)
    return B.level(a, s['target'], s['window']), dict(B.used)


def write(path, a):
    B.write(path, a)
    for _ in range(3):              # Vorbis can overshoot
        pk = np.abs(sf.read(path)[0]).max()
        if pk <= db(-0.8): break
        a = a * db(-1.0) / pk; B.write(path, a)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]; tries = next((int(a[8:]) for a in sys.argv if a.startswith('--tries=')), 10)
    names = args or list(S); mp = os.path.join(K.HERE, 'built', 'heroes.json'); info = json.load(open(mp)) if os.path.exists(mp) else {}
    choice = {}
    if '--keep' in sys.argv: choice = {n: info[n]['try'] for n in names if n in info}
    todo = [n for n in names if n not in choice]
    if todo:
        with tempfile.TemporaryDirectory(dir=os.environ.get('XDG_RUNTIME_DIR', '/tmp')) as tmp:
            rows = []
            for n in todo:
                for g in range(tries):
                    try:
                        for v in range(min(S[n]['n'], 3)):
                            a, _ = make(n, g, v); p = f'{tmp}/{n}-{g}-{v}.wav'; sf.write(p, a[:int(6 * SR)], SR, subtype='PCM_16'); rows.append((n, g, p))
                    except Exception as e: print('!!', n, g, type(e).__name__, e, flush=True)
                print('.', end='', flush=True)
            print(flush=True)
            from clap_score import Clap
            c = Clap(); emb = c.audio_emb([p for _, _, p in rows])
        for n in todo:
            says = c.text_emb([S[n]['says']] + S[n]['nots'] + BAD); got = {}
            for (m, g, _), e in zip(rows, emb):
                if m == n:
                    q = (e @ says.T).tolist(); got.setdefault(g, []).append((q[0] - max(q[1:]), q[0]))
            best = sorted(got, key=lambda g: -(np.mean([x[0] for x in got[g]]) + 0.5 * np.mean([x[1] for x in got[g]])))
            choice[n] = best[0]; info.setdefault(n, {})['order'] = best
            info[n]['clap'] = [round(float(np.mean([x[k] for x in got[best[0]]])), 3) for k in (0, 1)]
    for n in names:
        s = S[n]; src = {}
        for v, f in enumerate(files(n)):
            a, used = make(n, choice[n], v); write(f'{OUT}/{f}.ogg', a); src.update(used)
        info.setdefault(n, {}).update({'try': choice[n], 'sources': src, 'target': s['target'], 'window': s['window'], 'exact': s['exact'], 'loop': s['loop'], 'files': files(n)})
        print(f"{n:18} try {choice[n]:2} margin {info[n].get('clap', ['?', '?'])}", flush=True)
        save(mp, n, info[n])


def save(path, name, row):
    """Several builders may run at once."""
    with open(path + '.lock', 'w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        info = json.load(open(path)) if os.path.exists(path) else {}
        info[name] = row; json.dump(info, open(path + '.new', 'w'), indent=1); os.replace(path + '.new', path)


if __name__ == '__main__':
    sys.path.insert(0, '~/projects/moba-art/audio/clap')
    main()
