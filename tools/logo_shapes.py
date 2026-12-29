#!/usr/bin/env python3
"""Builds ui/logo_shapes.gd, the outlines of the start logo (ui/logo.gd): grapple's mark with the slot its cord lies in,
and the word in Figtree Bold. Outlines and not the font: smaller, and as sharp on every screen.
  nix-shell -p "python3.withPackages(ps: [ps.shapely ps.fonttools ps.uharfbuzz])" --run "python3 tools/logo_shapes.py <figtree-latin-700-normal.ttf>"
"""
import math, os, sys
import uharfbuzz as hb
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont
from shapely import LineString, Point, Polygon, constrained_delaunay_triangles, set_precision
from shapely.ops import unary_union

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "logo_shapes.gd")
SIZE, SPACING = 138.0, -4.0  # of the word, in the mock-up's 1280x720
FINE = 0.05  # how far a curve may be from its straight pieces, in the same


def curve(a, b, c):
    """A quadratic curve without its first point."""
    bend = math.hypot(a[0] - 2 * b[0] + c[0], a[1] - 2 * b[1] + c[1])
    n = max(1, math.ceil(math.sqrt(bend / (4 * FINE))))
    return [tuple((1 - t) ** 2 * a[k] + 2 * t * (1 - t) * b[k] + t * t * c[k] for k in (0, 1)) for t in (i / n for i in range(1, n + 1))]


def letter(glyphs, name, k):
    pen = DecomposingRecordingPen(glyphs)
    glyphs[name].draw(pen)
    rings, now = [], []
    at = lambda p: (p[0] * k, -p[1] * k)
    for what, points in pen.value:
        if what == "moveTo":
            now = [at(points[0])]
        elif what == "lineTo":
            now.append(at(points[0]))
        elif what == "qCurveTo":
            offs = [at(p) for p in points]
            for i in range(len(offs) - 1):
                end = offs[-1] if i == len(offs) - 2 else ((offs[i][0] + offs[i + 1][0]) / 2, (offs[i][1] + offs[i + 1][1]) / 2)
                now += curve(now[-1], offs[i], end)
        elif what == "closePath":
            rings.append(Polygon(now).buffer(0))
    rings.sort(key=lambda r: r.area, reverse=True)
    shape = rings[0]
    for r in rings[1:]:  # what lies inside is a hole, what lies beside belongs to it
        shape = shape.difference(r) if shape.contains(r.representative_point()) and shape.buffer(-0.01).contains(r) else shape.union(r)
    return shape


def write(shape):
    shape = set_precision(shape, 0.01)
    assert shape.geom_type == "Polygon", shape.geom_type
    rings = [list(r.coords)[:-1] for r in (shape.exterior, *shape.interiors)]
    index = {p: i for i, p in enumerate(p for r in rings for p in r)}
    fill = [index[p] for t in constrained_delaunay_triangles(shape).geoms for p in list(t.exterior.coords)[:3]]
    row = lambda numbers: "[" + ",".join(map(str, numbers)) + "]"
    return '{"rings": [' + ", ".join(row([round(c * 100) for p in r for c in p]) for r in rings) + '], "fill": ' + row(fill) + "}"


def mark():
    hook = Polygon([(75, 65.72), (71.24, 18), (28, 18), (21, 67), (29.26, 52.6), (41.75, 49.91), (33.8, 44.68), (41.65, 31), (59.27, 31), (62, 65.72)])
    eye = Point(68.5, 71.5).buffer(10.5, 24).difference(Point(68.5, 71.5).buffer(4.3, 16))
    slot = LineString([(68.5, 71.5), (26.07, 113.93)]).buffer(3.9, cap_style="flat")
    return unary_union([hook, eye]).difference(slot)


font = TTFont(sys.argv[1])
glyphs, k = font.getGlyphSet(), SIZE / font["head"].unitsPerEm
face = hb.Font(hb.Face(hb.Blob.from_file_path(sys.argv[1])))
said = hb.Buffer()
said.add_str("grapple")
said.guess_segment_properties()
hb.shape(face, said)
x, places, letters = 0.0, [], {}
for info, pos in zip(said.glyph_infos, said.glyph_positions):
    name = font.getGlyphName(info.codepoint)
    letters.setdefault(name, letter(glyphs, name, k))
    places.append('["%s", %g]' % (name, round(x, 2)))
    x += pos.x_advance * k + SPACING
with open(OUT, "w") as f:
    f.write('extends RefCounted\n## Built by tools/logo_shapes.py, not by hand. "rings": the outline, then its holes, x and y in\n## turn, in hundredths; "fill": triangles over their points.\n\n')
    f.write("## In the box of 100 of brand/grapple-mark-mono.svg, without the cord.\nconst MARK := %s\n\n" % write(mark()))
    f.write('## In units of the 1280x720 mock-up, from the start of the line. [letter, where along it].\nconst WORD := [%s]\n' % ", ".join(places))
    f.write("const LETTERS := {\n%s}\n" % "".join('\t"%s": %s,\n' % (n, write(s)) for n, s in letters.items()))
print("written,", os.path.getsize(OUT), "bytes, word", round(x, 1), "wide")
