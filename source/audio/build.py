"""Build the game's sounds from real CC0 recordings (fs.py fetches them). Writes ../game/sounds/*.ogg.

  . ./env.sh; nice -n 19 $PY build.py [sound ...]

Only processing is applied to the recordings (cut, filter, resample, envelope, saturate, a little reverb
on the distant shots). No tone or noise generators are mixed in. Also writes meta/build.json (sources per
sound, levels) and the sound section of ../game/CREDITS.md.
"""
import glob, json, os, sys
import numpy as np, soundfile as sf
from scipy import signal

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'game', 'sounds')
MOBA = '~/projects/moba-art/audio/build'
SR = 44100
rng = np.random.default_rng(11)

META, MOBA_PARTS = {}, {}
for p in glob.glob(os.path.join(HERE, 'meta', '[!_]*.json')):
    if os.path.basename(p) not in ('build.json', 'check.json', 'heroes.json', 'heroes_check.json'):
        for k, v in json.load(open(p)).items(): META[int(k)] = v
for p in glob.glob(os.path.join(MOBA, 'parts', 'index_*.json')):
    for k, v in json.load(open(p)).items(): MOBA_PARTS[k] = v
used = {}      # sources of the sound being built: url -> user


def db(x): return 10 ** (x / 20)


def read(path):
    a, sr = sf.read(path, dtype='float64', always_2d=True)
    a = a.mean(1)
    if sr != SR: a = signal.resample_poly(a, SR, sr)
    return a


_src = {}
def src(fsid):
    """A whole downloaded recording."""
    if fsid not in _src:
        import subprocess
        path = glob.glob(os.path.join(HERE, 'parts', '*', f'{fsid}_src.mp3'))[0]
        raw = subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
        _src[fsid] = np.frombuffer(raw, dtype=np.float32).astype(float)
    return _src[fsid]


def credit(fsid):
    used[META[fsid]['url']] = META[fsid]['user']


def filt(a, hz, kind, order=2):
    return signal.sosfilt(signal.butter(order, hz, kind, fs=SR, output='sos'), a)


def rate(a, r):
    """Play r times as fast (pitch and length together, like tape)."""
    if abs(r - 1) < 1e-3: return a
    return np.interp(np.arange(0, len(a) - 1, r), np.arange(len(a)), a)


def glide(a, r0, r1):
    """Tape speed sliding from r0 to r1 across the clip: a machine spinning up or down."""
    out, pos = [], 0.0
    n = int(len(a) / ((r0 + r1) / 2))
    r = np.linspace(r0, r1, n)
    idx = np.cumsum(r) - r[0]
    idx = idx[idx < len(a) - 1]
    return np.interp(idx, np.arange(len(a)), a)


def fade(a, fin=0.002, fout=0.02):
    a = a.copy()
    i, o = min(int(fin * SR), len(a)), min(int(fout * SR), len(a))
    if i: a[:i] *= np.linspace(0, 1, i)
    if o: a[-o:] *= np.linspace(1, 0, o) ** 2
    return a


def onset(a, thr=0.12):
    i = int(np.argmax(np.abs(a) > thr * (np.abs(a).max() or 1)))
    return a[max(0, i - int(0.0015 * SR)):]


def decay(a, t60):
    """Extra damping: down 60 dB after t60 seconds."""
    return a * np.exp(-6.9 * np.arange(len(a)) / SR / t60)


def L(a, at=0.0, gain=0.0, dur=None, lp=None, hp=None, r=1.0, fin=0.001, fout=0.03, trim=0.12, start=None):
    """One layer: (samples, start time). The clip is cut at its own onset and levelled to peak 1 first."""
    if start is not None: a = a[int(start * SR):]
    elif trim: a = onset(a, trim)
    a = rate(a, r)
    if dur: a = a[:int(dur * SR)]
    if hp: a = filt(a, hp, 'high')
    if lp: a = filt(a, lp, 'low')
    a = a / (np.abs(a).max() or 1) * db(gain)
    return fade(a, fin, fout), at


