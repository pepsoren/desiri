"""The small map in the corner: flat shapes, clear where there is no ground. -> map/<key>/mini.png; MAP=<key>"""
from which import *; from layout import *; from PIL import Image, ImageDraw; from shapely import affinity
BX, K = (-93, -57.866, 186, 115.733), 16; im = Image.new('RGBA', (int(BX[2] * K), int(BX[3] * K)), (0x1c, 0x3a, 0x42, 0)); d = ImageDraw.Draw(im)
def lay(g, c, once=False):
    for p in shapely.get_parts(g if once else g.union(affinity.rotate(g, 180, origin=(0, 0)))):
        if p.geom_type != 'Polygon': continue
        q = lambda r: [((x - BX[0]) * K, (y - BX[1]) * K) for x, y in r.coords]; m = Image.new('L', im.size, 0); e = ImageDraw.Draw(m); e.polygon(q(p.exterior), fill=255); [e.polygon(q(h), fill=0) for h in p.interiors]; im.paste(Image.new('RGBA', im.size, c), mask=m)
VALLA = os.environ.get('MAP') == 'valla'; lay(LAND, '#142b32')
if VALLA: lay(DUG, '#24464e'); lay(shapely.unary_union([G.LineString([PASS.pt(d), PASS.pt(d + .5)]).buffer(PASS_W(d)) for d in np.arange(0, PASS.cum[-1] - .4, .5)] + [PASS_A['p'], shapely.affinity.rotate(PASS_B['p'], 180, origin=(0, 0))]), '#24464e', True); lay(BK, '#24464e'); lay(SKY, '#30575f'); lay(P._p(GORGE), '#1f4a55'); lay(CAMP, '#3a646c')
else: lay(P._p(OPEN), '#30575f'); lay(BASIN, '#1f4a55'); lay(HALL, '#24464e'); lay(G.Point(*BASE).buffer(BR), '#3a646c')
way = lambda f, w: G.LineString([f.pt(s) for s in np.arange(0, f.cum[-1], .5)]).buffer(w / 2)
for f in INFO['ways'][::-1]: lay(way(f, 7), '#5a828a')
lay(ROUND if VALLA else ISLE, '#5a828a'); VALLA and [lay(p, '#142b32') for p in LEGS]; im.resize((900, 560), Image.LANCZOS).save(os.path.dirname(os.path.abspath(__file__)) + f'/../../map/{INFO["key"]}/mini.png')
