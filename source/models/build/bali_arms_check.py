"""how the first-person hands sit on the shaft with the poses of build/bali_grips.json: $PY build/bali_arms_check.py"""
import sys, os, json, numpy as np; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bali_grip_solve as S
G = json.load(open('build/bali_grips.json'))
for f in ('hands.npz', 'hands_own.npz'):
    S.Z = dict(np.load('out/bali/' + f))
    for g in ('closed', 'loose'):
        for q in 'RL': print(f, g, q, S.tell(S.Hand(q), G[g]))
