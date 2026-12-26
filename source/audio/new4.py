@cue(1, -16, 'long steel wires pulled tighter and tighter until they hum', 'a guitar|a zipper|a clock|a squeaky door|brakes squealing', window=0.4, exact=0.6)
def ines_recall(t):
    a = filt(K._wavof('49706_1'), 2300, 'low'); b = filt(K._wavof('840471_1'), 2400, 'low'); p = snap(t.c('pluck', top=2)); ts = quicken(0.14, 0.055, 0.6)
    return end(glue(mix((rise(a, 0.6, -12, 1.0, 0.6, 1.05), 0), (rise(b, 0.6, -13, 1.1, 0.42, 0.75), 0), (rise(filt(t.c('m:bow_draw_creak', top=5, secs_min=0.3), 1600, 'low'), 0.6, -16, 1.0, 0.5, 0.7) * 0.6, 0),
        *ticks(p, ts, np.linspace(-9, -3, len(ts)), 0.45, 0.16, 0.8, lp=3200), low(gain=-7, dur=0.15, r=0.9)), 2.0, 0.07, 0.3), 0.6, 0.02)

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

@cue(1, -14, 'a huge cracked bronze bell hauled back on a thick iron chain, its hum swelling louder and louder', 'a choir|a synthesizer|knocking|hammering', window=0.4, exact=1.5)
def toll_windup(t):
    c = t.c('chain_iron', top=6, secs_min=0.6); big = t.c('bell_big', top=2, secs_min=3)[int(0.3 * SR):]; other = t.c('bell_big', top=5, n=1, secs_min=3)[int(0.3 * SR):]
    pull = []
    for i, (x, d) in enumerate([(0.0, 0.52), (0.48, 0.5), (0.94, 0.56)]):        # three long hauls, not knocks
        pull.append(bed(rise(filt(c, 2600, 'low'), d, -9, 0.8, 0.5 + 0.05 * i, 0.68 + 0.06 * i, fout=0.05), x, -3 + 1.5 * i, fin=0.02, fout=0.05))
        pull.append(bed(rise(filt(t.c('metal_groan', top=6, secs_min=0.6), 700, 'low'), d, -8, 0.8, 0.5, 0.62, fout=0.06), x, -5 + i, fin=0.03, fout=0.06))
    return end(glue(mix((rise(filt(big, 1700, 'low'), 1.5, -13, 1.0, 0.56, 0.74) * 1.5, 0), (rise(filt(other, 1500, 'low'), 1.5, -15, 1.1, 0.59, 0.785) * 0.9, 0), (rise(filt(t.c('quake m:earth_rumble', secs_min=0.8), 160, 'low'), 1.5, -14, 1.2) * 0.5, 0),
        H(t.c('iron_knock', top=5), gain=-6, dur=0.3, r=0.58, lp=1300), *pull), 2.2, 0.18, 0.8), 1.5, 0.02)

@cue(1, -15, 'a hard dull pressure blow to the head, then a cracked bell beating roughly in the ears', 'a synthesizer|a phone|a drum|calm meditation', window=0.3)
def staggered(t):
    big = filt(t.c('bell_big', top=2, secs_min=3), 900, 'low'); n = int(1.0 * SR)
    a = glide(big[:int(1.4 * SR)], 0.8, 0.64)[:n]; b = glide(big[int(0.05 * SR):int(1.45 * SR)], 0.856, 0.672)[:n]
    rough = np.tanh((norm(a) + norm(b[:len(a)]) * 0.9) * 2.2)                 # two cracked halves a little apart: they beat
    return end(glue(mix(low(gain=5, r=0.9, dur=0.13, lp=420), H(t.c('m:flesh', top=5, att_max=20), gain=1, dur=0.1, lp=2400, r=0.75), H(t.c('iron_knock', top=5), gain=0, dur=0.12, r=0.6, lp=1500), H(t.c('thud_dull', att_max=20), gain=2, dur=0.14, lp=500, r=0.85),
        bed(rough, 0.03, -3, fin=0.03, fout=0.75)), 2.4, 0.05, 0.3, hp=60), 0.95, 0.55)

@cue(1, -15, 'a heavy stone slab clamping shut and grinding tight, close and dry', 'a footstep|coins|gravel|an explosion|a drum', window=0.2)
def held(t):
    g = t.c('m:stone_slide', top=7, secs_min=0.4); g2 = t.c('claw_scrape', top=4, secs_min=0.3)
    grind = glide(steady(long(filt(filt(g, 3200, 'low'), 160, 'high'), 1.4), 0.08, 0.7), 0.72, 0.5)[:int(0.55 * SR)]
    return end(glue(mix(H(t.c('stone_smash', top=5, att_max=40), gain=1, dur=0.16, lp=3600, r=0.66), H(t.c('rock_crack', top=5, att_max=60), gain=-3, dur=0.12, lp=4000, r=0.75), H(t.c('thud_dull', att_max=30), gain=-1, dur=0.12, lp=480, r=0.85),
        bed(grind, 0.03, 0, fin=0.02, fout=0.2), bed(glide(steady(long(filt(g2, 2400, 'low'), 1.2), 0.08, 0.7), 0.5, 0.38)[:int(0.5 * SR)], 0.06, -5, fin=0.03, fout=0.2),
        H(t.c('stone_smash', top=5, n=1), at=0.3, gain=-4, dur=0.14, lp=2600, r=0.6), H(t.c('stone_smash', top=5, n=2), at=0.45, gain=-8, dur=0.12, lp=2400, r=0.62)), 2.1, 0.02, hp=75), 0.65, 0.2)
