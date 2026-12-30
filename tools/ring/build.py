"""python tools/ring/build.py    everything of the map at once: what is touched (map/ring/*.bin, plan.json) and what is seen (map/ring/look/*.glb). RAYS=8 for a quick draft."""
from which import *; import time, pickle, multiprocessing as mp; import finish, export, scene; from layout import *; from kit import bag
LOOK = os.path.join(export.OUT, 'look/')
def part(f): t = time.time(); bag.__init__(); f(); return f.__name__, time.time() - t, bag.b, bag.solid, bag.lamps, bag.once, bag.lamps_once
def main():
    t0 = time.time(); os.makedirs(LOOK, exist_ok=True); P.build()
    if 'far' in sys.argv: scene.far(); finish.finish_far(LOOK + 'far.glb'); return
    getattr(scene, 'ready', lambda: None)()
    with mp.get_context('fork').Pool(3, maxtasksperchild=1) as pool:
        for name, t, b, s, l, o, lo in pool.imap(part, scene.PARTS, 1):
            for k, (V, N, C, F, n) in b.items(): q = bag.b.setdefault(k, [[], [], [], [], 0]); q[0] += V; q[1] += N; q[2] += C; q[3] += [f + q[4] for f in F]; q[4] += n
            bag.solid += s; bag.lamps += l; bag.once += o; bag.lamps_once += lo; print(name, round(t, 1), 's', sum(len(f) for q in b.values() for f in q[3]), 'triangles', flush=True)
    pickle.dump(bag.b, open(HERE + '/out/bag.pkl', 'wb'))
    np.savez(HERE + '/out/extra.npz', solid=np.concatenate(bag.solid), lamps=np.array(bag.lamps), once=np.concatenate(bag.once or [np.zeros((0, 3))]), lamps_once=np.array(bag.lamps_once).reshape(-1, 3)); X = export.solid(bag.solid, bag.once); export.fence(); export.plan(bag.lamps, once=bag.lamps_once)
    if 'shapes' in sys.argv: return      # for holes.py: nothing the game loads has changed but what one touches
    finish.finish(X, LOOK + 'look.glb', cast=X.reshape(-1, 3, 3)); print('all', round(time.time() - t0, 1), 's')
if __name__ == '__main__': main()
