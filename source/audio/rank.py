"""CLAP-rank the sliced takes of each part category (target minus worst wrong description), with basic measures."""
import glob, json, os, sys
sys.path.insert(0, '~/projects/moba-art/audio/clap')
import numpy as np, soundfile as sf
from clap_score import Clap
HERE = os.path.dirname(os.path.abspath(__file__))
BAD = ['a synthesized electronic video game sound', 'people talking', 'birds chirping', 'music playing']
T = {'gun_shot': 'a single loud gunshot', 'gun_distant': 'a distant gunshot echoing', 'reload': 'a gun being reloaded, metal magazine clicks',
     'dryfire': 'the dry click of an empty gun', 'step_water': 'one footstep splashing in shallow water', 'step_stone': 'one boot footstep on stone',
     'step_wood': 'one boot footstep on a wooden plank', 'step_metal': 'one footstep on a metal plate', 'jump_land': 'boots landing after a jump, heavy thud',
     'anvil': 'a heavy hammer striking metal', 'door': 'a heavy iron door slamming with echo', 'gate': 'a heavy rusty metal gate creaking open',
     'horn': 'a deep low horn blast', 'switch': 'a heavy mechanical lever clunk', 'chain': 'a heavy iron chain rattling', 'click': 'a soft short button click',
     'creak': 'old metal creaking and groaning'}
c = Clap(); out = {}
for cat in sys.argv[1:] or T:
    files = sorted(glob.glob(os.path.join(HERE, 'parts', cat, '*.wav')))
    if not files: continue
    s = np.array(c.scores(files, [T[cat]] + BAD))
    rows = []
    for f, row in zip(files, s):
        a, sr = sf.read(f); a = a.mean(1) if a.ndim > 1 else a
        sp = np.abs(np.fft.rfft(a)) ** 2; fr = np.fft.rfftfreq(len(a), 1 / sr)
        pk = np.abs(a).max(); att = (np.argmax(np.abs(a) > 0.5 * pk) - np.argmax(np.abs(a) > 0.1 * pk)) / sr * 1000
        rows.append([os.path.basename(f), round(float(row[0] - row[1:].max()), 3), round(float(row[0]), 3), round(len(a) / sr, 2),
                     int((fr * sp).sum() / sp.sum()), round(float(att), 1), round(float(20 * np.log10(np.sqrt((a * a).mean()) / pk)), 1)])
    rows.sort(key=lambda r: -r[1]); out[cat] = rows
    print('##', cat, '(file margin target secs centroid attack_ms rms-peak_dB)')
    for r in rows[:14]: print('  ', *r)
p = os.path.join(HERE, 'meta', '_ranks.json'); old = json.load(open(p)) if os.path.exists(p) else {}
old.update(out); json.dump(old, open(p, 'w'))
