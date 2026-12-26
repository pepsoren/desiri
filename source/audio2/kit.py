"""The workshop for Desiri's sounds, second time round (work/sound2/research/CRAFT.md is the why).
Layers with one job and one band each, onsets lined up, a real room, near and far apart. 48 kHz.

  . ../audio/env.sh; nice -n 19 $PY <hero>.py [sound ...]

A sound file is a function decorated with @sound(...) that returns mono (n,) or stereo (n, 2) samples:

  @sound(4, lufs=-17, says='a taut steel wire struck and a rifle shot')
  def ines_shot(i):                       # i: which variant, 0..3
      return mix(L(src(712577), hp=2000, lp=10000, dur=.05, gain=0),
                 L(src(828786), rate=.84, hp=150, lp=900, dur=.18, gain=-2, drive=2),
                 (sub(.16, 110, 50), 0, -5), tail=.8, wet=-16)
"""
import os; [os.environ.setdefault(k,"2") for k in ("OMP_NUM_THREADS","OPENBLAS_NUM_THREADS")]
import functools, glob, inspect, json, os, subprocess, sys, time
import numpy as np, soundfile as sf
from scipy import signal
from scipy.ndimage import maximum_filter1d, uniform_filter1d
HERE = os.path.dirname(os.path.abspath(__file__)); AUDIO = os.path.join(HERE, '..', 'audio')
SRC, OUT = os.path.join(HERE, 'src'), os.path.join(HERE, 'out')
SR = 48000
os.makedirs(SRC, exist_ok=True); os.makedirs(OUT, exist_ok=True)
S, _used = {}, {}
db = lambda x: 10 ** (x / 20)
def rng(*k): return np.random.default_rng(abs(hash_(repr(k))) % 2 ** 32)
def hash_(s):
    import hashlib; return int(hashlib.md5(s.encode()).hexdigest()[:12], 16)


# ---- recordings (CC0 only)
def info(fsid):
    p = os.path.join(SRC, f'{fsid}.json')
    if not os.path.exists(p):
        sys.path.insert(0, AUDIO); import fs
        r = fs.api(f'sounds/{int(fsid)}/', fields=fs.FIELDS)
        assert 'publicdomain/zero' in r['license'] or r['license'] == 'Creative Commons 0', f'{fsid} is not CC0: {r["license"]}'
        tmp = os.path.join(SRC, f'{fsid}.mp3.{os.getpid()}'); open(tmp, 'wb').write(fs.F.get(r['previews']['preview-hq-mp3'])); os.replace(tmp, os.path.join(SRC, f'{fsid}.mp3'))
        json.dump({k: r[k] for k in ('id', 'name', 'username', 'license', 'duration', 'url')}, open(p, 'w')); time.sleep(.6)
    return json.load(open(p))

@functools.lru_cache(maxsize=64)
def _load(fsid, stereo):
    raw = subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-i', os.path.join(SRC, f'{fsid}.mp3'), '-ac', '2' if stereo else '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    a = np.frombuffer(raw, np.float32).astype(float); a = a.reshape(-1, 2) if stereo else a
    return a / (np.abs(a).max() or 1)

def src(fsid, start=None, end=None, stereo=False):
    """A recording by its Freesound id, whole or from `start` to `end` seconds."""
    r = info(fsid); _used[r['url']] = r['username']; a = _load(fsid, stereo)
    return a[int((start or 0) * SR):int(end * SR) if end else None].copy()

def strikes(a, least=.35, apart=.12):
    """Where the separate events of a recording begin, in seconds: pick a slice with src(id, t, t + 1)."""
    m = a if a.ndim == 1 else a.mean(1); e = follower(np.abs(m), .5, 60); pk = e.max(); out = []
    i = 0
    while i < len(e):
        if e[i] > least * pk:
            out.append(round(max(0, i / SR - .004), 3)); i += int(apart * SR)
            while i < len(e) and e[i] > least * pk * .7: i += 200
        i += 48
    return out


# ---- shaping
def band(a, lo=None, hi=None, order=4):
    """24 dB an octave each side."""
    if lo: a = signal.sosfilt(signal.butter(order, lo, 'high', fs=SR, output='sos'), a, axis=0)
    if hi and hi < SR / 2 - 100: a = signal.sosfilt(signal.butter(order, hi, 'low', fs=SR, output='sos'), a, axis=0)
    return a

