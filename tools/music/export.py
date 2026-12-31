#!/usr/bin/env python3
"""Turns one track's stems (WAV) into what the game plays: music/<track>/<block>_<stem>.ogg and music/<track>/blocks.json.
  tools/music/export.sh <folder with blocks.json and the WAVs> <track>     again at any time; only what changed is written
Every file begins with LEAD seconds of silence, so that ui/music_deck.gd can start it early and be exact to the
sample. Silent stems and silent ends are left out. Levels are not touched: those are the game's.

The source blocks.json is {block: {bars, state, tune}} or {"samples_per_bar", "beats", "key", "gain", "quality": {stem: 0 to 1}, "blocks": {...}}; what it does not
say is taken from the first track. The game knows no block by its name, so what a block is for is written down here:
  theme  of a whole track: the game opens with it
  first  what its state begins with (else the first one listed)      bare  nearly nothing in it      won  of an end: which one
For the ways from one section to another a block says, bar by bar, which chord is on (chords) and how its end is (lines: free, held, up,
note, mid), from which step the tune must be silent if it is left there (hush), what does not go with its first notes (rubs), and whether it
may open a section (opens) and take a farewell (bye); pulse: false where no drums keep time. The files for the way itself lie in ../bridges with a bridges.json: {name: {kind, bars,
line, stem, chords}}, see ui/music_order.gd. A track without them plays too, only plainer."""
import json, os, sys, hashlib
from concurrent.futures import ThreadPoolExecutor
import numpy as np, soundfile as sf

LEAD = 1.0                                                       # s
RATE = 48000
SILENT = 10 ** (-66 / 20)
STEMS = {'low': .20, 'tops': .35, 'mids': .25, 'tune': .30}      # Vorbis quality, 0 to 1; see tools/music/quality.py for what that costs
SIDE = 10 ** (-24 / 20)                                          # less than this beside the middle is mono
BEGIN = ('menu', 'pick', 'run', 'high')                          # states that have one block to begin with
UNUSED = ('swell',)                                              # its strings are a bridge
SAYS = ('chords', 'lines', 'hush', 'rubs', 'opens', 'bye', 'pulse')     # what a block says about being left and entered
VERSION = 4


def encode(x, path, q):
    # in pieces: libsndfile's Vorbis writer overflows its stack with one long block
    with sf.SoundFile(path, 'w', RATE, x.shape[1], format='OGG', subtype='VORBIS', compression_level=1 - q) as f:
        for i in range(0, len(x), 4096): f.write(x[i:i + 4096])


