#!/usr/bin/env python3
"""Builds ui/fonts/desiri.otf, the heading alphabet cut like the logo, from the approved mockups' shapes
(work/pick/wall.js). Needs fonttools and skia-pathops, in a throwaway venv:
  python3 -m venv /tmp/fv && /tmp/fv/bin/pip install fonttools skia-pathops && /tmp/fv/bin/python tools/font.py
"""
import os
import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.pens.transformPen import TransformPen
from fontTools.svgLib.path import parse_path

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "fonts", "desiri.otf")
TALL, CAP, GAP, SPACE = 132, 700, 11, 44


def R(x, y, w, h):
    return f"M{x} {y}h{w}v{h}h{-w}Z"


def P(*points):
    return "M" + "L".join(f"{x} {y}" for x, y in points) + "Z"


def door(x, w, top):
    return f"M{x} 134V{top + w / 2}A{w / 2} {w / 2} 0 0 1 {x + w} {top + w / 2}V134Z"


def win(x, w, top, bot):
    return f"M{x} {bot}V{top + w / 2}A{w / 2} {w / 2} 0 0 1 {x + w} {top + w / 2}V{bot}Z"


def H(x0, x1, y, o=24, e=12):
    s = 2 if x0 > x1 else -2
    return P((x0 + s, y - o / 2), (x1, y - e / 2), (x1, y + e / 2), (x0 + s, y + o / 2))


def V(y0, y1, x, o=24, e=12):
    s = 2 if y0 > y1 else -2
    return P((x - o / 2, y0 + s), (x - e / 2, y1), (x + e / 2, y1), (x + o / 2, y0 + s))


BOX = R(0, 0, 88, 132)
LETTERS = {
    "A": (88, "M0 132V44A44 44 0 0 1 88 44V132Z", [win(31, 26, 30, 66), door(31, 26, 88)]),
    "B": (86, "M0 0H50A32 32 0 0 1 70 58A37 37 0 0 1 49 132H0Z", [H(84, 38, 60, 16, 6), win(31, 24, 24, 46), win(31, 24, 76, 108)]),
    "C": (84, "M84 0H46A46 46 0 0 0 0 46V86A46 46 0 0 0 46 132H84Z", [P((86, 36), (34, 52), (34, 80), (86, 96))]),
    "D": (94, "M0 0H46A48 48 0 0 1 94 48V84A48 48 0 0 1 46 132H0Z", [win(33, 26, 36, 98)]),
    "E": (80, R(0, 0, 80, 132), [H(80, 34, 43), H(80, 34, 89)]),
    "F": (78, P((0, 0), (78, 0), (78, 30), (34, 37), (34, 57), (70, 53), (70, 81), (34, 77), (34, 132), (0, 132)), []),
    "G": (90, "M90 0H46A46 46 0 0 0 0 46V86A46 46 0 0 0 46 132H90V62H48V84H60V100H46A14 14 0 0 1 32 86V46A14 14 0 0 1 46 32H90Z", []),
    "H": (88, BOX, [V(0, 50, 44, 30, 28), door(30, 28, 82)]),
    "I": (34, R(0, 0, 34, 132), []),
    "J": (86, "M36 0H86V89A43 43 0 0 1 0 89V72H32V89A10 10 0 0 0 52 89V34H36Z", []),
    "K": (90, P((0, 0), (34, 0), (34, 44), (58, 0), (94, 0), (60, 64), (94, 132), (56, 132), (34, 88), (34, 132), (0, 132)), []),
    "L": (76, P((0, 0), (34, 0), (34, 98), (76, 92), (76, 132), (0, 132)), []),
    "M": (116, R(0, 0, 116, 132), [P((36, -2), (80, -2), (60, 62), (56, 62)), door(31, 20, 70), door(65, 20, 70)]),
    "N": (94, R(0, 0, 94, 132), [P((30, -2), (62, -2), (63, 62), (57, 64)), P((64, 134), (32, 134), (31, 70), (37, 68))]),
    "O": (94, "M0 47A47 47 0 0 1 94 47V85A47 47 0 0 1 0 85Z", ["M33 47A14 14 0 0 1 61 47V88A14 14 0 0 1 33 88Z"]),
    "P": (86, "M0 0H48A40 40 0 0 1 48 86H34V132H0Z", [win(32, 22, 26, 60)]),
    "Q": (94, "M0 47A47 47 0 0 1 94 47V132H47A47 47 0 0 1 0 85Z", ["M32 47A14 14 0 0 1 60 47V88A14 14 0 0 1 32 88Z", P((66, 134), (88, 134), (60, 94), (54, 98))]),
    "R": (94, "M0 0H50A42 42 0 0 1 92 42V44A36 36 0 0 1 77 73L97 132H0Z", [R(32, 29, 28, 20), door(32, 30, 82)]),
    "S": (88, "M40 0H88V92A40 40 0 0 1 48 132H0V40A40 40 0 0 1 40 0Z", [H(90, 34, 43), H(-2, 54, 89)]),
    "T": (84, P((0, 0), (84, 0), (84, 36), (60, 40), (59, 132), (25, 132), (24, 40), (0, 36)), []),
    "U": (88, "M0 0H88V88A44 44 0 0 1 0 88Z", [P((28, -2), (60, -2), (55, 94), (33, 94))]),
    "V": (94, P((0, 0), (35, 0), (47, 78), (59, 0), (94, 0), (68, 132), (26, 132)), []),
    "W": (128, P((0, 0), (34, 0), (41, 80), (52, 0), (76, 0), (87, 80), (94, 0), (128, 0), (112, 132), (72, 132), (64, 70), (56, 132), (16, 132)), []),
    "X": (92, P((0, 0), (36, 0), (46, 34), (56, 0), (92, 0), (66, 66), (92, 132), (56, 132), (46, 98), (36, 132), (0, 132), (26, 66)), []),
    "Y": (92, P((0, 0), (35, 0), (46, 40), (57, 0), (92, 0), (63, 82), (63, 132), (29, 132), (29, 82)), []),
    "Z": (84, P((0, 0), (84, 0), (84, 30), (42, 100), (84, 96), (84, 132), (0, 132), (0, 102), (42, 32), (0, 36)), []),
    "-": (46, R(0, 52, 46, 28), []),
}