def bell(a, hz, gain, q=1.0):
    """A peak or dip of `gain` dB round `hz`."""
    A, w = 10 ** (gain / 40), 2 * np.pi * hz / SR; al = np.sin(w) / (2 * q)
    b, c = [1 + al * A, -2 * np.cos(w), 1 - al * A], [1 + al / A, -2 * np.cos(w), 1 - al / A]
    return signal.lfilter(np.array(b) / c[0], np.array(c) / c[0], a, axis=0)

def follower(x, attack, release):
    """Envelope with attack and release in ms (worked out at 6 kHz)."""
    k = 8; n = len(x) // k + 1; y = np.zeros(n); xs = np.pad(x, (0, n * k - len(x))).reshape(n, k).max(1)
    a, r = np.exp(-1000 * k / SR / attack), np.exp(-1000 * k / SR / release); v = 0.0
    for i in range(n): v = xs[i] + (a if xs[i] > v else r) * (v - xs[i]); y[i] = v
    return np.repeat(y, k)[:len(x)]

def shape(x, attack=4, sustain=0):
    """Transient shaper: dB more on the attacks, dB more on what follows."""
    m = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
    f, s = follower(m, .5, 40), follower(m, 15, 40); t = np.clip((f - s) / (f + 1e-9), 0, 1)
    g = db(attack * t + sustain * (1 - t)); return x * (g if x.ndim == 1 else g[:, None])

def drive(x, k):
    """Warmth for one layer, never for the whole mix."""
    p = np.abs(x).max() or 1; return np.tanh(x / p * k) / np.tanh(k) * p

def rate(a, r):
    """Tape speed: one number, or an array as long as you like that is spread over the sound (pitch moves)."""
    if np.isscalar(r):
        if abs(r - 1) < 1e-4: return a
        idx = np.arange(0, len(a) - 1, r)
    else:
        r = np.asarray(r, float); n = int(len(a) / r.mean()) + 1
        idx = np.cumsum(np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(r)), r)); idx = idx[idx < len(a) - 1]
    if np.max(r) > 1.05: a = band(a, None, .47 * SR / np.max(r))
    i = idx.astype(int); f = idx - i; f = f if a.ndim == 1 else f[:, None]
    return a[i] * (1 - f) + a[i + 1] * f

st = lambda n: 2 ** (n / 12)      # semitones to tape speed

def fade(a, fin=.001, fout=.03, power=2.0):
    a = a.copy(); i, o = min(int(fin * SR), len(a)), min(int(fout * SR), len(a))
    sh = (lambda v: v) if a.ndim == 1 else (lambda v: v[:, None])
    if i: a[:i] *= sh(np.linspace(0, 1, i))
    if o: a[-o:] *= sh(np.linspace(1, 0, o) ** power)
    return a

def curve(a, points):
    """Loudness drawn by hand: [(seconds, dB), ...]."""
    t = np.arange(len(a)) / SR; g = db(np.interp(t, [p[0] for p in points], [p[1] for p in points])); return a * (g if a.ndim == 1 else g[:, None])

def onset(a, below=-30):
    m = np.abs(a) if a.ndim == 1 else np.abs(a).max(1); i = int(np.argmax(m > m.max() * db(below))); return a[i:]

def norm(a, peak=0.0): return a / (np.abs(a).max() or 1) * db(peak)
def pad(a, n): return a[:n] if len(a) >= n else np.concatenate([a, np.zeros((n - len(a),) + a.shape[1:])])


# ---- made from nothing: weight, air, movement
def noise(secs, seed=0, colour=0.0):
    """White noise, or falling `colour` dB an octave (3 pink, 6 brown)."""
    n = int(secs * SR); a = rng('noise', seed).standard_normal(n)
    if colour:
        f = np.fft.rfft(a); hz = np.maximum(np.fft.rfftfreq(n, 1 / SR), 30); a = np.fft.irfft(f * (hz / 1000) ** (-colour / 6.02), n)
    return a / np.abs(a).max()

def sub(secs, f0=110, f1=48, falls=.04, decay=.18):
    """The push in the chest: a sine that falls from f0 to f1."""
    t = np.arange(int(secs * SR)) / SR; f = f1 + (f0 - f1) * np.exp(-t / falls)
    return fade(np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / (decay / 3)) * np.minimum(t / .003, 1), 0, .02)

