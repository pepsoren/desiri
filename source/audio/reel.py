"""Join finished sounds into one file for a listener, and print when each starts.
  reel.py <out.mp3> <name-or-path> ...      name = file in $SOUNDS (without .ogg)
"""
import os, subprocess, sys
import numpy as np, soundfile as sf
D = os.environ.get('SOUNDS', '~/projects/hero-shooter/work/join/sounds/sounds')
SR = 44100; out = [np.zeros((int(0.3 * SR), 2))]; at = 0.3
for n in sys.argv[2:]:
    a, sr = sf.read(n if '/' in n else f'{D}/{n}.ogg', always_2d=True)
    assert sr == SR, n
    a = a[:int(6 * SR)]
    if a.shape[1] == 1: a = np.repeat(a, 2, 1)
    print(f'{int(at // 60)}:{at % 60:04.1f} {os.path.basename(n).replace(".ogg", "")}')
    out += [a, np.zeros((int(0.8 * SR), 2))]; at += len(a) / SR + 0.8
w = sys.argv[1] + '.wav'; sf.write(w, np.concatenate(out), SR)
subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-y', '-i', w, '-b:a', '192k', sys.argv[1]], check=True); os.remove(w)
