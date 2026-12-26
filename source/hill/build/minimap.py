"""The small map in the corner: flat shapes, clear where there is no ground. -> out/mini.png"""
from layout import *; from PIL import Image, ImageDraw
BX, S_K = (-90, -56, 180, 112), 16
im = Image.new('RGBA', (BX[2] * S_K, BX[3] * S_K), (0x1c, 0x3a, 0x42, 0)); d = ImageDraw.Draw(im); both = lambda g: g.union(A.rotate(g, 180, origin=(0, 0)))
def lay(g, c):
    for p in getattr(both(g), 'geoms', [both(g)]):
        q = lambda r: [((x - BX[0]) * S_K, (y - BX[1]) * S_K) for x, y in r.coords]; d.polygon(q(p.exterior), fill=c)
poly = lambda a: G.Polygon(a).buffer(0)
BACK, HIGH, WAY, HOUSE = '#24464e', '#30575f', '#5a828a', '#142b32'
lay(poly(OUT0), BACK)
lay(poly(S_([(2, -17), (-13, -19), (-22, -11), (-34, -2), (-34, 7), (-20, 9), (-12, 18), (2, 17), (8, 0)])), HIGH)
for h in H: lay(h.box(-h.W / 2, h.W / 2, -h.D / 2, h.D / 2).buffer(.3, join_style=2), HOUSE)
for w in (RA.poly(7.5), RB.poly(7), poly(ring(*BASE, 11, 48)), poly(ring(0, 0, 11, 48))): lay(w, WAY)
im.resize((900, 560), Image.LANCZOS).save(os.path.dirname(os.path.abspath(__file__)) + '/../out/mini.png')
