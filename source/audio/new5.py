@cue(1, -15, 'a hard dull blow to the chest, then a thin raw metal ringing in the ears', 'a synthesizer|a phone|a rubber band|a drum', window=0.3)
def staggered(t):
    b = K._wavof('668647_1'); n = int(1.0 * SR)                                # the toll itself, nothing bent: what is left of it in the ears
    ring = filt(filt(b[int(0.06 * SR):], 1500, 'high'), 5200, 'low')[:n]; dull = filt(rate(b, 0.62), 420, 'low')[int(0.05 * SR):][:n]
    return end(glue(mix(low(gain=5, r=0.85, dur=0.15, lp=380), H(t.c('m:flesh', top=5, att_max=20), gain=1, dur=0.1, lp=2600, r=0.75), H(t.c('iron_knock', top=5), gain=0, dur=0.11, r=0.6, lp=1700), H(t.c('thud_dull', att_max=20), gain=2, dur=0.14, lp=500, r=0.85),
        bed(ring, 0.02, -11, fin=0.02, fout=0.8), bed(dull, 0.02, -7, fin=0.02, fout=0.6)), 2.2, 0.04, 0.3, hp=55), 1.0, 0.6)

@cue(1, -19, 'an old fluorescent tube ticking on and crackling thin and cold close to the ear', 'a camera|a synthesizer|a doorbell|a coin|a horn|a bee', window=0.4)
def seen_through(t):
    tube = t.c('tube_flicker', top=6, secs_min=0.3); arc = filt(filt(lampwork(t)[0], 1400, 'high'), 7000, 'low'); gl = t.c('m:glass_shimmer', top=6)
    return end(glue(mix(H(t.c('spark', att_max=15), gain=-3, dur=0.03, lp=8000, hp=900), H(t.c('m:glass_shimmer lantern_clank', top=4, att_max=30), gain=-2, dur=0.12, lp=8000, hp=1200, r=1.1), H(tube, at=0.004, gain=0, dur=0.3, lp=7500, hp=700),
        bed(long(arc, 1.1, 0.2)[:int(0.85 * SR)], 0.03, -8, fin=0.02, fout=0.6), H(tube, at=0.2, gain=-5, dur=0.3, lp=7000, hp=800, r=1.06), H(tube, at=0.45, gain=-9, dur=0.3, lp=6500, hp=800), L(gl, at=0.05, gain=-9, dur=0.7, lp=6500, hp=1400, r=0.85, fout=0.55)), 1.3, 0.05, 0.2, hp=350), 0.9, 0.5)

@cue(1, -16, 'a heavy iron latch cocked close by with one short dark iron ring', 'a bell|a synthesizer|a beep|a door|a gun reloading', window=0.4)
def ult_ready(t):
    h = t.c('horn_low', top=3); h = steady(norm(h[int(0.2 * SR):]), 0.3, 0.8); h = filt(rate(long(h, 1.0, 0.25), 0.66), 900, 'low')[:int(0.85 * SR)]
    return end(glue(mix(H(t.c('m:iron_bolt', top=5, att_max=25), gain=0, dur=0.1, lp=5000, r=0.78), H(t.c('iron_knock', top=5), gain=0, dur=0.4, lp=2400, r=0.62), H(t.c('m:ratchet_click', top=6), at=0.0, gain=-4, dur=0.06, lp=5000, r=0.7), H(t.c('m:iron_bolt', top=5, n=1, att_max=25), at=0.075, gain=-1, dur=0.12, lp=3800, r=0.65), low(at=0.075, gain=-2, r=0.7, dur=0.3),
        H(t.c('sheet_metal', top=6, ring_min=0.3), at=0.075, gain=-9, dur=0.8, lp=1100, r=0.5, fout=0.65), bed(h, 0.02, -5, fin=0.03, fout=0.6)), 2.1, 0.09, 0.35), 0.95, 0.5)

@cue(3, -16, 'a gunshot a long way off outdoors, dull, with a long dark echo off stone', 'thunder|a drum|a firework|a cannon|a door')
def shot_far(t):
    k = [0.86, 1.0, 0.93][t.i % 3]; s = [K._wavof('337241_1'), t.c('p:gun_shot', top=8, att_max=20), K._wavof('337241_1')][t.i % 3]; o = t.c('shot_open', top=3)
    ech = [H(s, at=x * (1 + 0.12 * t.i), gain=g, dur=0.4, lp=lp, r=k * 0.96) for x, g, lp in [(0.11, -9, 1300), (0.25, -13, 900), (0.44, -17, 650)]]
    a = mix(H(s, gain=0, dur=0.4, lp=1900, hp=140, r=k), H(o, gain=-4, dur=0.9, lp=1300, r=k, fout=0.7), low(gain=-9, r=0.9 * k, lp=300, dur=0.18), *ech)
    a = filt(a, 2300, 'low'); a[:int(0.004 * SR)] *= np.linspace(0, 1, int(0.004 * SR))
    return end(B.room(np.tanh(norm(filt(a, 90, 'high')) * 1.5), 0.7, 0.26, lp=1300), 1.15, 0.6)
