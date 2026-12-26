@cue(1, -14, 'an enormous church bell heard muffled by stunned ears after a crushing blow', 'a synthesizer|a phone|a rubber band|a drum', window=0.4)
def staggered(t):
    b = toll(Pick('toll', 7, 0)); far = b                                      # the finished toll (its chosen take), heard through stunned ears
    for _ in range(2): far = filt(far, 1250, 'low')
    ring = filt(filt(b[int(0.04 * SR):], 1700, 'high'), 5000, 'low')
    x = norm(far[:int(1.4 * SR)]); k = np.linspace(0, 1, len(x)); x = x * (1 - 0.35 * k)
    blow = filt(mix(low(gain=2, r=0.5, dur=0.32, lp=170), H(t.c('iron_drop', att_max=30), gain=0, dur=0.3, r=0.55, lp=1300), H(t.c('stone_smash', top=5, att_max=40), gain=-4, dur=0.16, r=0.6, lp=1800)), 38, 'high')
    return end(np.tanh(mix((x, 0), (norm(blow, 1), 0), bed(ring[:int(1.3 * SR)], 0.04, -13, fin=0.05, fout=0.9)) * 1.25), 1.4, 0.75)
