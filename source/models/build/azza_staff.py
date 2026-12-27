"""Azza's staff: 2.24 m, stands along z, the fist closes round z 0. The flame is its own file, azza_flame: it goes out and fills up again."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
M_ = mat('copper', 'a5655c'); MD = mat('copper_dark', '6e3d40'); ML = mat('copper_light', 'd29a86'); IR = mat('iron', '474a56'); IL = mat('iron_light', '6a6e7c')
T = Matrix.Translation; TOP = .720
def staff():
    lathe('Pole', [(0, -1.255), (.012, -1.245), (.019, -1.17), (.0165, -1.14), (.0165, TOP)], IR, Matrix(), 12); lathe('Foot', [(.0165, -1.15), (.027, -1.135), (.027, -1.105), (.0165, -1.09)], M_, Matrix(), 14)
    for z in (-.10, .10): lathe(f'Ferrule{z}', [(.0165, z - .016), (.0245, z - .012), (.0245, z + .012), (.0165, z + .016)], M_, Matrix(), 14)
    lathe('Grip', [(.0165, -.088), (.0205, -.084), (.0205, .084), (.0165, .088)], mat('wine_dark', '4a1833'), Matrix(), 12)
    lathe('Neck', [(.0165, TOP - .15), (.030, TOP - .138), (.027, TOP - .06), (.048, TOP - .02), (.076, TOP), (.076, TOP + .018), (0, TOP + .018)], M_, Matrix(), 12); lathe('Lip', [(.074, TOP - .004), (.084, TOP), (.084, TOP + .014), (.074, TOP + .018)], ML, Matrix(), 24)
    lathe('Hoop', [(.110, TOP + .056), (.128, TOP + .054), (.130, TOP + .076), (.112, TOP + .078)], M_, Matrix(), 28)
def claws():
    for i in range(4):                                    # four iron fingers over the fire, flat and pointed
        a = i * math.pi / 2 + math.pi / 4; u = V3((math.cos(a), math.sin(a), 0)); P = [u * r + V3((0, 0, TOP + z)) for r, z in ((.058, .004), (.108, .050), (.132, .125), (.112, .215), (.060, .285), (.022, .330))]
        lock(f'Claw{i}', [tuple(p) for p in P], .021, .017, (-math.sin(a), math.cos(a), 0), IR, (.9, 1, 1.05, .95, .7, .35, .03), 12)
finish('azza_staff', dict(staff=staff, claws=claws))
