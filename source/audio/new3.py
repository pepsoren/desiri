@cue(1, -15, 'thin glass and an old transformer buzzing cold and tense right in the ear', 'a camera|a synthesizer|a doorbell|a coin|a door latch', window=0.4)
def seen_through(t):
    arc, hum = lampwork(t); gl = t.c('m:glass_shimmer', top=6)
    return end(glue(mix(H(t.c('breaker', att_max=30, n=2), gain=-9, dur=0.1, lp=3000, r=0.85), H(t.c('tube_flicker', top=6), at=0.01, gain=-5, dur=0.3, lp=5000, hp=250),
        bed(glide(long(filt(arc, 4500, 'low'), 1.3), 1.25, 1.0)[:int(0.95 * SR)], 0.0, -3, fin=0.012, fout=0.6, hp=300), bed(glide(long(hum, 1.5), 1.5, 1.35)[:int(0.95 * SR)], 0.0, 0, fin=0.012, fout=0.55, lp=2200),
        L(gl, at=0.015, gain=-3, dur=0.6, lp=5500, hp=700, r=0.7, fout=0.45), L(gl, at=0.3, gain=-8, dur=0.55, lp=4500, hp=600, r=0.62, fout=0.45)), 1.9, 0.09, 0.3), 1.0, 0.55)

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

@cue(3, -15, 'a pistol shot far away outdoors, a crisp crack and its echo', 'thunder|a drum|a firework|a cannon')
def shot_far(t):
    k = t.wob(0.04); s = K._wavof('337241_1'); near = t.c('p:gun_shot', top=6, att_max=20)
    a = mix(H(s, gain=0, dur=0.6, lp=4200, hp=150, r=k), H(near, gain=-6, dur=0.06, lp=4500, hp=500, r=k), low(gain=-12, r=0.95 * k, lp=320, dur=0.12), H(s, at=0.16 + 0.02 * t.i, gain=-14, dur=0.3, lp=1300, r=0.94 * k))
    return end(B.room(np.tanh(norm(filt(a, 110, 'high')) * 1.5), 0.35, 0.15, lp=1900), 0.75, 0.35)

@cue(1, -16, 'a heavy iron spring wound up and locked, then a dark low horn swelling', 'a bell|a synthesizer|a beep|a gun reloading', window=0.4)
def ult_ready(t):
    c = t.c('m:ratchet_click', top=6)
    return end(glue(mix(H(c, gain=-4, dur=0.08, lp=4500, r=0.75), H(t.c('iron_knock', top=5), at=0.07, gain=-1, dur=0.3, lp=2200, r=0.7), low(at=0.07, gain=-3, r=0.7, dur=0.3),
        (rise(filt(t.c('strain', top=5), 1500, 'low'), 0.62, -15, 0.8, 0.45, 0.72, fout=0.25) * 0.6, 0.08), horn(t, 0.08, -1, 0.5, 1.05, 0.75, fin=0.22, bend=0.6)), 1.9, 0.12, 0.4), 1.15, 0.5)

@cue(1, -16, 'a thin steel frame folding up in a heap, lantern glass breaking, a relay clacking dead', 'cutlery|a car crash|a synthesizer|a whistle', window=0.4)
def fall_merjensy(t):
    hum = lampwork(t)[1]
    return end(glue(mix(bed(long(hum, 0.3), 0.0, -7, fin=0.002, fout=0.1, lp=900), H(t.c('breaker', n=1, att_max=30), at=0.13, gain=-1, dur=0.12, lp=4500, r=0.75), H(t.c('gear_fall thin_metal_step', top=5), at=0.0, gain=-3, dur=0.35, lp=4000, r=0.85),
        H(t.c('metal_break', top=5, att_max=40), at=0.2, gain=0, dur=0.6, lp=4500, r=0.8), H(t.c('glass_break', top=5, att_max=60), at=0.22, gain=-4, dur=0.6, lp=6500, r=0.85), H(t.c('thud_dull', att_max=30), at=0.2, gain=0, dur=0.25, lp=450, r=0.8),
        H(t.c('thin_metal_step', top=6, att_max=40), at=0.46, gain=-5, dur=0.2, lp=4500, r=0.8), H(t.c('thin_metal_step', top=6, n=1, att_max=40), at=0.62, gain=-9, dur=0.2, lp=4500, r=0.9)), 1.8, 0.09), 1.1, 0.5)
