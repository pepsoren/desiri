"""Try alternatives for a weak sound and print CLAP margins (scratch tool; winners are copied into build.py)."""
import sys, tempfile, os
sys.path.insert(0, '~/projects/moba-art/audio/clap')
import numpy as np, soundfile as sf
from clap_score import Clap
from build import *
from check import BAD, T

def V():
    slams = {'406197': lambda: whole(406197, dur=1.3, lp=3500, fout=0.5), '570004': lambda: whole(570004, dur=1.5, lp=2500, fout=0.6),
             '570001': lambda: whole(570001, dur=1.6, lp=2500, fout=0.6), '814976': lambda: whole(814976, dur=1.8, lp=2500, fout=0.7)}
    die = {'crank': lambda g: layer(spin(False), 0.35, g), 'engine': lambda g: fade(norm(cut(186966, 0.3, 1.8), g), 0.02, 0.5),
           'creak': lambda g: take('creak', '508281_1', gain=g, dur=1.6, r=0.8, fout=0.6)}
    for sn, sf_ in slams.items():
        yield 'captured_them', sn, mix(sf_())
        yield 'stolen_them', sn, mix(sf_())
        for dn, d in die.items():
            x = d(-8); x = x if isinstance(x, tuple) else (x, 0.35)
            yield 'captured_them', f'{sn}+{dn}', mix(sf_(), x, horn(0.5, -6, 0.75, 0.62, 1.4))
            yield 'stolen_them', f'{sn}+{dn}', mix(take('chain', '734608_3', gain=-6, dur=0.6, lp=4000, r=0.8, fout=0.3), (sf_()[0], 0.3), (x[0], 0.45))
            yield 'round_lost', f'{sn}+{dn}', mix(sf_(), (x[0], 0.3), horn(0.3, -1, 0.75, 0.6, 2.0))
            yield 'match_lost', f'{sn}+{dn}', mix(sf_(), (x[0], 0.3), horn(0.3, -1, 0.75, 0.62, 1.4), horn(1.7, -1, 0.62, 0.45, 2.2))

c = Clap(); tmp = tempfile.mkdtemp(); rows = []
for cue, label, a in V():
    if sys.argv[1:] and cue not in sys.argv[1:]: continue
    p = os.path.join(tmp, f'{len(rows)}.wav'); sf.write(p, norm(a, -3), SR); rows.append([cue, label, p])
for cue in dict.fromkeys(r[0] for r in rows):
    rs = [r for r in rows if r[0] == cue]
    s = c.scores([r[2] for r in rs], [T[cue]] + BAD)
    out = sorted(((x[0] - max(x[1:]), x[0], r[1]) for r, x in zip(rs, s)), reverse=True)[:6]
    print('##', cue); [print(f'   {m:+.3f} {t:.3f} {l}') for m, t, l in out]
for r in rows: os.remove(r[2])
os.rmdir(tmp)
