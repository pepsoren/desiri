@cue(4, -17, 'a thick heavy iron chain swung hard and pulled taut', 'a sword swish|a jingling of keys|coins')
def swing(t):
    k = t.wob(0.05)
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

@cue(4, -16, 'a bullet slapping into a thick cast bronze bell, a dry crack and a short dark clang', 'a coin|a small bell|a glass|a brass cup')
def ring_hit(t):
    k = t.wob(0.05)
    return end(glue(mix(H(t.v('bullet_hit', top=4, att_max=12), gain=0, dur=0.07, lp=7500, r=0.9 * k), H(t.c('rifle_old', top=6, att_max=30), gain=-9, dur=0.03, lp=6500, r=1.2),
        bell(t, 1.12 * k, 0.32, -2, lp=2300, fout=0.27), H(t.c('iron_knock', top=5), gain=-4, dur=0.13, lp=2200, r=0.85 * k)), 2.1, 0.05), 0.34, 0.2)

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

@cue(1, -13, 'a thick cast bronze bell snapping and breaking, big heavy pieces falling, a choked bell', 'glass breaking|a car crash|cutlery|sheet metal|tin cans', window=0.4)
def bell_break(t):
    k = t.c('iron_knock', top=5)
    return end(glue(mix(H(t.c('rock_crack', att_max=60), gain=-2, dur=0.2, r=0.8, lp=5000), H(k, gain=0, dur=0.45, r=0.62, lp=3200), low(gain=0, r=0.6, dur=0.32),
        bell(t, 0.82, 0.55, 0, lp=2600, fout=0.42), bell(t, 0.775, 0.5, -4, at=0.006, lp=2200, n=1, fout=0.4),
        H(k, at=0.2, gain=-4, dur=0.3, r=0.8, lp=1900), H(t.c('bell_dull', top=4), at=0.33, gain=-4, dur=0.35, r=0.68, lp=1700), H(k, at=0.47, gain=-8, dur=0.35, r=0.7, lp=1500),
        H(t.c('stone_smash'), at=0.21, gain=-10, dur=0.3, r=0.7, lp=2600), L(t.c('chain_iron', top=6), at=0.4, gain=-12, dur=0.6, lp=2400, r=0.6, fout=0.4)), 2.2, 0.12, 0.3), 1.15, 0.55)

@cue(1, -14, 'a huge bell hauled back link by link on a thick iron chain, iron groaning, a deep hum growing', 'a choir|a synthesizer|concrete dragged', window=0.4, exact=1.5)
def toll_windup(t):
    link = t.c('chain_link', top=4); link = snap(link); k = t.c('iron_knock', top=5); hum = t.c('bell_big', top=2, secs_min=3)[int(0.4 * SR):]; ts = [0.0, 0.33, 0.62, 0.87, 1.09, 1.27, 1.41]
    l = []
    for i, x in enumerate(ts):
        l += [L(link, at=x, gain=-6 + i, dur=0.24, r=0.55 + 0.02 * i, lp=2700, fout=0.14), H(k, at=x, gain=-8 + i, dur=0.2, r=0.58 + 0.02 * i, lp=1300)]
    return end(glue(mix((rise(filt(hum, 1100, 'low'), 1.5, -17, 1.1, 0.5, 0.72) * 1.1, 0), (rise(filt(t.c('strain', top=5), 1500, 'low'), 1.5, -18, 1.2, 0.42, 0.62) * 0.8, 0),
        (rise(filt(t.c('quake m:earth_rumble', secs_min=0.8), 160, 'low'), 1.5, -16, 1.2) * 0.5, 0), *l), 2.1, 0.12, 0.45), 1.5, 0.02)

