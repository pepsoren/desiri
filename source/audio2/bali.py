"""Bali: seasoned wood under load and cut linen. The gesture is a held breath, then one straight clean stroke.

  . ../audio/env.sh; nice -n 19 $PY bali.py [sound ...]

A long hardwood shaft that slides through a palm, is stopped in the hand, bends and shivers; the blade is a short dry edge and
never rings. No room is baked in: on these short dry blows it reads as a gunshot, and the game has its own. Quiet and exact: no flourish, no swoosh, no voice beyond breath. Spec and lengths: work/sound2/reels/bali/SPEC.md.
"""
from kit import *
import mender as M                              # builds nothing when it is imported
from mender import cut, sharp, hit, of, run, ease, held, step_, bed, W, V, BODY, PAT, FLESH, RUBBLE
S.clear()

# ---- recordings, each scored by material first (work/sound2/reels/bali/SPEC.md)
STAFF = [(434979, 3.94), (434979, 5.73), (434979, 7.17), (434979, 10.14), (774269, .39), (434979, 8.42)]     # a staff struck, or stopped in a bare hand. Not 434979 at 1.02 (a rifle's bolt), not 531877 (pitched down it is a shot). Under 6 kHz they stop being wood and become shots
ROD = [(774269, .39), (434979, 7.17)]     # 593178 is metal
CREAKS = [(506661, .42, .40), (506662, .0, .42), (506659, .05, .50), (506665, .05, .33)]     # long boards bent. 506664 is a spring, 506660 a latch
PALM = [(527407, .24, .42), (560349, .26, .16), (527407, .34, .32)]                                                                          # a dry hand along wood. 682869 is a gun
LINEN = [(391447, .62), (493448, .27), (391448, 9.78), (493408, .21), (494790, .27), (391945, .22), (493404, .22), (391447, 3.64), (852785, 3.47), (391448, 6.88), (391448, .64), (391448, 2.29)]    # a shirt and sheets snapped once: where each is loudest
FLAP = (701647, 5.55)                                                                                                                        # cloth in wind
AIR = [(422510, .07), (422512, .07), (422499, .07), (422500, .06), (352719, .12)]
INTO = [(504618, .36), (411742, .36)]                                                                                                        # a blade driven in. 363066 is a whip and a gun, 344404 a bolt
MEAT = FLESH[:2]                                                                                                                             # 649968 is a bolt and glass, 649978 wet
EDGE = [(743259, .02), (816680, .32), (743258, .02), (816680, .44)]                                                                          # short dry steel
DIRT = [(319216, t) for t in (1.27, 2.51, 3.79, 5.06, 6.42, 9.16, 10.41, 11.64)]
EARTH = [(504289, .22), (504290, .35), (504285, .10), (504287, .68)]                                                                        # a sole turning in dirt
PUNCH = [(884019, 1.07), (753427, 1.29), (853588, 2.06), (884019, 3.27), (753427, 3.92), (853588, 4.69), (753427, 5.78), (853588, 7.26), (753427, 8.44), (884019, 5.67)]
CORD = [(137711, 17.30), (802697, 1.46), (137711, 14.35)]
QUIVER = [(534946, .165), (534943, .155), (534949, .66)]                                                                                      # an arrow stands and trembles

def swing(i, t, ahead, after, semis=0, hp=60, lp=12000, look=.09):
    """A piece round its loudest moment, which comes `ahead` seconds in: cloth and air have no edge, they arrive."""
    r = st(semis); s = max(0, t - look); a = cut(i, s, look * 2); p = s + np.argmax(follower(np.abs(a), 1, 12)) / SR; s = max(0, p - ahead * r)
    a = rate(cut(i, s, (p - s) + after * r + .02), r); lead = ahead - (p - s) / r
    a = band(np.concatenate([np.zeros(int(max(0, lead) * SR)), a]), hp, lp, 2); return norm(fade(pad(a, int((ahead + after) * SR)), min(.02, ahead * .7), after * .75))
def linen(k, ahead=.045, after=.2, semis=0, hp=230, lp=11000): return swing(*LINEN[k % 12], ahead, after, semis, hp, lp)
def air(k, ahead=.05, after=.09, semis=0, hp=260, lp=3500): return swing(*AIR[k % 5], ahead, after, semis, hp, lp)
def wood(k, secs, semis=0, hp=170, lp=8000, soft=.001, **kw): return of(STAFF, k, secs, semis, hp=hp, lp=lp, soft=soft, **kw)
def stretch(i, t, d, secs):
    """So much of a recording, brought to `secs` by tape, but never more than four semitones."""
    r = float(np.clip(d / secs, .8, 1.26)); a = rate(cut(i, t, min(d, secs * r) + .01), r); return looped(a, secs + .01, .03) if len(a) < secs * SR else a
def palm(k, secs, hp=700, lp=12000):
    """The shaft runs through the hand, faster and faster, and is stopped."""
    a = norm(band(pad(stretch(*PALM[k % 3], secs), int(secs * SR)), hp, lp, 2)); return fade(ease(norm(even(a, .04, .6)), [(0, -16), (secs * .75, -2), (secs, 0)]), .008, .008)
