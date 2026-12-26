"""Makes every picture the effects use, from code alone. Run:
    uv run --with numpy --with pillow --with scipy vfx/make_textures.py
tex/shapes.png  4x4 cells. R: height, 0 outside to 1 in the heart (cutting higher makes the shape smaller).
                G: light, for smoke. B: unused.
tex/noise.png   tiles. Every value is equally common, so cutting at x removes exactly x of it.
                R: clouds, G: long torn strokes along x, B: cracks (0 in the crack)."""
import numpy as np, os
from PIL import Image
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__)); N = 256; S = 4
rng = np.random.default_rng(11)
y, x = np.mgrid[0:N * S, 0:N * S]; X = (x + .5) / (N * S) * 2 - 1; Y = 1 - (y + .5) / (N * S) * 2  # y up
R = np.hypot(X, Y); A = np.arctan2(Y, X)


def height(mask, power=1.0):
    """Distance from the edge inwards, 1 at the deepest place."""
    d = nd.distance_transform_edt(mask)
    d = (d / max(d.max(), 1e-6)) ** power
    out = nd.distance_transform_edt(~mask) / (N * S) * 2
    return np.where(mask, .5 + .5 * d, np.clip(.5 - out * 4.0, 0, .5))  # .5 is the edge: smooth to cut


def wob(seed, terms, amp):
    r = np.random.default_rng(seed); out = 0
    for k in terms:
        out = out + np.sin(A * k + r.uniform(0, 6.28)) * amp * r.uniform(.5, 1) / (k ** .55)
    return out


def splat(seed):
    m = R < .5 + wob(seed, (2, 3, 5, 7), .16)
    r = np.random.default_rng(seed)
    for _ in range(9):  # drops thrown clear of it, on a neck or free
        a, d, s = r.uniform(0, 6.28), r.uniform(.55, .84), r.uniform(.04, .12)
        m |= np.hypot(X - np.cos(a) * d, Y - np.sin(a) * d) < s
    return height(m), None


def puff(seed):
    """A cauliflower of round lumps, each lit from the upper left."""
    r = np.random.default_rng(seed); m = np.zeros_like(X, bool); z = np.full_like(X, -9.0); lit = np.zeros_like(X)
    lumps = [(0, 0, .5)] + [(np.cos(a) * d, np.sin(a) * d, s) for a, d, s in
        [(i * 6.28 / 9 + r.uniform(-.25, .25), r.uniform(.38, .52), r.uniform(.24, .38)) for i in range(9)]]
    for cx, cy, s in lumps:
        q = 1 - ((X - cx) ** 2 + (Y - cy) ** 2) / s ** 2
        h = np.sqrt(np.clip(q, 0, 1)) * s + (.1 if s < .5 else 0)
        on = (q > 0) & (h > z)
        light = ((X - cx) * -.55 + (Y - cy) * .75) / s + .25 * h / s
        lit = np.where(on, light, lit); z = np.where(on, h, z); m |= q > 0
    return height(m), np.clip(lit * .5 + .5, 0, 1)


def star(points, inner, sharp, seed=0, jag=0.0):
    r = np.random.default_rng(seed)
    long = np.array([1 - jag * r.uniform(0, 1) for _ in range(points)])
    t = (A / (2 * np.pi) * points + .25 * points) % points; i = np.floor(t + .5).astype(int) % points
    f = np.abs((t + .5) % 1 - .5) * 2  # 0 on a spike, 1 between two
    edge = inner + (long[i] * .96 - inner) * (1 - f) ** sharp
    return height(R < edge, .8), None


def shard():
    m = (Y < .9 + X * .4) & (Y > -.92 + np.abs(X + .1) * 2.4) & (Y < .75 - X * 1.7 + .3) & (X > -.55)
    return height(m), None


def drop():  # a tongue: round low, drawn to a point high
    w = .42 * np.sqrt(np.clip(1 - ((Y + .45) / .5) ** 2, 0, 1)) * (Y < -.45) + .42 * np.clip((.95 - Y) / 1.4, 0, 1) ** 1.35 * (Y >= -.45)
    return height(np.abs(X - .10 * np.sin((Y + .45) * 3)) < w), None