@cue(1, -15, 'a dull pressure blow to the head, then a low muffled bell hum dying in the ears', 'a synthesizer|a phone|a drum', window=0.3)
def staggered(t):
    hum = filt(t.c('bell_big', top=2, secs_min=3), 620, 'low')
    return end(glue(mix(low(gain=2, r=0.75, dur=0.2, lp=300), H(t.c('m:flesh', top=5), gain=-3, dur=0.12, lp=1600, r=0.7), H(t.c('iron_knock', top=5), gain=-3, dur=0.16, r=0.55, lp=900),
        bed(glide(hum[:int(1.3 * SR)], 0.8, 0.62)[:int(1.05 * SR)], 0.015, 0, fin=0.02, fout=0.75)), 2.2, 0.08, 0.3, hp=55), 1.05, 0.6)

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

@cue(1, -16, 'steel cables pulled tighter and tighter, groaning, a heavy ratchet under them', 'a guitar|a zipper|a clock', window=0.4, exact=0.6)
def ines_recall(t):
    c = snap(t.c('m:ratchet_click pulley2', top=6, att_max=100)); ts = quicken(0.12, 0.05, 0.6); g = filt(t.c('strain', top=5), 3400, 'low'); g2 = filt(t.c('strain', top=5, n=1), 3000, 'low')
    return end(glue(mix((rise(g, 0.6, -13, 1.0, 0.7, 1.35), 0), (rise(g2, 0.6, -16, 1.2, 0.95, 1.7) * 0.8, 0), (rise(t.c('winch', top=4, secs_min=0.6), 0.6, -20, 1.2, 0.6, 0.9) * 0.4, 0),
        *ticks(c, ts, np.linspace(-14, -7, len(ts)), 0.62, 0.07, 0.78, lp=3000)), 1.9, 0.05), 0.6, 0.012)

@cue(1, -16, 'an iron hook latching with a snap, then a steel wire hauling a heavy load in fast', 'a zipper|a sewing machine|a bicycle bell|a fishing reel', window=0.4)
def ines_reel(t):
    w = filt(t.c('winch', top=4, secs_min=0.7), 2600, 'low'); g = filt(t.c('strain', top=5), 3200, 'low'); c = t.c('m:cloth_big m:cloth_heavy_swish', top=5)
    return end(glue(mix((rise(g, 0.35, -12, 1.0, 0.7, 1.05) * 0.7, 0), H(t.c('m:iron_bolt', att_max=60), gain=0, dur=0.12, lp=5000, r=0.85), H(t.c('iron_knock', top=5), gain=-6, dur=0.12, lp=1500, r=0.9),
        H(t.c('m:iron_bolt', n=2, att_max=40), at=0.33, gain=0, dur=0.12, lp=4500, r=0.75), low(at=0.34, gain=-3, dur=0.16, r=0.8), H(t.c('cable', top=1), at=0.34, gain=-2, dur=0.2, lp=4500, r=0.8),
        bed(glide(steady(long(g, 1.6), 0.1, 0.8), 0.9, 1.7)[:int(0.85 * SR)], 0.35, -3, fin=0.02, fout=0.3), bed(glide(long(w, 1.6), 0.6, 1.0)[:int(0.9 * SR)], 0.35, -6, fin=0.02, fout=0.3),
        bed(long(c, 0.8, 0.1), 0.38, -6, fin=0.1, fout=0.35, lp=1800)), 1.9, 0.06), 1.2, 0.3)

