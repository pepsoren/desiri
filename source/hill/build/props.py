"""The only way a prop gets onto the hill (PLACEMENT.md, B to F). Each says its job, the place of use it belongs to and why it is there, in words.
What breaks a rule is refused with the rule's name, and the build stops: move the thing, do not soften the rule."""
from landmarks import *; import inspect, os
JOBS = ('cover', 'landmark', 'dressing')
USES = {}                                                     # name -> (x, y, how far its things may lie, who works there and what for)
PLACED = []; LAMPS = []; HUNG = []; GREEN = []; REFUSED = []
class No(Exception): pass
def use(name, x, y, story, reach=4.): USES[name] = (x, y, reach, story)
# ---- what the rules measure against
def openings():
    """every door and window of the houses, as they were drawn: (what, middle on the wall x y, way out, width, bottom and top in plan heights)"""
    import houses, pickle; keep = os.environ.get('OPENINGS')
    if keep and os.path.exists(keep): return pickle.load(open(keep, 'rb'))
    out = []; was = dict(bag.__dict__); bag.__init__(); f0 = houses.door, houses.window
    def rec(f, k):
        def g(F, x, y, w, h, *a, **q): c = F.p(x, y, 0.); n = F.p(x, y, 1.) - c; z = c[1] + OFF; out.append((k, np.array([c[0], c[2]]), np.array([n[0], n[2]]), w, *((z, z + h) if k == 'door' else (z - h / 2, z + h / 2)))); return f(F, x, y, w, h, *a, **q)
        return g
    try: houses.door, houses.window = rec(houses.door, 'door'), rec(houses.window, 'window'); houses.dress()
    finally: houses.door, houses.window = f0; bag.__dict__.clear(); bag.__dict__.update(was)
    keep and pickle.dump(out, open(keep, 'wb')); return out
class Site:
    """the bare hill as the rules see it: ways, doors, stairs, walls. Made once, after the plan is built"""
    def __init__(s):
        # each with the heights it lies at: what is a storey higher or lower is not in its way
        s.doors = [(G.LineString([k['o'] - k['d'] * 1.5, k['i'] + k['d'] * 1.5]).buffer(k['w'] / 2 + .05, cap_style='flat'), min(k['z0'], k['z1']), max(k['z0'], k['z1'])) for k in DOORS]
        s.stairs = [(G.LineString([a - d * 1.2, b + d * 1.2]).buffer(w / 2, cap_style='flat'), *sorted((float(f(a[None])[0]), float(f(b[None])[0])))) for a, b, d, n, L, f, w, cr in STEPS]
        s.bridges = [(G.LineString([p - f.d * 1.5, q + f.d * 1.5]).buffer(w / 2, cap_style='flat'), *sorted((float(f(p[None])[0]), float(f(q[None])[0])))) for p, q, f, w in BRIDGES]
        s.open = [(k, G.LineString([c - n * .3, c + n * (1.3 if k == 'door' else .6)]).buffer(w / 2 + .1, cap_style='flat'), z0, z1) for k, c, n, w, z0, z1 in openings()]
        # the open arches of the houses one walks through
        for h in H:
            for n, u, w, z, up, rise in h.open: g_ = -1 if n == 'front' else 1; c = h.w([[u, g_ * h.D / 2]])[0]; v = h.R @ np.array([0, g_ * 1.]); s.open.append(('door', G.LineString([c - v * 1.3, c + v * 1.5]).buffer(w / 2 + .1, cap_style='flat'), z, z + up + rise))
        s.ways = shapely.unary_union([G.LineString(f.p).buffer(3.0) for f in (RA, RB)])
        s.w = [w for w in P.walls]; s.seg = np.array([[w['p'][0], w['p'][1]] for w in s.w]); s.lo = np.array([w['lo'].min() for w in s.w]); s.hi = np.array([w['hi'].min() for w in s.w]); s.tree = shapely.STRtree([G.LineString(q) for q in s.seg])
        s.solid_ = [(G.Point(x, y).buffer(.62), .5) for x, y in PILLARS] + [(A.rotate(G.box(x - W / 2, y - D / 2, x + W / 2, y + D / 2), g, origin=(x, y)), h) for x, y, W, D, g, h in HEDGE] + [(G.Point(x, y).buffer(.33), 3.) for x, y, *_ in TREES]
    ROUND = [(G.Point(x, 24.4).buffer(.48), 3.) for x in (-32.2, -28.4)]      # the pillars of the Undercroft
    @property
    def solid(s): return s.ROUND if LEVEL else s.solid_
    def shut(s, poly, z0, z1):
        """what of a house it would stand or hang in front of"""
        return next((k for k, g, a, b in s.open if g.intersects(poly) and z0 < b and z1 > a), None)
    def hits(s, l, poly, z): return any(g.intersects(poly) and a - 1.6 < z < b + 1.6 for g, a, b in l)
    def walls(s, poly, z, reach, up=.5):
        """walls within reach that rise at least `up` over floor z: (distance, index)"""
        i = s.tree.query(poly, predicate='dwithin', distance=reach); i = [k for k in i if s.lo[k] < z + .35 and s.hi[k] > z + up]; return sorted((s.tree.geometries[k].distance(poly), int(k)) for k in i)
