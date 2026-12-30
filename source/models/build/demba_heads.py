"""Heads for the warriors of Demba who stand on their spears in Valla (the designer's easter egg, 30 December): Bali's people, not Bali. Eyes closed, faces at rest.
blender -b -P build/demba_heads.py -- one|two|three    writes out/demba/<name>/{head,hair}.glb; the rest of them is made of Bali's parts (demba.py)"""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); K = sys.argv[-1]; sys.argv = ['x', '--', 'head', 'hair']
import bali; from bali import *
GREY, GREYD = ('8d8782', '6d6763') if K == 'two' else ('2a2423', '191415')
def calm():
    """Bali's head without his open eyes and his frown"""
    bali.head(); keep = []
    for o in list(bpy.data.objects):
        if o.name.startswith(('White', 'Iris', 'Pupil', 'Glint', 'Lash', 'LidEdge', 'Crease', 'Socket', 'Brow', 'Burn')): bpy.data.objects.remove(o)
        else: keep.append(o)
    p = Grid((-.074, .028, .000), (.074, .127, .160), .0017); q, qb_, qr = skull(p); pn = ss_(.034, .020, p.ax) * ss_(.052, .062, p.z) * ss_(.140, .120, p.z); look = (p, blur(qb_, 8) * (1 - pn) + blur(qr, 8) * pn); new = []; brow = mat('brow_' + K, GREY if K == 'two' else '1c1718')
    for m, k in ((1, 'R'), (-1, 'L')):
        S = lambda n, t, b, mt, lift, nu=18, nv=2: new.append(strip(n + k, p, q, t, b, mt, lift, nu, nv, m, look))
        S('Lid', [(247, 319), (255, 308), (266, 303.5), (279, 303), (292, 306), (301, 313), (307, 322)], [(247, 319), (255, 326), (266, 330), (279, 331), (292, 329.5), (301, 326), (307, 322)], mat('lid', '8a5a4a'), .0010, 18, 5)
        S('Closed', [(245, 317.5), (255, 324.5), (266, 328.4), (279, 329.4), (292, 327.8), (301, 324.4), (308.5, 320)], [(245, 317.5), (254, 328.4), (266, 333.2), (279, 334.2), (292, 332.2), (302, 327.6), (308.5, 320)], mat('lash', '1d1312'), .0022, 24, 2)
        S('Fold', [(250, 307), (258, 300.5), (268, 298.0), (280, 298.2), (293, 301.5)], [(250, 307), (258, 302.4), (268, 300.0), (280, 300.2), (293, 301.5)], mat('lid_crease', '6e4338'), .0007, 14, 1)
        S('Under', [(256, 338), (268, 341.5), (281, 342), (294, 339)], [(256, 338), (268, 343.4), (281, 344), (294, 339)], mat('under', '7d5042'), .0007, 14, 1)
        S('Calm', [(237, 291), (246, 279), (258, 271.6), (272, 270.4), (290, 273.6), (306, 279), (316, 285)], [(237, 291), (247, 285.4), (258, 279.8), (272, 279), (289, 282.6), (305, 288), (316, 285)], brow, .0024, 26, 3)
        if K == 'two':
            for i, y in enumerate((236, 222)): S(f'Line{i}', [(282 + 6 * i, y), (300, y - 2.5), (320, y - 3), (336, y - 2)], [(282 + 6 * i, y), (300, y - .8), (320, y - 1.2), (336, y - .2)], mat('age', '74493c'), .0006, 14, 1)
            S('Cheek', [(284, 402), (289, 392), (297, 382.5)], [(284, 402), (291, 393.6), (297, 382.5)], mat('age', '74493c'), .0008, 10, 1)
    place(new, 1.0, (0, 0, CHINZ)); return keep + new
def layer(n, g, sk, on, th, mt, tris): return shape(n, g, I(.0022, sk - th, on), mt, tris)
def head():
    obs = calm()
    if K != 'three':                                                               # one: a short beard along the jaw; two: a full grey one
        g = Grid((-.096, -.03, -.050), (.096, .130, .118), .0026); f, base, _ = skull(g); x, y, z = g.ax, g.y, g.z; long_ = K == 'two'
        up = .052 + .062 * ss_(.075, .015, y) * (1 if long_ else .9)                                              # its upper edge: from under the lip up to the ears
        on = np.maximum(z - up, .012 - y - .35 * (z - .05)); lips = g.cone((-.021, .098, .0435), (.021, .098, .0435), .0145); on = np.maximum(on, -lips)
        th = .0085 if long_ else .0040; b = I(.003, f - th - (.0016 * np.sin(330 * x + 60 * z) * np.sin(210 * z) if long_ else 0), on)
        if long_: b = U(.012, b, I(.004, g.cone((0, .070, .004), (0, .078, -.030), .034, .016), z - .020))
        o = [shape('Beard', g, b, mat('beard_' + K, GREY), 1500)]
        W_ = [(0, .0605), (.012, .0590), (.0235, .0535), (.0300, .0420)]; ax = np.abs(x); d2 = 1e3 + 0 * x                     # under the nose, over the corners of the mouth, down into the beard
        for (x0, z0), (x1, z1) in zip(W_, W_[1:]): t_ = np.clip(((ax - x0) * (x1 - x0) + (z - z0) * (z1 - z0)) / ((x1 - x0)**2 + (z1 - z0)**2), 0, 1); d2 = np.minimum(d2, np.hypot(ax - x0 - t_ * (x1 - x0), z - z0 - t_ * (z1 - z0)))
        m_ = I(.0020, f - (.0062 if long_ else .0034), np.maximum(d2 - (.0056 if long_ else .0044), .05 - y)); o.append(shape('Moustache', g, m_, mat('beard_' + K, GREY), 420)); place(o, 1.0, (0, 0, CHINZ))
def hair():
    """one: shaven, a shadow of stubble; two: cropped grey; three: a knot on the crown"""
    g = Grid((-.102, -.130, .03), (.102, .130, .330 if K == 'three' else .262), .0034); f, _, _ = skull(g); x, y, z = g.ax, g.y, g.z
    line = .203 - 1.05 * np.clip(.050 - y, 0, .2) + .004 * np.cos(x / .012); line = np.maximum(line, .150 - .75 * np.clip(.030 - y, 0, .2)); line = np.maximum(line, .062)              # the hairline: over the brow, in front of the ear, down to the neck
    ear = g.ball((.080, -.018, .098), (.030, .028, .040), True); on = np.maximum(line - z, -ear); th = {'one': .0011, 'two': .0052, 'three': .0062}[K]; mt = mat('hair_' + K, {'one': '4d342d', 'two': GREYD, 'three': '2a2423'}[K]); h = I(.0010 if K == 'one' else .0030, f - th, on); obs = [shape('Hair', g, h, mt, 2600)]
    if K == 'three':
        k = U(.004, g.ball((0, -.050, .268), (.031, .033, .027)), g.cone((0, -.044, .235), (0, -.048, .252), .022, .019)); obs.append(shape('Knot', g, k, mt, 700)); obs.append(tube('KnotTie', [(.0225 * math.cos(t), -.046 + .0225 * math.sin(t), .2435 - .004 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 15)[:-1]], .0052, mat('tie', '5f6143'), 7, 0, True))
        for i in range(9): a = -1.1 + i * .275; pts = [(.070 * math.sin(a) * t**.8 * 1.0, .085 - .125 * t, 0) for t in np.linspace(0, 1, 9)]; st = [tuple(V3((px, py, .0))) for px, py, _ in pts]
    place(obs, 1.0, (0, 0, CHINZ))
finish('demba/' + K, dict(head=head, hair=hair))