@cue(1, -14, 'dozens of thick steel cables groaning and pulled to breaking, louder and louder', 'a synthesizer|a choir|a guitar|a zipper', window=0.4, exact=1.5)
def ines_ult(t):
    l = []
    for i in range(7):                                       # each its own cable, coming in one after the other, all climbing
        x = 0.16 * i; g = filt(t.c('strain', top=6, n=i), 3400 - 200 * i, 'low'); r0 = [0.42, 0.7, 0.55, 0.95, 0.5, 1.15, 0.8][i]
        l.append(bed(rise(g, 1.5 - x, -13, 1.0, r0, r0 * 1.6, fout=0.012), x, -4 - (i % 3), fin=0.05, fout=0.012))
    c = snap(t.c('m:ratchet_click pulley2', top=6)); ts = quicken(0.24, 0.07, 1.5)
    return end(glue(mix(*l, H(t.c('iron_knock', top=5), gain=-1, dur=0.35, lp=1800, r=0.6), H(t.c('m:iron_bolt', att_max=40), gain=-4, dur=0.12, lp=4000, r=0.75), low(gain=-4, dur=0.25, r=0.6),
        (rise(filt(t.c('quake m:earth_rumble', secs_min=0.8), 150, 'low'), 1.5, -14, 1.2) * 0.45, 0), *ticks(c, ts, np.linspace(-13, -8, len(ts)), 0.5, 0.09, 0.65, lp=2600)), 2.2, 0.11, 0.4), 1.5, 0.012)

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

@cue(3, -16, 'a big beast heaving a boulder, a low grunt and rock scraping off rock', 'a sword|a person talking|a puff of air')
def rubble_throw(t):
    k = t.wob(0.05)
    return end(glue(mix(L(t.c('beast_breath m:animal_growl', top=5), gain=0, dur=0.26, lp=1700, r=0.62 * k, fin=0.004, fout=0.12), H(t.v('m:stone_slide', top=6), gain=-1, dur=0.2, lp=3800, r=0.8 * k), H(t.v('stone_smash', top=5, att_max=35), at=0.09, gain=-3, dur=0.14, lp=3600, r=0.8 * k),
        H(t.c('thud_dull', att_max=30), at=0.09, gain=0, dur=0.2, lp=480, r=0.8), low(at=0.09, gain=-3, dur=0.18, lp=260), H(t.v('rubble_fall', top=8), at=0.14, gain=-11, dur=0.18, lp=3500)), 2.0, 0.05), 0.36, 0.14)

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

@cue(1, -16, 'a heavy beast sliding over a gravel edge and landing with a thud in a pit', 'a splash|a drum|a puff')
def hole_in(t):
    g = t.c('m:gravel_drag rubble_fall', top=6, secs_min=0.3)
    return end(glue(mix(bed(glide(long(g, 0.5, 0.05), 1.05, 0.6)[:int(0.26 * SR)], 0, -1, fin=0.002, fout=0.08, lp=4200), H(t.c('dig_dirt', top=5), gain=-3, dur=0.15, lp=3500, r=0.8), H(t.c('body_fall', att_max=60), at=0.2, gain=1, dur=0.3, lp=800, r=0.7), low(at=0.205, gain=1, dur=0.25, r=0.7),
        H(t.c('thud_dull', att_max=30), at=0.2, gain=0, dur=0.25, lp=500, r=0.7), huff(t, 0.22, -9, 0.25, 0.6), L(t.c('rubble_fall', top=5), at=0.28, gain=-13, dur=0.3, lp=1800, r=0.8)), 2.0, 0.13, 0.25), 0.62, 0.25)

@cue(1, -15, 'a heavy stone slab locking shut on the legs, slow grinding weight', 'a footstep|coins|gravel')
def held(t):
    g = t.c('m:stone_slide', top=7, secs_min=0.4)
    return end(glue(mix(low(gain=1, r=0.65, dur=0.3), H(t.c('stone_smash', top=5, att_max=40), gain=-1, dur=0.3, lp=2600, r=0.6), H(t.c('thud_dull', att_max=30), gain=1, dur=0.28, lp=420, r=0.75),
        bed(glide(steady(long(filt(g, 2000, 'low'), 1.2), 0.1, 0.6), 0.6, 0.42)[:int(0.55 * SR)], 0.06, -2, fin=0.03, fout=0.25), H(t.c('stone_smash', top=5, n=1), at=0.34, gain=-6, dur=0.25, lp=1700, r=0.58), H(t.c('thud_dull', att_max=30), at=0.34, gain=-4, dur=0.2, lp=350, r=0.7)), 2.2, 0.08, 0.22), 0.72, 0.28)