def prepared(path):
    """A stem as it is encoded, without the silence before it; None for a silent one."""
    x, sr = sf.read(path, dtype='float32', always_2d=True); assert sr == RATE, (path, sr)
    loud = np.nonzero(np.abs(x).max(1) > SILENT)[0]
    if not len(loud): return None
    n = min(int(loud[-1]) + 1 + RATE // 20, len(x)); x = x[:n].copy(); r = RATE // 20
    x[-r:] *= np.linspace(1, 0, r, dtype='float32')[:, None]
    m, s = x.mean(1), (x[:, 0] - x[:, -1]) / 2
    return m[:, None] if np.sqrt((s ** 2).mean()) < SIDE * np.sqrt((m ** 2).mean()) else x


def main(src, out, track):
    said = json.load(open(src + '/blocks.json')); blocks = said.get('blocks', said); d = f'{out}/music/{track}'; os.makedirs(d, exist_ok=True)
    blocks = {n: b for n, b in blocks.items() if not n.startswith(UNUSED)}
    quality = {**STEMS, **(said.get('quality', {}) if 'blocks' in said else {})}                          # a breath is noise, and noise goes first
    under = os.path.dirname(os.path.abspath(src)); own = os.path.basename(os.path.abspath(src))      # beside the blocks: bridges, or bridges/<name> where there are several tracks
    ways = next((w for w in (f'{under}/bridges', f'{os.path.dirname(under)}/bridges/{own}') if os.path.exists(w + '/bridges.json')), None)
    bridges = json.load(open(ways + '/bridges.json')) if ways else {}; assert not set(bridges) & set(blocks)
    stamp = d + '/.export.json'; was = json.load(open(stamp)) if os.path.exists(stamp) else {}

    def one(job):
        """One stem: [what it was made from, its length], and whether it was written now."""
        name, k = job; q = quality[k]; f = f'{name}_{k}.ogg'; old = was.get(f, ['', 0]); wav = f'{ways if name in bridges else src}/{name}.{k}.wav'
        if not os.path.exists(wav): return ['', 0], 0
        key = hashlib.sha1(open(wav, 'rb').read() + repr((LEAD, q, SILENT, SIDE, VERSION)).encode()).hexdigest()
        if old[0] == key and (old[1] == 0 or os.path.exists(f'{d}/{f}')): return old, 0
        x = prepared(wav)
        if x is None: return [key, 0], 0
        encode(np.concatenate([np.zeros((int(LEAD * RATE), x.shape[1]), 'float32'), x]), f'{d}/{f}', q)
        return [key, len(x)], 1

    jobs = [(name, k) for name in blocks for k in STEMS] + [(name, b['stem']) for name, b in bridges.items()]
    with ThreadPoolExecutor(4) as pool: done = list(pool.map(one, jobs))
    now = {f'{n}_{k}.ogg': row for (n, k), (row, _) in zip(jobs, done)}
    rows, begun = {}, set()
    for name, b in blocks.items():
        stems = [k for k in STEMS if now[f'{name}_{k}.ogg'][1]]; st = b['state']
        row = {'bars': b['bars'], 'state': st, 'stems': stems}
        if b.get('tune') and 'tune' in stems: row['tune'] = True
        if b.get('first', st in BEGIN and st not in begun and not any(o.get('first') for o in blocks.values() if o['state'] == st)): row['first'] = True
        begun.add(st)
        if b.get('bare', name.endswith(('_empty', '_far', '_bare'))): row['bare'] = True
        if st == 'end': row['won'] = b.get('won', name.endswith('won'))
        row.update({k: b[k] for k in SAYS if b.get(k) not in (None, [], {}, True)})
        rows[name] = row
    bar = said.get('samples_per_bar', 66208); beats = said.get('beats', 4)
    head = {'tempo': round(RATE * 60 * beats / bar, 3), 'samples_per_bar': bar, 'rate': RATE, 'beats': beats, 'key': said.get('key', 'E minor'), 'gain': said.get('gain', 0.0), 'lead': LEAD}
    if said.get('theme', 'samples_per_bar' not in said): head['theme'] = True      # the game opens with it: the first track
    with open(d + '/blocks.json', 'w') as f:
        f.write('{\n' + ''.join(f'"{k}": {json.dumps(v)},\n' for k, v in head.items()) + '"blocks": {\n' + ',\n'.join(f'\t"{n}": {json.dumps(r)}' for n, r in rows.items()) + '\n}')
        f.write((',\n"bridges": {\n' + ',\n'.join(f'\t"{n}": {json.dumps(b)}' for n, b in bridges.items() if now[f'{n}_{b["stem"]}.ogg'][1]) + '\n}' if bridges else '') + '\n}\n')
    for f in os.listdir(d):                                      # what no block has any more
        if f.endswith('.ogg') and not now.get(f, [0, 0])[1]:
            for gone in (f, f + '.import'):
                if os.path.exists(f'{d}/{gone}'): os.remove(f'{d}/{gone}')
    json.dump(now, open(stamp, 'w'), indent=0, sort_keys=True)
    size = {k: sum(os.path.getsize(f'{d}/{f}') for f in os.listdir(d) if f.endswith(f'_{k}.ogg')) / 1e6 for k in STEMS}
    way = sum(os.path.getsize(f'{d}/{n}_{b["stem"]}.ogg') for n, b in bridges.items() if now[f'{n}_{b["stem"]}.ogg'][1]) / 1e6
    print(f'{track}: {sum(1 for v in now.values() if v[1])} files, {sum(w for _, w in done)} written, {sum(1 for v in now.values() if not v[1])} silent stems left out,',
          f'{sum(size.values()):.1f} MB, {way:.2f} of it for {len(bridges)} bridges', {k: round(v, 1) for k, v in size.items()})


if __name__ == '__main__': main(*sys.argv[1:4])