LEVEL = []
class below:
    """with below(h): what is placed stands on the highest floor under plan height h: in a room inside the hill"""
    def __init__(s, h): s.h = h
    def __enter__(s): LEVEL.append(s.h)
    def __exit__(s, *_): LEVEL.pop()
def bare(x, y):
    if not LEVEL: return P.bare(x, y)
    h = P.height(x, y, under=LEVEL[-1]); return None if h is None or h < LEVEL[-1] - 4.6 or P.within(x, y, h + .3) else h
_site = []
def site():
    if not _site: _site.append(Site())
    return _site[0]
class Seat:
    """where a prop stands: u along its wall, v away from the wall, z up from the floor it stands on; leans with the ground"""
    def __init__(s, x, y, turn, z, lean): s.x, s.y, s.z = x, y, z; a = np.radians(turn); s.U2 = np.array([np.cos(a), np.sin(a)]); s.V2 = np.array([-s.U2[1], s.U2[0]]); s.lean = lean
    def __call__(s, u, v, h=0.): q = s.U2 * u + s.V2 * v; return np.array([s.x + q[0], Y(s.z) + h + s.lean @ q, s.y + q[1]])
    def ax(s):
        U = unit(np.array([s.U2[0], s.lean @ s.U2, s.U2[1]])); V = np.array([s.V2[0], s.lean @ s.V2, s.V2[1]]); W = unit(np.cross(V, U)); return np.stack([U, W, np.cross(U, W)], 1)
def _foot(x, y, turn, w, d, round_=False): return G.Point(x, y).buffer(w / 2, quad_segs=5) if round_ else A.rotate(G.box(x - w / 2, y - d / 2, x + w / 2, y + d / 2), turn, origin=(x, y))
KINDS = {}
def kind(w, d, h, body=None, round_=False, flat=False, wall=False):
    """a kind of prop: how wide, how deep, how high. body: whether it can be touched (from half a metre up it must be). wall: it hangs on or leans at a wall. flat: may lie in a way, being no higher than a finger"""
    def deco(f): KINDS[f.__name__] = dict(f=f, w=w, d=d, h=h, body=h >= .5 if body is None else body, round=round_, flat=flat, wall=wall); return f
    return deco
