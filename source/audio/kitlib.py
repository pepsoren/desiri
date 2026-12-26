"""What heroes.py is made with: a pool of all CC0 parts (parts2/, the other game's, and parts/) that can be asked
for by what they are and how they measure, and the few ways of treating them. No tone or noise is generated."""
import glob, hashlib, json, os
import numpy as np
from scipy.ndimage import uniform_filter1d
import build as B
from build import SR, L, mix, filt, rate, glide, fade, norm, steady, seamless, db, onset

HERE = B.HERE
POOL = {}          # category -> [{path, url, user, score}]


# not what they were fetched for, or somebody's finished effect rather than a recording
BAN = {104055, 104056, 799137, 628640, 494798, 494800, 494801, 859087, 697826, 730489, 323687, 876422, 876423, 876424, 876426, 737428, 332058, 332059,
       368650, 449952, 838805, 330133, 642947, 402938, 578417, 769864, 812538, 99630, 580040, 353233, 582518, 582517, 330249, 330250, 330246, 330247, 330243, 143565, 884127, 415200, 450046, 582030, 179355, 415873}
# asked for the first, look in these: the second round of fetching found better ones
ALIAS = {'chain_heavy': 'chain_big chain_heavy', 'iron_drop': 'iron_big iron_slam', 'lever': 'iron_slam', 'cable_tight': 'cable', 'winch': 'winch2', 'contactor': 'breaker contactor',
         'sail_snap': 'sail_big sail_snap', 'spark_shower': 'blow_up', 'dynamo': 'engine_old', 'rope_tight': 'rope2', 'pulley': 'pulley2', 'servo': 'servo2', 'church_bell': 'church_bell bell_big'}


def _fill():
    p = os.path.join(HERE, 'meta2.json')
    if os.path.exists(p):
        for cat, rows in json.load(open(p)).items():
            POOL[cat] = [dict(path=os.path.join(HERE, r['file']), url=r['url'], user=r['user'], score=r['score']) for r in rows]
    for cat, rows in B.MOBA_PARTS.items():
        POOL['m:' + cat] = [dict(path=os.path.join(B.MOBA, r['file']), url=r['url'], user=r['user'], score=r['score']) for r in rows]
    ranks = json.load(open(os.path.join(HERE, 'meta', '_ranks.json')))
    for cat, rows in ranks.items():
        l = []
        for r in rows:
            fsid = int(r[0].split('_')[0])
            if fsid in B.META:
                l.append(dict(path=os.path.join(HERE, 'parts', cat, r[0]), url=B.META[fsid]['url'], user=B.META[fsid]['user'], score=r[1]))
        POOL['p:' + cat] = l
    for cat in POOL: POOL[cat] = [r for r in POOL[cat] if int(r['url'].rstrip('/').split('/')[-1]) not in BAN]


_fill()
_wav, _feat = {}, {}


def wav(path):
    if path not in _wav: _wav[path] = filt(B.read(path), 32, 'high')      # what no speaker plays only eats loudness
    return _wav[path]


def feat(path):
    """secs, att (ms from a tenth to the peak's 5 ms loudness), cent (Hz), low (share of power under 200 Hz), ring (s from the
    peak until 25 dB down), floor (dB: the quietest tenth against the peak), hits (separate strikes)."""
    if path in _feat: return _feat[path]
    a = wav(path); n = max(1, int(0.005 * SR))
    env = np.sqrt(np.maximum(uniform_filter1d(a * a, n), 0)); pk = env.max() or 1e-9; i = int(np.argmax(env))
    start = int(np.argmax(env > 0.1 * pk))
    after = np.flatnonzero(env[i:] > pk * 0.056)
    sp = np.abs(np.fft.rfft(a[max(0, start):])) ** 2; fr = np.fft.rfftfreq(len(a[max(0, start):]), 1 / SR)
    big = env > 0.4 * pk; ups = np.flatnonzero(big[1:] & ~big[:-1]); hits = 1 + int((np.diff(ups) > 0.06 * SR).sum()) if len(ups) else 1
    _feat[path] = dict(secs=len(a) / SR, att=(i - start) / SR * 1000, cent=float((fr * sp).sum() / sp.sum()), low=float(sp[fr < 200].sum() / sp.sum()),
                       ring=(after[-1] / SR if len(after) else 0.0), floor=float(20 * np.log10(np.percentile(env, 10) / pk + 1e-9)), hits=hits)
    return _feat[path]


def ok(path, need):
    f = feat(path)
    for k, v in need.items():
        name, side = k.rsplit('_', 1)
        if side == 'max' and f[name] > v or side == 'min' and f[name] < v: return False
    return True


class Pick:
    """One try at a sound: `g` which try, `v` which variant of it. c() keeps the same part for all variants
    of a try, v() changes it with the variant."""
    def __init__(self, name, g, v): self.name, self.g, self.i = name, g, v; self.rng = np.random.default_rng(self._h('rng', v))

    def _h(self, *k): return int(hashlib.md5(repr((self.name, self.g) + k).encode()).hexdigest()[:8], 16)

    def _pool(self, cats, top, need):
        out = []
        for cat in ' '.join(ALIAS.get(c, c) for c in cats.split()).split():
            if cat not in POOL: continue
            rows = [r for r in POOL.get(cat, []) if ok(r['path'], need)] or POOL.get(cat, [])
            out += rows[:top]
        if not out: raise KeyError(cats)
        return out

    def _use(self, r): B.used[r['url']] = r['user']; return wav(r['path'])

    def c(self, cats, top=6, n=0, **need):
        l = self._pool(cats, top, need); return self._use(l[(self._h('c', cats, n)) % len(l)])

    def v(self, cats, top=8, n=0, **need):
        l = self._pool(cats, top, need); return self._use(l[(self._h('v', cats, n) + self.i) % len(l)])

    def wob(self, amount=0.04):
        """Pitch of this variant."""
        return 1.0 + (self.rng.random() * 2 - 1) * amount


