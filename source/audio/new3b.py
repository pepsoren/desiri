import re
s=open('kitlib.py').read()
if '_wavof' not in s:
    s=s.replace("def low(at=0.0", '''def _wavof(file):
    """One certain part, by file name."""
    r = next(r for rows in POOL.values() for r in rows if os.path.basename(r['path'])[:-4] == file); B.used[r['url']] = r['user']
    return wav(r['path'])


def low(at=0.0''',1)
    open('kitlib.py','w').write(s)
h=open('heroes.py').read()
m=re.search(r'def paws\(t, s\):\n(?:    [^\n]*\n)+',h)
new='''def paws(t, s):
    """Claws first, then the wide soft pad and the weight: the ticks are what tells it from a boot."""
    dry = s == 'stone'; k = t.wob(0.06); g = {'stone': 0, 'wood': -1, 'water': -3}[s]
    claws = [H(t.v('claw_tick', top=4, n=i), at=x, gain=g - y, dur=0.03, hp=900, lp=7000 if dry else 5200, r=q * k) for i, (x, y, q) in enumerate([(0.0, 1, 0.72), (0.013, 3, 0.62), (0.03, 5, 0.8)])]
    drag = H(t.v('claw_drag', top=3), at=0.03, gain=g - 7 + (3 if s == 'wood' else 0), dur=0.07, hp=700, lp=5000, r=0.85 * k)
    return end(glue(mix(*claws, drag, H(t.v('paw_step m:foot_push', top=6, att_max=60), at=0.02, gain=-1, dur=0.2, lp=1300, r=0.62 * k), H(t.c('thud_dull m:weight', top=4, att_max=40), at=0.02, gain=-2, dur=0.2, lp=280, r=0.8),
        *([H(t.v('m:flesh', top=4), at=0.018, gain=-5, dur=0.14, lp=1800, r=0.7)] if s == 'water' else []), *[(a, at + 0.018) for a, at in ground(t, s, -7 if s != 'water' else -4, 0.7)]), 1.5, 0.05), 0.34 if s == 'water' else 0.27, 0.13)
'''
h=h[:m.start()]+new+h[m.end():]
h=h.replace("stepping('paws', 'one soft heavy barefoot step of a clawed beast', paws, 3)","stepping('paws', 'one heavy step of a big clawed beast, claws clicking', paws, 3)")
open('heroes.py','w').write(h)