def refuse(rule, text): raise No(f'{rule}: {text}')
def place(what, at, turn, job, use_, why, group, on=None, scale=1., gap_ok=None, **k):
    """at: plan x, y of its middle. turn: degrees. use_: a name from USES. group: the cluster it is part of. on: what it stands on (another prop placed before)"""
    K = KINDS[what]; w, d, h = K['w'] * scale, K['d'] * scale, K['h'] * scale; x, y = at; s = site(); tag = f"{what} at ({x:.1f}, {y:.1f})"
    try:
        # B: a job and a reason
        if job not in JOBS: refuse('B', f'"{job}" is no job')
        if len(why.split()) < 5: refuse('C', 'the reason must be a sentence')
        if use_ not in USES: refuse('C2', f'no place of use called "{use_}"')
        ux, uy, reach, _ = USES[use_]
        if np.hypot(x - ux, y - uy) > reach: refuse('C2', f'{np.hypot(x - ux, y - uy):.1f} m from "{use_}": it does not belong there')
        foot = _foot(x, y, turn, w, d, K['round'])
        # it rests on one floor
        if on is None:
            q = np.array([(x, y)] + list(foot.buffer(-.02).exterior.coords)); z = [bare(*p) for p in q]
            if any(v is None for v in z): refuse('C5', 'part of it stands in a wall or on nothing')
            z = np.array(z); M = np.c_[q - [x, y], np.ones(len(q))]; fit = np.linalg.lstsq(M, z, rcond=None)[0]; off = np.abs(z - M @ fit).max(); tilt = np.degrees(np.arctan(np.hypot(*fit[:2])))
            if off > .045 and not K['wall']: refuse('C5', f'the floor under it is uneven by {off * 100:.0f} cm')
            if K['wall']: fit = np.array([0, 0, z.min()]); off = tilt = 0      # what hangs on a wall or leans at it hangs straight, whatever the ground does
            if tilt > (15 if h < .5 else 9): refuse('C5', f'the floor slopes {tilt:.0f} degrees')
            z0, lean = float(fit[2]), fit[:2]
        else:
            b = PLACED[on] if isinstance(on, int) else on
            if not b['foot'].buffer(.03).contains(foot) and foot.intersection(b['foot']).area < .7 * foot.area: refuse('C5', f"it hangs over the {b['what']} it stands on")
            z0, lean = b['z'] + b['h'], b['lean']
        # D: the ways stay bare
        if not K['flat'] and on is None:
            if foot.intersects(s.ways): refuse('D1', f"{min(RA.at(p)[1][0] for p in foot.exterior.coords):.1f} / {min(RB.at(p)[1][0] for p in foot.exterior.coords):.1f} m from the middle of a cart route; 3.0 stay bare")
            if s.hits(s.doors, foot, z0): refuse('D1', 'within 1.5 m of a door')
            if s.hits(s.stairs, foot, z0): refuse('D2', 'at the foot or head of stairs')
            if s.hits(s.bridges, foot, z0): refuse('D2', 'at the end of a bridge')
        o = s.shut(foot, z0 + .02, z0 + h - .03)
        if o: refuse('D1', f'it stands in front of a house\'s {o}')
        if any(foot.distance(G.Point(*q[:2])) < .95 for q in SPAWNS): refuse('R13', 'where somebody comes back to life')
        near = s.walls(foot, z0, 1.6)
        rest = [p for p in PLACED if abs(p['z'] - z0) < 1.5 and p is not on and p.get('room') == (LEVEL[-1] if LEVEL else None)]      # what stands in a room is not near what stands outside
        # B: the right size for its job
        if job == 'cover':
            if not (h >= 2.2 or 1.1 <= h <= 1.3 and 1.5 <= max(w, d) <= 3): refuse('B', f'cover is 1.1 to 1.3 high and 1.5 to 3 wide, or over 2.2: this is {h:.2f} by {max(w, d):.2f}')
            c = [p for p in PLACED if p['job'] == 'cover' and p['foot'].distance(foot) < 6]
            if c: refuse('R9', f"{c[0]['foot'].distance(foot):.1f} m from the next cover; 6 to 12")
        if job == 'dressing' and h >= .5 and on is None:
            by = [q for q, _ in near if q < .3] + [p['foot'].distance(foot) for p in rest if p['h'] >= h * .8 and p['foot'].distance(foot) < .12 and p['group'] == group] + [q.distance(foot) for q, _ in s.solid if q.distance(foot) < .3]
            if not by: refuse('B', f'{h:.2f} m high and by itself on open floor: it must stand against a wall or cover')
        if job == 'landmark' and any(p['job'] == 'landmark' and p['foot'].distance(foot) < 25 for p in PLACED): refuse('B', 'two landmarks in one area')
        # A6: a body fits past it, or nothing does
        if K['body'] and on is None:
            for q, i in near:
                if .16 < q < 1.55 and near[0][0] > .3: refuse('A6', f'a slot of {q:.2f} m between it and a wall')
            for p in rest:
                q = p['foot'].distance(foot)
                if p['body'] and p['on'] is None and .12 < q < 1.55 and not (p['group'] == group and gap_ok): refuse('A6', f"a slot of {q:.2f} m between it and the {p['what']}")
        # C5: nothing through anything
        for p in rest:
            if (p['z'] < z0 + h - .02 and z0 < p['z'] + p['h'] - .02) and foot.buffer(-.025).intersects(p['foot'].buffer(-.025)) and foot.buffer(-.025).intersection(p['foot'].buffer(-.025)).area > .0008: refuse('C5', f"it stands in the {p['what']} at ({p['at'][0]:.1f}, {p['at'][1]:.1f})")
        for q, _ in s.solid:
            if q.buffer(-.03).intersects(foot): refuse('C5', 'it stands in a hedge, a pillar or a trunk')
        # C3, C6: clusters, and room between them
        for p in rest:
            if p['group'] != group and p['foot'].distance(foot) < 5 - 1e-6 and not K['flat']: refuse('C3', f"{p['foot'].distance(foot):.1f} m from the cluster \"{p['group']}\"; at least 5")
        if K['wall']:
            e = np.array([np.cos(np.radians(turn)), np.sin(np.radians(turn))])
            for f in (-.5, 0, .5):
                m = np.array(at) + e * w * f; m_ = s.walls(G.Point(*m), z0, d / 2 + .16, min(h * .8, 1.6))
                if not m_: refuse('C1', f"the wall it leans on ends before it does, {f * w:+.2f} m from its middle")
        if K['wall'] and (not near or near[0][0] > .12): refuse('C1', f"it leans on a wall, and the next is {near[0][0] if near else 9:.2f} m off")
    except No as e: raise No(f'{tag} refused. {e}') from None
    me = dict(room=LEVEL[-1] if LEVEL else None, what=what, at=(x, y), turn=turn, job=job, use=use_, why=why, group=group, foot=foot, z=z0, h=h, lean=lean, body=K['body'], on=None if on is None else True, w=w, d=d); PLACED.append(me)
    r = rng('prop', what, x, y); t = Seat(x, y, turn, z0, lean)
    if scale != 1.: k['s'] = scale
    n = len(bag.solid); K['f'](t, r, **k); assert (len(bag.solid) > n) == K['body'], f'{tag}: its body does not fit the rule'
    return me