def run_in(k, secs, semis=0):
    """The shaft goes on through the hands for a moment after the point has met something: what no gun has."""
    return norm(ease(palm(k, secs, 350, 4500)[::-1], [(0, -3), (secs * .3, 0), (secs, -14)]))
def drag(k, secs, hp=300, lp=4500):
    """A blade or a sole grates along something for a moment. Under a dry blow it is what no gun has (material score of the wall: gun 26 without, 5 with it)."""
    return norm(fade(band(cut(*EARTH[k % 4], secs + .03), hp, lp, 2)[:int(secs * SR)], .006, secs * .4))
def creak(k, secs, semis=0, hp=130, lp=8500):
    i, t, d = CREAKS[k % 4]; r = st(semis); a = rate(cut(i, t, min(d, secs * r) + .02), r); return norm(fade(band(pad(a, int(secs * SR)), hp, lp, 2), .004, min(.03, secs * .3)))
def nose(secs, start=2.0, hp=350, lp=6000, r=1.0):
    """Breath drawn in through the nose, short."""
    return norm(fade(band(rate(cut(569568, start - .1, secs * r + .05), r), hp, lp, 2), .02, .01))
def out(secs, semis=0, hp=250, lp=6500):
    """Breath let go through the teeth, no voice in it."""
    return norm(fade(band(rate(cut(638611, .22, secs * st(semis) + .05), st(semis)), hp, lp, 2), .008, secs * .7))
def flutter(secs, t=0, r=1.0, hp=150, lp=11000):
    """Linen streaming after him. Never levelled: levelled cloth is a plastic bag."""
    a = band(rate(cut(FLAP[0], 6.35 + .5 * (t % 2), min(secs * r, 1.0) + .05), r), hp, lp, 2); return norm(fade(a[:int(secs * SR)], .02, secs * .35))
def turn(k, secs, hp=250, lp=8000, r=1.0):
    i, t = EARTH[k % 4]; return norm(fade(band(rate(cut(i, t, secs * r + .03), r), hp, lp, 2), .006, secs * .4))
def body(secs, semis=0, lp=480, stay=.17):
    """A body's weight that stays for a moment. The recording holds a second thump at .18 s: only its first one is used."""
    return held(mix((hit(BODY, .165, semis, hp=45, lp=lp, soft=.005, fout=.06), 0, 0), (hit(PAT, secs, semis - 4, hp=45, lp=min(lp, 420), soft=.008), .012, -4)), stay)
def shiver(k, secs, semis=0, hp=130, lp=3500):
    """What stands in something trembles, less and less."""
    return ease(of(QUIVER, k, secs, semis, hp=hp, lp=lp, soft=.004, fout=secs * .7), [(0, 0), (secs, -10)])

def blow(i, p, hold, plank=-2, cloth=-2, wooden=-2, secs=.5):
    """The point goes into somebody. What was heard as right (the kick, the hit on planks) and nothing that was heard as a shot or as glass:
    a body struck, the coat with it, the shaft stopped dead. The shaft's trembling, wet flesh and creaks on top of the blow made it a gun."""
    return [(of(PUNCH, [6, 3, 8, 1, 4, 9, 6, 3][i % 8], .24, p, hp=90, lp=4600, soft=.003), 0, 0), (body(.32, p + 2, 520, hold), 0, 0), (held(of(MEAT, i, .3, p, hp=80, lp=2000, soft=.005), .8 * hold), .002, -5), (of(INTO, i, .2, p + 1, hp=250, lp=5000, soft=.004), 0, -10),
            (linen(i + 2, .02, .26, p + 1, 200, 8000), .02, cloth), (wood(i + 1, .28, p, 120, 7500, .002), 0, wooden), (of(W.WOOD, i * 2, .26, p + 1, hp=90, lp=3000, soft=.002), 0, plank)]

# ---------------------------------------------------------------- the thrust: .117 s to the point, once in .6 s
T = 7 / 60
def _thrust(i, own):
    k = i if own else i * 5 + 3; v = V[i % 8] * .5; lead = [(-7, 0, -3), (-4, -3, -2), (-9, -1, 0), (-3, -1, -4), (-6, 0, -5), (-10, -2, 0), (-5, 0, -1), (-8, 0, -5)][i % 8]
    lay = [(palm(k, T + .004, 450, 6500), 0, lead[0] if own else lead[0] - 5), (linen(k, .05, .2, -1 + v, 170, 9000), T - .062, lead[1]), (air(k, .05, .07, v), T - .055, -9),
           (wood(k, .19, -1 + v, 170 if own else 150, 7500, .002), T, lead[2]), (hit(PAT, .13, 1 + v, hp=85, lp=900, soft=.004), T, -10), (palm(k + 1, .17, 600, 6000)[::-1], .20, -20 if own else -26)]     # out, stopped in the hand, drawn back
    return mix(*lay, secs=.46 if own else .5)
