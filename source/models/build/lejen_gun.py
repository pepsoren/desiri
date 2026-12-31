"""Lejen's pistol: put together from the best parts of several old ones. y runs to the muzzle, z up, x its right side; the origin is the middle of the grip. 42 cm long."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
SEAT = Matrix.Translation((.2085, -.066, .905 + .085)) @ Matrix.Rotation(math.radians(-3.5), 4, 'Y') @ Matrix.Rotation(math.radians(-97), 4, 'X')              # how it sits in his holster
def build():
    M_ = lambda n, h: mat('ljg_' + n, h)
    ST, STD, STL, BR, BONE, BONED, DARK, LEA = M_('steel', '6f727a'), M_('dark', '3d3f48'), M_('light', 'a5a7aa'), M_('brass', '94815a'), M_('bone', 'd6cbb0'), M_('boned', '97896c'), M_('bore', '15151a'), M_('leather', '3a2c2b')
    CAVITY[0] = .5; AX = .078; g = Grid((-.034, -.096, -.115), (.034, .135, .125), .0030)
    P = lambda y, z: (0, y, z)
    fr = U(.008, g.box((0, .010, .076), (.0125, .034, .037), .008), g.box((0, .078, .038), (.0120, .048, .010), .006), g.box((0, .118, .076), (.0135, .014, .037), .007), g.box((0, .062, .1075), (.0100, .066, .0065), .004)); fr = U(.012, fr, g.cone(P(-.012, .058), P(-.026, .020), .0120, .0110)); shape('Frame', g, fr, ST, 1000)
    gr = U(.012, g.cone(P(-.016, .036), P(-.030, -.020), .0165, .0165, axis=(1, 0, 0), flat=.92), g.cone(P(-.030, -.020), P(-.056, -.062), .0165, .0200, axis=(1, 0, 0), flat=.86), g.ball(P(-.058, -.068), (.0185, .0250, .0180))); gr = I(.005, gr, -.086 - g.z, g.z - .044 - .5 * g.y); shape('Grip', g, gr, BONE, 800)
    shape('Butt', g, I(.003, gr - .0028, g.z + .067 - .25 * (g.y + .055)), BR, 500); shape('Strap', g, I(.002, gr - .0022, g.ax - .0050, g.y + .012 - .42 * g.z, -(g.z + .067 - .25 * (g.y + .055))), STD, 400)
    for m in (1, -1):
        for i in range(5): stroke(f'Mark{i}{m}', g, gr, [(m * .03, -.022 - .0030 * i + dy - .004 * i * .4, -.004 - .0125 * i + dz) for dy, dz in ((-.008, -.003), (.008, .003))], .0026, BONED, .0008, 6, 0, .7)
    cy = along((0, .040, AX - .004), (0, .100, AX - .004)); lathe('Cylinder', [(0, 0), (.0215, 0), (.0245, .003), (.0245, .050), (.0215, .056), (0, .056)], STD, cy, 24)
    for i in range(6): a = math.pi / 3 * i; c = lambda y, r_=.0238: (r_ * math.sin(a), y, AX - .004 + r_ * math.cos(a)); tube(f'Flute{i}', [c(.062), c(.080), c(.0975)], [.0030, .0046, .0046], DARK, 6)
    oc = along((0, .126, AX + .010), (0, .300, AX + .010)); lathe('Barrel1', [(0, 0), (.0158, 0), (.0152, .116), (0, .116)], ST, oc, 8)                                          # eight-sided behind, round in front, a brass collar where the two meet
    lathe('Collar', [(.0120, .110), (.0182, .110), (.0190, .114), (.0190, .130), (.0182, .134), (.0120, .134)], BR, oc, 20); lathe('Barrel2', [(0, .130), (.0128, .130), (.0118, .212), (.0118, .218), (.0150, .220), (.0156, .226), (.0156, .240), (.0142, .244), (.0074, .244), (.0070, .220)], STL, oc, 20); lathe('Bore', [(.0074, .234), (0, .234)], DARK, oc, 14)
    lathe('Rod', [(0, 0), (.0066, 0), (.0066, .150), (.0084, .153), (.0084, .168), (0, .170)], STD, along((0, .128, AX - .016), (0, .3, AX - .014)), 12)
    for i, y in enumerate((.196, .262)): k = Grid((-.016, y - .010, AX - .032), (.016, y + .010, AX + .004), .0026); shape(f'Lug{i}', k, k.box((0, y, AX - .009), (.0070, .0055, .0150), .003), STD, 160)
    q = Grid((-.012, .345, AX + .012), (.012, .375, AX + .048), .0022); shape('Sight', q, I(.002, q.box((0, .358, AX + .028), (.0024, .0100, .0100), .001), (q.z - AX - .034) - .6 * (q.y - .358)), BR, 120)
    h = Grid((-.014, -.060, .070), (.014, .012, .146), .0028); ham = U(.006, h.cone(P(-.018, .100), P(-.030, .118), .0068, .0060), h.cone(P(-.030, .118), P(-.048, .127), .0056, .0038)); shape('Hammer', h, ham, STD, 320)
    tube('Guard', [P(.092, .030), P(.092, .008), P(.078, -.010), P(.052, -.014), P(.026, -.004), P(.006, .020), P(-.004, .034)], [.0040, .0042, .0044, .0044, .0042, .0040, .0040], ST, 8, 2); tube('Trigger', [P(.050, .030), P(.055, .014), P(.050, .000)], [.0036, .0032, .0026], STL, 7, 1)
    for m in (1, -1):
        for y, z in ((.004, .072), (.118, .066)): lathe(f'Screw{y}{m}', [(.0044, 0), (.0040, .0014), (0, .0016)], STL, along((m * .0122, y, z), (m * .1, y, z)), 10)
    W = Grid((-.03, .13, AX - .03), (.03, .24, AX + .04), .0030)                                                       # a strip of leather bound round the barrel, for the other hand
    wf = W.cone((0, .12, AX + .009), (0, .30, AX + .009), .0162, .0160)
    lathe('Bind', [(.0150, .044), (.0186, .045), (.0180, .058), (.0190, .060), (.0184, .073), (.0194, .075), (.0186, .088), (.0150, .089)], LEA, oc, 14)
if __name__ == '__main__':
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    from sdf import finish
    def gun(): build()
    finish('lejen_gun', dict(gun=gun))
