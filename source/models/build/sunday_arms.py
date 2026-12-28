"""Sunday's own arms, for their own eyes: the bare arms of sunday.py at a finer grain and with joints for every finger.
build/own_arms.sh sunday <checkout>      -> <checkout>/art/sunday_arms.glb"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brawn import *
A = brawn((0, 0, 0), 'f3c0a0', 'ffd8c2')
A.save('arms', os.path.join(HERE, '..', 'done', 'sunday_rigged.glb'), os.path.join(sys.argv[-1], 'sunday_arms.glb'))
