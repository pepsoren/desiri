"""python build/build.py [part ...]   everything, or without the parts named -part"""
import sys, os, time; from layout import *; import walls, finish; t = time.time(); OUT = os.path.dirname(os.path.abspath(__file__)) + '/../out'
P.build(); walls.dress()
for m in ("houses", "places"):
    try: mod = __import__(m)
    except ModuleNotFoundError as e:
        if e.name != m: raise
        continue
    mod.dress(); print(m, round(time.time() - t, 1))
S = P.solid(); X = np.concatenate([S.reshape(-1, 3)] + bag.solid) if bag.solid else S.reshape(-1, 3); X = np.r_[X, X * [-1, 1, -1]].astype('<f4'); X.tofile(OUT + '/solid.bin'); print('solid', len(X) // 3)
import export; export.fence(OUT + '/fence.bin'); export.plan(OUT + '/plan.json'); json.dump(bag.lamps, open(OUT + '/lamps.json', 'w')); cast = np.concatenate([S.reshape(-1, 3)] + bag.solid + bag.shade).reshape(-1, 3, 3); finish.finish(X, OUT + '/look.glb', cast=cast); print('all', round(time.time() - t, 1))
