"""The shapes of the props. Smooth, few parts, flat colour. t(u, v, h): u along the wall, v away from it, h over the floor. What is half a metre and higher has a body just like it looks."""
from props import *; from places import _boxpts; from walls import noise
def box(t, u, v, h, w, d, z, mat='wood', col=None, r=None, bev=.02, solid=False, tip=None, rough=.004):
    """middle at u, v, h; w along the wall, d deep, z high"""
    R = t.ax() if tip is None else t.ax() @ tip; cbox(mat, t(u, v, h), (w / 2, z / 2, d / 2), R, wood(r) if col is None else col, bev, rough, 0, r); solid and bag.hull(_boxpts(t(u, v, h), V3(w / 2, z / 2, d / 2), R))
def round_(t, u, v, h, prof, col, mat='wood', n=14, solid=False, R=None):
    prof = [*prof, prof[0]] if min(prof[0][0], prof[-1][0]) > 0 else prof      # a hoop is closed
    c = t(u, v, h); R = t.ax() if R is None else R; lathe(mat, c, prof, col, R, n)
    if solid: pr = np.array(prof); a = np.arange(10) * np.pi / 5; bag.hull([c + R @ V3(np.cos(q) * k, z, np.sin(q) * k) for q in a for k, z in ((pr[pr[:, 1].argmin()][0], pr[:, 1].min()), tuple(pr[pr[:, 0].argmax()]), (max(pr[pr[:, 1] > pr[:, 1].max() - .03][:, 0]), pr[:, 1].max()))])
lying = lambda t: t.ax() @ np.array([[0, 1, 0], [1, 0, 0], [0, 0, -1.]])      # its axis along the wall
facing = lambda t: t.ax() @ np.array([[1, 0, 0], [0, 0, -1.], [0, 1, 0]])     # its axis away from the wall
GREY = [C_['stone'], C_['stone2'], C_['warm'], C_['stone']]
# ---- store
@kind(.8, .8, .8)
def crate(t, r, s=1.):
    a = .8 * s; box(t, 0, 0, a / 2, a - .06, a - .06, a - .06, col=C_['timber3'], r=r)
    for e in (-1, 1):
        for f in (-1, 1): box(t, e * (a / 2 - .045), f * (a / 2 - .045), a / 2, .09, .09, a, r=r)
        for q in (.05, a - .05): box(t, 0, e * (a / 2 - .012), q, a - .1, .03, .1, r=r); box(t, e * (a / 2 - .012), 0, q, .03, a - .1, .1, r=r)
        k = np.radians(45); box(t, 0, e * (a / 2 - .022), a / 2, a * 1.18, .022, .09, r=r, tip=axes(0, 45))
    for k in range(3): box(t, (k - 1) * a / 3, 0, a - .02, a / 3 - .012, a, .035, r=r)
    bag.hull(_boxpts(t(0, 0, a / 2), V3(a, a, a) / 2, t.ax()))