def _wavof(file):
    """One certain part, by file name."""
    r = next(r for rows in POOL.values() for r in rows if os.path.basename(r['path'])[:-4] == file); B.used[r['url']] = r['user']
    return wav(r['path'])


def low(at=0.0, gain=0.0, r=0.8, lp=220, dur=0.25, which=182051):
    """Weight: the bottom of a recorded blast."""
    return B.whole(which, at=at, gain=gain, r=r, lp=lp, dur=dur, fout=dur * 0.7)


def long(a, secs, cross=0.15):
    """A bed held for `secs`: the recording laid end to end with soft joins."""
    n = int(secs * SR); c = min(int(cross * SR), len(a) // 3)
    out = a.copy()
    while len(out) < n:
        t = np.linspace(0, np.pi / 2, c)
        out = np.concatenate([out[:-c], out[-c:] * np.cos(t) + a[:c] * np.sin(t), a[c:]])
    return out[:n]


def rise(a, secs, start=-22.0, power=1.5, r0=1.0, r1=1.0, even=0.7, fout=0.02):
    """A wind-up: the bed grows until its very end, `secs` in."""
    a = steady(norm(a), 0.15, even) if even else a
    a = long(a, secs * max(r0, r1) + 0.3)
    if r0 != 1.0 or r1 != 1.0: a = glide(a, r0, r1)
    a = long(a, secs)
    t = np.linspace(0, 1, len(a)) ** power
    return fade(norm(a) * 10 ** ((start * (1 - t)) / 20), 0.008, fout)


def snap(a):
    """From just before the strongest strike of a part."""
    env = np.sqrt(np.maximum(uniform_filter1d(a * a, int(0.004 * SR)), 0)); i = int(np.argmax(env))
    back = env[max(0, i - int(0.07 * SR)):i + 1]; quiet = np.flatnonzero(back < 0.22 * env[i])
    return a[max(0, i - len(back) + 1 + (quiet[-1] if len(quiet) else 0) - int(0.001 * SR)):]


def H(a, at=0.0, gain=0.0, dur=0.3, fout=None, **kw):
    """One strike."""
    return L(snap(a), at=at, gain=gain, dur=dur, fout=dur * 0.6 if fout is None else fout, trim=0, fin=0.0005, **kw)


def bed(a, at, gain=0.0, fin=0.01, fout=0.1, lp=None, hp=None):
    if lp: a = filt(a, lp, 'low')
    if hp: a = filt(a, hp, 'high')
    return fade(norm(a, gain), fin, fout), at


def glue(a, drive=1.5, wet=0.10, size=0.16, hp=45, lp=None):
    """The layers become one thing: pushed together into soft saturation and stood in the same small stone room."""
    a = filt(a, hp, 'high')
    if lp: a = filt(a, lp, 'low')
    a = norm(a) * drive
    a = np.tanh(a) if drive > 0 else a
    return B.room(a, size, wet, lp=2600, pre=0.011) if wet else a


def end(a, secs, fout=0.12):
    n = int(secs * SR)
    if len(a) < n: a = np.concatenate([a, np.zeros(n - len(a))])
    return fade(a[:n], 0.0005, fout)


def ticks(part, times, gains, r=1.0, dur=0.12, r1=None, **kw):
    """The same mechanical click again and again, at the times given."""
    out = []
    for i, (t, g) in enumerate(zip(times, gains)):
        k = i / max(1, len(times) - 1)
        out.append(L(part, at=t, gain=g, dur=dur, r=r + ((r1 or r) - r) * k, fout=dur * 0.6, **kw))
    return out


def quicken(first, last, secs):
    """Times that come closer together, from every `first` s to every `last` s."""
    t, out = 0.0, []
    while t < secs - 0.03:
        out.append(t); t += first + (last - first) * (t / secs)
    return out


def group(name, *files):
    """A hand-picked category, by file name: for when what a part measures matters more than what it was fetched for."""
    seen = {}
    for rows in list(POOL.values()):
        for r in rows: seen.setdefault(os.path.basename(r['path'])[:-4], r)
    POOL[name] = [seen[f] for f in files if f in seen]
    assert POOL[name], name


group('chain_iron', '336888_1', '410560_1', '853503_4', '429215_1', '791907_1', '57640_1', '741284_3')      # big dark links
group('chain_link', '429215_1', '741284_2', '741284_3', '853503_4')                                         # one or two of them
group('strain', '508277_1', '508277_2', '508277_3', '508280_1', '840471_1', '508275_1')                     # steel under load, singing
group('iron_knock', '841804_1', '801616_1', '450792_1', '450792_3', '450792_2')
group('rush', '735900_1', '735907_1', '735901_1', '841835_1', '875462_1')                                   # air moved by weight
group('shot_open', '421710_1', '815476_1', '427597_1', '458382_1')                                          # shots with the land round them
group('claw_tick', '875428_1', '875428_2', '875428_3', '875428_4')                                          # hard and tiny, on stone
group('claw_drag', '390842_2', '743251_1', '364709_1')
group('horn_low', '362206_1', '362205_1', '539956_1', '374251_1')                                           # the horns a listener believed
group('war_drum', '669856_1', '832098_1', '625862_1')
group('taut', '49706_1', '840471_1')                                                                        # a long wire under load, humming
group('pluck', '877944_1', '406494_1', '392060_3')                                                          # that wire struck once
group('zipline', '196403_1', '196403_2')                                                                    # a wheel running down a steel cable
