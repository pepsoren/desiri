"""Draws the plan from above, coloured by height -> out/plan.png (a check for the eye, not a game file)"""
from which import *; from layout import *; from PIL import Image, ImageDraw, ImageFont
K = 14; BX = (-90, -56, 180, 112)
def draw(path, cut=None, both_=False):
    P.faces if hasattr(P, 'faces') else P.build()
    W = BX[2] if both_ else 94; im = Image.new('RGB', (W * K, BX[3] * K), '#101418'); d = ImageDraw.Draw(im); q = lambda r, s=1: [((s * x - BX[0]) * K, (s * y - BX[1]) * K) for x, y in r.coords]
    ramp = [(-3, (40, 60, 120)), (-1.5, (50, 110, 170)), (.4, (120, 150, 130)), (.9, (150, 170, 110)), (3.4, (215, 170, 90)), (3.9, (235, 120, 80)), (8, (90, 80, 95)), (18, (150, 135, 150))]
    col = lambda h: tuple(int(np.interp(h, [r[0] for r in ramp], [r[1][i] for r in ramp])) for i in range(3))
    for f, c in P.faces:
        if not c: continue
        x = np.array([f.representative_point().coords[0]]); hs = [float(k[1](x)[0]) for k in c]
        if cut is not None: hs = [h for h in hs if h <= cut] or hs[:1]
        for s in ((1, -1) if both_ else (1,)): d.polygon(q(f.exterior, s), fill=col(max(hs)))
    F = ImageFont.load_default(14)
    for f in INFO['ways']: d.line([((x - BX[0]) * K, (y - BX[1]) * K) for x, y in f.p], fill='white', width=2)
    for x in range(-90, 1, 10): d.line([((x + 90) * K, 0), ((x + 90) * K, im.height)], fill='#333c', width=1); d.text(((x + 90) * K + 2, 2), str(x), fill='yellow', font=F)
    for y in range(-50, 56, 10): d.line([(0, (y + 56) * K), (im.width, (y + 56) * K)], fill='#333c', width=1); d.text((2, (y + 56) * K + 2), str(y), fill='yellow', font=F)
    for b in BUILD: x, y = b['p'].representative_point().coords[0]; d.text(((x + 90) * K, (y + 56) * K), str(b['i']), fill='red', font=F)
    im.save(path)
if __name__ == '__main__': draw(HERE + '/out/plan.png', cut=4.5)
