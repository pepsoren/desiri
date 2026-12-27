"""python build/build.py          everything (RAYS=8 for a quick draft)
The ground, the houses and what stands on them are made side by side and put together at the end."""
import sys, os, time, multiprocessing as mp; from layout import *; import walls, houses, landmarks, scene, finish; t0 = time.time(); OUT = os.environ.get('OUT') or os.path.dirname(os.path.abspath(__file__)) + '/../out'
def part(f):
    t = time.time(); f(); return f.__module__ + '.' + f.__name__, time.time() - t, bag.b, bag.solid, bag.shade, bag.lamps, bag.src
def main():
    P.build()
    with mp.get_context('fork').Pool(3, maxtasksperchild=1) as pool:
        for name, t, b, s, d, l, src in pool.imap(part, [walls.sides, walls.floors, houses.dress, landmarks.dress if os.environ.get('BARE') else scene.dress], 1):
            for k, (V, N, C, F, n) in b.items():
                q = bag.b.setdefault(k, [[], [], [], [], 0]); q[0] += V; q[1] += N; q[2] += C; q[3] += [f + q[4] for f in F]; q[4] += n
            bag.solid += s; bag.shade += d; bag.lamps += l; [a.extend(b_) for a, b_ in zip(bag.src, src)]; print(name, round(t, 1), 's', sum(len(f) for q in b.values() for f in q[3]), 'triangles', flush=True)
    S = P.solid(); X = np.concatenate([S.reshape(-1, 3)] + bag.solid); X = np.r_[X, X * [-1, 1, -1]].astype('<f4'); X.tofile(OUT + '/solid.bin'); print('solid', len(X) // 3)
    if bag.src[0]: import pickle; o = bag.src; pickle.dump((np.concatenate(o[0]), o[1], np.concatenate([S.reshape(-1, 3, 3).astype('f4')] + o[2]), [('plan', len(S))] + o[3]), open(OUT + '/src.pkl', 'wb'))
    if os.environ.get('BARE') and os.path.exists(OUT + '/boxes.json'): os.remove(OUT + '/boxes.json')
    import export; export.fence(OUT + '/fence.bin'); export.plan(OUT + '/plan.json'); json.dump(bag.lamps, open(OUT + '/lamps.json', 'w'))
    if not os.environ.get('NOLOOK'): finish.finish(X, OUT + '/look.glb', cast=np.concatenate([S.reshape(-1, 3)] + bag.solid + bag.shade).reshape(-1, 3, 3), west=lambda c: (np.hypot(c[:, 0] - TOWER[0], c[:, 2] - TOWER[1]) < TOWER[2] + 1) & (c[:, 1] > 10.2 - OFF))
    print('all', round(time.time() - t0, 1))
if __name__ == '__main__': main()
