#!/usr/bin/env python3
"""Desiri logo, round 1: three hand-drawn directions as SVG. python3 logo.py writes a.svg, b.svg, c.svg and icons."""
import math
BONE, AMBER, DEEP = "#ece5d3", "#ffb02e", "#0c2025"

def poly(*pts): return "M" + "L".join(f"{x:.2f} {y:.2f}" for x, y in pts) + "Z"
def box(x0, y0, x1, y1): return poly((x0, y0), (x1, y0), (x1, y1), (x0, y1))
def arch(x0, x1, top, bottom):
    "A doorway: round head, straight sides, wound the other way so it cuts a hole."
    r = (x1 - x0) / 2
    return f"M{x0} {bottom}L{x1} {bottom}L{x1} {top+r}A{r} {r} 0 0 0 {x0} {top+r}Z"
def move(d, x, y=0): return f'<path fill-rule="evenodd" d="{d}" transform="translate({x} {y})"/>'

# ---- A: the word is a drowned skyline. Letters stand in water; tops are broken; one window is lit.
def drowned():
    H, s = 150, 30
    D = poly((0, 0), (54, 0), (84, 30), (84, H - 30), (54, H), (0, H)) + poly((s + 2, 27), (s + 2, H - 27), (42, H - 27), (52, H - 39), (52, 39), (42, 27))
    E = poly((0, 0), (70, 0), (60, 26), (s, 26), (s, 60), (62, 60), (62, 86), (s, 86), (s, 122), (72, 122), (72, H), (0, H))
    S = poly((22, 0), (76, 0), (76, 26), (34, 26), (30, 30), (30, 54), (76, 76), (76, H), (0, H), (0, 122), (46, 122), (46, 92), (0, 70), (0, 22))
    R = poly((0, 0), (54, 0), (80, 26), (80, 66), (62, 84), (84, H), (52, H), (36, 92), (s, 92), (s, H), (0, H)) + poly((s, 26), (s, 66), (44, 66), (50, 60), (50, 34), (42, 26))
    # towers: tall with a broken crown, and a shorter snapped one
    T1 = poly((0, -34), (7, -34), (7, -50), (14, -62), (20, -50), (20, -40), (27, -40), (27, -26), (34, -20), (34, H), (0, H)) 
    T2 = poly((0, 6), (13, 17), (18, 12), (34, 40), (34, H), (0, H))
    out, x, parts = "", 0, []
    for d, w in ((D, 84), (E, 72), (S, 76), (T1, 34), (R, 84), (T2, 34)):
        parts.append(move(d, x)); xs = x; x += w + 15
    W = x - 15
    word = "".join(parts)
    # water: still slivers, narrowing with depth, parted where the tower's light falls
    slivers, y, h = "", H + 11, 9.0
    cx = 84 + 72 + 76 + 45 + 17
    for i in range(4):
        a, b = i * 38 + i * i * 6, W - i * 26 - i * i * 4
        slivers += f"M{a:.1f} {y+h/2:.1f}Q{cx} {y-h*.5:.1f} {b:.1f} {y+h/2:.1f}Q{cx} {y+h*1.5:.1f} {a:.1f} {y+h/2:.1f}Z"
        y += h + 6; h *= .84
    tower = 84 + 72 + 76 + 45
    lit = f'<path fill="{AMBER}" d="{arch(tower + 11, tower + 23, 4, 30)}"/>'
    glow = f'<path fill="{AMBER}" d="{box(tower + 5, H, tower + 29, H + 90)}" clip-path="url(#w)"/>'
    return (W, -62, H + 72, f'<defs><clipPath id="w"><path d="{slivers}"/></clipPath></defs><g fill="{BONE}">{word}<path d="{slivers}"/></g>{lit}{glow}')

# ---- B: letters are blocks of wall, the holes in them are doorways. One doorway is lit.
def walls():
    H = 132
    D = f"M0 0H46A48 48 0 0 1 94 48V{H-48}A48 48 0 0 1 46 {H}H0Z" + arch(34, 60, 36, 97)
    E = box(0, 0, 78, H) + poly((78, 40), (34, 43.5), (34, 47), (78, 50.5)) + poly((78, 82), (34, 85.5), (34, 89), (78, 92.5))
    S = f"M36 0H88V{H-36}A36 36 0 0 1 52 {H}H0V36A36 36 0 0 1 36 0Z" + poly((88, 40), (34, 43.5), (34, 47), (88, 50.5)) + poly((0, 82), (54, 85.5), (54, 89), (0, 92.5))
    I = box(0, 0, 34, H)
    R = f"M0 0H52A40 40 0 0 1 92 40V46A34 34 0 0 1 78 73L96 {H}H0Z" + arch(32, 60, 82, H) + poly((32, 38), (60, 41), (60, 44.5), (32, 47.5))
    x, parts, litx = 0, "", 0
    for n, d, w in (("D", D, 94), ("E", E, 78), ("S", S, 88), ("I", I, 34), ("R", R, 96), ("I", poly((0, 0), (34, 32), (34, H), (0, H)), 34)):
        parts += move(d, x)
        if n == "D": litx = x
        x += w + 8
    lit = f'<path fill="{AMBER}" d="{arch(34, 60, 36, 97)}" transform="translate({litx} 0)"/>'
    return (x - 8, 0, H, f'<g fill="{BONE}">{parts}</g>{lit}')

