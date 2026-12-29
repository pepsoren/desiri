"""lays the outline of the model (cyan) over the outline in the designer's pictures (yellow), and says how far apart they are. ./bali.sh photographs first; run: python3 build/bali_overlay.py [out dir]"""
import sys, numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
R = '../../concepts/round-11/'; O = sys.argv[1] if len(sys.argv) > 1 else 'out'
def solid(im, tol):
    a = np.asarray(im.convert('RGB')).astype(float); bg = nd.gaussian_filter(np.median(a[:, :6], 1), (12, 0))[:, None]; m = np.abs(a - bg).max(2) > tol; m |= (a[:, :, 0] - a[:, :, 1] > 6); m = nd.binary_closing(m, iterations=3); m = nd.binary_opening(m, iterations=2); l, n = nd.label(m); s = nd.sum(m, l, range(1, n + 1)); m = np.isin(l, 1 + np.flatnonzero(s > 1500)); h, k = nd.label(~m); s = nd.sum(~m, h, range(1, k + 1)); return ~np.isin(h, 1 + np.flatnonzero(s > 500))
def edge(m, w): return nd.binary_dilation(m, iterations=w) & ~nd.binary_erosion(m, iterations=1)
def lay(his, ours, tol, w=1):
    a, b = solid(his, tol), solid(ours, 5); im = np.asarray(his.convert('RGB')).astype(float) * .55; d = nd.distance_transform_edt(~edge(a, 0)); e = b & ~nd.binary_erosion(b); 
    im[edge(a, w)] = (255, 214, 60); im[edge(b, w)] = (60, 225, 255); return Image.fromarray(im.astype('uint8')), a, b, d[e]
if __name__ == '__main__':
    P = []
    for i, x in enumerate((20, 458, 910)):
        his = Image.open(R + 'bali-turnaround.png').crop((x, 60, x + 420, 740)).resize((1260, 2040), Image.LANCZOS); im, a, b, d = lay(his, Image.open(f'out/bali-j{i+1}.png'), 22); P.append(im); mm = d / (3 * 354) * 1000; print(('front', 'side', 'back')[i], 'mean %.1f mm, 90%% within %.1f mm, worst %.1f mm' % (mm.mean(), np.percentile(mm, 90), mm.max()))
        if '-v' in sys.argv:
            for z in np.arange(1.78, .03, -.06):
                y = int((718 - 60 - z * 354) * 3); f = lambda m: [round(float(v) / 3 / 354 * 1000) for v in np.flatnonzero(np.diff(np.r_[0, m[min(max(y, 0), 2039)].astype(int), 0]))]; print('  z %.2f' % z, f(a), f(b))
    W = Image.new('RGB', (3780, 2040)); [W.paste(p, (1260 * i, 0)) for i, p in enumerate(P)]; W.save(O + '/bali-overlay-body.png')
    his, Q = Image.open(R + 'bali-face.png'), []
    for k, box in (('jf', (76, 56, 596, 756)), ('js', (748, 56, 1268, 756))):
        im, a, b, d = lay(his.crop(box).resize((1040, 1400), Image.LANCZOS), Image.open(f'out/bali-{k}.png').crop(box).resize((1040, 1400), Image.LANCZOS), 16); Q.append(im); mm = d / (2 * 1538) * 1000; print('face', k, 'mean %.1f mm, 90%% within %.1f mm, worst %.1f mm' % (mm.mean(), np.percentile(mm, 90), mm.max()))
    W = Image.new('RGB', (2080, 1400)); [W.paste(p, (1040 * i, 0)) for i, p in enumerate(Q)]; W.save(O + '/bali-overlay-face.png')
    # the head of his spear, lying as he drew it
    his = Image.open(R + 'bali-spear.png').crop((0, 278, 1344, 478)).resize((2688, 400), Image.LANCZOS); im, a, b, d = lay(his, Image.open('out/bali_spear-j1.png'), 22); mm = d / 1144 * 1000; print('spear', 'mean %.1f mm, 90%% within %.1f mm, worst %.1f mm' % (mm.mean(), np.percentile(mm, 90), mm.max())); im.save(O + '/bali-overlay-spear.png')