@sound(8, lufs=-22.5, says='his own thrust: a dry shaft runs through the palm, a linen sleeve snaps straight, and the hand stops it dead')
def bali_thrust(i): return _thrust(i, True)
@sound(6, lufs=-21.5, says='somebody thrusts a long spear: linen snaps, a wooden shaft is stopped in a hand')
def bali_thrust_near(i): return _thrust(i, False)
@sound(4, lufs=-23, says='the same a street away: one small dry snap of cloth and wood')
def bali_thrust_far(i):
    v = V[i] * .5; return mix((linen(i + 2, .04, .18, 0 + v, 420, 4500), T - .04, 0), (air(i, .04, .08, v, 400, 3500), T - .045, -5), (wood(i, .14, 1 + v, 450, 5000, .003), T, -10), tail=.35, wet=-22, lp=3000, secs=.5)
@sound(8, lufs=-19.2, says='the point goes into a person: a short dry stab through a coat, the body behind it, and the shaft jolts in the hands')
def bali_thrust_hit(i):
    v = V[i] * .6; return mix(*blow(i, .5 + v, .13, [-3, -2, -4, -2, -3, -4, -2, -3][i], [-2, 0, -1, -3, 0, -2, -1, 0][i], [-2, -1, -3, -1, 0, -2, -3, -1][i]), secs=.45)
@sound(6, lufs=-24, says='the point meets a stone wall: a small dry tick of steel, and the shaft knocks in the hands')
def bali_thrust_wall(i):
    v = V[i] * .7
    return mix((of(W.STONE, i * 2 + 1, .12, 0 + v, hp=180, lp=4000, soft=.003), 0, -7), (wood(i, .26, -1 + v, 150, 8000, .002), .001, 0), (of(EDGE, i, .045, -3 + v, hp=1400, lp=6500), 0, -11), (shiver(i, .30, 2 + v, 180, 3200), .02, -9), (drag(i, .14, 400, 5000), .0, -4), secs=.42)
@sound(5, lufs=-22, says='the point sticks in a plank for a moment: a dull dry thk of wood')
def bali_thrust_wood(i):
    v = V[i] * .7; return mix((of(INTO, i, .16, -2 + v, hp=180, lp=5500), 0, 0), (of(W.WOOD, i + 1, .2, v, hp=100, lp=2600, soft=.002), 0, -2), (wood(i + 2, .12, v, 220, 5000), .002, -5), (creak(i, .09, 2, 400, 5000), .05, -17), secs=.42)
@sound(4, lufs=-19.5, says='the point meets something built, a machine or a barrier: boards and dull plate, no ring')
def bali_thrust_built(i):
    v = V[i] * .7; return mix((of(W.WOOD, i * 2, .24, 0 + v, hp=110, lp=3000, soft=.002), 0, -1), (of(EDGE, i, .07, -5 + v, hp=600, lp=5500), 0, -5), (drag(i, .16, 250, 3000), 0, -5), (hit(PAT, .18, -2 + v, hp=90, lp=1100), 0, -8), (wood(i + 3, .24, -2 + v, 150, 7000), .002, 0), (shiver(i, .26, 0 + v, 150, 3000), .03, -12), secs=.45)
# ---------------------------------------------------------------- the leap: .183 s down, then flung
SINK = 11 / 60
@sound(3, lufs=-20, exact=round(SINK, 4), says='he sinks to spring: a sole turns hard in grit, two hands close on the shaft and it takes the strain, a breath drawn in')
def bali_sink(i):
    v = V[i] * .5
    a = mix((creak([0, 1, 0][i], SINK - .02, -1 + v + (i == 2) * 2, 130, 5500), .015, 0), (nose(SINK - .01, lp=4500), .005, -3), (linen(i + 3, .07, .09, -3, 160, 6000), .07, -3), (turn(i, .13, 180, 2600, 1.0), .02, -8))
    return step_(ease(pad(a, int(SINK * SR)), [(0, -9), (.05, -8), (.12, -3), (.178, 0)]), SINK, .004)
@sound(3, lufs=-18, says='he shoots off: one hard push of a sole, linen cracks open and streams after him')
def bali_leap(i):
    v = V[i] * .5
    return mix((of(W.HIKE, i * 2, .14, 0 + v, hp=170, lp=3000, soft=.006), 0, -7), (hit(PAT, .14, 1 + v, hp=80, lp=700, soft=.005), 0, -9), (drag(i + 1, .16, 200, 3000), .004, -9), (linen([0, 4, 7][i], .03, .24, -2 + v, 170, 11000), .004, 0),
               (ease(flutter(.5, i, [1, 1, 1.2][i]), [(0, -6), (.12, 0), (.5, -9)]), .06, -9), (air(4, .06, .2, -1 + v, 200, 2500), .02, -13), secs=.62)
@sound(4, lufs=-17.8, says='his whole weight behind the point: a deep dry stab through coat and body, the shaft bends and gives a short crack of strain')
def bali_leap_hit(i):
    v = V[i] * .5; return mix(*blow(i, -2 + v, .18), (creak(i, .2, -1 + v, 140, 5000), .09, -12), secs=.6)
