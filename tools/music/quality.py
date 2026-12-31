#!/usr/bin/env python3
"""What the ogg files cost against the stems they are made of: python tools/music/quality.py <folder with the WAVs> [block ...]
For some Vorbis qualities and each stem: kbit/s, how far the noise lies under the music, the level change in the top
octaves, and up to where the sound reaches."""
import os, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np, soundfile as sf
from export import STEMS, RATE, encode, prepared

src = sys.argv[1]; names = sys.argv[2:] or ['menu_tune', 'pick_steps', 'run_open', 'fight_tune', 'high_chase']; N = 4096
db = lambda x: 10 * np.log10(x + 1e-20); fr = np.fft.rfftfreq(N, 1 / RATE)


def spec(x):
    m = x.mean(1); n = len(m) // N; return (np.abs(np.fft.rfft(m[:n * N].reshape(n, N) * np.hanning(N), axis=1)) ** 2).mean(0)


def one(job):
    k, q = job; kb = sec = 0; s = np.zeros(N // 2 + 1); e = s.copy(); o = s.copy()
    for nm in names:
        x = prepared(f'{src}/{nm}.{k}.wav')
        if x is None: continue
        with tempfile.TemporaryDirectory() as t:
            f = t + '/a.ogg'; encode(x, f, q); y = sf.read(f, dtype='float32', always_2d=True)[0][:len(x)]; kb += os.path.getsize(f) * 8 / 1000; sec += len(x) / RATE
        x = x[:len(y)]; s += spec(x); e += spec(y - x); o += spec(y)
    if not sec: return f'{k} {q}: silent'
    band = lambda a, lo, hi: a[(fr >= lo) & (fr < hi)].sum()
    dead = np.nonzero((fr > 2000) & (db(o) < db(s) - 6) & (s > s.max() * 1e-9))[0]; top = fr[dead[0]] / 1000 if len(dead) else RATE / 2000
    return f"{k:5} q {q:.2f}: {kb / sec:4.0f} kbit/s, noise {db(e.sum()) - db(s.sum()):4.0f} dB (2-5 kHz {db(band(e, 2000, 5000)) - db(band(s, 2000, 5000)):4.0f}), 5-10 kHz {db(band(o, 5000, 10000)) - db(band(s, 5000, 10000)):+.2f} dB, 10-16 kHz {db(band(o, 10000, 16000)) - db(band(s, 10000, 16000)):+.2f} dB, reaches {top:.1f} kHz"


def whole(nm):
    """All stems of a block together, as they are shipped (export.STEMS)."""
    a = b = np.zeros((1, 2), 'float32')
    for k, q in STEMS.items():
        x = prepared(f'{src}/{nm}.{k}.wav')
        if x is None: continue
        with tempfile.TemporaryDirectory() as t: encode(x, t + '/a.ogg', q); y = sf.read(t + '/a.ogg', dtype='float32', always_2d=True)[0]
        n = max(len(a), len(x)); a, b = (np.pad(u, ((0, n - len(u)), (0, 0))) + np.pad(np.broadcast_to(v[:n], (min(len(v), n), 2)), ((0, n - min(len(v), n)), (0, 0))) for u, v in ((a, x), (b, y)))
    s, o, e = spec(a), spec(b), spec(b - a); bands = [(60, 500), (500, 2000), (2000, 5000), (5000, 10000), (10000, 16000)]
    f = lambda lo, hi: (fr >= lo) & (fr < hi)
    return f'{nm}: ' + ', '.join(f'{lo}-{hi} Hz {db(o[f(lo, hi)].sum()) - db(s[f(lo, hi)].sum()):+.2f} dB (noise {db(e[f(lo, hi)].sum()) - db(s[f(lo, hi)].sum()):.0f})' for lo, hi in bands)


if __name__ == '__main__':
    with ThreadPoolExecutor(4) as pool:
        print('as shipped', STEMS); print('\n'.join(pool.map(whole, names)))
        print('\n'.join(pool.map(one, [(k, q) for k in STEMS for q in (.1, .2, .3, .4)])))
