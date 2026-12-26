"""Sunday, measured off concepts/round-3/sheet-sunday.png. blender -b --factory-startup -P build/sunday.py"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import math
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
SKIN = mat('skin', 'f3c0a0'); COAT = mat('coat', '1c4088'); VEST = mat('vest', '2b375e'); TROU = mat('trousers', '2c282e')
BOOT = mat('boots', '2c262b'); STRAP = mat('straps', '5a4238'); IRON = mat('iron', '727886'); IRON2 = mat('clapper', '6a6a80'); BRASS = mat('bronze', 'ad6830')
BROW = mat('brow', '17131c'); DARK = mat('dark', '2a1a22'); EYE = mat('eye', 'e6dad2'); GLOW = mat('glow_crack', 'ffe2a0', True); INNER = mat('bell_inside', '4a3020'); LIP = mat('lip', '9c6660')

# ---------- skin: head ----------
def head():
    g = Grid((-.16, -.16, 1.62), (.16, .24, 2.09), .0032)
    Z = 1.787; q = lambda z, *p: (Z + z, list(p))
    rows = [q(-.014, (0, .160), (.034, .158), (.048, .138), (.060, .085), (.064, .03)),
            q(.000, (0, .175), (.040, .172), (.053, .150), (.058, .090), (.059, .03)),
            q(.022, (0, .184), (.043, .179), (.065, .150), (.0735, .090), (.0750, .03)),
            q(.046, (0, .1785), (.041, .1745), (.075, .147), (.0840, .088), (.0860, .03)),
            q(.070, (0, .1830), (.037, .1770), (.081, .143), (.0900, .086), (.0920, .03)),
            q(.095, (0, .1815), (.034, .1750), (.086, .141), (.095, .084), (.098, .03)),
            q(.125, (0, .1790), (.034, .1730), (.089, .139), (.096, .082), (.099, .03)),
            q(.165, (0, .1870), (.052, .1770), (.085, .134), (.094, .080), (.098, .03)),
            q(.200, (0, .1690), (.046, .1590), (.077, .122), (.089, .075), (.095, .03)),
            q(.240, (0, .1250), (.034, .1160), (.057, .088), (.069, .058), (.074, .03))]
    m = blur(mask(g, .045, rows), 1); m = I(.007, m, g.plane((0, .165, Z + .001), (0, -.16, -1)), g.z - 1.990)
    f = U(.03, m, g.ball((0, .052, 1.958), (.092, .112, .098))); calm = blur(m, 8)
    f = U(.010, f, g.box((.036, .168, 1.947), (.032, .016, .010), .008, rot(0, -8, -10), True))  # brow ridge
    f = cut(.012, f, g.ball((.040, .200, 1.9235), (.025, .025, .0115), True))                    # eye sockets
    # nose: bridge, wedge, wings
    f = U(.008, f, g.cone((0, .180, 1.950), (0, .200, 1.8915), .0105, .0135)); f = U(.006, f, g.box((0, .200, 1.8870), (.0150, .0150, .0095), .006), g.ball((.0190, .1865, 1.8855), .0100, True))
    f = I(.004, f, U(0, g.plane((0, .19, 1.8765), (0, .22, -1)), g.y - .1835, g.z - 1.870, .034 - g.ax))
    f = U(.012, f, g.ball((0, .1740, 1.8330), (.034, .0105, .0075)))
    st = lambda a, lo, hi: np.clip((a - lo) / (hi - lo), 0, 1); w = np.maximum(.92 * (1 - st(g.z, 1.862, 1.876)), .85 * st(g.ax, .032, .046) * (1 - st(g.z, 1.900, 1.912)))
    # ears
    ear = g.ball((.103, .035, 1.925), (.011, .021, .032), True, rot(-12, 0, -14)); ear = cut(.006, ear, g.ball((.113, .040, 1.928), (.007, .012, .019), True)); f = U(.01, f, ear)
    # neck, with the two straps of muscle down to the collarbone
    neck = U(.03, g.cone((0, -.01, 1.66), (0, .022, 1.84), .118, .088), g.cone((.06, .10, 1.69), (.078, .02, 1.88), .022, .024, True))
    f = U(.012, f, neck); f = U(.05, f, g.box((0, .03, 1.62), (.15, .15, .05), .04))
    shape('Head', g, f, SKIN, 5400, (calm, w * (1 - st(-g.y, -.06, -.02))))
    face_f = f
    def patch(name, poly, mt, lift, deep, tris):
        """a crisp painted patch lying on the face, outlined in x/z"""
        d = -1e3 * np.ones_like(f); s = np.sign(sum(poly[i-1][0]*poly[i][1] - poly[i][0]*poly[i-1][1] for i in range(len(poly))))
        for i in range(len(poly)):
            (x0, z0), (x1, z1) = poly[i - 1], poly[i]; L = math.hypot(x1 - x0, z1 - z0)
            d = np.maximum(d, s * ((g.ax - x0) * (z1 - z0) - (g.z - z0) * (x1 - x0)) / L)
        shape(name, g, I(.002, face_f - lift, -face_f - deep, d, .1 - g.y), mt, tris)
    patch('Brow', [(.0110, 1.9285), (.0110, 1.9475), (.0500, 1.9600), (.0770, 1.9500), (.0790, 1.9400), (.0500, 1.9385)], BROW, .0036, .004, 420)
    patch('EyeDark', [(.0170, 1.9225), (.0170, 1.9350), (.0600, 1.9420), (.0660, 1.9360), (.0560, 1.9215), (.0320, 1.9175)], DARK, .0012, .006, 260)
    patch('EyeWhite', [(.0215, 1.9240), (.0220, 1.9305), (.0560, 1.9360), (.0590, 1.9335), (.0520, 1.9240), (.0320, 1.9208)], EYE, .0026, .003, 120)
    patch('Iris', [(.0310, 1.9215), (.0300, 1.9330), (.0450, 1.9355), (.0475, 1.9330), (.0460, 1.9225)], BROW, .0040, .003, 90)
    y = lambda x: .186 - 5 * x * x; FOLD = mat('skin_fold', 'b57a62')
    stroke('Mouth', g, f, [(x, y(x), z) for x, z in ((-.046, 1.8360), (-.030, 1.8405), (0, 1.8415), (.030, 1.8405), (.046, 1.8360))], .0052, mat('mouth_line', '4a2226'), .0014, 30)
    stroke('LipLow', g, f, [(x, y(x), z) for x, z in ((-.024, 1.8255), (0, 1.8235), (.024, 1.8255))], .0050, FOLD, .0010, 18)
    stroke('Fold', g, f, [(.0265, .182, 1.8870), (.0400, .176, 1.8700), (.0530, .166, 1.8480)], .0046, FOLD, .0010, 20, m=True)

# ---------- skin: arm and hand (built on the right, mirrored) ----------
SH, EL, WR = np.array((.385, -.055, 1.60)), np.array((.625, -.045, 1.285)), np.array((.885, .055, 1.045))
def arm():
    CAVITY[0] = .4
    g = Grid((.24, -.32, .68), (1.18, .29, 1.80), .0055)
    ua = EL - SH; fa = WR - EL; u = ua / np.linalg.norm(ua); v = fa / np.linalg.norm(fa)
    up = np.array((.80, 0, .60)); back = np.array((0, -1, 0)); front = -back
    def P(o, d, t, *off): return tuple(o + d * t + sum((w * np.array(a) for a, w in off), np.zeros(3)))
    out = np.cross(u, (0, 1, 0)); out = out if out[2] > 0 else -out     # up-and-outward side of the arm
    L1, L2 = np.linalg.norm(ua), np.linalg.norm(fa)
    f = g.cone(P(SH, u, -.06), P(SH, u, L1), .120, .100)
    delt = U(.010, g.cone(P(SH, u, -.02, (out, .030)), P(SH, u, .185, (out, .066)), .135, .050), g.cone(P(SH, u, -.02, (back, .085), (out, .015)), P(SH, u, .17, (back, .055), (out, .060)), .105, .042), g.cone(P(SH, u, -.02, (front, .080), (out, .015)), P(SH, u, .17, (front, .055), (out, .058)), .108, .042))
    bic = g.cone(P(SH, u, .12, (front, .062), (out, -.050)), P(SH, u, L1 - .035, (front, .066), (out, -.030)), .108, .070)
    tri = U(.008, g.cone(P(SH, u, .08, (back, .075), (out, .005)), P(SH, u, L1 - .08, (back, .072), (out, .040)), .100, .050), g.cone(P(SH, u, .10, (back, .045), (out, -.075)), P(SH, u, L1 - .07, (back, .045), (out, -.055)), .092, .058))
    brachialis = g.cone(P(SH, u, .20, (out, .055), (front, .01)), P(SH, u, L1 + .02, (out, .050), (front, .02)), .062, .050)
    f = U(.02, f, tri); f = U(.010, f, brachialis); f = U(.007, f, bic); f = U(.007, f, delt)
    # forearm: heavy at the elbow, square at the wrist
    fo = np.cross(v, (0, 1, 0)); fo = fo if fo[2] > 0 else -fo
    core = g.cone(P(EL, v, -.03), P(WR, v, .03), .112, .074)
    brach = g.cone(P(EL, v, -.045, (fo, .052), (front, .035)), P(EL, v, .235, (fo, .020), (front, .040)), .102, .050)
    ext = g.cone(P(EL, v, .02, (back, .052), (fo, .045)), P(EL, v, .25, (back, .032), (fo, .022)), .090, .044)
    flex = g.cone(P(EL, v, .02, (fo, -.055), (front, .020)), P(EL, v, .25, (fo, -.026), (front, .010)), .104, .052)
    flex2 = g.cone(P(EL, v, .035, (fo, -.045), (back, .050)), P(EL, v, .22, (fo, -.018), (back, .025)), .078, .040)
    f = U(.022, f, U(.008, core, brach, ext, flex, flex2))
    f = U(.010, f, g.ball(P(EL, v, -.02, (back, .098), (fo, .01)), .034))                      # elbow bone
    # hand: palm edge-on from the front, thumb forward
    d = np.array((.60, .10, -.79)); d /= np.linalg.norm(d); side = np.array((-.36, 1, -.15)); side -= d * (side @ d); side /= np.linalg.norm(side); n = np.cross(side, d); n = n if n[0] > 0 else -n   # n: back of the hand
    R = np.stack([n, side, d], 1).astype(F); c = WR + d * .075
    f = U(.03, f, g.box(P(WR, d, .075, (side, .002)), (.040, .100, .078), .032, R))
    f = U(.02, f, g.cone(P(WR, d, .030, (side, .060), (n, -.020)), P(WR, d, .105, (side, .098), (n, -.030)), .048, .036))   # heel of the thumb
    for i, (o, l, r) in enumerate([(.078, .172, .0250), (.026, .200, .0260), (-.026, .188, .0250), (-.077, .152, .0220)]):
        k0 = P(WR, d, .135, (side, o), (n, .004)); k1 = P(WR, d, .135 + l * .50, (side, o * 1.10), (n, .004)); k2 = P(WR, d, .135 + l, (side, o * 1.08), (n, -.020))
        fin = U(.005, g.cone(k0, k1, r * 1.04, r * .94), g.cone(k1, k2, r * .97, r * .70)); f = U(.010 if i == 0 else .003, f, fin)
        f = U(.010, f, g.ball(P(WR, d, .130, (side, o), (n, .020)), .022))
    t0, t1, t2 = P(WR, d, .080, (side, .100), (n, -.028)), P(WR, d, .140, (side, .150), (n, -.050)), P(WR, d, .205, (side, .150), (n, -.062))
    f = U(.012, f, U(.006, g.cone(t0, t1, .038, .032), g.cone(t1, t2, .032, .025)))
    for s, name in ((1, 'ArmR'), (-1, 'ArmL')):
        ob = shape(name, g, f, SKIN, 3900)
        if s < 0: ob.scale.x = -1
    print('hand', c)

# ---------- clothes ----------
def body(g, grow=0.0):
    """the coat as one closed solid"""
    z = g.z
    w = smooth(z, [.26, .33, .55, .80, 1.05, 1.25, 1.50, 1.66, 1.735, 1.775, 1.82, 1.87, 1.92], [.492, .485, .452, .422, .395, .384, .387, .402, .412, .375, .275, .175, .135])
    yf = smooth(z, [.26, .55, .80, 1.05, 1.25, 1.42, 1.55, 1.66, 1.75, 1.82, 1.92], [.358, .345, .336, .330, .322, .312, .285, .240, .185, .140, .10])
    yb = smooth(z, [.26, .55, .80, 1.05, 1.25, 1.50, 1.66, 1.75, 1.82, 1.92], [-.352, -.330, -.305, -.285, -.285, -.310, -.300, -.265, -.225, -.17])
    c, d = (yf + yb) / 2, (yf - yb) / 2; p = 2.9
    f = ((g.ax / w)**p + (np.abs(g.y - c) / d)**p)**(1 / p) - 1
    f = f * np.minimum(w, d)
    for _ in range(1): f = g.dist(f)
    return f - grow
def coat():
    g = Grid((-.54, -.42, .22), (.54, .42, 1.95), .0075); f = body(g); t = .024
    a = np.arctan2(g.x, g.y); low = np.clip((1.15 - g.z) / .85, 0, 1)**1.4
    f = f + low * (.010 * np.sin(a * 7 + 1.1 * np.sign(g.x)) + .006 * np.sin(a * 13 + 2 * np.sin(g.z * 4)))
    s = I(.008, f, -(f + t))
    op = smooth(g.z, [.26, .60, .92, 1.20, 1.45, 1.60, 1.75, 1.80], [.236, .212, .188, .160, .140, .134, .135, .145])
    s = cut(.006, s, I(0, g.ax - op, -g.y))
    s = I(.006, s, (.325 - .105 * g.y / .35) - g.z, g.z - 1.865 - .1 * (g.ax > .2))
    slit = np.where(g.y < 0, g.ax - np.maximum(.004, .036 * np.clip((.60 - g.z) / .23, 0, 1)), 1); s = cut(.004, s, I(0, slit, g.z - .60))
    ang = np.arctan2(g.z - 1.53, g.y + .055); torn = .010 * np.sin(ang * 9 + 1) * np.sin(ang * 4) + .006 * np.sin(ang * 23)
    hole = (np.sqrt(((g.y + .055) / .168)**2 + ((g.z - 1.53) / .205)**2) - 1) * .18 + torn
    s = cut(.006, s, I(0, hole, .27 - g.ax))
    s = cut(.02, s, np.sqrt((g.x / .125)**2 + ((g.y - .0) / .15)**2) * .13 - .13 + 10 * (g.z < 1.70))
    # a few long folds
    shape('Coat', g, s, COAT, 6800); CD = mat('coat_dark', '122a60')
    for k in (1, -1):
        for i, (p, w) in enumerate([(((k * .335, .25, 1.18), (k * .345, .26, .95), (k * .375, .27, .66), (k * .40, .27, .40)), .020), (((k * .23, .33, 1.02), (k * .25, .34, .82), (k * .275, .34, .60)), .013), (((k * .40, .05, 1.22), (k * .42, .06, .98), (k * .46, .06, .62)), .018), (((k * .37, -.18, 1.20), (k * .40, -.20, .92), (k * .43, -.22, .56)), .022), (((k * .14, -.28, 1.05), (k * .16, -.30, .82), (k * .20, -.33, .50)), .020), (((k * .25, -.27, 1.16), (k * .28, -.29, .94), (k * .32, -.30, .74)), .013),
                (((k * .30, .27, 1.27), (k * .36, .20, 1.215), (k * .39, .10, 1.225)), .014), (((k * .39, -.10, 1.27), (k * .34, -.22, 1.205), (k * .24, -.28, 1.21)), .014)]): stroke(f'Fold{i}{k}', g, f, p, w, CD, .0018, 24)
    g = Grid((-.25, .28, 1.0), (-.14, .38, 1.26), .0035); fs = []
    for z in (1.20, .985 + .04):
        c = body(g); fs.append(I(.001, c - .003, -c - .004, np.abs(g.z - z + (g.x + .2) * .12) - .0032, np.abs(g.x + .200) - .022))
    shape('Slits', g, U(0, *fs), DARK, 160)
def vest():
    g = Grid((-.27, .02, .84), (.27, .36, 1.86), .006); f = body(g, -.034)
    s = I(.01, f, -(f + .03), .03 - g.y)
    bottom = .905 + .10 * np.clip(1 - g.ax / .066, 0, 1) + .055 * np.clip((g.ax - .066) / .13, 0, 1)
    top = np.interp(g.ax, [0, .012, .035, .09, .13, .2], [1.615, 1.655, 1.700, 1.735, 1.80, 1.86]).astype(F)
    s = I(.005, s, bottom - g.z, g.z - top); s = cut(.006, s, I(0, g.ax - .0022, -(f + .008)))
    shape('Vest', g, s, VEST, 2600)
    # toggles
    g2 = Grid((-.06, .2, 1.03), (.06, .36, 1.50), .0035)
    f2 = body(g2, -.034); y = {}
    fs = []
    for z in (1.462, 1.330, 1.196, 1.062):
        yy = float(np.interp(z, [1.05, 1.25, 1.42, 1.5], [.330, .322, .312, .298])) - .031
        fs += [g2.cone((-.036, yy, z), (.036, yy, z), .0075), g2.ball((.040, yy, z), .0125, True)]
    shape('Toggles', g2, U(.004, *fs), IRON, 900)
def legs():
    g = Grid((-.38, -.22, .33), (.38, .24, 1.02), .008)
    leg = U(.03, g.cone((.125, .0, .86), (.195, .0, .60), .155, .128, True), g.cone((.195, 0, .60), (.212, .0, .43), .128, .112, True))
    bag = g.ball((.212, .0, .415), (.125, .125, .052), True)
    fold = g.ball((.208, .005, .50), (.128, .128, .050), True)
    f = U(.018, U(.02, leg, fold), bag); f = U(.05, f, g.box((0, -.01, .93), (.24, .17, .09), .08)); f = I(.01, f, .365 - g.z)
    shape('Trousers', g, f, TROU, 3000)
    g = Grid((.06, -.16, -.005), (.38, .27, .44), .006); r = rot(0, 0, -7)
    sh = U(.03, g.cone((.212, -.015, .42), (.218, -.025, .20), .098, .088), g.cone((.218, -.025, .20), (.225, -.02, .09), .088, .090))
    foot = U(.05, g.box((.236, .055, .070), (.084, .162, .068), .052, r), g.ball((.232, .0, .115), (.082, .115, .075)))
    f = U(.03, sh, foot); f = U(.008, f, g.ball((.221, -.022, .150), (.099, .099, .022)))
    sole = g.box((.238, .056, .016), (.088, .168, .017), .008, r); sole = U(.01, sole, g.box((.232, -.065, .02), (.084, .058, .021), .008, r)); f = I(.004, U(.003, f, sole), -g.z)
    for s in (1, -1):
        ob = shape('Boot' + 'RL'[s < 0], g, f, BOOT, 1700)
        if s < 0: ob.scale.x = -1
def straps():
    g = Grid((-.44, -.42, 1.10), (.44, .42, 1.90), .0065); f = body(g)
    lay = lambda d, a=.016: I(.006, f - a, -(f - .001), d)
    up = lay(I(0, np.abs(g.ax - np.interp(g.z, [1.5, 1.75, 1.9], [.262, .292, .285])) - .046, 1.56 - g.z, np.where(g.y < 0, 1.50 - g.z, -1)))
    yc = np.interp(g.y, [-.36, -.10, .07, .18, .27, .33], [1.315, 1.225, 1.255, 1.36, 1.47, 1.53])
    lo = lay(I(0, (np.abs(g.z - yc) - .050) * .8, .245 - g.ax))
    shape('Straps', g, U(0, up, lo), STRAP, 3000)
    band('ChestStrap', g, f, [(.232, .30, 1.553), (.15, .31, 1.558), (0, .31, 1.560), (-.15, .31, 1.558), (-.232, .30, 1.553)], .078, .011, STRAP, lift=.030)
    for k in (1, -1): stroke(f'ChestEdge{k}', g, f, [(-.225, .33, 1.556 + k * .029), (0, .34, 1.560 + k * .029), (.225, .33, 1.556 + k * .029)], .006, mat('strap_dark', '33251f'), .0425, 20, 1, .6)
    # rings at the chest, buckles at the back
    from mathutils import Matrix, Vector
    def ring(p, R, r, rx, rz=1.0, name='Ring'):
        V, Q = [], []; A, B = 18, 7
        for i in range(A):
            a = 2 * math.pi * i / A
            for j in range(B):
                b = 2 * math.pi * j / B; q = Vector(((R + r * math.cos(b)) * math.cos(a), r * math.sin(b), (R + r * math.cos(b)) * math.sin(a) * rz)); q.rotate(Matrix(rx).to_euler() if not hasattr(rx, 'to_matrix') else rx); V.append(tuple(q + Vector(p)))
                Q.append((i*B+j, i*B+(j+1)%B, ((i+1)%A)*B+(j+1)%B, ((i+1)%A)*B+j))
        make(name, V, Q, IRON)
    from mathutils import Euler
    for s in (1, -1):
        ring((s * .250, .330, 1.535), .043, .0085, Euler((-.25, 0, -s * .25)), name='RingF' + 'RL'[s < 0])
        ring((s * .210, -.345, 1.615), .042, .0085, Euler((0, 0, 1.2 * s)), name='RingB' + 'RL'[s < 0]); ring((s * .285, -.350, 1.322), .042, .0085, Euler((0, 0, 1.2 * s)), name='RingC' + 'RL'[s < 0])
def hooks():
    g = Grid((-.34, -.56, 1.20), (.34, -.28, 1.74), .006)
    f = U(.0, g.cone((.225, -.30, 1.625), (.175, -.44, 1.60), .034, m=True, flat=.35, axis=(1, .35, 0)), g.cone((.310, -.29, 1.315), (.225, -.50, 1.345), .034, m=True, flat=.35, axis=(1, .35, 0)))
    shape('Hooks', g, f, STRAP, 700)
def collar():
    # base (on the coat), crest (the fold), outer edge: from the middle of the back round to the end of the lapel
    S = [((0, -.135, 1.80), (0, -.140, 1.925), (0, -.232, 1.835)), ((.080, -.115, 1.80), (.086, -.115, 1.922), (.155, -.205, 1.812)),
         ((.128, -.04, 1.785), (.136, -.035, 1.908), (.245, -.085, 1.782)), ((.140, .045, 1.76), (.146, .055, 1.880), (.292, .045, 1.752)),
         ((.138, .120, 1.70), (.146, .140, 1.815), (.300, .168, 1.712)), ((.130, .190, 1.63), (.142, .215, 1.735), (.300, .238, 1.665)),
         ((.130, .222, 1.59), (.139, .250, 1.690), (.215, .275, 1.668))]
    L = [((.130, .230, 1.57), (.139, .254, 1.665), (.262, .272, 1.628)), ((.134, .262, 1.48), (.142, .292, 1.560), (.214, .304, 1.530)), ((.140, .282, 1.36), (.148, .318, 1.440), (.196, .324, 1.410)), ((.150, .290, 1.24), (.158, .328, 1.300), (.168, .331, 1.285))]
    def sheet(name, S, n):
        V, Q = [], []; S = [[np.array(p) for p in s] for s in S]
        def cr(P, t):
            i = min(int(t), len(P) - 2); u = t - i; a, b, c, d = P[max(i-1, 0)], P[i], P[i+1], P[min(i+2, len(P)-1)]
            return .5 * (2*b + (c-a)*u + (2*a-5*b+4*c-d)*u*u + (3*b-a-3*c+d)*u**3)
        prof = 9
        for k in range(n + 1):
            t = k / n * (len(S) - 1); b, c, o = (cr([s[j] for s in S], t) for j in range(3))
            for q in range(prof):
                u = q / (prof - 1)
                if u < .4: p = b + (c - b) * (u / .4)
                else: v = (u - .4) / .6; p = c + (o - c) * v + np.array((0, 0, 1)) * .012 * math.sin(math.pi * v)
                V.append(p)
        for k in range(n):
            for q in range(prof - 1): a = k * prof + q; Q.append((a, a + prof, a + prof + 1, a + 1))
        ob = make(name, V, Q, COAT)
        for m in (('MIRROR', {}), ('SOLIDIFY', {'thickness': .020, 'offset': 0}), ('BEVEL', {'width': .006, 'segments': 1, 'limit_method': 'ANGLE', 'angle_limit': 1.0})):
            if m[0] == 'MIRROR' : mod = ob.modifiers.new('m', 'MIRROR'); mod.merge_threshold = .002; continue
            mod = ob.modifiers.new(m[0], m[0]); [setattr(mod, a, b) for a, b in m[1].items()]
        dg = bpy.context.evaluated_depsgraph_get(); ob.data = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)); ob.modifiers.clear()
        for p in ob.data.polygons: p.use_smooth = True
    sheet('Collar', S, 22); sheet('Lapels', L, 10)

# ---------- the bell ----------
def bell():
    CAVITY[0] = .6
    N = 44; prof = [(.000, .700), (.060, .698), (.130, .676), (.176, .640), (.200, .596), (.2045, .592), (.2100, .586), (.2100, .578), (.2050, .572), (.2065, .520), (.2115, .516), (.2130, .508), (.2115, .500), (.2070, .496),
        (.2160, .400), (.2320, .290), (.2520, .215), (.2590, .210), (.2620, .200), (.2590, .190), (.2640, .180), (.3000, .112), (.3500, .062), (.3900, .030), (.4020, .018), (.4000, .000), (.3820, -.008)]
    inner = [(.3820, -.008), (.3600, .006), (.3000, .070), (.2350, .180), (.1900, .400), (.1700, .560), (.000, .640)]
    from mathutils import Matrix, Euler, Vector
    M = Matrix.Translation((0, -.672, 1.100)) @ Euler((math.radians(-15), 0, 0)).to_matrix().to_4x4()
    # crack path: angle from straight back, height
    crack = [(-.10, .690), (.16, .640), (.00, .560), (.22, .455), (-.12, .360), (.02, .300), (.00, .225), (.17, .130), (.13, .050), (.19, -.002)]
    branch = [(-.06, .385), (.20, .335), (.24, .275), (.44, .215)]
    def rad(z): return float(np.interp(z, [p[1] for p in prof[::-1]], [p[0] for p in prof[::-1]]))
    def lathe(name, prof, mt, flip=False):
        V, Q = [], []; P = len(prof)
        for i in range(N):
            a = 2 * math.pi * i / N
            for r, z in prof: V.append(M @ Vector((r * math.sin(a), -r * math.cos(a), z)))
            for j in range(P - 1):
                q = (i*P+j, i*P+j+1, ((i+1)%N)*P+j+1, ((i+1)%N)*P+j); Q.append(q[::-1] if flip else q)
        return make(name, [tuple(v) for v in V], Q, mt)
    lathe('Bell', prof, BRASS); lathe('BellInside', inner, INNER)
    def on(a, z, lift): r = rad(z) + lift; return M @ Vector((r * math.sin(a), -r * math.cos(a), z))
    def ribbon(name, path, w0, w1, lift, mt, jitter=0):
        V, Q = [], []; pts = []
        for (a0, z0), (a1, z1) in zip(path, path[1:]):
            for k in range(6): t = k / 6; pts.append((a0 + (a1 - a0) * t, z0 + (z1 - z0) * t))
        pts.append(path[-1]); n = len(pts)
        for i, (a, z) in enumerate(pts):
            w = w0 + (w1 - w0) * i / (n - 1); w = w if 0 < i < n - 1 else w * .35; r = max(rad(z), .05)
            (a0, z0), (a1, z1) = pts[max(i - 1, 0)], pts[min(i + 1, n - 1)]; dx, dz = (a1 - a0) * r, z1 - z0; L = math.hypot(dx, dz)
            for s in (-1, 1): V.append(tuple(on(a - s * w * dz / L / r, z + s * w * dx / L, lift)))
            if i: b = 2 * i; Q.append((b, b + 1, b - 1, b - 2))
        return make(name, V, Q, mt)
    ribbon('CrackEdge', crack, .017, .021, .0030, DARK); ribbon('CrackEdge2', branch, .012, .006, .0030, DARK)
    ribbon('CrackGlow', crack, .0085, .0125, .0062, GLOW); ribbon('CrackGlow2', branch, .0070, .002, .0062, GLOW)
    ribbon('CrackOld', [(-1.00, .490), (-.95, .430), (-.70, .390), (-.52, .372), (-.42, .355), (-.20, .372)], .004, .0055, .0035, DARK)
    ribbon('CrackOld2', [(1.35, .300), (1.20, .225), (1.30, .160), (1.22, .070), (1.25, .0)], .003, .008, .0035, DARK)
    def patch(name, pts, mt, lift=.0016):
        V, Q = [], []; m = 7
        for i, (a, lo, hi) in enumerate(pts):
            for k in range(m): V.append(tuple(on(a, lo + (hi - lo) * k / (m - 1), lift)))
        for i in range(len(pts) - 1):
            for k in range(m - 1): b = i * m + k; Q.append((b, b + m, b + m + 1, b + 1))
        return make(name, V, Q, mt)
    HI, MID, LOW = mat('bronze_light', 'ffc46a'), mat('bronze_mid', 'cf8a44'), mat('bronze_dark', '7a4628')
    for k, (a0, f) in enumerate(((-1.15, 1), (1.02, .9), (2.55, 1), (-2.35, .8))):
        patch(f'Light{k}', [(a0 - .30, .36, .41), (a0 - .22, .30, .47), (a0 - .10, .27, .485), (a0 + .02, .30, .47), (a0 + .12, .33, .44), (a0 + .20, .37, .40)], MID)
        patch(f'Shine{k}', [(a0 - .15, .375, .395), (a0 - .09, .315, .455), (a0 - .02, .325, .45), (a0 + .05, .37, .40)], HI, .0028)
        patch(f'Lip{k}', [(a0 - .42, .036, .050), (a0 - .30, .034, .078), (a0 - .05, .032, .070), (a0 + .10, .034, .088), (a0 + .30, .036, .060), (a0 + .36, .038, .044)], HI if f == 1 else MID)
        patch(f'Crown{k}', [(a0 - .30, .615, .630), (a0 - .10, .606, .655), (a0 + .16, .606, .648), (a0 + .30, .612, .625)], MID)
        patch(f'Deep{k}', [(a0 + .62, .24, .30), (a0 + .72, .225, .40), (a0 + .84, .225, .47), (a0 + .95, .235, .36), (a0 + 1.02, .26, .30)], LOW)
    # rivets
    V, Q = [], []
    for i in range(16):
        a = 2 * math.pi * (i + .5) / 16; c = Vector((math.sin(a) * .207, -math.cos(a) * .207, .545)); nrm = Vector((math.sin(a), -math.cos(a), 0)); t = Vector((math.cos(a), math.sin(a), 0)); u = Vector((0, 0, 1)); b0 = len(V)
        for rr, h in ((.0135, -.002), (.0115, .008), (.006, .012)):
            for j in range(8): b = j * math.pi / 4; V.append(tuple(M @ (c + nrm * h + (t * math.cos(b) + u * math.sin(b)) * rr)))
        for k in range(2):
            for j in range(8): Q.append((b0+k*8+j, b0+k*8+(j+1)%8, b0+k*8+8+(j+1)%8, b0+k*8+8+j))
        Q.append(tuple(b0 + 16 + j for j in range(8)))
    make('Rivets', V, Q, BRASS)
    # the loop on top: a chunky arch, squared like the sheet
    g = Grid((-.14, -.14, -.08), (.14, .14, .20), .0055)
    R = np.maximum(np.maximum(g.ax * .97, np.abs(g.z - .035) * .97), (g.ax + np.abs(g.z - .035)) * .74)
    loop = I(.010, R - .083, .050 - R, np.abs(g.y) - .031); loop = U(.015, loop, g.box((0, 0, -.045), (.09, .06, .02), .012))
    ob = shape('Loop', g, loop, BRASS, 900); ob.matrix_world = M @ Matrix.Translation((0, 0, .745))
    g = Grid((-.08, -.08, -.10), (.08, .08, .45), .006); c = U(.01, g.ball((0, 0, -.02), .060), g.cone((0, 0, .0), (0, 0, .42), .020))
    ob = shape('Tongue', g, c, BRASS, 900); ob.matrix_world = M

def clapper():
    # held in the right hand: chain up to z 0, iron head below
    g = Grid((-.13, -.13, -1.02), (.13, .13, -.52), .0055); q = np.sqrt(g.x**2 + g.y**2)
    f = I(.010, q - .088, np.abs(g.z + .77) - .20); caps = I(.010, q - .108, np.abs(np.abs(g.z + .77) - .185) - .034); f = U(.004, f, caps); f = U(.004, f, I(.006, q - .097, np.abs(g.z + .77) - .016))
    f = U(.006, f, g.box((0, 0, -.545), (.034, .014, .040), .010))
    f = f + .0025 * np.sin(g.x * 60 + 3) * np.sin(g.z * 45) * np.sin(g.y * 55 + 1)
    shape('ClapperHead', g, f, IRON2, 1400)
    for i in range(9):
        V, Q = [], []; A, B = 12, 5; z0 = -.03 - i * .058
        for k in range(A):
            a = 2 * math.pi * k / A; cx, cz = math.sin(a) * .024, math.cos(a) * .040
            for j in range(B):
                b = 2 * math.pi * j / B; ox, oz = cx + math.sin(a) * .0095 * math.cos(b), cz + math.cos(a) * .0095 * math.cos(b); oy = .0095 * math.sin(b)
                V.append((ox, oy, z0 + oz) if i % 2 else (oy, ox, z0 + oz)); Q.append((k*B+j, k*B+(j+1)%B, ((k+1)%A)*B+(j+1)%B, ((k+1)%A)*B+j)[::(-1 if i % 2 else 1)])
        make(f'Link{i}', V, Q, IRON2)
PARTS = dict(clapper=clapper, head=head, arm=arm, coat=coat, vest=vest, legs=legs, straps=straps, hooks=hooks, collar=collar, bell=bell)
finish('sunday', PARTS)