@sound(3, lufs=-21, says='he lands and slides to a stop on his soles, upright, linen settling')
def bali_leap_land(i):
    v = V[i] * .5; slide = ease(turn(i + 1, .42, 250, 6000, .8), [(0, -2), (.05, 0), (.2, -4), (.42, -20)])
    return mix((of(W.HIKE, i, .15, -1 + v, hp=110, lp=5000, soft=.002), 0, 0), (hit(PAT, .15, 1 + v, hp=80, lp=800), 0, -7), (of(W.STONE, i * 3 + 1, .12, v, hp=110, lp=2600), .055, -9), (slide, .02, 1), (linen(i + 5, .04, .24, -2 + v, 180, 8000), .06, -1), secs=.62)

# ---------------------------------------------------------------- the vault: butt at .17 of .25; up .6; down .2-.5
@sound(2, lufs=-16.5, exact=.25, says='he rams the butt of a long shaft into the ground: a hard dry knock of wood on stone, it bites, and the shaft begins to bend and groan')
def bali_plant(i):
    v = [0, -.8][i]
    load = ease(creak([0, 2][i], .085, -2 + v, 110, 5000), [(0, -6), (.08, 0)])
    return step_(mix((linen(i + 1, .09, .07, -3, 150, 6000), .07, -5), (nose(.15, lp=4500), .01, -8),
                     (wood([0, 3][i], .09, -4 + v, 90, 7000, .002), .168, 0), (of(W.STONE, 3 + i, .085, -4 + v, hp=75, lp=2600, soft=.003), .168, -5), (hit(BODY, .09, 1, hp=55, lp=420, soft=.003), .168, -2), (of(DIRT, i, .08, -3, hp=150, lp=4000), .169, -4), (load, .172, 0)), .25, .003)
@sound(2, lufs=-16, says='the bent shaft creaks under all his weight and springs straight: it flings him up, linen streaming, and then it is almost quiet')
def bali_rise(i):
    v = [0, .7][i]; lift = 5 / 60
    bent = ease(mix((creak([0, 2][i], .13, -3 + v, 110, 5500), 0, 0), (creak([1, 0][i], .11, 0 + v, 160, 6000), .02, -4)), [(0, -3), (lift, 0), (.12, -8), (.15, -20)])
    return mix((bent, 0, -1), (wood([4, 1][i], .16, -5 + v, 100, 4500, .002), lift, 0), (air(i, .03, .16, -5, 90, 1500), lift + .01, -5), (shiver(i, .28, -4 + v, 90, 2200), lift + .005, -9), (turn(i, .14, 200, 3000), lift, -14), (hit(PAT, .16, 0, hp=70, lp=700), lift, -5),
               (linen([2, 0][i], .05, .26, -3 + v, 160, 10000), lift + .015, -2), (ease(flutter(.42, i, 1.1), [(0, -4), (.1, 0), (.28, -10), (.42, -30)]), lift + .08, -8), secs=.72)
def _dive(secs, k):
    """Falls on somebody, point first: exactly `secs`, loudest as it ends."""
    n = int(secs * SR); u = np.linspace(.92, 1.32, 8)
    cloth = mix((run(FLAP[0], 6.35 + k * .3, secs, u, 220, 10000, .3, .4), 0, 0), (run(FLAP[0], 6.6 + k * .2, secs, u * 1.06, 260, 11000, .3, .4), 0, -3)); rush = run(FLAP[0], 6.3 + k * .3, secs, u * .78, 260, 1500, .3, .5)
    a = ease(pad(mix((cloth, 0, 0), (rush, 0, -10)), n), [(0, -13), (secs * .35, -9), (secs * .7, -4), (secs, 0)])
    return step_(mix((a, 0, 0), (palm(k, .09, 500, 6000), .0, -9), (linen(k + 1, .03, .12, -1, 220, 9000), .0, -5), (creak(0, .08, 2, 200, 5000), secs - .085, -9)), secs, .004)
@sound(1, lufs=-15.5, exact=.5, says='somebody comes down from above, point first: the shaft turned over in his hands, then linen tearing at the wind, louder and higher until he is there')
def bali_dive(i): return _dive(.5, 0)
@sound(1, lufs=-15.5, exact=.3, says='the same from low down')
def bali_dive_short(i): return _dive(.3, 1)
@sound(3, lufs=-16.6, says='from above, a spear with a whole man on it goes through somebody and into the ground: a deep dry stab, a body struck down, earth under it')
def bali_dive_hit(i):
    v = [-.6, .3, -1.2][i]; return mix((mix(*blow(i, -2.5 + v, .22, -1)), 0, 0), (of(DIRT, i, .2, -3, hp=130, lp=4500, soft=.004), .012, -5), (linen(i, .03, .3, -4, 150, 6500), .03, -8), secs=.8)
@sound(3, lufs=-17.4, says='he missed: the point drives into the ground with his weight on it, earth breaks, and the long shaft stands there shivering')
def bali_dive_ground(i):
    v = [0, -.9, .7][i]
    return mix((of(DIRT, i + 2, .24, -3 + v, hp=100, lp=6000, soft=.002), 0, 0), (body(.32, -1 + v, 500, .18), 0, -1), (of(W.WOOD, i * 2, .26, -3 + v, hp=80, lp=3500, soft=.002), 0, 0), (wood(i, .3, -2 + v, 110, 7500, .002), .002, -1), (linen(i + 3, .03, .26, -3, 170, 8000), .03, -3),
               (shiver(i, .55, -3 + v, 100, 3200), .10, -13), (creak(i, .3, -2, 130, 4500), .11, -11), secs=.85)
