#!/usr/bin/env python3
"""The Desiri logo (direction B, picked by the designer 2026-12-25). Writes the final SVG and PNG files next to this script."""
import subprocess
from logo import poly, box, arch, BONE, AMBER, DEEP
H, GAP = 132, 8
WIN = (33, 61, 35, 97) # the lit window
def slit(x_open, x_end, y, wide=5.6, thin=1.9): # a crack: wide where it opens, thin where it stops
    return poly((x_open, y - wide), (x_end, y - thin), (x_end, y + thin), (x_open, y + wide))
UP, LOW = 45, 87 # both cracks sit at the same two heights in every letter
D = f"M0 0H46A48 48 0 0 1 94 48V{H-48}A48 48 0 0 1 46 {H}H0Z"
E = box(0, 0, 78, H) + slit(78, 34, UP) + slit(78, 34, LOW)
S = f"M40 0H88V{H-40}A40 40 0 0 1 48 {H}H0V40A40 40 0 0 1 40 0Z" + slit(88, 34, UP) + slit(0, 54, LOW)
I = box(0, 0, 34, H)
R = f"M0 0H50A42 42 0 0 1 92 42V44A36 36 0 0 1 77 73L97 {H}H0Z" + slit(33, 62, UP, 4.6) + arch(33, 61, 84, H)
B = poly((0, 0), (34, 33), (34, H), (0, H)) # the broken post
def word(ink, light):
    x, d = 0, ""
    for letter, w, kern in ((D, 94, -1), (E, 78, 0), (S, 88, 0), (I, 34, 0), (R, 97, -3), (B, 34, 0)):
        d += f'<path fill="{ink}" fill-rule="evenodd" d="{letter + (arch(*WIN) if light is None and x == 0 else "")}" transform="translate({x} 0)"/>'
        x += w + GAP + kern
    return d + (f'<path fill="{light}" d="{arch(*WIN)}"/>' if light else ""), x - GAP
def icon(ink, light, back=None, s=1.0):
    k = 74 * s / H; ox, oy = (100 - 94 * k) / 2, (100 - H * k) / 2
    win = (30, 64, 33, 99) # a little bigger than in the word, so it survives small sizes
    b = f'<rect width="100" height="100" fill="{back}"/>' if back else ""
    return b + f'<g transform="translate({ox:.2f} {oy:.2f}) scale({k:.4f})"><path fill="{ink}" d="{D}"/><path fill="{light}" d="{arch(*win)}"/></g>'
def save(name, body, w, h, px):
    open("logo/" + name + ".svg", "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}">{body}</svg>\n')
    subprocess.run(["rsvg-convert", "-w", str(px), "logo/" + name + ".svg", "-o", "logo/" + name + ".png"], check=True)
if __name__ == "__main__":
    for name, ink, light in (("desiri", BONE, AMBER), ("desiri-dark", DEEP, "#e8960f"), ("desiri-white", "#ffffff", None), ("desiri-black", "#000000", None)):
        body, w = word(ink, light); save(name, body, w, H, 2048)
    save("desiri-icon", icon(BONE, AMBER, DEEP), 100, 100, 1024)
    save("desiri-icon-clear", icon(BONE, AMBER, None, 1.3), 100, 100, 1024)
