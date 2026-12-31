#!/usr/bin/env python3
"""Two made-up tracks for the tests of the music, of other tempi than the real ones': nothing but clicks, one pitch and one
place in the beat for each stem, so that a recording tells when each was heard and how loud. The ways from one section to
another click too, elsewhere in the beat; what is held is a plain tone. The second track has none. They are not part of the game.
  tests/sound/tracks/make.py    (needs numpy and soundfile)"""
import json, os, subprocess, sys, tempfile
import numpy as np, soundfile as sf

RATE = 48000
STEMS = {'low': (500, 0.0), 'tops': (4000, .25), 'mids': (1250, .5), 'tune': (2200, .75)}     # Hz, where in the beat
BRIDGES = {'drive_a': ('drive', 8, 0, 'tops', 5600, .125), 'lift_a': ('lift', 1, 1, 'tops', 5600, .375), 'fall_a': ('fall', 8, 4, 'tops', 5600, .625),
           'up_fight_a': ('up', 1, 1, 'tune', 2900, .875), 'up_high_a': ('up', 1, 1, 'tune', 2900, .875), 'bye_a': ('bye', 2, 0, 'tune', 2900, .375),
           'tie_a': ('tie', 5, 1, 'mids', 7000, None), 'swell': ('swell', 2, 2, 'mids', 8500, None)}
TRACKS = {
    'ticks': (76800, 4, 'A minor', {'home': (4, 'menu'), 'porch': (4, 'menu'), 'dust': (4, 'menu', 'bare'), 'choose': (4, 'pick'), 'lift': (2, 'build'), 'go': (4, 'run'),
                                    'hit': (4, 'fight'), 'kick': (4, 'fight'), 'top': (4, 'high'), 'stroll': (4, 'calm'), 'yes': (2, 'end', 'won'), 'no': (2, 'end'), 'roll': (.5, 'fill')}, BRIDGES),
    'knocks': (72000, 3, 'C minor', {'a': (4, 'menu', 'bare'), 'b': (4, 'pick'), 'c': (4, 'run'), 'd': (4, 'fight')}, {}),              # hardly anything
}
here = os.path.dirname(os.path.abspath(__file__))
t = np.arange(-288, 289) / RATE


def clicks(bars, bar, beats, hz, place):
    x = np.zeros(round(bars * bar) + RATE // 2)
    for beat in range(round(bars * beats)):
        at = round((beat + place) * bar / beats) + 480                                       # 10 ms late, so that the first is whole
        x[at - 288:at + 289] += .4 * np.cos(np.pi * t / .012) ** 2 * np.cos(2 * np.pi * hz * t)
    return x


for track, (bar, beats, key, blocks, bridges) in TRACKS.items():
    with tempfile.TemporaryDirectory() as d:
        os.mkdir(d + '/blocks'); rows = {}
        for name, (bars, state, *flags) in blocks.items():
            for stem, (hz, place) in STEMS.items():
                x = clicks(bars, bar, beats, hz, place); sf.write(f'{d}/blocks/{name}.{stem}.wav', np.stack([x, x], 1), RATE, 'PCM_24')
            rows[name] = {'bars': bars, 'state': state, **{f: True for f in flags}, **({'chords': ['Am'] * int(np.ceil(bars))} if bridges else {})}
        json.dump({'samples_per_bar': bar, 'beats': beats, 'key': key, 'blocks': rows}, open(d + '/blocks/blocks.json', 'w'))
        if bridges:
            os.mkdir(d + '/bridges'); rows = {}
            for name, (kind, bars, line, stem, hz, place) in bridges.items():
                x = clicks(bars, bar, beats, hz, place) if place is not None else .2 * np.sin(2 * np.pi * hz * np.arange(bars * bar) / RATE)
                sf.write(f'{d}/bridges/{name}.{stem}.wav', np.stack([x, x], 1), RATE, 'PCM_24')
                rows[name] = {'kind': kind, 'bars': bars, 'line': line, 'stem': stem, **({'chords': ['Am']} if kind == 'tie' else {})}
            json.dump(rows, open(d + '/bridges/bridges.json', 'w'))
        subprocess.run([sys.executable, here + '/../../../tools/music/export.py', d + '/blocks', here, track], check=True)