@sound(2, lufs=-20, says='he pulls the spear out of the ground: earth grates along the blade, it comes free, the shaft is back in his hand')
def bali_pull_free(i):
    drag = ease(turn([0, 3][i], .15, 200, 4000, .9), [(0, -10), (.13, 0), (.15, -6)])
    return mix((drag, 0, -2), (creak([0, 2][i], .15, -1, 140, 5000), .0, -1), (of(DIRT, 4 + i, .14, 0, hp=180, lp=7000), .14, -1), (L(cut(RUBBLE[i + 2], .02, .5), pitch=0, hp=300, lp=4000, dur=.24)[0], .15, -17), (wood([5, 7][i], .14, -1, 170, 3800, .003), .205, -6), (linen(i + 6, .03, .18, 0, 260, 9000), .15, -6), secs=.45)

# ---------------------------------------------------------------- empty hands: the throw
@sound(1, lufs=-13, exact=.45, says='0.45 s warning: a hand slaps the shaft, it is drawn back and the wood strains, closer and higher, over one long drawn breath; dead still; one foot is stamped down, and then it comes')
def bali_throw_wind(i):
    top = .285; u = np.linspace(.8, 1.3, 6); ev = [(0, .13, -4), (.09, .09, -2), (.155, .07, 0), (.202, .055, 2), (.236, .045, 4), (.26, .03, 6)]
    row = [(creak([0, 2, 0, 1, 0, 2][k], d, p, 130, 7000), t, 0) for k, (t, d, p) in enumerate(ev)]
    breath = norm(fade(band(rate(cut(638611, .2, .5)[::-1], 1.0), 300, 6000, 2)[-int(top * SR):], .03, .004))
    a = ease(pad(mix(*row, (breath, 0, 0), (run(FLAP[0], 6.4, top, u, 180, 7000, .3, .4), 0, -5)), int(.45 * SR)), [(0, -14), (.08, -14), (.16, -9), (.23, -3), (.275, 0), (.283, -8), (.294, -48), (.45, -48)])
    cue = mix((of(W.STONE, 4, .08, -2, hp=80, lp=3500, soft=.002), 0, 0), (hit(PAT, .09, -1, hp=65, lp=900), 0, -1), (of(EARTH, 2, .07, -1, hp=300, lp=5000), .002, -6))
    return step_(mix((a, 0, 0), (cue, .312, 2)), .45, .003)
@sound(2, lufs=-13, says='he throws it with his whole body: linen cracks like a sail, the shaft leaves the palm, a hard breath, a cord whips out after it')
def bali_throw(i):
    whip = ease(run(664929, 1.9, .4, 1.2, 300, 6000, .08, .5), [(0, -10), (.08, 0), (.4, -16)])
    return mix((linen([0, 2][i], .03, .3, -4, 110, 9000), 0, 0), (linen([4, 0][i], .03, .26, -2, 180, 9000), .012, -3), (body(.3, -1, 500, .18), .012, -4), (run_in(i, .09), .0, -4), (wood([1, 3][i], .2, -3, 120, 7000, .003), .025, -3),
               (air(4, .04, .3, -3, 120, 2200), .03, -5), (out(.32, -1), .01, -3), (whip, .08, -11), (ease(flutter(.4, i, 1.1), [(0, 0), (.4, -16)]), .08, -9), secs=.9)
@sound(2, lufs=-16, says='the spear passes your head: a long thing cuts by very close, short and dry, the cord hissing after it')
def bali_spear_fly(i):
    return mix((air(4, .09, .16, 2 - i, 180, 6000), 0, 0), (air([1, 0][i], .07, .1, 3, 200, 7000), .02, -2), (ease(run(664929, 1.9 + i, .34, 1.25, 700, 9000, .05, .8), [(0, -20), (.09, 0), (.34, -18)]), .01, -5), (flutter(.2, i, 1.2, 400), .05, -9), secs=.42)
@sound(1, lufs=-26, loops=True, says='the spear in the air, with a cord running out behind it: a dry hiss of fibre and thin air')
def bali_spear_rush(i):
    return bed(3.2, 11, [(cut(701647, 5.6, 2.2), 1.1, 250, 4500, 0)], 1.2, .7)
def _stands(i, first, secs=.95):
    """Only when the blow is over does the shaft begin to tremble."""
    return mix((mix(*first), 0, 0), (shiver(i, .8, -3, 100, 3300), .10, -10), (creak(i, .34, -2, 120, 4500), .11, -12), secs=secs)
@sound(2, lufs=-15.6, says='the thrown spear goes into a person and stands: one deep thud, coat and body, the long shaft quivers')
def bali_spear_in(i):
    return _stands(i, blow(i, -2.5 - .8 * i, .24, 0))