def row(wall_at, things, job, use_, group, gap=.06, along=0., start=None):
    """things side by side at the foot of one wall, from left to right as one faces it: (what, why[, how far from the wall, turn, more]). Nothing of it is nearer to the next than a hand"""
    out = []; at = None; end = 0.
    for what, why, *m in things:
        off, tw, k = (list(m) + [0., 0., {}][len(m):])[:3]; K = KINDS[what]; w = K['w'] * k.get('scale', 1.); d = K['d'] * k.get('scale', 1.); o = max(.0 if K['wall'] else .06, off) + (.05 if K['round'] else 0)
        if at is None: at, turn = against(wall_at, along + w / 2, d, o, w) if start is None else against(wall_at, start + w / 2, d, o, w, ahead=True)      # start: how far on along the row, from the point given, its first thing begins
        else:                                                 # on along the wall, round its bends
            e = np.array([np.cos(np.radians(turn)), np.sin(np.radians(turn))]); v = np.array([-e[1], e[0]]); at, turn = against(at_ + e * (end + gap + w / 2) + v * .1, 0., d, o, w)
        e = np.array([np.cos(np.radians(turn)), np.sin(np.radians(turn))]); v = np.array([-e[1], e[0]]); at_ = np.array(at) + v * (.2 - d / 2 - o + .2); end = w / 2 + abs(tw) * .012; out.append(place(what, at, turn + tw, job, use_, why, group, gap_ok=True, **k))
    return out
