import json, sys
import numpy as np, soundfile as sf
from build import loud
out = {}
for f in ['fight_prelimiter', 'fight']:
    a, sr = sf.read(f'{sys.argv[1]}/{f}.wav'); pk = np.abs(a).max()
    out[f] = dict(seconds=round(len(a) / sr, 1), peak=round(float(20 * np.log10(pk)), 2), at_full_scale=int((np.abs(a) >= 0.999).sum()),
                  over_minus_1=int((np.abs(a) > 0.89).sum()), lufs=round(float(loud(a, None)), 1), loudest400=round(float(loud(a, 0.4)), 1))
    print(f, out[f])