def ring():
    thick = .065 + .055 * np.sin(A + .8) + .015 * np.sin(A * 9)
    return height(np.abs(R - .78) < np.clip(thick, .012, 1)), None


def crescent():
    m = (R < .92) & (np.hypot(X + .34, Y) > .86)
    return height(m), None


def plus():
    return height((np.maximum(np.abs(X), np.abs(Y)) < .78) & (np.minimum(np.abs(X), np.abs(Y)) < .25)), None


def scrap():  # torn cloth
    m = (np.abs(X + .12 * np.sin(Y * 4)) < .34 + .05 * np.sin(Y * 13)) & (np.abs(Y + .10 * np.sin(X * 9)) < .8)
    return height(m), None


def smear():  # one stroke of a dry brush
    r = np.random.default_rng(5); m = np.zeros_like(X, bool)
    for i in range(15):
        c = -.42 + i * .06; a, b = -.95 + r.uniform(0, .5) * abs(c) * 2, .95 - r.uniform(0, 1.1) * (abs(c) * 1.2 + .1)
        m |= (np.abs(Y - c - .10 * np.sin(X * 1.6)) < .034 * np.sqrt(np.clip((b - X) / .4, 0, 1))) & (X > a) & (X < b)
    return height(m, .6), None


def curl():  # a hook of wind
    t = np.linspace(0, 1, 260); a = 2.7 + t * 5.6; rr = .86 * (1 - t) ** .8 + .10
    px, py, w = np.cos(a) * rr, np.sin(a) * rr, .012 + .11 * np.sin(np.pi * np.clip(t * 1.05, 0, 1)) ** 1.2
    m = np.zeros_like(X, bool)
    for q in zip(px, py, w):
        m |= (X - q[0]) ** 2 + (Y - q[1]) ** 2 < q[2] ** 2
    return height(m), None


def chip():  # a hard five-sided piece
    m = np.ones_like(X, bool)
    for a, d in ((.3, .6), (1.7, .5), (2.9, .72), (4.0, .5), (5.2, .66)):
        m &= X * np.cos(a) + Y * np.sin(a) < d
    return height(m), None


cells = [splat(3), splat(8), puff(2), puff(9), star(4, .10, 2.6), star(11, .30, 1.6, 4, .55), shard(), drop(),
         ring(), crescent(), plus(), scrap(), smear(), star(2, .10, 2.2), curl(), chip()]
big = np.zeros((N * 4, N * 4, 3), np.uint8)
for i, (h, g) in enumerate(cells):
    g = h if g is None else g
    rgb = np.stack([h, g, np.zeros_like(h)], -1)
    small = rgb.reshape(N, S, N, S, 3).mean((1, 3))
    r, c = divmod(i, 4); big[r * N:(r + 1) * N, c * N:(c + 1) * N] = (small * 255 + .5).astype(np.uint8)
os.makedirs(HERE + "/tex", exist_ok=True)
Image.fromarray(big).save(HERE + "/tex/shapes.png", optimize=True)

M = 512


def even(v):
    order = v.ravel().argsort().argsort(); return (order / (v.size - 1)).reshape(v.shape)


def clouds(sx, sy, octaves):
    out = 0
    for o in range(octaves):
        w = nd.gaussian_filter(rng.standard_normal((M, M)), (sy / 2 ** o, sx / 2 ** o), mode="wrap")
        out = out + w / w.std() * .55 ** o
    return out


def cracks(count):
    p = rng.uniform(0, M, (count, 2)); yy, xx = np.mgrid[0:M, 0:M]
    wx, wy = clouds(16, 16, 2) * 3.0, clouds(16, 16, 2) * 3.0
    a = np.full((M, M), 1e9); b = a.copy()
    for q in p:
        dx = (xx + wx - q[0] + M / 2) % M - M / 2; dy = (yy + wy - q[1] + M / 2) % M - M / 2
        d = np.hypot(dx, dy); b = np.where(d < a, a, np.minimum(b, d)); a = np.minimum(a, d)
    return np.clip((b - a) / 26, 0, 1)


noise = np.stack([even(clouds(26, 26, 3)), even(clouds(60, 5, 3)), cracks(60)], -1)
Image.fromarray((noise * 255 + .5).astype(np.uint8)).save(HERE + "/tex/noise.png", optimize=True)