@kind(.62, .44, .34)
def tray(t, r, s=1., of='roots'):
    """an open box with what the garden gave"""
    box(t, 0, 0, .03, .6, .42, .05, r=r)
    for e in (-1, 1): box(t, 0, e * .205, .15, .62, .025, .26, r=r); box(t, e * .295, 0, .15, .025, .42, .26, r=r)
    for k in range(9): c = shade({'roots': C_['rust'] * 1.5, 'heads': C_['leaf2'] * 1.1, 'stones': C_['pale']}[of], r, .15); ball('soft' if of != 'stones' else 'stone', t((k % 3 - 1) * .18 + r.normal() * .015, (k // 3 - 1) * .125, .24 + r.uniform(0, .03)), r.uniform(.085, .1), c, k, .08, (9, 6), (1, .85, 1))
BARREL = np.array([(0, 0), (.30, 0), (.345, .2), (.365, .5), (.345, .8), (.30, 1.0), (.27, 1.0), (.27, .95), (0, .95)])
@kind(.73, .73, 1., round_=True)
def barrel(t, r, s=1., open=False):
    c = wood(r); p = BARREL * s; round_(t, 0, 0, 0, p, c, solid=True, n=16)
    for z in (.14, .36, .64, .86): q = np.interp(z, BARREL[1:6, 1], BARREL[1:6, 0]) * s; round_(t, 0, 0, z * s, [(q - .01, -.03 * s), (q + .012, -.026 * s), (q + .012, .026 * s), (q - .01, .03 * s)], C_['iron'], 'metal', 16)
    for a in np.arange(10) * .628: box(t, 0, 0, .5 * s, .001, .001, .001, col=c * .7, r=r) if False else None
    if open: round_(t, 0, 0, .955 * s, [(.265 * s, .004), (0, .004)], C_['dark'] * .8, 'metal', 16)
@kind(.95, .6, .62)
def cask(t, r, s=1.):
    """a cask lying in its cradle, its tap to the front"""
    c = wood(r); p = BARREL * [.78, .9]; R = facing(t); round_(t, 0, -.42 + .1, .31, np.c_[p[:, 0], p[:, 1] * .62 + .02], c, R=R, n=16)
    for z in (.1, .3, .5): q = np.interp(z / .62, BARREL[1:6, 1], BARREL[1:6, 0]) * .78; round_(t, 0, -.3 + z, .31, [(q - .01, -.025), (q + .012, -.02), (q + .012, .02), (q - .01, .025)], C_['iron'], 'metal', 16, R=R)
    for v in (-.18, .16): box(t, 0, v, .05, .9, .1, .1, r=r); [box(t, e * .33, v, .13, .12, .1, .12, r=r) for e in (-1, 1)]
    tube('wood', [t(0, .29, .16), t(0, .37, .16)], .02, C_['timber3'], 6); bag.hull([t(a * u, v, h) for a in (-1, 1) for v in (-.29, .29) for u, h in ((.45, .0), (.45, .12), (.27, .56), (.12, .62))])
@kind(.34, .34, .34, round_=True)
def bucket(t, r, s=1., full=None):
    round_(t, 0, 0, 0, [(0, 0), (.12, 0), (.16, .3), (.145, .3), (.115, .03), (0, .03)], wood(r), n=12); round_(t, 0, 0, .07, [(.128, -.015), (.14, 0), (.137, .015)], C_['iron'], 'metal', 12); round_(t, 0, 0, .24, [(.15, -.015), (.163, 0), (.158, .015)], C_['iron'], 'metal', 12); round_(t, 0, 0, .25, [(.14, 0), (0, 0)], C_[full or 'dark'] * .9, 'soft', 12)
    a = np.linspace(.35, np.pi - .35, 9); tube('metal', [t(np.cos(q) * .165, .08 * np.sin(q), .29 + np.sin(q) * .05) for q in a], .008, C_['iron'], 5)
@kind(.62, .46, .46)
def sack(t, r, s=1., col='canvas'):
    c = C_[col] * r.uniform(.75, .95); ball('soft', t(0, 0, .2), .3, c, int(r.integers(99)), .1, (12, 8), (1.0, .7, .74), R=t.ax()); round_(t, .03, 0, .37, [(.1, -.03), (.055, .02), (.04, .05), (.085, .1), (0, .085)], c * .92, 'soft', 9); round_(t, .03, 0, .415, [(.045, -.012), (.056, 0), (.045, .012)], C_['rope'], 'soft', 9)
@kind(.56, .56, .2, round_=True)
def coil(t, r, s=1.):
    for k in range(3): a = np.linspace(0, 2 * np.pi, 17)[:-1]; tube('soft', [t(np.cos(q) * (.235 - .012 * k), np.sin(q) * (.235 - .012 * k), .035 + .062 * k) for q in a], .034, C_['rope'] * (1 - .08 * k), 6, closed=True)
    tube('soft', [t(.2, .05, .19), t(.1, .2, .17), t(-.05, .24, .08), t(-.12, .2, .03)], .03, C_['rope'], 6)
# ---- the mason
@kind(2.5, 1.12, 1.2)
def ashlar(t, r, s=1.):
    """dressed stone in two courses on two sleepers, with a third begun"""
    for u in (-.85, .85): box(t, u, 0, .05, .16, 1.0, .1, r=r)
    box(t, 0, 0, .65, 2.44, 1.02, 1.06, 'stone', C_['seam'], r, .01)      # what one sees in the joints
    for k, (z0, z1) in enumerate(((.1, .64), (.65, 1.2))):
        c = [-1.25, -.35 + .2 * k, .42 + .1 * k, 1.25]
        for a, b in zip(c, c[1:]): box(t, (a + b) / 2, 0, (z0 + z1) / 2, b - a - .014, 1.12 - .04 * k, z1 - z0 - .012, 'stone', shade(GREY[r.integers(4)], r), r, .04)
    bag.hull(_boxpts(t(0, 0, .6), V3(1.25, .6, .56) - .012, t.ax()))
@kind(1.25, .62, .74)
def ashlars(t, r, s=1.):
    """a few cut stones laid ready"""
    for k, (u, h, w) in enumerate(((-.31, .185, .6), (.32, .185, .62), (-.33, .555, .56), (.28, .555, .6))): box(t, u, 0, h, w, .6 - .03 * (k > 1), .36, 'stone', shade(GREY[k % 4], r), r, .035)
    bag.hull(_boxpts(t(0, 0, .367), V3(.605, .365, .29), t.ax()))
@kind(.8, .5, .37)
def cutstone(t, r, s=1.):
    """one dressed stone, laid down where it will be lifted from"""
    box(t, 0, 0, .185, .8, .5, .37, 'stone', shade(GREY[r.integers(4)], r), r, .035)
@kind(1.3, .5, 2.3, wall=True)
def planks(t, r, s=1.):
    """long boards leaning at a wall"""
    for k in range(5):
        u = -.52 + .26 * k + r.normal() * .02; l = r.uniform(1.9, 2.32); a = .13 + .05 * (k % 2); beam('wood', t(u, .22 - .02 * (k % 2), .01), t(u + r.normal() * .05, .22 - .02 * (k % 2) - a * 2.1 * l / 2.32, l), .22, .035, wood(r), .008, .003, up=t.ax()[:, 0] if False else t.ax()[:, 2], r=r)
    bag.hull([t(u, v, h) for u in (-.63, .63) for v, h in ((.24, .0), (.18, .0), (-.17, 2.05), (-.23, 2.05))])
@kind(1.0, .6, .36)
def mortar(t, r, s=1.):
    """a tub of mortar with the trowel still in it"""
    for e in (-1, 1): box(t, 0, e * .285, .18, 1.0, .035, .32, r=r); box(t, e * .48, 0, .18, .035, .56, .32, r=r)
    box(t, 0, 0, .04, .96, .56, .06, r=r); ball('soft', t(.05, 0, .19), .44, C_['pale2'] * 1.15, 3, .06, (14, 7), (1.0, .22, .56), R=t.ax()); box(t, -.18, .06, .33, .16, .1, .012, 'metal', C_['iron'] * 1.3, r, .004, tip=axes(20, 0, 0)); tube('wood', [t(-.11, .05, .34), t(.03, .02, .4)], .018, C_['timber2'], 6)
@kind(.6, .85, 3.3, wall=True)
def ladder(t, r, s=1.):
    """leaning on the wall, where somebody goes up"""
    f = lambda u, k: t(u, .36 - .74 * k, .02 + 3.26 * k)
    for e in (-1, 1): beam('wood', f(e * .24, 0), f(e * .24, 1), .07, .05, wood(r), .012, .003, up=t.ax()[:, 0], r=r)
    for k in np.arange(.08, .97, .095): tube('wood', [f(-.25, k), f(.25, k)], .021, C_['timber2'], 6)
    bag.hull([f(e * .275, k) + V3(0, o, 0) for e in (-1, 1) for k in (0, 1) for o in (-.02, .02)] + [f(e * .275, k) + (f(0, .5) - f(0, .5)) + t.ax()[:, 2] * o for e in (-1, 1) for k in (.0, 1.) for o in (-.02, .02)])
# ---- the miners
@kind(1.7, .2, 1.75, wall=True)
def rack(t, r, s=1.):
    """a board on the wall, and the tools that belong on it"""
    for h in (1.05, 1.5): box(t, 0, -.06, h, 1.7, .05, .13, r=r)
    for u in (-.7, .7): box(t, u, -.07, .9, .12, .05, 1.65, r=r)
    for k, u in enumerate((-.52, -.2, .14, .5)):
        tube('wood', [t(u, .03, .03 + .22 * (k == 1)), t(u + .015, -.01, 1.62)], .02, C_['timber2'], 6)
        if k in (0, 3): a = np.linspace(-1, 1, 7); tube('metal', [t(u + .28 * q, -.005, 1.6 - .09 * q * q) for q in a], [.008, .018, .025, .032, .025, .018, .008], C_['iron'] * 1.25, 6)
        elif k == 1: box(t, u, .03, .16, .24, .02, .3, 'metal', C_['iron'] * 1.25, r, .008); box(t, u, .02, 1.6, .16, .03, .03, r=r)
        else: box(t, u + .015, -.01, 1.6, .26, .1, .1, 'metal', C_['iron'] * 1.1, r, .02)
    bag.hull(_boxpts(t(0, -.03, .88), V3(.84, .86, .07), t.ax()))
@kind(1.5, .72, .66)
def barrow(t, r, s=1., load='stones'):
    """one wheel, two handles, half full"""
    P_ = lambda u, v, h: t(u, v, h); q = [(-.42, .23, .3), (.42, .32, .33)]
    b = np.array([P_(-.45, -.2, .28), P_(.3, -.24, .3), P_(.3, .24, .3), P_(-.45, .2, .28), P_(-.56, -.28, .6), P_(.42, -.33, .62), P_(.42, .33, .62), P_(-.56, .28, .6)]); c = b.mean(0); col = wood(r)
    for f in ((0, 1, 2, 3), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        V = b[list(f)]; n = unit(np.cross(V[1] - V[0], V[2] - V[0])); n = n if n @ (V.mean(0) - c) > 0 else -n
        for e in (0, 1): W_ = V - n * .025 * e; m_ = n * (1 - 2 * e); fl = np.cross(W_[1] - W_[0], W_[2] - W_[0]) @ m_ > 0; bag.add('wood', W_, np.tile(m_, (4, 1)), col * (1 - .35 * e), np.array([(0, 1, 2), (0, 2, 3)]) if fl else np.array([(0, 2, 1), (0, 3, 2)]), False)
    for i in range(4): beam('wood', b[4 + i], b[4 + (i + 1) % 4], .04, .035, col * 1.1, .01, r=r)
    for e in (-1, 1): beam('wood', P_(-.66, e * .13, .24), P_(.75, e * .31, .42), .05, .05, wood(r), .012, r=r); beam('wood', P_(.36, e * .25, .33), P_(.42, e * .27, .0), .05, .05, wood(r), .012, r=r)
    wheel_(t(-.62, 0, .2), t.ax()[:, 2], .2, r, .05, 5)
    for k in range(7): cbox('stone', P_(-.3 + .16 * (k % 4) + r.normal() * .02, -.13 + .26 * (k // 4) + r.normal() * .02, .56 + r.uniform(0, .05)), (.09, .075, .085), t.ax() @ axes(r.uniform(0, 90), r.normal() * 9), shade(SP[k % 4], r), .03, .012, 0, r) if load == 'stones' else ball('soft', P_(-.3 + .16 * (k % 4), -.12 + .24 * (k // 4), .55), .13, C_['earth'] * 1.1, k, .1, (9, 6), (1, .6, 1))
    bag.hull([P_(u, v, h) for u in (-.57, .44) for v in (-.31, .31) for h in (0, .62)])
def wheel_(c, ax, rad, r, wide=.09, n=8, tyre=True):
    """a spoked wheel round the axis ax"""
    R = frame(ax); R = np.stack([R[:, 1], R[:, 0], -R[:, 2]], 1); q = wide / 2; lathe('wood', c, [(rad * .84, -q), (rad * .975, -q), (rad * .975, q), (rad * .84, q), (rad * .84, -q)], wood(r), R, 22); tyre and lathe('metal', c, [(rad * .97, -q * .9), (rad, -q * .8), (rad, q * .8), (rad * .97, q * .9)], C_['iron'], R, 22)
    lathe('wood', c, [(0, -q * 1.5), (rad * .15, -q * 1.5), (rad * .19, -q * .7), (rad * .19, q * .7), (rad * .15, q * 1.5), (0, q * 1.5)], C_['timber3'], R, 10); k = wood(r)
    for a in np.arange(n) * 2 * np.pi / n: o = R @ V3(np.cos(a), 0, np.sin(a)); beam('wood', c + o * rad * .15, c + o * rad * .87, wide * .55, rad * .085, k, .008, up=ax, r=r)
@kind(1.24, .42, 1.2, wall=True)
def wheel(t, r, s=1.):
    """a cart wheel leaning on the wall"""
    n = unit(t.ax()[:, 2] + t.ax()[:, 1] * .2); c = t(0, .02, .6); wheel_(c, n, .61, r, .1, 10); R = frame(n); bag.hull([c + n * e * .055 + (R[:, 1] * np.cos(a) + R[:, 2] * np.sin(a)) * .6 for e in (-1, 1) for a in np.arange(14) * np.pi / 7])
@kind(2.1, .5, .46)
def axle(t, r, s=1.):
    """an axle on two blocks, waiting for its wheels"""
    for u in (-.6, .6): box(t, u, 0, .12, .3, .44, .24, r=r, col=C_['timber3']);
    box(t, 0, 0, .33, 1.5, .16, .18, r=r)
    for e in (-1, 1): tube('metal', [t(e * .74, 0, .33), t(e * 1.04, 0, .33)], [.06, .04], C_['iron'] * 1.2, 9); round_(t, e * .78, 0, .33, [(0, -.03), (.085, -.03), (.085, .03), (0, .03)], C_['iron'], 'metal', 10, R=lying(t))
@kind(2.7, .78, .74)
def pitprops(t, r, s=1.):
    """round timber cut to length, in a heap between two stakes"""
    for k, (v, h) in enumerate([(-.24, .125), (.0, .125), (.24, .125), (-.12, .335), (.12, .335), (0, .545)]):
        l = r.uniform(1.18, 1.3); c = wood(r); a, b = t(-l + r.normal() * .03, v, h), t(l + r.normal() * .03, v, h); x_ = t.ax()[:, 0] * .02; tube('wood', [a + x_, b - x_], .122, c, 12, caps=False)
        for p, e in ((a, -1), (b, 1)): lathe('wood', p, [(.122, -.02), (.095, .0), (0, .0)], C_['pale'] * .85, np.stack([t.ax()[:, 1], t.ax()[:, 0] * e, np.cross(t.ax()[:, 1], t.ax()[:, 0] * e)], 1), 12)
    for u in (-.8, .8):
        for e in (-1, 1): box(t, u, e * .37, .3, .07, .05, .6, r=r)
    bag.hull([t(u, v, h) for u in (-1.22, 1.22) for v, h in ((-.36, .0), (.36, .0), (-.36, .2), (.36, .2), (-.24, .42), (.24, .42), (-.05, .665), (.05, .665))])
@kind(.36, .36, .3, round_=True)
def grease(t, r, s=1.):
    """the grease pot with its stick"""
    round_(t, 0, 0, 0, [(0, 0), (.13, 0), (.16, .1), (.15, .2), (.12, .24), (.105, .24), (.1, .19), (0, .19)], C_['iron'], 'metal', 12); tube('wood', [t(.02, 0, .16), t(.12, .05, .4)], .014, C_['timber2'], 5)
# ---- the garden
@kind(2.4, .95, .3)
def bed(t, r, s=1., of='heads'):
    """a kitchen bed: boards round good earth, two rows of green"""
    for e in (-1, 1): box(t, 0, e * .45, .1, 2.4, .05, .3, r=r); box(t, e * 1.175, 0, .1, .05, .86, .3, r=r)
    box(t, 0, 0, .1, 2.34, .86, .2, 'soft', C_['earth'] * .8, r, .03); of == 'beans' and ROOM.append((t.x, t.y, np.degrees(np.arctan2(t.U2[1], t.U2[0])), 1.2, .47, t.z - OFF, t.z - OFF + 1.1))
    for k in range(5):
        for v in (-.2, .2):
            p = t(-.92 + .46 * k + r.normal() * .03, v + r.normal() * .02, .2)
            if of == 'heads':
                ball('leaf', p + V3(0, .07, 0), .1, C_['leaf2'] * 1.15, k, .05, (9, 6), (1, .85, 1))
                for a in np.arange(7) * .9 + r.uniform(0, 1): o = V3(np.cos(a), 0, np.sin(a)); w = V3(-o[2], 0, o[0]) * .075; c = shade(C_['leaf2'], r, .12) * 1.2; V = np.array([p + o * .05, p + o * .13 + V3(0, .05, 0) - w, p + o * .2 + V3(0, .1, 0), p + o * .13 + V3(0, .05, 0) + w]); bag.add('leaf', V, np.tile(unit(V3(0, 1, 0) + o * .3), (4, 1)), np.array([c * .7, c, c * 1.35, c]), np.array([(0, 1, 2), (0, 2, 3), (2, 1, 0), (3, 2, 0)]), False)
            else: tube('wood', [p, p + V3(0, .9, 0)], .012, C_['timber2'], 5); [frond(p + V3(np.cos(a) * .02, h, np.sin(a) * .02), unit(V3(np.cos(a), -.6, np.sin(a))), V3(np.cos(a), 0, np.sin(a)), .24, .06, shade(C_['leaf2'], r, .15), unit(V3(np.cos(a), .6, np.sin(a))), r) for h in np.arange(.12, .9, .11) for a in [r.uniform(0, 6.28)]]
@kind(.42, .42, .4, round_=True)
def pot(t, r, s=1., col='roof'):
    round_(t, 0, 0, 0, [(0, 0), (.12 * s, 0), (.175 * s, .3 * s), (.195 * s, .3 * s), (.195 * s, .36 * s), (.165 * s, .36 * s), (.155 * s, .3 * s), (0, .3 * s)], C_[col] * r.uniform(1.0, 1.25), 'soft', 14); grass_(t(0, 0, .29 * s), r, .75 * s, 'leaf2')
@kind(.66, .66, .72, round_=True)
def jar(t, r, s=1.):
    """a big clay jar for water"""
    round_(t, 0, 0, 0, np.array([(0, 0), (.2, 0), (.3, .18), (.33, .36), (.27, .58), (.2, .64), (.2, .69), (.235, .72), (.17, .72), (.16, .62), (0, .6)]), C_['roof'] * 1.15, 'soft', 18, solid=True)
@kind(2.0, .56, 1.12)
def skeps(t, r, s=1.):
    """a bench with three straw beehives"""
    for u in (-.75, .75): box(t, u, 0, .27, .1, .5, .54, r=r)
    box(t, 0, -.12, .57, 2.0, .26, .06, r=r); box(t, 0, .15, .57, 2.0, .26, .06, r=r)
    for k, u in enumerate((-.62, .02, .64)):
        for j in range(7): a, b = [np.array((.215 * np.sqrt(max(0, 1 - (q / 7.4) ** 2.3)), .066 * q)) for q in (j, j + 1)]; round_(t, u, 0, .60, [tuple(a), tuple((a + b) / 2 + [.018, 0]), tuple(b)], C_['rope'] * (1.05 + .07 * (k % 2) - .02 * j), 'soft', 14)
        round_(t, u, 0, .60, [(.05, .455), (.03, .48), (0, .49)], C_['rope'], 'soft', 8); box(t, u, .212, .635, .09, .03, .05, 'soft', C_['black'], r, .01)
    bag.hull(_boxpts(t(0, 0, .3), V3(.99, .3, .27), t.ax())); [bag.hull([t(u + np.cos(a) * k, np.sin(a) * k, h) for a in np.arange(8) * np.pi / 4 for k, h in ((.225, .6), (.21, .8), (.05, 1.08))]) for u in (-.62, .02, .64)]
@kind(1.9, .5, 1.28)
def firewood(t, r, s=1.):
    """split logs between two posts, under two boards"""
    for u in (-.9, .9): box(t, u, 0, .6, .09, .44, 1.2, r=r)
    box(t, 0, 0, 1.24, 1.9, .5, .05, r=r); box(t, 0, 0, .61, 1.72, .36, 1.2, col=C_['black'], r=r); h = .1; k = 0
    while h < 1.12:
        n = 9 - k % 2;
        for i in range(n): k_ = int(r.integers(9)); u = (i - (n - 1) / 2) * .187; q = r.uniform(.082, .092); R = facing(t); round_(t, u, .24 - r.uniform(0, .03), h, [(q, -.2), (q, -.02), (q * .8, .0), (0, .002)], shade(C_['canvas2'] if k_ % 3 else C_['rope'], r, .14) * .62, R=R, n=8)
        h += .165; k += 1
    bag.hull(_boxpts(t(0, 0, .63), V3(.945, .63, .235), t.ax()))
@kind(1.6, .42, .47)
def bench(t, r, s=1.):
    for e in (-1, 1): box(t, 0, e * .105, .43, 1.6, .2, .055, r=r); box(t, e * .6, 0, .2, .09, .36, .4, r=r)
    box(t, 0, 0, .28, 1.2, .05, .09, r=r)
@kind(.86, .86, .42, round_=True)
def tub(t, r, s=1.):
    """the wash tub, with the board in it"""
    round_(t, 0, 0, 0, [(0, .02), (.34, 0), (.41, .4), (.385, .4), (.335, .1), (0, .1)], wood(r), n=18); round_(t, 0, 0, .3, [(.38, 0), (0, 0)], C_['glass'] * .8, 'soft', 18); [round_(t, 0, 0, h, [(q - .01, -.02), (q + .01, 0), (q - .005, .02)], C_['iron'], 'metal', 18) for h, q in ((.09, .362), (.3, .398))]
@kind(.5, .4, .44)
def basket(t, r, s=1., of='cloth'):
    round_(t, 0, 0, 0, [(0, 0), (.15, 0), (.21, .13), (.225, .28), (.205, .28), (.19, .14), (0, .1)], C_['rope'] * .85, 'soft', 14); [round_(t, 0, 0, h, [(q, -.018), (q + .014, 0), (q, .018)], C_['rope'] * 1.1, 'soft', 14) for h, q in ((.05, .175), (.13, .208), (.21, .218), (.28, .218))]
    if of == 'cloth': ball('soft', t(0, 0, .27), .19, C_['bone'] * .85, 2, .16, (12, 7), (1, .5, 1))
# ---- the one landmark of the garden hill
def legs(at, turn, uv, w):
    a = np.radians(turn); R = np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]]); return [np.asarray(at) + R @ np.array(q) for q in uv]
def pergola(at, turn, L_, W_, use_, why, up=2.95):
    """posts at both ends of the walk between the hedges, beams over it, and a vine that has taken it"""
    if any(p['job'] == 'landmark' and np.hypot(*(np.array(p['at']) - at)) < 25 for p in PLACED): raise No('pergola refused. B: two landmarks in one area')
    uv = [(e * L_ / 2, f * W_ / 2) for e in (-1, 1) for f in (-1, 1)] ; z = float(np.mean([bare(*q) for q in legs(at, turn, uv, .2)])); r = rng('pergola', *at); s = site()
    for q in legs(at, turn, uv, .2):
        g = G.Point(*q); f = bare(*q); bad = [k for k, _ in s.solid if k.distance(g) < .11]
        if bad or f is None: raise No(f'pergola refused. C5: its post at ({q[0]:.1f}, {q[1]:.1f}) stands in something')
        gap = [k.distance(g) - .11 for k, _ in s.solid if k.distance(g) < 1.7]
        if any(.16 < v < 1.5 for v in gap): raise No(f'pergola refused. A6: a slot of {min(gap):.2f} m at its post at ({q[0]:.1f}, {q[1]:.1f})')
        post(V3(q[0], Y(f) - .1, q[1]), V3(q[0], Y(z) + up + .1, q[1]), .22, .22, r); cbox('stone', V3(q[0], Y(f) + .06, q[1]), (.2, .11, .2), axes(turn), shade(SP[r.integers(4)], r), .03, .004, 0, r)
        PLACED.append(dict(what='pergola', at=tuple(at), turn=turn, job='landmark', use=use_, why=why, group='pergola', foot=G.Point(*q).buffer(.2, quad_segs=1), z=f, h=up + .3, lean=np.zeros(2), body=True, on=None, w=.2, d=.2))
    t = Seat(*at, turn, z, np.zeros(2)); a_ = t.ax()
    for f in (-1, 1): post(t(-L_ / 2 - .5, f * W_ / 2, up + .1), t(L_ / 2 + .5, f * W_ / 2, up + .1), .18, .22, r, solid=False); [bm(t(e * L_ / 2, f * W_ / 2, up - .55), t(e * (L_ / 2 - .5), f * W_ / 2, up + .02), .1, .1, r) for e in (-1, 1)]
    n = int(L_ / .85); ROOM.append((*at, turn, L_ / 2 + .6, W_ / 2 + .6, z - OFF + up - .4, z - OFF + up + 1.))
    for k in range(n + 1): u = -L_ / 2 + L_ * k / n; o = r.uniform(-.06, .06); post(t(u, -W_ / 2 - .5, up + .28 + .02 * (k % 2)), t(u + o, W_ / 2 + .5, up + .28), .1, .14, r, solid=False)
    for f, l0 in ((-1, 1.), (1, .62)):                        # the vine: a stem up one post, then along the beam
        b = t(-f * L_ / 2, f * W_ / 2, 0); q = np.linspace(0, 1, 9); tube('wood', [b + a_[:, 0] * (.15 * np.cos(v * 9)) + a_[:, 2] * (.15 * np.sin(v * 9)) + V3(0, v * (up + .3), 0) for v in q], np.linspace(.055, .035, 9), C_['timber3'], 6)
    lumps = [(e * L_ * q, f * W_ * .5, s) for e, f, q, s in ((-1, -1, .46, .62), (-1, -1, .22, .8), (-1, .1, .34, .7), (1, 1, .47, .66), (1, 1, .2, .82), (1, -.1, .33, .62), (-1, .9, .02, .6), (1, -1, .1, .55), (1, -.9, .42, .5), (-1, .95, .4, .48))]
    for k, (u, v, e) in enumerate(lumps):                      # soft clumps on the laths with light between them, strands hanging from their rims, as the trees have it
        u, v = u + r.normal() * .12, v + r.normal() * .08; c = t(u, v, up + .44); sq = V3(1, .42, 1); ball('leaf', c, e, C_['leaf2'] * .62, int(r.integers(1e6)), .1, (13, 7), tuple(sq))
        for _ in range(int(150 * e)):
            n_ = unit(r.normal(0, 1, 3)); o = c + n_ * e * sq * r.uniform(.96, 1.08); m_ = unit(n_ / sq); a = unit(np.cross(m_, V3(.31, .2, .9))); b = np.cross(m_, a); q = r.uniform(0, 6.28); a, b = a * np.cos(q) + b * np.sin(q), b * np.cos(q) - a * np.sin(q); z = r.uniform(.07, .13); k_ = shade(C_['leaf2' if r.random() < .6 else 'leaf'], r, .2) * (1.1 + .3 * m_[1]); bag.add('leaf', np.array([o - a * z, o + b * z * .55, o + a * z, o - b * z * .55]) + m_ * .02, np.tile(unit(m_ + V3(0, .3, 0)), (4, 1)), np.array([k_ * .7, k_, k_ * 1.3, k_]), np.array([(0, 1, 2), (0, 2, 3), (2, 1, 0), (3, 2, 0)]), False)
        for q in np.arange(0, 6.28, .42 / e) + r.uniform(0, 1): o = V3(np.cos(q), 0, np.sin(q)); frond(c + o * e * .9 - V3(0, .06, 0), unit(o * .16 - V3(0, 1, 0)), o, min(r.uniform(.28, .6), .75), .085, shade(C_['leaf2'], r, .2), unit(o + V3(0, .3, 0)), r)
# ---- overhead
@over
def washing(a, b, sag, r, cols=('bone', 'canvas', 'canvas2')):
    """a line with the wash on it"""
    rope(a, b, sag, .014); L_ = np.linalg.norm(b - a); d = unit((b - a) * [1, 0, 1]); x = .9
    while x < L_ - 1.2:
        w = r.uniform(.45, .95); l = r.uniform(.45, .8); q = (x + w / 2) / L_; m = 5; c = C_[cols[r.integers(len(cols))]] * r.uniform(.75, .95); nn = V3(-d[2], 0, d[0]); V = []
        for j in range(4):
            for i in range(m): s = (x + w * i / (m - 1)) / L_; p = a + (b - a) * s - V3(0, 4 * sag * s * (1 - s), 0); V.append(p + V3(0, .015 - l * j / 3, 0) + nn * (.05 * np.sin(i * 1.9 + x) * j / 3))
        V = np.array(V); i, j = np.meshgrid(np.arange(m - 1), np.arange(3)); k = (j * m + i).ravel(); F = np.r_[np.c_[k, k + 1, k + m + 1], np.c_[k, k + m + 1, k + m]]; X = V[F].reshape(-1, 3); g = np.cross(X[1::3] - X[0::3], X[2::3] - X[0::3]); g = np.repeat(g / np.linalg.norm(g, axis=1, keepdims=True), 3, 0); I = np.arange(len(X)).reshape(-1, 3); bag.on = True; bag.add('cloth', X, g, c, I, False); bag.on = False; bag.add('cloth', X - g * .004, -g, c * .85, I[:, ::-1], False); x += w + r.uniform(.15, .5)
@over
def cable(a, b, sag, r): rope(a, b, sag, .02, 'black' if 'black' in C_ else 'iron', 13)
@over
def herbs(a, b, sag, r):
    """bunches hung up to dry"""
    rope(a, b, sag, .014); L_ = np.linalg.norm(b - a)
    for x in np.arange(.5, L_ - .3, .42):
        q = x / L_; p = a + (b - a) * q - V3(0, 4 * sag * q * (1 - q) + .02, 0)
        for k in range(5): w = r.uniform(0, 6.28); o = V3(np.cos(w), 0, np.sin(w)); frond(p, unit(V3(0, -1, 0) + o * .22), o, r.uniform(.28, .42), .06, shade(C_['moss2' if k % 2 else 'leaf2'], r, .2), o, r)
FIXED = []
def fix(what, at, up, why, **k):
    """something let into or bolted to a wall, over head height (2.7 m and more) unless it is no thicker than 8 cm"""
    z = bare(*at); g = seg_at(at, z, 4., max(up, 1.)); tag = f'{what} at ({at[0]:.1f}, {at[1]:.1f})'
    if g is None: raise No(f'{tag} refused. C5: no wall that high within 4 m')
    if up < 2.7 and not k.pop('flush', False): raise No(f'{tag} refused. D4: {up} m up, in the band where heads are')
    if len(why.split()) < 5: raise No(f'{tag} refused. C: the reason must be a sentence')
    p, n, hi = g; w_ = k.get('w', dict(pegs=1.5, drying=2.4, sign=1., pulley=1.3).get(what, .6)); e_ = np.array([-n[1], n[0]]) * w_ / 2; o = site().shut(G.LineString([p - e_, p + e_]).buffer(.05), z + up - .35, z + up + .3)
    if o: raise No(f'{tag} refused. B5: it would hang over a house\'s {o}')
    n3 = V3(n[0], 0, n[1]); FIXED.append((what, p)); HUNG.append(dict(what=what, a=(*p, z + up), b=(*p, z + up), why=why)); ON[what](V3(p[0], Y(z + up), p[1]), n3, V3(-n3[2], 0, n3[0]), rng('fix', *at), hi=Y(hi), **k)
ON = {}
def on_wall(f): ON[f.__name__] = f; return f
@on_wall
def ring_chain(p, n, s, r, hi, l=1.1):
    """an iron ring and what is left of its chain"""
    cbox('metal', p + n * .05, (.13, .13, .03), np.stack([s, V3(0, 1, 0), n], 1), C_['rust'], .015); rivets([p + n * .08 + s * a + V3(0, b, 0) for a in (-.09, .09) for b in (-.09, .09)], n, .018); a = np.linspace(0, 2 * np.pi, 15)[:-1]; tube('metal', [p + n * .12 + s * np.sin(q) * .15 + V3(0, -.1 + np.cos(q) * .15, 0) for q in a], .022, C_['iron'], 6, closed=True); q = p + n * .12 - V3(0, .25, 0)
    k = 0
    while k * .1 < l - .1: R = axes(0, 0, 0); tube('metal', [q - V3(0, k * .1 + .05, 0) + (s if k % 2 else n) * np.cos(w) * .03 + V3(0, np.sin(w) * .062, 0) for w in np.arange(6) * 1.047], .012, C_['iron'], 5, closed=True); k += 1
@on_wall
def pulley(p, n, s, r, hi, l=2.2, drop=1.5):
    """a frame that stands out over the edge, a wheel in its end, the rope still in it"""
    top = p * [1, 0, 1] + V3(0, hi, 0); up = V3(0, 1, 0)
    for e in (-1, 1): a = p + s * e * .5; post(a * [1, 0, 1] - n * .02 + V3(0, hi - 1.35, 0) + n * .09, a * [1, 0, 1] + n * .09 + V3(0, hi + .02, 0), .16, .16, r, solid=False); post(a * [1, 0, 1] + n * .1 + V3(0, hi - 1.2, 0), a * [1, 0, 1] + n * 1.25 + V3(0, hi - .16, 0), .12, .12, r, solid=False); post(a * [1, 0, 1] + V3(0, hi - .06, 0), a * [1, 0, 1] * 1 + V3(0, hi - .06, 0) + n * l + s * -e * .28, .16, .18, r, solid=False)
    m = p + n * l / 2; ROOM.append((m[0], m[2], 0, l / 2 + .5, l / 2 + .5, hi - drop - .8, hi + .3)); c = top + n * (l - .16) - V3(0, .12, 0); post(c - s * .42 + up * .08, c + s * .42 + up * .08, .12, .12, r, solid=False); wheel_(c - up * .16, s, .2, r, .07, 5, True); g = c - up * .16 + n * .2; rope(g, g - up * drop, 0., .02); a = np.linspace(-.4, 3.6, 10); tube('metal', [g - up * (drop + .12) + n * np.cos(q) * .09 + up * np.sin(q) * .09 for q in a], np.linspace(.024, .01, 10), C_['iron'], 6)
@on_wall
def sign(p, n, s, r, hi, w=.95, of='picks'):
    """a board on an iron arm; on it, on both sides, what is to be had or done here"""
    if of != 'picks':
        ring_ = lambda x, y, a, b, k=16: G.Polygon([(x + a * np.cos(q), y + b * np.sin(q)) for q in np.arange(k) * 2 * np.pi / k])
        if of == 'loaf': m = [ring_(0, -.01, .24, .13).difference(shapely.unary_union([G.LineString([(x - .035, .05), (x + .035, -.03)]).buffer(.014) for x in (-.11, 0, .11)]))]
        elif of == 'jar': m = [G.Polygon([(-.055, -.18), (.055, -.18), (.13, -.06), (.135, .02), (.10, .09), (.05, .125), (.075, .175), (-.075, .175), (-.05, .125), (-.10, .09), (-.135, .02), (-.13, -.06)])]
        elif of == 'spool': m = [G.box(-.16, .12, .16, .17), G.box(-.16, -.17, .16, -.12), G.box(-.115, .035, .115, .105), G.box(-.115, -.04, .115, .02), G.box(-.115, -.105, .115, -.055)]
        else: m = [ring_(0, -.03, .15, .14).difference(shapely.unary_union([G.LineString([(0, -.12), (x, .06)]).buffer(.010) for x in (-.07, 0, .07)])), G.Polygon([(-.02, .10), (-.13, .19), (-.03, .17), (0, .20), (.03, .17), (.13, .19), (.02, .10)])]
        for e in (-1, 1): sheet('wood', shapely.unary_union(m), lambda q, e=e: p + n * .6 + V3(0, .16, 0) + s * .033 * e + q[:, :1] * n * e + q[:, 1:] * V3(0, 1, 0), s * e, C_['pale2'])
    for e in (-1, 1) if of == 'picks' else ():                # a pick and a hammer crossed, painted pale on both sides
        q = p + n * .6 + V3(0, .16, 0) + s * .034 * e; R = np.stack([n, V3(0, 1, 0), s], 1)
        for a in (42, -42): cbox('wood', q, (.022, .19, .006), R @ axes(0, a), C_['pale2'], .003); u = (R @ axes(0, a))[:, 1]; w_ = (R @ axes(0, a))[:, 0]; cbox('wood', q + u * .17, (.10 if a > 0 else .075, .022 if a > 0 else .04, .007), R @ axes(0, a), C_['pale2'], .004)
    post(p + V3(0, .55, 0), p + V3(0, .55, 0) + n * 1.1, .05, .05, r, mat='metal', col=C_['iron']); [tube('metal', [p + n * q + V3(0, .53, 0), p + n * q + V3(0, .4, 0)], .012, C_['iron'], 5) for q in (.3, .9)]; cbox('wood', p + n * .6 + V3(0, .16, 0), (.42, .25, .03), np.stack([n, V3(0, 1, 0), s], 1), C_['timber2'], .02); box_body(p + n * .6 + V3(0, .16, 0), (.42, .25, .035), np.stack([n, V3(0, 1, 0), s], 1))
@on_wall
def roots(p, n, s, r, hi, w=1.6, l=1.4):
    """roots of what grows above, come over the edge and down the wall; they end over head height"""
    top = p * [1, 0, 1] + V3(0, hi, 0)
    def run(a, e, x0, dx, W_, b, deep=0):                     # one root, thick at the edge, its forks going off to the sides
        q = np.linspace(0, 1, 8); P_ = [top + s * (x0 + dx * v ** 1.4 + .05 * np.sin(b + 5 * v)) + n * (.03 + W_ * .6 + .02 * np.sin(7 * v + b)) + V3(0, a - e * v, 0) for v in q]
        if deep == 0: P_ = [top + s * (x0 - dx * .3) - n * .5 - V3(0, .16 + W_, 0), top + s * (x0 - dx * .1) - n * .2 + V3(0, W_ * .3, 0), top + s * x0 - n * .02 + V3(0, W_ * .9, 0)] + P_[0:]; W2 = np.r_[W_ * .8, W_, W_, W_ * (1 - .8 * q)]
        else: W2 = W_ * (1 - .8 * q)
        tube('wood', P_, W2, C_['timber3'] * c_, 7)
        if deep < 2 and e > .35:
            for f in (.3, .58)[:2 - deep]: g_ = r.choice([-1, 1]); run(a - e * f, e * (1 - f) * r.uniform(.6, 1.), x0 + dx * f ** 1.4 + .05 * np.sin(b + 5 * f), g_ * r.uniform(.15, .4) * w * .5, W_ * (1 - .8 * f) * .8, r.uniform(0, 6), deep + 1)
    for k in range(max(2, int(round(w * 1.7)))): c_ = r.uniform(1., 1.35); m = max(2, int(round(w * 1.7))); x = (k / (m - 1) - .5) * w * .8 + r.normal() * .08; run(-.02, l * (1 - .7 * (x / w) ** 2) * r.uniform(.7, 1), x, r.uniform(-.3, .3), r.uniform(.055, .085), r.uniform(0, 6))
@on_wall
def anchor(p, n, s, r, hi):
    """the iron cross at the end of a tie that holds the wall together"""
    R = np.stack([s, V3(0, 1, 0), n], 1)
    for a in (38, -38): cbox('metal', p + n * .04, (.34, .045, .018), R @ axes(0, a), C_['iron'] * 1.15, .012)
    round_n = np.stack([s, n, np.cross(s, n)], 1); lathe('metal', p + n * .05, [(.085, 0), (.085, .025), (.05, .04), (0, .04)], C_['iron'] * 1.3, round_n, 10)
@on_wall
def drying(p, n, s, r, hi, w=2.4):
    """a pole on two arms under the eaves, herbs and onions tied to it"""
    o = p + n * .34
    for e in (-1, 1): post(p + s * e * w * .42 - n * .02, p + s * e * w * .42 + n * .42, .06, .06, r); bm(p + s * e * w * .42 + n * .02 - V3(0, .3, 0), p + s * e * w * .42 + n * .3 - V3(0, .02, 0), .05, .05, r)
    tube('wood', [o + s * w / 2 + V3(0, .05, 0), o - s * w / 2 + V3(0, .05, 0)], .028, C_['timber2'], 7)
    for k, x in enumerate(np.arange(-w / 2 + .18, w / 2 - .1, .27)):
        q = o + s * x; c = [C_['moss2'], C_['leaf2'], C_['rope']][k % 3]
        if k % 4 == 3: [ball('soft', q - V3(0, .1 + .1 * j, 0) + s * .035 * (-1) ** j + n * .02 * (j % 3 - 1), .058, shade(C_['rust'] * 1.7, r, .12), j, .04, (8, 6)) for j in range(4)]; continue
        tube('soft', [q + V3(0, .02, 0), q - V3(0, .1, 0)], .02, C_['rope'], 5)
        for j in range(6): a = r.uniform(0, 6.28); d = V3(np.cos(a), 0, np.sin(a)); frond(q - V3(0, .06, 0), unit(V3(0, -1, 0) + d * .24), d, r.uniform(.3, .42), .055, shade(c, r, .18), d, r)
@on_wall
def pegs(p, n, s, r, hi, w=1.5):
    """a board with pegs, ropes and a block hung up out of the wet"""
    cbox('wood', p + n * .03, (w / 2, .09, .03), np.stack([s, V3(0, 1, 0), n], 1), wood(r), .012)
    for k, x in enumerate(np.linspace(-w / 2 + .2, w / 2 - .2, 4)):
        q = p + s * x + n * .05; tube('wood', [q, q + n * .13 + V3(0, .03, 0)], .022, C_['timber2'], 6); c = q + n * .09
        if k in (0, 2):
            for j in range(3): a = np.linspace(0, 2 * np.pi, 15)[:-1]; e = .2 - .015 * j; tube('soft', [c + n * (.025 * j - .02) + s * np.cos(b) * e * .72 - V3(0, e - .02 - np.sin(b) * e, 0) for b in a], .022, C_['rope'] * (1 - .1 * j), 5, closed=True)
        elif k == 1: wheel_(c - V3(0, .22, 0) + n * .02, n, .13, r, .06, 5, True); tube('metal', [c, c - V3(0, .1, 0)], .014, C_['iron'], 5)
        else: tube('metal', [c + V3(0, .02, 0), c - V3(0, .34, 0)], .016, C_['iron'], 5); tube('metal', [c - V3(0, .34, 0), c - V3(0, .42, 0) + s * .06, c - V3(0, .38, 0) + s * .13, c - V3(0, .3, 0) + s * .14], .018, C_['iron'], 6)
