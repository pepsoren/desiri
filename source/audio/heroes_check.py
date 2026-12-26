"""Numbers for every sound heroes.py built: length (of a wind-up: exactly the game's), how soon it starts and peaks,
loudness, clipping, clicks at the ends, loop seams, total size. Prints what is wrong; --all prints every line.
  . ./env.sh; $PY heroes_check.py [--all]
"""
import glob, json, os, sys
import numpy as np, soundfile as sf
from scipy.ndimage import uniform_filter1d
import build as B
from heroes import S, OUT, files
from build import SR, loud
bad = 0; rows = {}
for name, s in S.items():
    for f in files(name):
        p = f'{OUT}/{f}.ogg'
        if not os.path.exists(p): print('missing', f); bad += 1; continue
        a, sr = sf.read(p, always_2d=True); m = a.mean(1); pk = np.abs(a).max(); w = []
        env = np.sqrt(np.maximum(uniform_filter1d(m * m, int(0.003 * SR)), 0)); e = env.max()
        lead = np.argmax(np.abs(m) > pk * 0.03) / SR * 1000; att = np.argmax(env > 0.7 * e) / SR * 1000
        l = loud(a if a.shape[1] > 1 else m, s['window']); secs = len(m) / SR
        sp = np.abs(np.fft.rfft(m)) ** 2; fr = np.fft.rfftfreq(len(m), 1 / SR); band = lambda lo, hi: 10 * np.log10(sp[(fr >= lo) & (fr < hi)].sum() / sp.sum() + 1e-9)
        if s['exact'] and abs(secs - s['exact']) > 0.012: w.append(f"length {secs:.3f}, due {s['exact']}")
        if pk > 0.97: w.append(f'peak {pk:.3f}')
        if abs(l - s['target']) > 2.5: w.append(f"loudness {l:.1f}, due {s['target']}")
        if s['loop']:
            jump = np.abs(a[0] - a[-1]).max(); step = np.percentile(np.abs(np.diff(m)), 99.9); r = int(0.05 * SR)
            if jump > max(step * 1.5, 0.01): w.append(f'seam jumps {jump:.3f}')
            if name != 'low_health' and name != 'capture_loop':
                d = 20 * np.log10(np.sqrt((m[-r:] ** 2).mean() + 1e-12) / np.sqrt((m[:r] ** 2).mean() + 1e-12))
                if abs(d) > 5: w.append(f'seam level {d:+.1f} dB')
        else:
            if lead > (25 if s['exact'] else 6): w.append(f'starts after {lead:.0f} ms')
            if not s['exact'] and s['window'] == 0.2 and att > 60 and not name.startswith(('step', 'land', 'swing', 'claw_swing', 'cloth', 'lamp_throw', 'rubble_throw', 'jump', 'ring_down', 'hole_in', 'beam', 'seen', 'held', 'stake_out')): w.append(f'peak only after {att:.0f} ms')
            if np.abs(m[-int(0.002 * SR):]).max() > 0.03 * pk or np.abs(m[:8]).max() > 0.12 * pk: w.append('click at an end')
        rows[f] = dict(secs=round(secs, 3), lead=round(float(lead), 1), attack=round(float(att), 1), peak=round(float(20 * np.log10(pk)), 1), lufs=round(float(l), 1), low=round(float(band(20, 200)), 1), mid=round(float(band(200, 2000)), 1), high=round(float(band(4000, 22050)), 1))
        if w: bad += 1
        if w or '--all' in sys.argv: print(f"{f:20} {rows[f]['secs']:6.2f}s att {att:4.0f} peak {rows[f]['peak']:5.1f} LUFS {l:6.1f}  low {rows[f]['low']:5.1f} mid {rows[f]['mid']:5.1f} high {rows[f]['high']:5.1f}  {'; '.join(w)}")
size = sum(os.path.getsize(p) for p in glob.glob(OUT + '/*.ogg')); print(f'{len(rows)} files, {bad} with something wrong; sounds/ {size / 1e6:.1f} MB')
json.dump(rows, open(os.path.join(B.HERE, 'built', 'check.json'), 'w'), indent=0)
