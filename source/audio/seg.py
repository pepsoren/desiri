"""Rank windows of long recordings with CLAP: seg.py <category> <window s> "target text"."""
import glob, os, sys, tempfile
sys.path.insert(0, '~/projects/moba-art/audio/clap')
import numpy as np, soundfile as sf
from clap_score import Clap, load_audio
HERE = os.path.dirname(os.path.abspath(__file__))
BAD = ['a synthesized electronic video game sound', 'people talking', 'birds chirping', 'music playing', 'traffic and car engines']
c = Clap(); tmp = tempfile.mkdtemp()
jobs = [a.split(':') for a in sys.argv[1:]]
import json
for cat, win, target in jobs:
    win = float(win); files, info = [], []
    for src in sorted(glob.glob(os.path.join(HERE, 'parts', cat, '*_src.mp3'))):
        a = load_audio(src, 44100, 90); hop = max(win / 2, 1.0); t = 0.0
        while t + win * 0.7 <= len(a) / 44100:
            x = a[int(t * 44100):int((t + win) * 44100)]; t0 = t; t += hop
            rms = np.sqrt((x * x).mean())
            if rms < 1e-3: continue
            p = os.path.join(tmp, f'{len(files)}.wav'); sf.write(p, x / np.abs(x).max() * 0.7, 44100)
            win4 = [w.std() for w in np.array_split(x, 8)]
            files.append(p); info.append((os.path.basename(src).split('_')[0], round(t0, 1), round(float(min(win4) / (max(win4) + 1e-9)), 2), round(float(20 * np.log10(rms)), 1)))
    s = np.array(c.scores(files, [target] + BAD)); m = s[:, 0] - s[:, 1:].max(1)
    print('##', cat, '(id start steadiness rms margin)')
    for i in np.argsort(-m)[:8]: print('  ', *info[i], round(float(m[i]), 3), round(float(s[i, 0]), 3))
    for f in files: os.remove(f)
os.rmdir(tmp)