def take(name, fsid_take, **kw):
    fsid = int(fsid_take.split('_')[0]); credit(fsid)
    return L(read(os.path.join(HERE, 'parts', name, fsid_take + '.wav')), **kw)


def whole(fsid, **kw):
    credit(fsid)
    return L(src(fsid), **kw)


def moba(cat, k, **kw):
    """A part already fetched for the other game (CC0 Freesound slices, read only)."""
    p = MOBA_PARTS[cat][k]
    used[p['url']] = p['user']
    return L(read(os.path.join(MOBA, p['file'])), **kw)


def mix(*layers):
    n = max(int(at * SR) + len(a) for a, at in layers)
    out = np.zeros(n)
    for a, at in layers:
        i = int(at * SR); out[i:i + len(a)] += a
    return out


def room(a, seconds, wet, lp=2500, pre=0.03):
    """Echoes off far walls: a dozen later, duller copies of the sound itself."""
    n = len(a) + int(seconds * SR)
    out = np.zeros(n); out[:len(a)] += a
    dull = filt(np.concatenate([a, np.zeros(n - len(a))]), lp, 'low')
    for k, at in enumerate(np.linspace(pre, seconds, 12) * rng.uniform(0.85, 1.0, 12)):
        i = int(at * SR)
        out[i:] += dull[:n - i] * wet * np.exp(-3.0 * at / seconds) * (-1 if k % 3 == 1 else 1)
    return out


# ---- loudness (ITU-R BS.1770 K weighting)

