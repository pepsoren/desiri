"""The fire in the head of Azza's staff: black, with a white-hot skin that shows only round its edge. Its foot sits at z 0."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
BL = mat('black', '0a090d'); HOT = mat('glow_hot', 'fff1c9', True)
def flame():
    p = [(0, -.052), (.030, -.046), (.054, -.022), (.060, .006), (.050, .040), (.030, .080), (.012, .125), (0, .158)]
    def one(name, M, prof, mt):
        o = lathe(name, prof, mt, M, 16)
        for v in o.data.vertices: w = v.co - Vector((0, 0, .055)); t = max(0, (w.z + .02) / .18); v.co.x += .030 * math.sin(t * 4.2) * t; v.co.y += .016 * math.sin(t * 5 + 1) * t
        return o
    for i, (dx, dy, dz, q) in enumerate(((0, 0, 0, 1.12), (.036, .012, .010, .68), (-.034, -.014, .004, .60))):
        M = Matrix.Translation((dx, dy, dz + .058)) @ Matrix.Scale(q, 4); one(f'Flame{i}', M, p, BL); g_ = .0085 / q; o = one(f'FlameEdge{i}', M, [(max(r + g_, 0) if 0 < j < len(p) - 1 else 0, z + (g_ if j == len(p) - 1 else -g_ if j == 0 else 0)) for j, (r, z) in enumerate(p)], HOT); o.data.flip_normals()
finish('azza_flame', dict(flame=flame))