def shape(path_data):
    path = pathops.Path()
    parse_path(path_data, path.getPen())
    path.simplify()
    return path


def main():
    scale = CAP / TALL
    order, cmap, metrics, strings = [".notdef", "space"], {32: "space", 160: "space"}, {}, {}
    for name in (".notdef", "space"):
        pen = T2CharStringPen(round(SPACE * scale), None)
        strings[name] = pen.getCharString()
        metrics[name] = (round(SPACE * scale), 0)
    for letter, (wide, outline, cuts) in LETTERS.items():
        name = "hyphen" if letter == "-" else letter
        cut = shape(outline)
        for d in cuts:
            cut = pathops.op(cut, shape(d), pathops.PathOp.DIFFERENCE)
        wide = max(wide, round(cut.bounds[2])) # a bulge wider than the letter's box would touch the next one
        advance = round((wide + GAP) * scale)
        pen = T2CharStringPen(advance, None)
        cut.draw(TransformPen(pen, (scale, 0, 0, -scale, 0, CAP)))
        order.append(name)
        strings[name] = pen.getCharString()
        metrics[name] = (advance, round(cut.bounds[0] * scale))
        cmap[ord(letter)] = name
        cmap[ord(letter.lower())] = name

    fb = FontBuilder(1000, isTTF=False)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupCFF("Desiri-Wall", {"FullName": "Desiri Wall"}, strings, {})
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=800, descent=-200)
    fb.setupNameTable({"familyName": "Desiri Wall", "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, usWinAscent=800, usWinDescent=200, sCapHeight=CAP)
    fb.setupPost()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    fb.save(OUT)
    print(os.path.normpath(OUT), len(order), "glyphs")


if __name__ == "__main__":
    main()
