@cue(1, -14, 'a heavy blow, then a deep cracked bell heard muffled, with a thin ringing in stunned ears', 'a synthesizer|a phone|a rubber band|a drum', window=0.4)
def staggered(t):
    b = K._wavof('668647_1'); s = snap(b); n = int(1.15 * SR)                  # the toll itself at the toll's pitch, as through water; nothing bent
    deep = filt(rate(s, 0.62), 850, 'low')[:n]; over = filt(filt(rate(s, 0.62), 700, 'high'), 1700, 'low')[:n]; ring = filt(filt(s[int(0.05 * SR):], 1700, 'high'), 5200, 'low')[:n]
    return end(glue(mix(low(gain=3, r=0.7, dur=0.2, lp=320), H(t.c('m:flesh', top=5, att_max=20), gain=-2, dur=0.1, lp=2600, r=0.75), H(t.c('iron_knock', top=5), gain=-1, dur=0.14, r=0.6, lp=1700),
        bed(deep, 0.004, 2, fin=0.002, fout=0.85), bed(over, 0.004, -5, fin=0.002, fout=0.6), bed(ring, 0.03, -9, fin=0.05, fout=0.8)), 2.2, 0.06, 0.4, hp=50), 1.15, 0.7)