@sound(2, lufs=-16.4, says='the thrown spear stands in a wall or the ground: stone cracks round the point, the long shaft hums and quivers')
def bali_spear_wall(i):
    return _stands(i, [(of(W.STONE, 2 + 3 * i, .24, -3, hp=90, lp=5000, soft=.002), 0, 0), (of(W.WOOD, i * 2, .3, -3, hp=80, lp=3500), 0, 0), (of(EDGE, i, .06, -4, hp=900, lp=6500), 0, -8), (of(DIRT, i + 1, .2, -2, hp=200, lp=6000), .004, -5), (wood(i, .34, -3, 100, 7500, .002), .002, 0), (hit(PAT, .2, -4, hp=65, lp=900), 0, -5)])
@sound(1, lufs=-17, says='the thrown spear stands in boards and iron, the cart: a big hollow wooden thud, the shaft quivers')
def bali_spear_cart(i):
    return _stands(i, [(of(W.WOOD, 4, .45, -3, hp=80, lp=5000), 0, 0), (of(W.WOOD, 2, .35, -5, hp=70, lp=3000), .001, -2), (of(EDGE, i, .07, -6, hp=500, lp=5500), 0, -6), (hit(PAT, .2, -4, hp=70, lp=1000), 0, -6), (wood(3, .3, -3, 120, 7000), .002, -1)])
@sound(1, lufs=-29, loops=True, says='a cord under tension from his arm to the spear: it strains in long slow creaks, more and more')
def bali_cord_hold(i):
    """Over a low strain of fibre lie seven long creaks, slowed, each rising and falling over half a second or more, never two alike: a strain, not a wind and not a tick."""
    n = 9 * SR; o = np.zeros(2 * n); R = rng('cord')
    for t, j, r in zip((0, 1.35, 2.5, 3.95, 5.2, 6.4, 7.75), (0, 1, 0, 2, 1, 0, 2), (.62, .7, .55, .66, .6, .68, .58)):
        c = CREAKS[j]; a = norm(band(rate(cut(*c), r), 150, 3200, 2)); a = a * np.sin(np.linspace(0, np.pi, len(a))) ** 1.2; k = int((t + R.uniform(-.1, .1) + .12) * SR); o[k:k + len(a)] += a * db(R.uniform(-4, 0))
    return norm(norm(o[:n] + o[n:]) + norm(bed(9, 31, [(cut(664929, 1.0, 2.6), .9, 300, 2600, 0)], 2.6, .9)) * db(-9))
@sound(1, lufs=-15, says='he yanks the cord: it cracks taut, the spear tears loose and comes flying back, nearer and nearer')
def bali_cord(i):
    back = ease(mix((run(664929, 2.0, .33, np.linspace(1.0, 1.25, 5), 250, 9000, .2, .5), 0, 0), (run(FLAP[0], 6.4, .33, np.linspace(1.0, 1.3, 5), 200, 10000, .3, .4), 0, -4)), [(0, -15), (.12, -11), (.24, -4), (.31, 0), (.33, -10)])
    return step_(mix((linen(3, .04, .12, 0, 240, 9000), .015, -4), (creak(0, .09, 1, 200, 5000), .0, -5), (held(of(MEAT, 0, .2, 0, hp=120, lp=3000, soft=.004), .1), .085, -7), (of(CORD, 0, .16, 2, hp=130, lp=6000), .06, -5), (of(CORD, 0, .16, 0, hp=90, lp=7000), .06, -2), (hit(PAT, .12, -1, hp=70, lp=900), .06, -7), (of(CORD, 2, .1, 1, hp=150, lp=7000), .062, -5), (of(INTO, 1, .12, -1, hp=250, lp=6000, soft=.004), .085, -6), (back, .02, -2)), .37, .02)
@sound(3, lufs=-17.5, says='the shaft smacks into his palm and is held: wood on skin, a short run through the hand, linen; it is his again')
def bali_home(i):
    v = [0, -.8, .9][i]
    return mix((wood([0, 3, 1][i], .2, 0 + v, 130, 9000), 0, 0), (of(PUNCH, [6, 3, 1][i], .14, 3 + v, hp=180, lp=6000, soft=.002), .001, -2), (hit(PAT, .18, 1 + v, hp=85, lp=1200), 0, -3), (wood([2, 1, 0][i], .12, 1 + v, 220, 8000), .078, -8), (linen(i + 1, .02, .26, -1 + v, 200, 9000), .012, 0), secs=.55)
@sound(2, lufs=-20, exact=.25, says='he takes hold of the shaft that stands in somebody: a hand closes on wood, and it strains as he pulls')
def bali_grip(i):
    pull = ease(mix((creak([0, 2][i], .16, -2, 130, 5500), 0, 0), (turn(i, .15, 200, 3000), 0, -14)), [(0, -11), (.08, -4), (.15, 0)])
    return step_(mix((wood([5, 2][i], .12, -1, 160, 3200, .004), .075, -9), (hit(PAT, .09, 3, hp=110, lp=1500, soft=.003), .075, -5), (linen(i, .06, .1, -1, 200, 7000), .02, -6), (pull, .088, 0)), .25, .003)
