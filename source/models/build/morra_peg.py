"""The stake Morra ties her line to, off concepts/round-4/sheet-morra-peg-1.png. The point at z 0 is where it enters the ground; 80 cm in all."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
WOOD = mat('wood', '6f4032'); WOODD = mat('wood_dark', '432420'); WOODL = mat('wood_light', '8f5641'); ST = mat('steel', '8f8a80'); STL = mat('steel_light', 'b8b2a4'); STD = mat('steel_dark', '4e4b49'); GL = mat('glow_seam', '8fdcff', True)
K = .80 / 622; z = lambda v: (691 - v) * K; R = lambda p: p * K
def peg():
    n = 24
    lathe('Wood', [(R(60), z(530)), (R(64), z(500)), (R(61), z(400)), (R(64), z(300)), (R(63), z(245))], WOOD, n=n)
    for i in range(11):                                                                                   # cracks and light streaks in the grain
        a = .5 + i * .53; r = R(64.6); h0, h1 = z(520 - (i * 37) % 90), z(270 + (i * 53) % 110); m = WOODL if i % 3 == 0 else WOODD
        tube(f'Grain{i}', [((R(62) + .0004) * math.sin(a + .03 * math.sin(t * 5 + i)), -(R(62) + .0004) * math.cos(a + .03 * math.sin(t * 5 + i)), h0 + (h1 - h0) * t) for t in np.linspace(0, 1, 7)], [.0008, .002, .0028, .0030, .0026, .002, .0008] if m == WOODD else [.001, .004, .005, .005, .005, .004, .001], m, 5)
    for k in (1, -1): 
        b = Matrix.Rotation(0 if k > 0 else math.pi, 4, 'Z'); ob = make(f'glow{k}', [tuple(b @ Vector((x, -(R(65.6) + d), h))) for h in (z(526), z(252)) for d in (0, .002) for x in (-R(7), R(7))], [(2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], GL); fix(ob)
    lathe('LowCollar', [(R(60), z(526)), (R(69), z(524)), (R(70), z(520)), (R(70), z(566)), (R(66), z(570))], ST, n=n); lathe('TopCollar', [(R(60), z(254)), (R(69), z(252)), (R(70), z(248)), (R(70), z(210)), (R(66), z(207)), (R(62), z(207)), (R(62), z(190)), (R(58), z(187)), (0, z(187))], ST, n=n)
    ob = lathe('Point', [(R(66), z(566)), (R(50), z(598)), (R(26), z(645)), (0, z(691))], ST, n=8)
    for p in ob.data.polygons: p.use_smooth = False
    for j, v in enumerate((230, 545)):
        for i in range(8): a = math.pi / 4 * i; lathe(f'Pin{j}{i}', [(R(8), -.001), (R(7.6), .004), (R(4), .007), (0, .0078)], STL, frame((R(69.5) * math.sin(a), -R(69.5) * math.cos(a), z(v)), (math.cos(a), math.sin(a), 0), (0, 0, 1)), 8)
    g = Grid((-.028, -.034, z(192)), (.028, .034, z(138)), .0036); f = g.box((0, 0, z(168)), (.020, .026, .026), .010); f = cut(.003, f, g.box((0, 0, z(166)), (.05, .0125, .0125), .012)); shape('Lug', g, f, ST, 420)
    c = z(125); tube('Ring', [(R(46) * math.sin(t), 0, c + R(46) * math.cos(t)) for t in np.linspace(0, 2 * math.pi, 28, endpoint=False)], R(10), ST, 9, 0, True)
finish('morra_peg', dict(peg=peg))