def tone(secs, hz, partials=((1, 0),), decay=None):
    """Partials [(ratio, dB)] on a pitch: a number or a drawn line of numbers. For glass, wire, bell bodies under recordings."""
    n = int(secs * SR); f = np.full(n, float(hz)) if np.isscalar(hz) else np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(hz)), hz)
    ph = 2 * np.pi * np.cumsum(f) / SR; a = sum(db(g) * np.sin(ph * r + 1.7 * k) * (np.exp(-np.arange(n) / SR * 6.9 / decay * (1 + .25 * k)) if decay else 1) for k, (r, g) in enumerate(partials))
    return a / np.abs(a).max()

def sweep(a, line, q=1.5, block=256):
    """A band-pass whose middle follows a drawn line of Hz: whooshes, needles, breath."""
    n = len(a); f = np.interp(np.linspace(0, 1, n // block + 2), np.linspace(0, 1, len(line)), line); out = np.zeros(n); lo = bp = 0.0; damp = 1 / q
    f = np.minimum(f, SR / 7)
    for b in range(0, n, block):
        k = 2 * np.sin(np.pi * f[b // block] / SR)
        for i in range(b, min(b + block, n)):
            lo += k * bp; hp = a[i] - lo - damp * bp; bp += k * hp; out[i] = bp
    return out / (np.abs(out).max() or 1)

def drift(n, seed, hz=.7, amount=1.0):
    """Slow random movement round 0, for loops that live. Closes on itself."""
    k = max(4, int(n / SR * hz * 2)); p = rng('drift', seed).uniform(-1, 1, k); p = np.append(p, p[0])
    x = np.linspace(0, k, n, endpoint=False); i = x.astype(int); f = (1 - np.cos(np.pi * (x - i))) / 2; return (p[i] * (1 - f) + p[i + 1] * f) * amount

def grains(a, secs, size=.1, over=4, seed=0, cents=20, spread=None):
    """A bed out of a short recording: grains from random places. Closes on itself when made into a loop()."""
    n = int(secs * SR); w = int(size * SR); hop = w // over; out = np.zeros(n + w); r = rng('grains', seed); win = np.hanning(w); top = len(a) - int(w * 1.1) - 2
    assert top > 0, 'the recording is shorter than a grain'
    for k in range(0, n, hop):
        p = r.integers(0, top) if spread is None else int(np.clip(k / n * top + r.uniform(-spread, spread) * SR, 0, top))
        g = rate(a[p:p + int(w * 1.1)], 2 ** (r.uniform(-cents, cents) / 1200)); out[k:k + w] += pad(g, w) * win
    return out[:n] / (np.abs(out).max() or 1)


# ---- the place
@functools.lru_cache(maxsize=16)
def ir(t60=.7, lo=1.1, hi=.4, pre=.012, seed=1, stereo=False):
    """A stone street or hall that swallows its highs: three bands of dying noise and a few early walls."""
    r = rng('ir', seed, stereo)
    def one():
        n = int(t60 * max(lo, 1) * SR); out = np.zeros(n + int(pre * SR)); t = np.arange(n) / SR
        for (l, h), k, g in (((60, 400), lo, 1.0), ((400, 3000), 1.0, .8), ((3000, 11000), hi, .5)):
            out[int(pre * SR):] += band(r.standard_normal(n), l, h, 2) * np.exp(-6.9 * t / (t60 * k)) * g
        for at in (.017, .026, .038, .057): out[int((at + r.uniform(0, .004)) * SR)] += r.uniform(3, 6) * db(-60 * at)
        return out / np.sqrt((out ** 2).sum())
    return np.stack([one(), one()], 1) if stereo else one()

def room(a, t60=.7, wet=-14, stereo=False, hp=150, lp=6000, **kw):
    """Stands the sound in a room. `wet`: peak of the room against the peak of the sound, dB."""
    h = ir(t60, stereo=stereo, **kw); m = a if a.ndim == 1 else a.mean(1)
    if stereo: w = np.stack([signal.fftconvolve(a if a.ndim == 1 else a[:, c], h[:, c]) for c in (0, 1)], 1)
    else: w = signal.fftconvolve(m, h); a = m
    w = band(w, hp, lp, 2); w = w / (np.abs(w).max() or 1) * np.abs(a).max() * db(wet)
    if stereo and a.ndim == 1: a = np.stack([a, a], 1)
    w[:len(a)] += a; return w

def echo(a, taps, lp=1500):
    """Walls far off: [(seconds, dB), ...]."""
    out = np.zeros(len(a) + int((max(t for t, _ in taps) + .01) * SR)); out[:len(a)] = a; w = band(a, None, lp, 2)
    for t, g in taps: i = int(t * SR); out[i:i + len(w)] += w * db(g)
    return out


# ---- putting it together
def L(a, at=0.0, gain=0.0, rate_=None, hp=None, lp=None, dur=None, fin=.0005, fout=None, attack=0, sustain=0, drive_=0, trim=True, pitch=0, decay=None, pan=None):
    """One layer. at: seconds. gain: its peak in dB against the loudest layer. pitch: semitones by tape (or rate_, also a
    drawn line). hp, lp: its band. attack, sustain: transient shaper dB. drive_: warmth 1-3. decay: seconds to -60 dB.
    trim: starts at its own onset, so that layers line up within a millisecond."""
    a = rate(a, rate_ if rate_ is not None else st(pitch))
    if trim: a = onset(a)
    if dur: a = a[:int((dur + .02) * SR)]
    if attack or sustain: a = shape(a, attack, sustain)
    if hp or lp: a = band(a, hp, lp)
    if dur: a = a[:int(dur * SR)]
    if decay: a = a * (np.exp(-6.9 * np.arange(len(a)) / SR / decay) if a.ndim == 1 else np.exp(-6.9 * np.arange(len(a)) / SR / decay)[:, None])
    if drive_: a = drive(a, drive_)
    a = fade(a, fin, min(len(a) / SR * .6, dur * .6 if dur else .05) if fout is None else fout)
    if pan is not None: a = np.stack([a * np.cos((pan + 1) * np.pi / 4), a * np.sin((pan + 1) * np.pi / 4)], 1) * 1.2
    return norm(a) * db(gain), at

def mix(*layers, tail=None, wet=-14, stereo=False, secs=None, **kw):
    """Lays them over each other. A layer is what L() gives, or (samples, at, dB). tail: a room of so many seconds."""
    ls = [(norm(l[0]) * db(l[2]), l[1]) if len(l) == 3 else l for l in layers]
    n = max(int(max(at, 0) * SR) + len(a) for a, at in ls); two = stereo or any(a.ndim == 2 for a, _ in ls); out = np.zeros((n, 2) if two else n)
    first = min(0, min(at for _, at in ls)); out = np.zeros((n + int(-first * SR) + 1,) + out.shape[1:])
    for a, at in ls:
        i = int((at - first) * SR); a = a[:, None] if two and a.ndim == 1 else a; out[i:i + len(a)] += a
    if tail: out = room(out, tail, wet, two, **kw)
    if secs: out = fade(pad(out, int(secs * SR)), 0, min(.25, secs * .4))
    return out

def rise(a, secs, start=-22, end=-6, semis=9, opens=(600, 7000), pulse=(3, 11, .3), gap=.07):
    """A wind-up out of a bed: louder, higher, brighter, faster, with a breath held just before it lands. Exactly `secs`."""
    n = int(secs * SR); u = np.linspace(0, 1, 200); a = rate(looped(a, secs * st(semis) + .2), st(semis * u ** 1.5)); a = pad(a, n); u = np.linspace(0, 1, n)
    if opens:
        cuts = np.geomspace(opens[0], opens[1], 7); y = np.stack([band(a, None, c, 2) for c in cuts]); x = u * 6; i = np.minimum(x.astype(int), 5); f = x - i; a = y[i, np.arange(n)] * (1 - f) + y[i + 1, np.arange(n)] * f
    a = norm(a) * db(start + (end - start) * u ** 1.8)
    if pulse: ph = 2 * np.pi * np.cumsum(pulse[0] + (pulse[1] - pulse[0]) * u) / SR; a *= 1 - pulse[2] * (.5 + .5 * np.cos(ph))
    if gap: g = int(gap * SR); a[-g:] *= db(-12 * np.minimum(np.linspace(0, 3, g), 1))
    return fade(a, .012, .006)

def looped(a, secs, cross=.12):
    """Held for so long: laid end to end with soft joins."""
    n = int(secs * SR); c = min(int(cross * SR), len(a) // 3); out = a.copy(); t = np.linspace(0, np.pi / 2, c); t = t if a.ndim == 1 else t[:, None]
    while len(out) < n: out = np.concatenate([out[:-c], out[-c:] * np.cos(t) + a[:c] * np.sin(t), a[c:]])
    return out[:n]

def loop(a, cross=.6):
    """Closes a bed on itself."""
    c = int(cross * SR); t = np.linspace(0, np.pi / 2, c); t = t if a.ndim == 1 else t[:, None]; out = a[c:].copy(); out[-c:] = out[-c:] * np.cos(t) + a[:c] * np.sin(t); return out

def even(a, over=.15, amount=.8):
    """Levels a bed: nothing sticks out of it."""
    m = a if a.ndim == 1 else a.mean(1); e = np.sqrt(np.maximum(uniform_filter1d(m * m, int(over * SR)), 0)) + 1e-6; g = (np.median(e) / e) ** amount; return a * (g if a.ndim == 1 else g[:, None])


# ---- finishing and files
def kweight(a):
    b1, a1 = [1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, .73248077421585]
    return signal.lfilter([1, -2, 1], [1, -1.99004745483398, .99007225036621], signal.lfilter(b1, a1, a, axis=0), axis=0)

def loud(a, window=.4):
    """LUFS of the loudest `window` seconds (all of it: None)."""
    w = kweight(a); p = w ** 2 if w.ndim == 1 else (w ** 2).sum(1); n = len(p) if window is None else min(len(p), int(window * SR))
    return -.691 + 10 * np.log10(np.convolve(p, np.ones(n) / (n if window is None else int(window * SR)), 'valid').max() + 1e-12)

def limit(a, ceiling=-1.0):
    m = np.abs(a) if a.ndim == 1 else np.abs(a).max(1); c = db(ceiling)
    if m.max() <= c: return a
    n = int(.0015 * SR); g = np.minimum(1, c / np.maximum(maximum_filter1d(m, 2 * n + 1), 1e-9)); g = np.minimum(uniform_filter1d(g, n), g if False else 1); g = uniform_filter1d(np.minimum(g, 1), n)
    return np.clip(a * (g if a.ndim == 1 else g[:, None]), -c, c)

def sound(variants=1, lufs=-18, says='', loops=False, exact=None, window=.4, family=None):
    """variants: files name_1 ... (one: just name). lufs: loudest 0.4 s of the file. exact: seconds it must last."""
    def d(f): S[f.__name__] = dict(make=f, n=variants, lufs=lufs, says=says, loop=loops, exact=exact, window=None if loops else window, by=os.path.basename(inspect.getfile(f))[:-3]); return f
    return d

def build(only=()):
    """Makes everything that was declared (or only those named) into out/, with sources and levels in out/<file>.json."""
    book = {}
    for name, s in S.items():
        if only and name not in only: continue
        for i in range(s['n']):
            _used.clear(); a = np.asarray(s['make'](i), float); a = band(a, 32, None, 2)
            if s['exact']: a = fade(pad(a, int(s['exact'] * SR)), 0, .004)
            elif not s['loop']: a = fade(a, .0004, .02)
            a = norm(a); g = s['lufs'] - loud(a, s['window']); a = limit(a * db(g)); f = name if s['n'] == 1 else f'{name}_{i + 1}'
            assert np.isfinite(a).all(), f
            short = s['lufs'] - loud(a, s['window'])      # what the limiter had to take
            sf.write(os.path.join(OUT, f + '.wav'), a, SR, subtype='PCM_24')
            subprocess.run(['ffmpeg', '-nostdin', '-y', '-v', 'error', '-i', os.path.join(OUT, f + '.wav'), '-c:a', 'libvorbis', '-q:a', '6', os.path.join(OUT, f + '.ogg')], check=True)
            book[f] = dict(says=s['says'], lufs=round(s['lufs'] - short, 1), secs=round(len(a) / SR, 3), by=s['by'], loop=s['loop'], sources=dict(_used))
            json.dump(book[f], open(os.path.join(OUT, f + '.json'), 'w'), indent=1)
            print(f"{f:22} {len(a) / SR:6.2f}s  crest {20 * np.log10(np.abs(a).max() / np.sqrt((a ** 2).mean() * (1 if a.ndim == 1 else 1))):5.1f}" + (f'   LIMITED {short:.1f} dB: lower lufs or tame its peaks' if short > 1.5 else ''), flush=True)

def main(): build([a for a in sys.argv[1:] if not a.startswith('-')])