def against(wall_at, along=0., deep=.5, off=.075, wide=0., ahead=False):
    """a place at the foot of the wall nearest to a point: gives (x, y), turn. deep, wide: the prop's size; along: metres along the wall.
    On a bent wall it turns with the bend and stands off till its corners are clear"""
    p = np.asarray(wall_at, float); z = bare(*p); s = site(); z is None and refuse('C1', f'{wall_at} lies in a wall'); near = lambda m: s.walls(G.Point(*m), z, 4., 1.); q = near(p); q or refuse('C1', f'no wall near {wall_at}')
    a, b = s.seg[q[0][1]]; n = s.w[q[0][1]]['n']; e = unit(b - a); along = along * np.sign(e @ [n[1], -n[0]]) if ahead else along; m = a + e * ((p - a) @ e + along); e = np.array([n[1], -n[0]]); n = np.array(n, float)
    if wide:
        c = []
        for f in (-.5, .5):
            m_ = m + e * wide * f + n * .3; k = next((k for d, k in near(m_) if s.w[k]['n'] @ n > .6), None)
            if k is None: break
            a, b = s.seg[k]; c.append(a + (b - a) * np.clip((m_ - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1))
        if len(c) == 2 and np.hypot(*(c[1] - c[0])) > .5 * wide: e = unit(c[1] - c[0]); n = np.array([-e[1], e[0]]) * np.sign(np.array([-e[1], e[0]]) @ n); m = (c[0] + c[1]) / 2
        g = np.degrees(np.arctan2(e[1], e[0]))
        while off < .4 and any(bare(*(m + n * (off + deep * v) + e * wide * u)) is None for u in (-.5, -.25, 0, .25, .5) for v in (0, .5, 1)): off += .02
    c = m + n * (deep / 2 + off); return (float(c[0]), float(c[1])), float(np.degrees(np.arctan2(e[1], e[0])))
def seg_at(p, z, reach=4., up=1.):
    """the wall's face nearest to a point: the point on it and the way out of it"""
    if z is None: raise No(f'({p[0]:.1f}, {p[1]:.1f}) lies in a wall')
    s = site(); q = s.walls(G.Point(*p), z, reach, up)
    if not q: return None
    a, b = s.seg[q[0][1]]; n = s.w[q[0][1]]['n']; e = b - a; t = np.clip((np.asarray(p, float) - a) @ e / (e @ e), 0, 1); return a + e * t, n, float(s.hi[q[0][1]])
# ---- F: lamps
MARKS = ('door', 'stairs', 'fork', 'bridge end', 'tunnel mouth')
def lamp_for(marks, thing, at, why, up=2.75):
    """marks: what sort of thing it marks; thing: where that is; at: a point by the wall it hangs on"""
    tag = f'lamp at ({at[0]:.1f}, {at[1]:.1f})'; z = bare(*at)
    try:
        if marks not in MARKS: refuse('F1', f'a lamp marks one of {MARKS}')
        if np.hypot(at[0] - thing[0], at[1] - thing[1]) > 3.2: refuse('F1', 'too far from what it marks')
        if len(why.split()) < 5: refuse('F1', 'the reason must be a sentence')
        if not 2.6 <= up <= 3.0: refuse('F2', '2.6 to 3.0 m over the floor')
        for q in bag.lamps + [l['p'] for l in LAMPS]:
            if np.hypot(q[0] - at[0], q[2] - at[1]) < 9.5 and abs(q[1] - Y(z + up)) < 2.2: refuse('F3', f'{np.hypot(q[0] - at[0], q[2] - at[1]):.1f} m from the lamp at ({q[0]:.1f}, {q[2]:.1f}); 10 to 18')
        g = seg_at(at, z, 4., up + .5)
        if g is None: refuse('F2', 'no wall high enough within 4 m for its bracket')
    except No as e: raise No(f'{tag} refused. {e}') from None
    p, n, _ = g; bracket(V3(p[0], Y(z + up), p[1]), V3(n[0], 0, n[1]), rng('lamp', *at)); LAMPS.append(dict(p=bag.lamps[-1], marks=marks, why=why)); return bag.lamps[-1]
def lamp_post(marks, thing, at, to, why, up=2.8):
    """only where no wall is high enough: a post set against the end of a parapet or a rail, never out on the floor. to: the point its arm reaches towards"""
    tag = f'lamp post at ({at[0]:.1f}, {at[1]:.1f})'; z = bare(*at); s = site(); pt = G.Point(*at)
    try:
        if z is None: refuse('C5', 'it stands in a wall')
        if marks not in MARKS: refuse('F1', f'a lamp marks one of {MARKS}')
        if np.hypot(at[0] - thing[0], at[1] - thing[1]) > 3.2: refuse('F1', 'too far from what it marks')
        if len(why.split()) < 5: refuse('F1', 'the reason must be a sentence')
        g = seg_at(at, z, 4., up + .5)
        if g is not None: refuse('F2', 'there is a wall for a bracket within 4 m')
        w = s.walls(pt, z, 1.7, .8)
        if not w or w[0][0] > .24: refuse('F2', f'it stands {w[0][0] if w else 9:.2f} m off the nearest wall: free on the floor')
        for q in bag.lamps + [l['p'] for l in LAMPS]:
            if np.hypot(q[0] - at[0], q[2] - at[1]) < 9.5 and abs(q[1] - Y(z + up)) < 2.2: refuse('F3', f'{np.hypot(q[0] - at[0], q[2] - at[1]):.1f} m from the lamp at ({q[0]:.1f}, {q[2]:.1f}); 10 to 18')
        for l, n in ((s.doors, 'door'), (s.stairs, 'stairs'), (s.bridges, 'bridge')):
            if s.hits(l, pt.buffer(.1), z): refuse('D1', f'it stands in the way of the {n}')
        if pt.distance(s.ways) == 0: refuse('D1', 'in a cart route')
    except No as e: raise No(f'{tag} refused. {e}') from None
    r = rng('post', *at); d = unit(np.array(to, float) - at); D3 = V3(d[0], 0, d[1]); b = V3(at[0], Y(z), at[1]); top = b + V3(0, up + .55, 0); post(b - V3(0, .15, 0), top, .17, .17, r); cbox('stone', b + V3(0, .05, 0), (.17, .13, .17), np.stack([D3, V3(0, 1, 0), V3(-d[1], 0, d[0])], 1), shade(SP[0], r), .03, .004, 0, r)
    post(top - V3(0, .12, 0) - D3 * .12, top - V3(0, .12, 0) + D3 * .72, .1, .12, r); bm(top - V3(0, .62, 0), top - V3(0, .16, 0) + D3 * .46, .08, .08, r); tube('metal', [top - V3(0, .16, 0) + D3 * .58, b + D3 * .58 + V3(0, up + .28, 0)], .012, C_['iron'], 5); lamp(b + D3 * .58 + V3(0, up, 0), r); box_body(b + V3(0, up / 2 + .3, 0), (.11, up / 2 + .3, .11), np.stack([D3, V3(0, 1, 0), V3(-d[1], 0, d[0])], 1))
    ROOM.append((*at, 0, .8, .8, z - OFF + up - .3, z - OFF + up + .5)); LAMPS.append(dict(p=bag.lamps[-1], marks=marks, why=why)); return bag.lamps[-1]
# ---- what hangs overhead
def hang(what, a, b, why, sag=.4, **k):
    """a, b: (x, y, plan height), both in masonry or timber. Nothing of it lower than 2.7 m over any floor"""
    a, b = np.asarray(a, float), np.asarray(b, float); tag = f'{what} from ({a[0]:.1f}, {a[1]:.1f}) to ({b[0]:.1f}, {b[1]:.1f})'; low = k.pop('drop', 0.)
    try:
        if len(why.split()) < 5: refuse('C', 'the reason must be a sentence')
        for e, o in ((a, b), (b, a)):
            d = unit((o - e)[:2])
            if not k.get('free') and not any(P.within(*(e[:2] - d * t), e[2]) for t in (.0, .1, .2)): refuse('C5', f'its end at ({e[0]:.1f}, {e[1]:.1f}, {e[2]:.1f}) is held by nothing')
        for t in np.linspace(.05, .95, 19):
            q = a + (b - a) * t; f = P.height(q[0], q[1], under=q[2] - .1); z = q[2] - 4 * sag * t * (1 - t) - low
            if f is not None and z - f < 2.7: refuse('D4', f'only {z - f:.2f} m over the floor at ({q[0]:.1f}, {q[1]:.1f})')
    except No as e: raise No(f'{tag} refused. {e}') from None
    k.pop('free', None); HUNG.append(dict(what=what, a=a, b=b, why=why)); OVER[what](V3(a[0], Y(a[2]), a[1]), V3(b[0], Y(b[2]), b[1]), sag, rng('hang', *a), **k)
OVER = {}
def over(f): OVER[f.__name__] = f; return f
# ---- E: green
def grow(what, at, why, s=1., col='leaf2'):
    """a bush or a tuft, at the foot of a wall, a rock or a tree"""
    x, y = at; tag = f'{what} at ({x:.1f}, {y:.1f})'; z = bare(x, y); si = site(); pt = G.Point(x, y); rad = dict(tuft=.18, bush=.42)[what] * s
    try:
        if z is None: refuse('E1', 'it grows in a wall')
        if len(why.split()) < 4: refuse('E1', 'the reason must be a sentence')
        w = si.walls(pt, z, .75 if what == 'bush' else .5); t = [q for q, _ in si.solid if q.distance(pt) < .9]
        if not w and not t: refuse('E1', 'alone on open ground')
        f = pt.buffer(rad)
        for n, q in (('a cart route', [(si.ways, -99, 99)]), ('a door', si.doors), ('stairs', si.stairs), ('a bridge', si.bridges)):
            if si.hits(q, f, z): refuse('D1', f'in the way of {n}')
        if what == 'bush' and .85 * s > .9: refuse('E2', 'a bush is lower than 0.9 m')
        if any(p['foot'].intersects(f.buffer(-.1)) for p in PLACED if abs(p['z'] - z) < 1): refuse('C5', 'it grows through a prop')
    except No as e: raise No(f'{tag} refused. {e}') from None
    GREEN.append((what, x, y)); r = rng('grow', x, y)
    if what == 'tuft': grass_(V3(x, Y(z), y), r, s, col)
    else: bush_(V3(x, Y(z), y), r, s, col)
def grass_(p, r, s, col):
    """long soft blades bending out from one root"""
    for k in range(int(9 * s) + 3):
        a = r.uniform(0, 6.28); l = .36 * s * r.uniform(.6, 1.15); o = V3(np.cos(a), 0, np.sin(a)); b = p + o * r.uniform(.01, .09) * s - V3(0, .03, 0); w = V3(-o[2], 0, o[0]) * .028; t = np.linspace(0, 1, 4); c = shade(C_[col], r, .16); V = np.concatenate([[b + o * l * .55 * q ** 1.7 + V3(0, l * (q - .22 * q * q), 0) + w * e * (1 - q * .96) for e in (-1, 1)] for q in t]); i = np.arange(3)[:, None] * 2; F = np.concatenate([i + [0, 1, 3], i + [0, 3, 2]]); bag.add('leaf', V, np.tile(unit(V3(0, 1, 0) - o * .3), (8, 1)), np.repeat([c * g for g in (.5, .85, 1.1, 1.4)], 2, 0), np.r_[F, F[:, ::-1]], False)
def bush_(p, r, s, col):
    """a round low bush of leaves that lie over one another, no body: one walks through it"""
    e = V3(.40, .36, .40) * s; c = p + V3(0, e[1] * .62, 0); ball('leaf', c, e[0] * .92, C_['leaf'] * .5, int(r.integers(1e6)), .05, (12, 7), (1, .88, 1)); m = 34
    for i in range(m):                                        # evenly over its dome, from above down
        z = 1 - 1.45 * (i + .5) / m; a = i * 2.39996 + r.normal() * .1; q = np.sqrt(1 - z * z); n = V3(q * np.cos(a), z, q * np.sin(a)); clump(c + n * e, unit(n / e), r, r.uniform(.75, 1.) * s, 6, 1.35)
def climb(at, w, l, why, top=None, col='leaf2'):
    """ivy from a wall's upper edge, none of it lower than 2.7 m over the floor in front"""
    z = bare(*at); g = seg_at(at, z, 4., 2.9); tag = f'ivy at ({at[0]:.1f}, {at[1]:.1f})'
    if g is None: raise No(f'{tag} refused. E: no wall of 2.9 m and more here')
    p, n, hi = g; hi = top or hi; l = min(l, hi - z - 2.72)
    if l < .25: raise No(f'{tag} refused. D4: the wall is too low, it would hang in the way')
    if len(why.split()) < 4: raise No(f'{tag} refused. C: the reason must be a sentence')
    ivy(V3(p[0], Y(hi) + .03, p[1]), V3(n[0], 0, n[1]), w, l, rng('ivy', *at), col); GREEN.append(('ivy', *p))
# ---- E1 to C6, over everything at once
def review(log=print):
    """what only shows when all of them stand: like clusters in sight of each other, lonely things, how much floor they cover"""
    groups = {}
    for p in PLACED: groups.setdefault(p['group'], []).append(p)
    bad = []
    for g, l in groups.items():
        if len(l) < 3 and not any(p['job'] != 'dressing' for p in l): bad.append(f'C3: "{g}" is no cluster, only {len(l)} thing(s)')
    k = {g: (sorted(p['what'] for p in l), np.mean([p['at'] for p in l], 0)) for g, l in groups.items()}
    for a in k:
        for b in k:
            if a < b and k[a][0] == k[b][0] and np.hypot(*(k[a][1] - k[b][1])) < 40: bad.append(f'C6: "{a}" and "{b}" are the same cluster twice')
    log('props', len(PLACED), 'in', len(groups), 'clusters; lamps', len(LAMPS), '; overhead', len(HUNG), '; green', len(GREEN), '; floor covered', round(sum(p['foot'].area for p in PLACED if p['on'] is None), 1), 'm2'); assert not bad, '\n'.join(bad)
ROOM = []      # what thin things overhead take up
def boxes():
    """for the ground's test: where props stand, how high, and whether they have a body: middle, turn, half width, half depth, foot, top, body"""
    return [[round(float(v), 3) for v in (*p['at'], p['turn'], p['w'] / 2, p['d'] / 2, p['z'] - OFF, p['z'] - OFF + p['h'])] + [bool(p['body'])] for p in PLACED] + [[round(float(v), 3) for v in q] + [False] for q in ROOM]
def listing(path):
    json.dump([dict(what=p['what'], at=[round(float(v), 2) for v in p['at']], floor=round(p['z'], 2), size=[round(p['w'], 2), round(p['d'], 2), round(p['h'], 2)], job=p['job'], use=p['use'], who=USES[p['use']][3], why=p['why'], cluster=p['group'], body=p['body']) for p in PLACED] + [dict(what='lamp', at=[round(l['p'][0], 2), round(l['p'][2], 2)], marks=l['marks'], why=l['why']) for l in LAMPS] + [dict(what=h['what'], a=[round(float(v), 2) for v in h['a']], b=[round(float(v), 2) for v in h['b']], why=h['why']) for h in HUNG], open(path, 'w'), indent=1)