@sound(2, lufs=-17, says='the spear comes out: a coat tears off the blade, a body lets go of it, the shaft is in both hands')
def bali_spear_out(i):
    return mix((palm(i, .14, 500, 8000), .0, -4), (linen(i + 4, .05, .26, -1, 200, 10000), .03, 0), (of(INTO, i, .16, 0, hp=250, lp=6000, soft=.008), .06, -6), (hit(PAT, .18, 0, hp=75, lp=900, soft=.004), .06, -5), (wood([1, 3][i], .22, 0, 150, 8000, .002), .125, 0), secs=.55)
# ---------------------------------------------------------------- bare hands: .1 s to the blow, once in .333 s
def _fist(i, own):
    v = V[i % 8] * .6; k = i * 2 + (0 if own else 5)
    return mix((linen(k, .06, .2, -1 + v, 160, 9000), .1 - .062, 0), (linen(k + 3, .06, .16, 1 + v, 250, 9000), .1 - .055, -3), (air(i, .05, .09, 1, 250, 3500), .1 - .05, -7), (hit(PAT, .1, 1 + v, hp=80, lp=500, soft=.006), .1, -15), secs=.3 if own else .36)
@sound(6, lufs=-26, says='a bare fist shoots out of a linen sleeve: one short snap of cloth, nothing in the hand')
def bali_fist(i): return _fist(i, True)
@sound(5, lufs=-23.5, says='somebody strikes with bare hands: a linen sleeve snaps')
def bali_fist_near(i): return _fist(i, False)
@sound(4, lufs=-24, says='a kick straight ahead: a heavier skirt of cloth thrown open, the standing sole turns')
def bali_kick(i):
    v = V[i] * .6; return mix((linen(i * 2 + 1, .06, .2, -2 + v, 170, 11000), .1 - .055, 0), (linen(i + 5, .05, .16, 0 + v, 220, 12000), .1 - .045, -2), (air(i, .05, .16, -3, 160, 3000), .06, -3), (hit(PAT, .1, 0 + v, hp=80, lp=450, soft=.006), .1, -16), secs=.38)
@sound(8, lufs=-19, says='knuckles land on a body: one dense dull blow on cloth and flesh, bone behind it, no smack of a film')
def bali_fist_hit(i):
    v = V[i] * .6
    return mix((of(PUNCH, [6, 3, 8, 1, 4, 9, 6, 3][i], .18, 1 + v + (i > 5), hp=110, lp=3800, soft=.003), 0, 0), (body(.22, 3 + v, 560, .11), 0, -1), (held(of(MEAT, i, .22, 1 + v, hp=100, lp=2200, soft=.005), .1), .002, -5), (linen(i + 7, .02, .16, 0 + v, 250, 8000), .012, -4), secs=.38)
@sound(4, lufs=-15.5, says='the sole of a foot drives into a chest and pushes: deeper and longer than the fist, cloth and ribs, somebody is shoved back')
def bali_kick_hit(i):
    v = V[i] * .6
    return mix((of(PUNCH, i * 2 + 1, .22, -3 + v, hp=100, lp=4800, soft=.002), 0, 0), (body(.32, -1 + v, 560, .18), 0, 0), (held(of(FLESH, i, .3, -3 + v, hp=75, lp=2000, soft=.004), .16), 0, -2), (of(W.HIKE, i, .12, 0 + v, hp=300, lp=5000, soft=.002), .001, -7), (sub(.18, 95, 48, .04, .15), .001, -8), (linen(i + 2, .01, .26, -2 + v, 200, 8000), .03, -7), secs=.5)
@sound(4, lufs=-22.5, says='a fist or a sole meets a wall: short, dull, skin on stone')
def bali_fist_wall(i):
    v = V[i] * .7; return mix((of(PUNCH, [6, 3, 8, 1][i], .16, 1 + v, hp=110, lp=4500, soft=.002), 0, 0), (body(.16, 3 + v, 600, .08), 0, -3), (of(W.STONE, i * 2, .12, 0 + v, hp=140, lp=3000, soft=.002), .001, -7), (drag(i, .13, 500, 5000), .0, -6), (linen(i + 3, .02, .16, 0, 250, 8000), .012, -6), secs=.34)
@sound(2, lufs=-18, says='he leaps with empty hands and a leg goes out ahead of him: a push off the ground, linen streaming, then one heavy snap of a skirt')
def bali_flying_kick(i):
    v = [0, -.8][i]
    return mix((of(W.HIKE, i * 2 + 1, .16, -1 + v, hp=130, lp=6000), 0, -1), (held(hit(PAT, .18, 0 + v, hp=65, lp=900), .09), 0, -2), (linen([1, 6][i], .03, .22, -2 + v, 180, 10000), .004, -3), (ease(flutter(.5, i + 1), [(0, -8), (.15, -2), (.5, -9)]), .05, -10), (linen([0, 2][i], .06, .22, -3 + v, 150, 10000), .28 - .06, 0), secs=.62)