# ---- C: lower case. Two lamps on two posts: one still lit, one dead.
def lamps():
    X, s = 100, 27                                  # x-height, stem
    def bowl(x0, x1, y0, y1, c): # an eight-cornered ring, thinner across the top and bottom
        o = [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]
        i0, i1, j0, j1, k = x0 + s, x1 - s, y0 + 20, y1 - 20, c * .5
        i = [(i0 + k, j0), (i1 - k, j0), (i1, j0 + k), (i1, j1 - k), (i1 - k, j1), (i0 + k, j1), (i0, j1 - k), (i0, j0 + k)]
        return poly(*o) + poly(*i)
    d = poly((22, 0), (51, 0), (51, -52), (78, -64), (78, X), (22, X), (0, X - 22), (0, 22)) + poly((37, 21), (51, 21), (51, X - 21), (37, X - 21), (27, X - 31), (27, 31))
    e = poly((22, 0), (56, 0), (78, 22), (78, 60), (27, 60), (27, X - 31), (37, X - 21), (74, X - 21), (66, X), (22, X), (0, X - 22), (0, 22)) + poly((37, 20), (27, 30), (27, 42), (52, 42), (52, 30), (42, 20))
    S = poly((20, 0), (68, 0), (60, 21), (31, 21), (27, 25), (27, 33), (70, 51), (70, X - 20), (50, X), (0, X), (8, X - 21), (39, X - 21), (43, X - 25), (43, X - 33), (0, 49), (0, 20))
    i = poly((0, 0), (s, 0), (s, X), (0, X))
    r = poly((0, 0), (s, 0), (s, 8), (35, 0), (62, 0), (53, 23), (38, 23), (s, 34), (s, X), (0, X))
    lamp = poly((13.5, -58), (32, -37), (13.5, -16), (-5, -37))
    x, parts, lit = 0, "", ""
    first = True
    for n, w in (("d", 78), ("e", 78), ("s", 70), ("i", s), ("r", 60), ("i", s)):
        parts += move({"d": d, "e": e, "s": S, "i": i, "r": r}[n], x)
        if n == "i":
            if first: lit += f'<path fill="{AMBER}" d="{lamp}" transform="translate({x} 0)"/>'; first = False
            else: lit += f'<path fill="none" stroke="{BONE}" stroke-width="5" d="{poly((13.5, -53.5), (28, -37), (13.5, -20.5), (-1, -37))}" transform="translate({x} 0)"/>'
        x += w + (15 if n != "r" else 9)
    return (x - 15 + 4, -64, X, f'<g fill="{BONE}">{parts}</g>{lit}')

# ---- icons, 100 x 100
ICON = {
 "a": f'<g fill="{BONE}"><path d="{poly((31, 25), (39, 25), (39, 33), (44, 33), (44, 13), (50, 1), (56, 13), (56, 33), (61, 33), (61, 19), (69, 26), (69, 76), (31, 76))}{arch(43, 57, 42, 65)}" fill-rule="evenodd"/><path d="M8 84Q50 77 92 84Q50 91 8 84ZM26 94Q50 89 74 94Q50 99 26 94Z"/></g><path fill="{AMBER}" d="{arch(43, 57, 42, 65)}"/>',
 "b": f'<path fill="{BONE}" fill-rule="evenodd" d="M14 6H46A40 44 0 0 1 86 50A40 44 0 0 1 46 94H14Z{arch(37, 61, 30, 72)}"/><path fill="{AMBER}" d="{arch(37, 61, 30, 72)}"/>',
 "c": f'<path fill="{BONE}" d="{poly((36, 58), (50, 51), (64, 58), (64, 96), (36, 96))}"/><path fill="{AMBER}" d="{poly((50, 2), (72, 25), (50, 48), (28, 25))}"/>',
}
def svg(body, x0, y0, w, h): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x0:.1f} {y0:.1f} {w:.1f} {h:.1f}">{body}</svg>'
if __name__ == "__main__":
    for n, f in (("a", drowned), ("b", walls), ("c", lamps)):
        w, top, bottom, body = f()
        open(f"{n}.svg", "w").write(svg(body, 0, top, w, bottom - top))
        open(f"{n}-icon.svg", "w").write(svg(ICON[n], 0, 0, 100, 100))
