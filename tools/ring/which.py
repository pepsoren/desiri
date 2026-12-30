"""First line of every tool here: MAP=courts makes it work on that map's own layout.py, city.py and so on; without it, the Ring's."""
import sys, os
KEY = os.environ.get('MAP', 'ring'); HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', KEY); GAME = os.path.join(HERE, '../../map', KEY) + '/'
if KEY != 'ring': sys.path.insert(0, HERE)
os.makedirs(HERE + '/out', exist_ok=True); os.makedirs(GAME, exist_ok=True)