def kweight(a):
    def shelf():
        f0, g, q = 1681.97, 4.0, 0.7071
        k = np.tan(np.pi * f0 / SR); vh = db(g); vb = vh ** 0.4997; a0 = 1 + k / q + k * k
        return [(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0], [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
    def high():
        f0, q = 38.135, 0.5003
        k = np.tan(np.pi * f0 / SR); a0 = 1 + k / q + k * k
        return [1, -2, 1], [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
    for b, aa in (shelf(), high()): a = signal.lfilter(b, aa, a, axis=0)
    return a


def loud(a, window=0.2):
    """Loudest `window` seconds, in LUFS. window=None: the whole clip (ungated)."""
    k = kweight(a) ** 2
    if k.ndim > 1: k = k.sum(1)
    if window is None: p = k.mean()
    else:
        n = int(window * SR); k = np.concatenate([k, np.zeros(n)])
        c = np.concatenate([[0], np.cumsum(k)]); p = (c[n:] - c[:-n]).max() / n
    return -0.691 + 10 * np.log10(p + 1e-20)


def limit(a, ceiling):
    """Look-ahead peak limiter, 1.5 ms in, 40 ms out."""
    env = np.abs(a) if a.ndim == 1 else np.abs(a).max(1)
    need = np.minimum(1.0, ceiling / (env + 1e-12))
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    look = int(0.0015 * SR)
    g = minimum_filter1d(need, 2 * look + 1)
    rel = np.exp(-1 / (0.04 * SR)); cur = 1.0; out = np.empty_like(g)
    for i, v in enumerate(g):
        cur = v if v < cur else 1 - (1 - cur) * rel
        out[i] = min(cur, v)
    out = np.minimum(uniform_filter1d(out, look), need)
    return a * (out if a.ndim == 1 else out[:, None])


def level(a, target, window=0.2, ceiling=-2.0):
    a = a - a.mean(0)
    g = db(target - loud(a, window))
    for _ in range(4):
        b = limit(a * g, db(ceiling))
        g *= db(min(3.0, target - loud(b, window)))
    return limit(a * g, db(ceiling))


def seamless(a, cross):
    """Make a loop: the last `cross` seconds are faded into the first."""
    n = int(cross * SR)
    t = np.linspace(0, np.pi / 2, n)
    if a.ndim > 1: t = t[:, None]
    head = a[:n] * np.sin(t) + a[-n:] * np.cos(t)
    return np.concatenate([head, a[n:-n]])


def cut(fsid, start, dur):
    credit(fsid)
    return src(fsid)[int(start * SR):int((start + dur) * SR)].copy()


def norm(a, gain=0.0):
    return a / (np.abs(a).max() or 1) * db(gain)


def steady(a, window=0.5, amount=0.6):
    """Even out a bed or loop so no part of it jumps out."""
    from scipy.ndimage import uniform_filter1d
    env = np.sqrt(np.maximum(uniform_filter1d(a * a, int(window * SR), mode='wrap'), 1e-14))
    ref = np.median(env)
    return a * (ref / np.maximum(env, ref * 0.25)) ** amount


# ---- recipes

def master_hit(a, tame=0.25):
    """High-pass rumble, soften the 2-5 kHz bite."""
    a = filt(a, 45, 'high')
    b, aa = signal.iirpeak(3300, 1.0, fs=SR)
    return a - tame * signal.lfilter(b, aa, a)


def cut_to(a, seconds, fout):
    return fade(a[:int(seconds * SR)], 0.0005, fout)


GUN = [  # crack, body, action, pitch
    ('344143_1', 182051, '679876_1', 1.00),
    ('162403_1', 163460, '679877_1', 0.97),
    ('344142_1', 182051, '363167_2', 1.03),
    ('692209_1', 163460, '679876_1', 0.95),
]


def shot(i):
    crack, body, action, r = GUN[i]
    a = mix(
        take('gun_shot', crack, r=r, dur=0.16, lp=9000, fout=0.09),
        whole(body, gain=0.0, r=r * 0.82, dur=0.2, lp=420, fout=0.13),
        take('reload', action, gain=-15, at=0.042, dur=0.075, hp=1200, lp=8000, fout=0.03),
        whole(182051, gain=-13, at=0.05, start=0.09, lp=2200, hp=120, dur=0.34, fin=0.02, fout=0.25),
    )
    a = np.tanh(norm(a) * 2.2)                      # thicken: more body for the same peak
    return cut_to(master_hit(a, 0.3), 0.4, 0.2)


def shot_far(i):
    """Rifles really recorded from a distance, with a little low weight and wall echo."""
    far, body = [('431834_1', 182051), ('431826_1', 163460), ('427597_1', 182051)][i]
    dry = mix(
        take('gun_distant', far, dur=0.7, lp=4500, fout=0.35),
        whole(body, gain=-8, r=0.7, dur=0.25, lp=300, fout=0.18),
    )
    a = room(np.tanh(norm(dry) * 1.5), 0.4, 0.22, lp=1800)
    return cut_to(filt(a, 70, 'high'), 0.75, 0.3)


def reload():
    """Magazine out, magazine in, bolt home; the last one lands as the 1.5 s reload ends."""
    a = mix(
        take('reload', '815879_4', at=0.03, gain=-8, dur=0.12),
        take('reload', '363167_2', at=0.09, gain=-5, dur=0.18),
        take('reload', '725397_6', at=0.14, gain=-13, dur=0.3, lp=6000, fout=0.1),
        take('reload', '815879_1', at=0.66, gain=-4, dur=0.3, fout=0.08),
        take('reload', '820157_1', at=0.76, gain=-5, dur=0.22, fout=0.08),
        take('reload', '679877_1', at=1.17, gain=-2, dur=0.3, fout=0.1),
        moba('iron_bolt', 0, at=1.25, gain=-9, dur=0.18, fout=0.08),
    )
    return master_hit(a, 0.3)[:int(1.5 * SR)]


def empty():
    return cut_to(master_hit(mix(take('dryfire', '844168_1', dur=0.14, fout=0.06, lp=7000)), 0.2), 0.14, 0.05)


def hit():
    a = mix(
        take('click', '477638_1', gain=0, dur=0.05, hp=500, lp=6500, fout=0.02),
        moba('flesh', 0, gain=-7, dur=0.07, lp=2500, hp=200, fout=0.04),
    )
    return cut_to(filt(a, 250, 'high'), 0.075, 0.035)


def kill():
    a = mix(
        take('anvil', '270589_1', gain=-3, r=0.62, dur=0.35, lp=6000, fout=0.2),
        moba('iron_bolt', 1, gain=-4, dur=0.2),
        whole(406197, gain=-3, lp=350, dur=0.35, fout=0.25, at=0.005),
        take('anvil', '784152_1', gain=-7, at=0.11, r=0.7, dur=0.3, fout=0.18),
    )
    return cut_to(master_hit(a, 0.25), 0.48, 0.2)


def hurt(i):
    a = mix(
        moba('flesh', [9, 5, 0][i], dur=0.24, lp=3000, fout=0.1),
        moba('weight', [4, 0, 0][i], gain=-7, dur=0.3, lp=500, fout=0.18),
        moba('cloth', [0, 1, 2][i], gain=-11, at=0.015, dur=0.22, lp=4000, fout=0.1),
    )
    return cut_to(master_hit(a), 0.3, 0.12)


def step_water(i):
    water = ['861370_7', '861370_5', '861370_3', '861370_8'][i]
    a = mix(
        take('step_water', water, dur=0.3, lp=9000, hp=150, fout=0.14, trim=0.2),
        take('step_stone', ['558472_8', '558472_3', '558472_6', '558472_5'][i], gain=-14, dur=0.14, lp=900, fout=0.06),
    )
    return cut_to(a, 0.32, 0.14)


def step_stone(i):
    a = mix(
        take('step_stone', ['558472_4', '558472_8', '558472_3', '558472_6'][i], dur=0.24, lp=7000, fout=0.1),
        take('step_stone', ['166509_1', '166507_1', '166508_1', '166506_1'][i], gain=-8, dur=0.18, hp=400, lp=5000, fout=0.08),
    )
    return cut_to(filt(a, 60, 'high'), 0.24, 0.1)


def step_wood(i):
    a = mix(
        take('step_wood', ['852320_8', '852320_6', '852320_5', '852320_2'][i], dur=0.22, lp=6000, fout=0.1, trim=0.2),
        take('step_metal', ['421134_1', '421137_1', '421133_1', '421136_1'][i], gain=-9, dur=0.24, lp=3500, fout=0.14, at=0.004),
    )
    return cut_to(filt(a, 70, 'high'), 0.26, 0.1)


def jump():
    a = mix(
        take('step_stone', '558472_8', gain=-3, r=1.15, dur=0.12, hp=250, lp=5000),
        moba('cloth', 3, gain=-4, dur=0.2, lp=3500, fin=0.01, fout=0.12, at=0.01),
    )
    return cut_to(a, 0.22, 0.1)


def land(i):
    a = mix(
        take('jump_land', ['558477_8', '555868_3'][i], dur=0.3, lp=6000, fout=0.14),
        moba('weight', [3, 4][i], gain=-6, dur=0.22, lp=350, fout=0.12),
        take('step_stone', ['558472_4', '558472_6'][i], gain=-7, at=0.05, dur=0.18),
    )
    return cut_to(filt(a, 50, 'high'), 0.36, 0.14)


def cart_loop():
    n = 7.0
    wheels = steady(norm(filt(cut(437085, 25.0, n), 80, 'high')), 0.6, 0.4)
    gears = steady(norm(filt(cut(452234, 30.0, n), 100, 'high')), 0.6, 0.5)
    rumble = rate(cut(437085, 12.0, n * 0.6), 0.6)[:int(n * SR)]
    rumble = steady(norm(filt(rumble, 220, 'low')), 0.6, 0.7)
    rumble = np.resize(rumble, len(wheels))
    squeak = norm(filt(cut(559470, 0.5, n), 300, 'high'))
    squeak = np.resize(squeak, len(wheels))
    a = norm(wheels) + norm(gears, -3)[:len(wheels)] + norm(rumble, -4) + squeak * db(-13)
    a = np.tanh(norm(a) * 1.8)
    return seamless(a, 0.8)


def capture_loop():
    n = 5.0
    crank = steady(norm(rate(cut(155390, 4.0, n), 0.8)[:int(n * SR)]), 0.4, 0.7)
    gears = steady(norm(rate(cut(452234, 4.0, n), 0.7)[:int(n * SR)]), 0.4, 0.7)
    n2 = min(len(crank), len(gears))
    a = filt(crank[:n2] + gears[:n2] * db(-4), 60, 'high')
    return seamless(np.tanh(norm(filt(a, 4500, 'low')) * 1.8), 0.6)


def spin(up):
    """A hand-cranked generator run up to speed, or left to die."""
    a = filt(cut(155390, 5.0, 2.2), 90, 'high')
    a = glide(a, 0.5, 1.5) if up else glide(a, 1.15, 0.3)
    return a[:int(1.5 * SR)]


def clang(at, r, gain=0.0, which='270589_1'):
    return take('anvil', which, at=at, r=r, gain=gain, dur=0.9, fout=0.4, lp=7000)


def horn(at, gain, r0, r1, dur):
    a = cut(99630, 0.2, dur * max(r0, r1) + 0.3)
    a = glide(a, r0, r1)[:int(dur * SR)]
    return fade(norm(filt(a, 2500, 'low'), gain), 0.05, dur * 0.45), at


def layer(a, at=0.0, gain=0.0, fin=0.01, fout=0.2):
    return fade(norm(a, gain), fin, fout), at


def echo(a, wet=0.16):
    return room(a, 0.8, wet, lp=3000)


def captured_us():
    """Good: the machine catches and climbs, two hammer blows going up, a horn."""
    return echo(mix(layer(spin(True), gain=-6, fin=0.15), clang(0.45, 0.72, -2), clang(0.78, 0.96, 0),
                    horn(0.78, -5, 1.12, 1.12, 1.1)))


def captured_them():
    """Bad: an iron door booms shut, the engine dies, the horn sags."""
    return echo(mix(whole(814976, dur=1.9, lp=2500, fout=0.8), layer(cut(186966, 0.3, 1.8), 0.35, -9, fout=0.5),
                    horn(0.5, -7, 0.75, 0.6, 1.4)), 0.1)


def stolen_us():
    return echo(mix(take('chain', '734608_3', gain=-5, dur=0.7, lp=6000, fout=0.3), clang(0.22, 0.85, -1, '270589_1'),
                    layer(spin(True), 0.3, -6, fin=0.15), clang(0.85, 1.05, -2)))


def stolen_them():
    return echo(mix(take('chain', '734608_3', gain=-8, dur=0.5, lp=4000, r=0.8, fout=0.25),
                    whole(406197, gain=0, at=0.28, dur=1.5, lp=3500, fout=0.6),
                    whole(406197, gain=-3, at=0.85, r=0.7, dur=1.5, lp=1500, fout=0.7),
                    horn(0.9, -8, 0.7, 0.55, 1.3)), 0.1)


def tunnels():
    return echo(mix(take('gate', '399446_1', gain=0, dur=2.3, fin=0.03, fout=0.7, trim=0.25),
                    take('switch', '429205_2', gain=-14, dur=0.2),
                    whole(406197, gain=-12, at=1.7, dur=0.8, lp=900, fout=0.4)), 0.1)


def round_won():
    return echo(mix(clang(0.0, 0.7), clang(0.35, 0.9), horn(0.6, -2, 1.1, 1.1, 1.9)), 0.1)


def round_lost():
    return echo(mix(whole(814976, dur=2.0, lp=2500, fout=0.9), take('creak', '508281_1', gain=-9, at=0.3, dur=1.8, r=0.75, fout=0.8),
                    horn(0.3, -3, 0.75, 0.58, 2.1)), 0.1)


def round_none():
    return echo(mix(whole(814976, dur=1.6, lp=2500, fout=0.8), clang(0.4, 0.55, -8)))


def match_won():
    return echo(mix(clang(0.0, 0.7), clang(0.32, 0.86), clang(0.64, 1.0), horn(0.64, -2, 1.1, 1.1, 1.1),
                    horn(1.85, -1, 1.1, 1.1, 2.1), clang(1.85, 0.7, -3)), 0.12)


def match_lost():
    return echo(mix(whole(814976, dur=2.0, lp=2500, fout=0.9), horn(0.3, -3, 0.75, 0.64, 1.4),
                    horn(1.65, -2, 0.62, 0.45, 2.3), take('creak', '508281_1', gain=-10, at=0.8, dur=2.4, r=0.65, fout=1.0),
                    whole(406197, gain=-5, at=1.65, r=0.65, dur=1.5, lp=700, fout=0.8)), 0.12)


def click():
    return cut_to(filt(mix(take('click', '878237_1', dur=0.09, lp=4500, fout=0.05)), 150, 'high'), 0.09, 0.04)


def vote():
    a = mix(moba('ui_latch_click', 2, dur=0.14, lp=5000, fout=0.07),
            take('click', '669468_1', gain=-12, at=0.012, dur=0.1, fout=0.05))
    return cut_to(a, 0.17, 0.07)


def ambient():
    """Wind off the water, small waves, and now and then old metal giving far away. Two channels."""
    n = 34.0
    out = np.zeros((int(n * SR), 2))
    for ch, (w, s) in enumerate([(4.0, 1.0), (10.5, 11.0)]):
        wind = steady(norm(filt(filt(cut(527281, w, n), 2500, 'low'), 60, 'high')), 2.0, 0.7)
        water = steady(norm(filt(cut(506299, s, n), 3500, 'low')), 2.0, 0.6)
        wind, water = np.resize(wind, len(out)), np.resize(water, len(out))
        out[:, ch] = norm(wind) * 0.6 + norm(water) * 0.35
    for at, (name, t, r, pan) in zip([3.5, 11.0, 19.5, 27.0], [
            ('creak', '207993_8', 0.6, 0.25), ('creak', '172407_1', 0.55, 0.8), ('creak', '508281_1', 0.5, 0.6), ('creak', '207993_1', 0.45, 0.15)]):
        a, _ = take(name, t, r=r, lp=1200, fin=0.4, fout=1.2, dur=4.0)
        a = norm(room(a, 1.6, 0.6, lp=1000), -9)
        i = int(at * SR); a = a[:len(out) - i]
        out[i:i + len(a), 0] += a * (1 - pan); out[i:i + len(a), 1] += a * pan
    return seamless(out, 2.0)


# name -> (builder, loudness target LUFS, measured over (s), kind)
S = {}
for i in range(4):
    S[f'shot_{i + 1}'] = (lambda i=i: shot(i), -14, 0.2, 'shot')
    S[f'step_water_{i + 1}'] = (lambda i=i: step_water(i), -20, 0.2, 'step')
    S[f'step_stone_{i + 1}'] = (lambda i=i: step_stone(i), -20, 0.2, 'step')
    S[f'step_wood_{i + 1}'] = (lambda i=i: step_wood(i), -20, 0.2, 'step')
for i in range(3):
    S[f'shot_far_{i + 1}'] = (lambda i=i: shot_far(i), -16, 0.2, 'shot')
    S[f'hurt_{i + 1}'] = (lambda i=i: hurt(i), -16, 0.2, 'hit')
for i in range(2):
    S[f'land_{i + 1}'] = (lambda i=i: land(i), -18, 0.2, 'step')
S.update({
    'jump': (jump, -21, 0.2, 'step'),
    'reload': (reload, -18, 0.2, 'gun'), 'empty': (empty, -22, 0.2, 'gun'),
    'hit': (hit, -20, 0.2, 'hit'), 'kill': (kill, -15, 0.2, 'hit'),
    'cart_loop': (cart_loop, -18, None, 'loop'), 'capture_loop': (capture_loop, -20, None, 'loop'),
    'captured_us': (captured_us, -16, 0.4, 'call'), 'captured_them': (captured_them, -16, 0.4, 'call'),
    'stolen_us': (stolen_us, -16, 0.4, 'call'), 'stolen_them': (stolen_them, -16, 0.4, 'call'),
    'tunnels': (tunnels, -18, 0.4, 'call'), 'round_won': (round_won, -15, 0.4, 'call'),
    'round_lost': (round_lost, -15, 0.4, 'call'), 'round_none': (round_none, -18, 0.4, 'call'),
    'match_won': (match_won, -15, 0.4, 'call'), 'match_lost': (match_lost, -15, 0.4, 'call'),
    'click': (click, -24, 0.2, 'ui'), 'vote': (vote, -22, 0.2, 'ui'),
    'ambient': (ambient, -27, None, 'loop'),
})


def write(path, a):
    with sf.SoundFile(path, 'w', SR, 1 if a.ndim == 1 else a.shape[1], format='OGG', subtype='VORBIS') as f:
        for i in range(0, len(a), 4096): f.write(a[i:i + 4096])   # one big write can crash libsndfile's Vorbis


def main():
    os.makedirs(OUT, exist_ok=True)
    bp = os.path.join(HERE, 'meta', 'build.json')
    info = json.load(open(bp)) if os.path.exists(bp) else {}
    for name in sys.argv[1:] or S:
        fn, target, window, kind = S[name]
        used.clear()
        a = fn()
        if kind != 'loop':
            nz = np.flatnonzero(np.abs(a) > 0.02 * np.abs(a).max())
            a = fade(a[max(0, nz[0] - int(0.001 * SR)):], 0.001, 0.008)      # no dead air before the sound
        a = level(a, target, window)
        path = os.path.join(OUT, name + '.ogg')
        write(path, a)
        # Vorbis can overshoot; pull down and write again until the decoded peak is safe
        for _ in range(3):
            pk = np.abs(sf.read(path)[0]).max()
            if pk <= db(-0.8): break
            a = a * db(-1.0) / pk; write(path, a)
        info[name] = {'kind': kind, 'target': target, 'window': window, 'sources': dict(used)}
        d = sf.read(path)[0]
        print(f'{name:14} {len(d) / SR:5.2f}s peak {20 * np.log10(np.abs(d).max()):5.1f} dB  {loud(d, window):6.1f} LUFS')
    json.dump(info, open(bp, 'w'), indent=1)
    credits(info)


def credits(info):
    urls = {}
    for name, v in info.items():
        for url, user in v['sources'].items():
            urls.setdefault(url, [user, set()])[1].add(name.rstrip('0123456789').rstrip('_'))
    lines = ['## Sounds', '',
             'Everything in `sounds/` is layered and processed (by `audio/build.py`) from these Freesound recordings, all CC0 1.0',
             '(public domain, https://creativecommons.org/publicdomain/zero/1.0/).', '']
    for url, (user, names) in sorted(urls.items(), key=lambda x: (sorted(x[1][1])[0], x[0])):
        lines.append(f'- {url} by {user} ({", ".join(sorted(names))})')
    path = os.path.join(HERE, '..', 'game', 'CREDITS.md')
    old = open(path).read().split('\n## Sounds')[0].rstrip()
    open(path, 'w').write(old + '\n\n' + '\n'.join(lines) + '\n')


if __name__ == '__main__':
    main()
