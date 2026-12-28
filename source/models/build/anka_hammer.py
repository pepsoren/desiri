"""Anka's hammer: a crane's two lifting magnets on one block. Stands along z, her upper fist closes round z 0, head up. After anka-hammer.jpeg"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
D = mat('mag', '50545c'); DL = mat('mag_light', '71767f'); DD = mat('mag_dark', '363a42'); POLE = mat('pole', '5c6068'); HOT = mat('glow_ring', '7ff0c4', True); SCR = [mat('scrap%d' % i, h) for i, h in enumerate(('8b9096', '6d6660', '9a8f82'))]
T = Matrix.Translation; TOP = .700; R = .186
X = lambda x, s: T((x, 0, TOP)) @ Matrix.Rotation(s * math.pi / 2, 4, 'Y')
def pole():
    lathe('Pole', [(0, -.420), (.0270, -.420), (.0270, TOP - .1)], POLE, Matrix(), 14)
    lathe('Butt', [(0, -.552), (.031, -.550), (.039, -.542), (.039, -.490), (.0335, -.482), (.0335, -.455), (.0270, -.448)], D, Matrix(), 18); lathe('ButtLip', [(.0395, -.504), (.0420, -.500), (.0420, -.492), (.0345, -.482)], DL, Matrix(), 18)
    lathe('Collar', [(.0270, TOP - .245), (.039, TOP - .236), (.039, TOP - .190), (.0335, TOP - .186), (.0335, TOP - .176), (.045, TOP - .166), (.045, TOP - .100), (.040, TOP - .085)], D, Matrix(), 20); lathe('CollarLip', [(.0455, TOP - .162), (.0475, TOP - .158), (.0475, TOP - .148), (.0455, TOP - .144)], DL, Matrix(), 20)
    for z in (-.345, .235): lathe(f'Grip{z}', [(.0270, z - .092), (.0315, z - .088), (.0315, z + .088), (.0270, z + .092)], mat('hide_dark', '4c342b'), Matrix(), 14)
def block():
    g = Grid((-.13, -.12, TOP - .12), (.13, .12, TOP + .12), .0050); f = g.box((0, 0, TOP), (.105, .078, .086), .016); shape('Block', g, f, D, 1200)
    for i, (d, r) in enumerate((((0, 1, 0), .046), ((0, -1, 0), .046), ((0, 0, 1), .044))):
        h = .086 if d[2] else .078; p = V3((0, 0, TOP)) + V3(d) * (h - .004); M = along(p, p + V3(d)); lathe(f'Boss{i}', [(r * 1.25, 0), (r * 1.25, .012), (r, .014), (r, .030), (r * .88, .036), (r * .62, .036), (r * .56, .030), (0, .030)], D, M, 26); lathe(f'BossLip{i}', [(r * 1.005, .024), (r * 1.03, .030), (r * .90, .0385), (r * .62, .0378)], DL, M, 26)
    for x in (.112, -.112): lathe(f'Neck{x}', [(.060, -.030), (.074, -.022), (.074, .022), (.060, .030)], DD, X(x, 1), 24)
def discs():
    for s, n in ((1, 'A'), (-1, 'B')):
        M = X(s * .128, s); lathe('Back' + n, [(0, 0), (R - .030, 0), (R - .008, .010), (R, .024), (R, .036)], D, M, 44); lathe('Ring' + n, [(R - .006, .034), (R - .004, .037), (R - .004, .053), (R - .006, .056)], HOT, M, 44)
        lathe('Face' + n, [(R, .054), (R, .076), (R - .009, .088), (R - .022, .092), (0, .092)], D, M, 44); lathe('Edge' + n, [(R + .0008, .074), (R - .0085, .0890), (R - .022, .0930), (R - .026, .0928)], DL, M, 44); lathe('EdgeB' + n, [(R + .0008, .026), (R + .0016, .030), (R + .0016, .0345), (R - .004, .0355)], DL, M, 44); lathe('EdgeC' + n, [(R - .004, .0545), (R + .0016, .0555), (R + .0016, .060), (R + .0008, .064)], DL, M, 44)
        lathe('Mid' + n, [(.052, .0915), (.050, .0965), (.042, .0985), (0, .0985)], DD, M, 26)
def scrap():
    """what still clings to the magnets"""
    R_ = np.random.RandomState(5)
    for s, n in ((1, 'A'), (-1, 'B')):
        M = X(s * .128, s)
        for i, (a, r, w, h, l) in enumerate(((40, .112, .030, .020, .036), (165, .122, .034, .018, .026), (268, .098, .024, .024, .030)) if s > 0 else ((75, .118, .032, .020, .032), (205, .106, .028, .026, .036), (318, .124, .024, .018, .022))):
            q = math.radians(a); B = M @ T((r * math.cos(q), r * math.sin(q), .090)) @ Matrix.Rotation(R_.rand() * 3, 4, 'Z') @ Matrix.Rotation((R_.rand() - .5) * .4, 4, 'X'); V = [tuple(B @ Vector((x * w * k, y * h * k, z))) for z, k in ((-.006, 1.0), (l, .80)) for x, y in ((-1, -1), (1, -.85), (.9, 1), (-.95, .9))]; V = [tuple(V3(v)) for v in V]
            ob = fix(make(f'Scrap{n}{i}', V, [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], SCR[i])); [setattr(p, 'use_smooth', False) for p in ob.data.polygons]
finish('anka_hammer', dict(pole=pole, block=block, discs=discs, scrap=scrap))