@sound(3, lufs=-15.6, says='a flying kick lands: a whole man behind one foot, a dense blow into a chest, somebody is thrown back')
def bali_flying_kick_hit(i):
    v = V[i] * .5
    return mix((of(PUNCH, [3, 1, 9][i], .26, -4 + v, hp=80, lp=5000, soft=.002), 0, 0), (body(.38, -3 + v, 560, .2), 0, 1), (held(of(FLESH, i + 1, .34, -3 + v, hp=80, lp=2600, soft=.004), .16), 0, -6), (sub(.24, 105, 42, .045, .2), .001, -4), (of(W.HIKE, i + 1, .14, -1 + v, hp=280, lp=5500), .001, -7), (linen(i, .01, .3, -3 + v, 180, 9000), .02, -5), secs=.65)

# ---------------------------------------------------------------- his body
@sound(3, lufs=-28, says='linen and a sash thrown up as he jumps')
def bali_coat(i): return mix((linen(i + 1, .03, .24, 0, 300, 12000), 0, 0), (linen(i + 6, .05, .22, 1, 320, 12000), .09, -3), secs=.36)
def light_foot(i, k):
    """The ball of a light foot on a thin sole: set down, not dropped."""
    r = [1.14, 1.2, 1.1, 1.24, 1.17, 1.07][i]
    return [W.lay(W.shot_of(W.HIKE, i * 2 + k + [1, 4, 2, 5, 0, 3][i], .2), -2, rate_=r, hp=170, lp=2800, dur=.10, attack=-8), W.lay(W.shot_of(W.STONE, i * 2 + k + 4, .2), -4, hp=130, lp=1500, rate_=r, dur=.09, attack=-5), (fade(turn(i + k, .09, 600, 6000), .02, .05), .02, -13)]
def _stride(i, surface, second=-7.0, gap=.22, wet=-23):
    """Controlled: the second foot is nearly as strong as the first, and always as far behind it."""
    lay = []; gap += [-.008, .006, -.004, .01, 0, -.01][i % 6]; second += [0, -1, .8, -.6, 1, -1.5][i % 6]
    for k, (at, g) in enumerate(((0.0, 0.0), (gap, second))):
        foot = light_foot(i, k)
        if surface == 'water': foot = [(band(a, None, 1000), t, q - 5) for a, t, q in foot]
        one = mix(*(foot + W.floor_of('thin' if surface == 'wood' else 'boots', surface, i, k)), (linen(i * 2 + k, .03, .1, 0, 300, 6000), .01, (-6 if k == i % 2 else -10) if surface != 'water' else -11 if k == i % 2 else -16)); one = band(one, 95, 7000 if surface == 'water' else 4200, 2)
        if surface != 'water': one = bell(one, 420, -4, .8)
        a = int(.012 * SR); one[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2; lay.append((norm(one) * db(g), at))
    return mix(*lay, tail=.3, wet=wet, lp=6000 if surface == 'water' else 3500)
def _steps(surface):
    def f(i): return _stride(i, surface)
    f.__name__ = f'step_linen_{surface}'; sound(6, lufs=-23.5 if surface == 'water' else -22.2, says=f'one light even stride of a lean man on thin soles, linen brushing, on {surface}')(f)
for s_ in ('stone', 'wood', 'water'): _steps(s_)
@sound(3, lufs=-19.6, says='he lands from a jump on the balls of his feet, almost together, and his linen after him')
def land_linen(i): return mix((_stride(i, 'stone', -3, .045, -20), 0, 0), (linen(i + 3, .05, .26, -1, 190, 9000), .0, 3))
@sound(1, lufs=-15, says='he falls: knees, then his side on the stones, and the long shaft drops out of his hand, strikes the ground with one end, then the other, and rolls once')
def fall_bali(i):
    return mix((of(W.STONE, 3, .15, -3, hp=85, lp=2600), 0, -7), (linen(1, .03, .24, -3, 170, 7000), 0, -6), (hit(BODY, .165, -2, hp=43, lp=900, fout=.06), .29, 0), (of(PUNCH, 6, .26, -5, hp=70, lp=2600, soft=.004), .29, -2), (body(.36, -2, 420, .2), .29, -1), (linen(0, .03, .3, -4, 140, 8000), .28, -3), (hit(PAT, .16, 0, hp=80, lp=1200), .47, -8),
               (wood(0, .3, -4, 110, 7000), .62, -1), (of(W.WOOD, 1, .3, 1, hp=110, lp=4000), .621, -5), (wood(3, .26, -2, 130, 7000), .80, -4), (of(W.WOOD, 3, .24, 2, hp=130, lp=4000), .801, -9), (wood(1, .2, 0, 170, 6500), .915, -9), (wood(2, .16, 1, 200, 6500), .985, -13), (wood(0, .14, 1, 220, 6000), 1.09, -16), (out(.5, -3, 200, 3000), .62, -14), secs=1.7)

def keep():
    """What a listener gave 8 or more stays as it was heard, whatever changes above: it is put back over the new build."""
    import glob, shutil
    for f in glob.glob('~/projects/hero-shooter/work/sound2/reels/bali/kept/*.ogg'):
        o = '~/projects/hero-shooter/audio2/out/' + os.path.basename(f); shutil.copy(f, o); a, sr = sf.read(f); sf.write(o[:-4] + '.wav', a, sr)

if __name__ == '__main__': main(); keep()
