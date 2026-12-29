"""Bali's spear, measured off concepts/round-11/bali-spear.png (572 px a metre): 2.15 m, one springy shaft, one plain blade, pale wrapping, an iron butt.
The shaft runs along z, the point up. ORIGIN = the grip: middle of the wrapless shaft where his rear hand closes, 0.85 m above the butt; point at z +1.30, butt end at z -0.85.
Shaft 4 cm thick, the same all the way, so either hand closes round it anywhere from z -0.78 to z +0.70. The flat of the blade faces y."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from kit import *
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
STEEL = mat('steel', '8f9399'); STEELL = mat('steel_light', 'b9c0c2'); WOOD = mat('wood', '966a4f'); WOODL = mat('wood_line', '6e4836'); WRAP = mat('wrap_pale', 'b5a690'); IRON = mat('iron', '60626a')
TIP, BUTT, R = 1.30, -.85, .020
def shaft():
    lathe('Shaft', [(R, BUTT + .02), (R, -.3), (R, .3), (R, .795), (0, .796)], WOOD, n=14)
    for i, (a, z0, z1, da) in enumerate(((.3, -.70, -.30, .25), (1.6, -.45, .05, -.2), (2.9, -.76, -.40, .2), (4.0, -.20, .28, .25), (5.2, -.62, -.16, -.2), (.9, .16, .60, -.2), (2.3, .22, .70, .2), (3.6, .34, .68, -.15), (5.0, .10, .52, .2))):   # a few long lines of the grain
        n = 9; V, Q = [], []
        for k in range(n): t = k / (n - 1); b = a + da * math.sin(t * 5); w = .10 * math.sin(math.pi * t)**.6 + .008; z = z0 + (z1 - z0) * t; V += [((R + .0005) * math.cos(b + s * w), (R + .0005) * math.sin(b + s * w), z) for s in (-1, 1)]
        for k in range(n - 1): Q.append((2*k, 2*k+1, 2*k+3, 2*k+2))
        make(f'Grain{i}', V, Q, WOODL)
    # eight sided iron butt
    lathe('Butt', [(0, BUTT), (.0265, BUTT), (.0290, BUTT + .005), (.0262, BUTT + .046), (.0275, BUTT + .047), (.0270, BUTT + .053), (.0195, BUTT + .054)], IRON, n=8); bpy.data.objects['Butt'].data.set_sharp_from_angle(angle=.3)
def blade():
    """flat hexagon of steel with a ridge down the middle"""
    prof = [(.798, .0200, .0190), (.8086, .0225, .0178), (.819, .0258, .0160), (.830, .0306, .0140), (.8386, .0376, .0122), (.846, .0440, .0110), (.862, .0402, .0104), (.873, .0386, .0100), (.905, .0376, .0098), (1.0125, .0333, .0090), (1.1455, .0272, .0080), (1.183, .0256, .0076), (1.210, .0215, .0066), (1.240, .0168, .0054), (1.2775, .0082, .0030), (TIP, .0004, .0004)]; V, Q = [], []      # his outline: flared shoulders, a waist, then straight to the point
    for z, w, t in prof: V += [(w, 0, z), (0, t, z), (-w, 0, z), (0, -t, z)]
    for i in range(len(prof) - 1): Q += [(i*4 + k, i*4 + (k+1) % 4, i*4 + 4 + (k+1) % 4, i*4 + 4 + k) for k in range(4)]
    o = fix(make('Blade', V, Q, STEEL))
    for p in o.data.polygons: p.use_smooth = False
    V, Q = [], []                                                                                          # the ground edge, a shade lighter
    for sx in (1, -1):
        for sy in (1, -1):
            b = len(V); sel = prof[4:]
            for z, w, t in sel: k = max(w - .0050, w * .55); y = t * (1 - k / max(w, 1e-6)); V += [(sx * w, 0, z), (sx * k, sy * (y + .0004), z)]
            Q += [(b + 2*i, b + 2*i + 1, b + 2*i + 3, b + 2*i + 2) if sx * sy > 0 else (b + 2*i, b + 2*i + 2, b + 2*i + 3, b + 2*i + 1) for i in range(len(sel) - 1)]
    for sx in (1, -1):                                                                                     # the ridge catches the light
        for sy in (1, -1):
            b = len(V); sel = prof[5:]
            for z, w, t in sel: k = min(.0011, w * .4); V += [(sx * k, sy * (t * (1 - k / max(w, 1e-6)) + .0004), z), (0, sy * (t + .0004), z)]
            Q += [(b + 2*i, b + 2*i + 1, b + 2*i + 3, b + 2*i + 2) if sx * sy > 0 else (b + 2*i, b + 2*i + 2, b + 2*i + 3, b + 2*i + 1) for i in range(len(sel) - 1)]
    e = make('Edge', V, Q, STEELL)
    for p in e.data.polygons: p.use_smooth = False
    lathe('Socket', [(.0198, .786), (.0198, .8005), (.0190, .8010), (0, .8015)], STEEL, n=12)
def binding():
    c = lambda z, r=.0222, tilt=0.0, a0=0.0: [(r * math.cos(a), r * math.sin(a), z + tilt * math.cos(a + a0)) for a in np.linspace(0, 2 * math.pi, 17)[:-1]]
    for i, z in enumerate((.728, .738, .784, .794)): tube(f'Turn{i}', c(z), .0052, WRAP, 6, 0, True)
    for i, (z, t, a) in enumerate(((.756, .014, 0), (.768, .014, 0), (.761, -.017, .3))): tube(f'Cross{i}', c(z, .0222 + .0012 * i, t, a), .0050, WRAP, 6, 0, True)
if __name__ == '__main__': finish('bali_spear', dict(shaft=shaft, blade=blade, binding=binding))
