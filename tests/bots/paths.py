#!/usr/bin/env python3
"""Overhead pictures of where everybody went, from a --track file of watch.gd. No window, no game.

  python3 tests/bots/paths.py TRACK.json OUT.png [ROUND] [FROM TO] [SOLIDS.json]     seconds into the round's play
Lines: blue crew blue, red crew red; thicker is later. A dot where they stand at the end, a cross where they fell.
Yellow: the cart. SOLIDS.json: another track file to take the map from.
"""
import json, subprocess, sys

W, H, Z = 1920, 1080, 12.0
HUES = [["#4da3ff", "#1f6fd6", "#7cc4ff", "#2fb7d9", "#8f9bff", "#35c9a5", "#b9d8ff", "#5be0ff"], ["#ff5a4d", "#d6321f", "#ff8f7c", "#e0559a", "#ffb07a", "#c94f8f", "#ffd0c4", "#ff6fd1"]]
HEROES = ["sunday", "ines", "koshen", "merjensy", "morra", "moda", "reva", "azza", "sella"]


def main(track, out, number=0, start=0, end=9999, solids=None):
    d = json.load(open(track))
    boxes = d.get("solids") or json.load(open(solids))["solids"]
    ends = [e[0] for e in d["events"] if e[1] == "round_end"]
    begin = ends[number - 1] if number else 0
    last = ends[number] if number < len(ends) else 10 ** 9
    lines = [l for l in d["track"] if begin < l[0] <= last and any(p[7] not in ("vote", "over") for p in l[4:])]
    first = lines[0][0]
    lines = [l for l in lines if start <= (l[0] - first) / 60 <= end]
    lo, hi = lines[0][0], lines[-1][0]
    xs = [p[3] for l in lines for p in l[4:] if p[6] and abs(p[3]) < 74]
    left, right = max(-80, min(xs) - 4), min(80, max(xs) + 4)
    scale = min((W - 80) / (right - left), (H - 170) / 52)
    ox, oy = W / 2 - (left + right) / 2 * scale, H / 2 + 35
    X, Y = lambda x: ox + x * scale, lambda z: oy + z * scale
    s = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" font-family="sans-serif"><rect width="{W}" height="{H}" fill="#14161a"/>']
    for b in sorted(boxes, key=lambda b: b[4]):
        tall = b[4]
        if b[1] > 1.5 and tall < 9 or tall < 0.05 or tall > 8.6:
            fill, op = "#2b3038", 0.45
        else:
            fill, op = ("#3a414c", 1) if tall > 1.6 else ("#2f353f", 1) if tall < 0.6 else ("#59616e", 1)
        s.append(f'<rect x="{X(b[0]):.1f}" y="{Y(b[2]):.1f}" width="{(b[3] - b[0]) * scale:.1f}" height="{(b[5] - b[2]) * scale:.1f}" fill="{fill}" opacity="{op}"/>')
    s.append(f'<rect x="{X(-7):.1f}" y="{Y(-7):.1f}" width="{14 * scale:.1f}" height="{14 * scale:.1f}" fill="none" stroke="#cfd6e0" stroke-width="2" stroke-dasharray="8 6"/>')
    cart = [(X(l[1]), Y(l[2])) for l in lines if l[3] >= 0]
    if cart:
        s.append('<polyline fill="none" stroke="#ffb020" stroke-width="9" opacity="0.55" stroke-linejoin="round" points="' + " ".join(f"{x:.1f},{y:.1f}" for x, y in cart) + '"/>')
        s.append(f'<rect x="{cart[-1][0] - 14:.1f}" y="{cart[-1][1] - 14:.1f}" width="28" height="28" fill="#ffb020"/>')
    who = {}
    for l in lines:
        for p in l[4:]:
            who.setdefault(p[0], []).append((l[0], p))
    for slot, seen in who.items():
        crew, key = seen[0][1][1], seen[-1][1][2]
        colour = HUES[crew][HEROES.index(key)] if key in HEROES else "#fff"
        was = None
        for t, p in seen:
            if not p[6]:
                was = None
                continue
            at = (X(p[3]), Y(p[5]))
            if was and abs(was[0] - at[0]) + abs(was[1] - at[1]) < 6 * scale:
                late = (t - lo) / max(1, hi - lo)
                s.append(f'<line x1="{was[0]:.1f}" y1="{was[1]:.1f}" x2="{at[0]:.1f}" y2="{at[1]:.1f}" stroke="{colour}" stroke-width="{1.6 + 2.6 * late:.1f}" stroke-linecap="round" opacity="{0.35 + 0.6 * late:.2f}"/>')
            was = at
        if was:
            s.append(f'<circle cx="{was[0]:.1f}" cy="{was[1]:.1f}" r="9" fill="{colour}" stroke="#fff" stroke-width="2"/><text x="{was[0] + 13:.1f}" y="{was[1] + 5:.1f}" fill="#fff" font-size="17">{key}</text>')
    falls = 0
    for e in d["events"]:
        if e[1] == "death" and lo <= e[0] <= hi:
            falls += 1
            x, y, c = X(e[3]), Y(e[4]), "#9cc8ff" if e[2] == 0 else "#ffb3a8"
            s.append(f'<path d="M{x - 7:.1f} {y - 7:.1f}l14 14m0 -14l-14 14" stroke="{c}" stroke-width="3.5"/>')
    s.append(f'<text x="40" y="56" fill="#fff" font-size="30">Round {number + 1}, {(lo - first) / 60:.0f} to {(hi - first) / 60:.0f} s</text>'
             f'<text x="40" y="88" fill="#aeb6c2" font-size="19">blue from the left, red from the right; a cross is a fall ({falls}); yellow is the cart</text></svg>')
    subprocess.run(["rsvg-convert", "-o", out, "/dev/stdin"], input="\n".join(s).encode(), check=True)


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) < 2:
        print(__doc__)
    else:
        main(a[0], a[1], int(a[2]) if len(a) > 2 else 0, float(a[3]) if len(a) > 3 else 0, float(a[4]) if len(a) > 4 else 9999, a[5] if len(a) > 5 else None)
