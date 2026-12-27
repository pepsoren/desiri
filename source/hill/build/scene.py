"""What stands on the hill and why. Every line goes through props.py, which refuses what breaks a rule."""
from things3 import *; from landmarks import dress as marks
import os
SOFT = bool(os.environ.get('SOFT')); BAD = []
def soft(f):
    """SOFT=1: say all that is refused instead of stopping at the first"""
    def g(*a, **k):
        try: return f(*a, **k)
        except (No, AssertionError) as e:
            if not SOFT: raise
            BAD.append(str(e))
    return g
place_, lamp_, hang_, grow_, climb_, fix_, pergola_, post_ = (soft(f) for f in (place, lamp_for, hang, grow, climb, fix, pergola, lamp_post))
def row_(*a, **k):
    if not SOFT: return row(*a, **k)
    return soft(row)(*a, **k) or [dict(PLACED[-1])] * 9
def green(pts, why, what='tuft', s=1.):
    for p in pts: grow_(what, p[:2], why, p[2] if len(p) > 2 else s)
@soft
def feet(p, off, why, what='tuft', col='leaf2'):
    """green at the foot of the wall nearest to p: off = metres along it and how big each one is"""
    for a, z in off: q, _ = against(p, a, .1, .12 if what == 'tuft' else .3); grow_(what, q, why, z, col)
def by(o, turn, u, v): a = np.radians(turn); return o[0] + u * np.cos(a) - v * np.sin(a), o[1] + u * np.sin(a) + v * np.cos(a)
H1, H2, H3, H4 = HEDGE      # two in the town's garden, two on the garden hill
# ---- the gorge: the low road, where the hill is cut open. Masons keep its walls up, miners go in and out of it, carts have broken down in it
def gorge():
    use('undercroft gate', -35.6, 20.2, 'miners who go into the Undercroft fetch their tools here and leave them here', 4.2)
    use('mason at the high buttress', -18.6, 15.2, 'a mason who sets new stones in the gorge wall', 5.5)
    use('broken cart', -42.6, 11.2, 'carters who mend a wheel where the road is flat enough', 4.5)
    use('bridge repair', -29.6, 7.2, 'carpenters who change the boards of the two bridges', 4.)
    r = 'undercroft gate'
    c = row_((-35.2, 20.2), [('rack', 'picks and shovels hang by the gate, one takes them going in'), ('barrel', 'drinking water for the shift stands beside the tools', .02)], 'dressing', r, 'tools at the gate', along=-1.2)
    place_('bucket', c[1]['at'], 20, 'dressing', r, 'the bucket one drinks from stands on the barrel', 'tools at the gate', on=c[1])
    q, a_ = against((-34.2, 20.0), -.1, .46, .1, .62); place_('sack', q, a_ + 8, 'dressing', r, 'a sack of wedges for the props, by the tools', 'tools at the gate', gap_ok=True)
    r = 'broken cart'
    row_((-44.4, 12.), [('crate', 'the load was taken off and stands by the wall', .04, 4), ('wheel', 'the mended wheel leans at the wall till it goes on'), ('axle', 'the axle lies on blocks in front of its wheel', .1, -5), ('grease', 'the grease pot stands where the axle gets its wheel', .12)], 'dressing', r, 'the broken cart', along=-.4)
    r = 'mason at the high buttress'
    row_((-18.8, 15.6), [('ladder', 'the ladder leans where the top course is being set'), ('cutstone', 'new stones lie under the place they go to', .02, 3), ('cutstone', 'the second of them, still to be lifted', .06, -6), ('mortar', 'the mortar stands within reach of the stones', .1), ('coil', 'the rope that lifts the stones lies by them', .06)], 'dressing', r, 'the mason', along=-1.6)
    r = 'bridge repair'
    row_((-29.4, 7.4), [('planks', 'new boards lean under the bridge they are for'), ('coil', 'the rope they are pulled up with lies by the boards', .06), ('sack', 'the sack of pegs stands by the boards', .05)], 'dressing', r, 'boards for the bridge', along=-1.)
    post_('bridge end', (-27.4, 18.9), (-26.12, 19.35), (-27.4, 19.9), 'it shows where the east bridge starts on the garden hill'); post_('bridge end', (-23., 4.5), (-24.68, 4.55), (-23.4, 3.6), 'it shows where the east bridge starts by the dome'); post_('bridge end', (-32.8, 6.6), (-34.3, 6.4), (-32.8, 5.8), 'it shows where the west bridge starts by the ring')
    fix_('ring_chain', (-37.4, 20.7), 3., 'carts were held on this chain while they were unloaded')
    fix_('ring_chain', (-43.6, 20.6), 3., 'the second ring for the carts, at the road\'s flat end')
    fix_('pulley', (-42.6, 20.4), 3.2, 'loads go up from the road to the yard above', drop=1.2)
    fix_('pegs', (-30.4, 7.4), 2.95, 'the ropes and blocks for the bridges hang here out of the wet')
    fix_('sign', (-33.3, 19.6), 2.95, 'the board says that this is the way into the Undercroft')
    for p in ((-39.8, 10.9), (-44.4, 12.3), (-21.8, 16.6), (-20.4, 4.6), (-27.8, 7.2)): fix_('anchor', p, 2.75, 'an iron tie holds the old gorge wall together here')
    for p, w, l, why in (((-26.9, 7.2), 2.2, 2.4, 'the terrace\'s ivy has come over the wall'), ((-31.2, 7.4), 1.4, 1.6, 'it follows the wall\'s wet seam beside the bridge'), ((-41.4, 11.), 2.8, 2.2, 'ivy over the sunny wall by the road\'s end'), ((-45.4, 12.4), 1.5, 1.2, 'the same ivy round the corner of the wall'), ((-23.6, 16.6), 2.6, 1.9, 'the hedge garden above hangs over here'), ((-34.6, 19.8), 1.8, 2., 'ivy above the tools at the gate')): climb_(p, w, l, why)
    fix_('roots', (-20.2, 16.), 2.8, 'roots of the tree on the garden hill come through the wall', w=2., l=.6); fix_('roots', (-36.6, 20.2), 3., 'roots of the old tree above the gate', w=1.8, l=2.); fix_('roots', (-29.2, 7.4), 3., 'roots of what grows on the terrace', w=1.4, l=1.6)
    feet((-26.4, 7.4), [(-.3, 1.1), (.3, .8)], 'it grows where the buttress keeps the rain'); feet((-46., 12.), [(0, 1.2), (-.5, .8), (.6, .9)], 'grass at the foot of the wall\'s end'); feet((-36.2, 9.6), [(0, 1.2), (.4, .8)], 'in the corner behind the buttress'); feet((-24.8, 17.6), [(0, 1.), (.5, .7), (-.6, .9)], 'where the wall drips'); feet((-31.4, 7.3), [(0, .9), (.5, 1.1)], 'at the foot of the wall by the west bridge'); feet((-15.2, 5.), [(0, 1.), (.6, .8)], 'at the foot of the ring\'s wall')
# ---- the garden hill: hedges and a walk between them, high over the gorge. Somebody still looks after it
def garden_hill():
    use('hedge walk', -26., 23.1, 'the gardener, and whoever sits under the vine', 6.)
    use('beehives', -34.6, 29.6, 'the keeper of the bees that work the hedges and the vine', 3.)
    use('seat over the gorge', -23.4, 19., 'who has climbed up here and wants to see the carts go by', 3.)
    pergola_((-26., 23.1), -14, 7.32, 3.1, 'hedge walk', 'a vine on posts makes the walk between the hedges the hill\'s one landmark')
    c = H4[:2]; place_('sack', by(c, -14, -1.15, .84), -6, 'dressing', 'hedge walk', 'the cuttings of the hedge are carried off in this sack', 'pergola'); place_('basket', by(c, -14, -.35, .86), -10, 'dressing', 'hedge walk', 'the basket for the cuttings stands beside the barrow', 'pergola', of='none'); place_('bucket', by(c, -14, .15, .8), 0, 'dressing', 'hedge walk', 'water for the roots of the hedge', 'pergola')
    row_((-24.8, 19.6), [('pot', 'a pot at the end of the bench', .06), ('bench', 'the bench stands with its back to the drop and looks at the vine', .02), ('pot', 'and one at its other end', .06, 0, dict(scale=.85, col='warm'))], 'dressing', 'seat over the gorge', 'pergola', along=-1.22)
    row_((-33.2, 29.6), [('pot', 'thyme for the bees stands by their bench', .08), ('skeps', 'the beehives stand with their backs to the rim wall, out of the wind'), ('pot', 'more of it on the other side', .08, 0, dict(scale=.85))], 'dressing', 'beehives', 'the beehives', along=-1.2)
    for u, v in ((-3.35, -.8), (-1.2, -.75), (2.3, -.75), (3.4, .7)): grow_('tuft', by(H3[:2], -14, u, v), 'long grass where the shears do not reach', .9)
    for u, v in ((-2.7, .72), (1.6, .74), (2.2, .72)): grow_('tuft', by(H4[:2], -14, u, v), 'long grass where the shears do not reach', 1.)
    for p in ((-20.45, 24.4), (-19.8, 25.05), (-33.95, 26.4), (-33.3, 26.95)): grow_('tuft', p, 'round the foot of the tree', 1.1)
    grow_('bush', (-19.7, 24.2), 'it stands at the foot of the tree', .9)
    feet((-20.2, 18.), [(0, 1.1), (.5, .8)], 'in the corner of the parapet'); feet((-31.2, 20.6), [(0, .9), (.45, 1.1)], 'at the foot of the parapet')
# ---- the garden behind the houses: beds, a cellar, what the kitchen throws out and hangs up
def garden():
    use('kitchen beds', -40.2, -9.6, 'the cook of the three houses, who lives from these beds', 6.5)
    use('cellar', -40.2, -16.2, 'the cook who carries barrels down into the cellar', 3.5)
    use('back of the east house', -29.6, -18., 'who lives in the east house, and cooks with wood', 4.)
    use('washing place', -43.4, -10.2, 'whoever washes, with the well a few steps away', 4.5)
    for k, (u, of) in enumerate(((-1.35, 'heads'), (1.2, 'beans'))): place_('bed', by(H2[:2], 14, u, 1.12), 14, 'dressing', 'kitchen beds', ('cabbages on the sunny side of the hedge', 'beans on sticks next to them in the sun')[k], 'kitchen beds', of=of)
    place_('tray', by(H2[:2], 14, 2.75, .86), 20, 'dressing', 'kitchen beds', 'the box the cabbages are carried in', 'kitchen beds', of='heads'); place_('bucket', by(H2[:2], 14, 3.3, .8), 0, 'dressing', 'kitchen beds', 'the watering bucket stands at the end of the beds', 'kitchen beds')
    c = row_((-39.9, -17.6), [('crate', 'empty crates wait to go down into the cellar', .05, 5), ('barrel', 'this barrel goes down next', .03), ('cask', 'the small cask is on its cradle to be tapped', .05)], 'dressing', 'cellar', 'at the cellar', along=-1.45)
    place_('tray', c[0]['at'], c[0]['turn'] - 12, 'dressing', 'cellar', 'roots from the beds, set down on the crates to be stored below', 'at the cellar', on=c[0])
    row_((-27.2, -17.2), [('firewood', 'firewood is stacked dry at the back of the house, beside its door', .03)], 'dressing', 'back of the east house', 'firewood and herbs', along=-.95)
    row_((-31.6, -18.6), [('basket', 'the basket the wood is carried in with stands under the window', .06, 0, dict(of='none')), ('bucket', 'the kitchen\'s bucket stands under its window', .08), ('pot', 'a pot of herbs under the kitchen window', .06)], 'dressing', 'back of the east house', 'firewood and herbs', along=-.7)
    row_((-43.4, -10.4), [('tub', 'the wash tub stands at the garden wall, out of the road', .06), ('basket', 'the wet wash waits in the basket beside it', .1), ('bench', 'the bench where the wash is wrung', .04), ('jar', 'water from the well, for the tub', .04)], 'dressing', 'washing place', 'washing', along=-1.8)
    fix_('drying', (-30.2, -18.), 3.15, 'herbs and onions dry under the eaves of the kitchen', w=1.8); climb_((-24.6, -9.6), 2.2, .5, 'ivy from the terrace above') if False else None
    for p in ((-22.3, -14.75), (-22.95, -14.1), (-37.9, 2.3), (-37.3, 2.95)): grow_('tuft', p, 'round the foot of the tree', 1.1)
    feet((-30.4, -17.2), [(0, 1.), (-.5, .8)], 'in the lee of the stair wall'); feet((-24.4, -9.4), [(0, .9), (.5, 1.1)], 'at the foot of the terrace wall'); feet((-32.2, -4.6), [(0, 1.), (.5, .8), (1., 1.2)], 'at the foot of the terrace wall'); feet((-41.2, -17.6), [(0, 1.1)], 'by the wall') if False else None; feet((-38.3, -14.2), [(0, 1.), (-.6, .8)], 'along the cellar stair')
# ---- the crew's yard: haulers live here. All of it under the three roofs and along the round wall, the ring stays free
def yard_():
    use('haulers\' rest', -76.6, 28.4, 'the haulers, who sit here till the cart goes again', 4.5)
    use('wheelwright', -71.6, 37.8, 'the crew\'s wheelwright, who keeps spare wheels ready', 4.5)
    use('crew\'s stores', -63.4, 37.4, 'the crew\'s storekeeper, who also sleeps here', 4.5)
    use('yard stone', -64.4, 24.2, 'masons who left the stone for the ring wall here', 2.)
    row_((-77.2, 31.4), [('bench', 'the crew sits here with its back to the wall', .04), ('bench', 'a second bench, for the crew is ten people', .04), ('shelf', 'each has a place on the shelf for what is his')], 'dressing', 'haulers\' rest', 'the haulers\' wall', start=-1.)
    row_((-70.4, 39.2), [('wheel', 'a spare wheel leans where the smith needs it'), ('wheel', 'and a second one of the same size'), ('anvil', 'tyres are beaten on the anvil under the roof', .06), ('grease', 'the grease pot for the hubs', .15)], 'dressing', 'wheelwright', 'the wheelwright', start=.5)
    c = row_((-61., 36.2), [('crate', 'crates are stacked against the wall in the dry', .04, 4), ('crate', 'a second row of crates', .04, -5), ('cot', 'the storekeeper sleeps beside what is stored', .05), ('jar', 'drinking water by the bed', .05)], 'dressing', 'crew\'s stores', 'the stores', start=.2)
    place_('tray', c[0]['at'], c[0]['turn'] + 14, 'dressing', 'crew\'s stores', 'bread and roots for the crew stand on the first crate', 'the stores', on=c[0]); place_('basket', c[1]['at'], c[1]['turn'] - 12, 'dressing', 'crew\'s stores', 'a basket set down on the second', 'the stores', on=c[1])
    place_('ashlar', (-64.4, 24.2), 90, 'cover', 'yard stone', 'dressed stone for the ring wall, set down where the carts could reach it', 'the yard\'s stone')
# ---- the graves under the high wall
def graves():
    use('old graves', -20., 38.4, 'the town\'s dead, and who tends their stones', 9.)
    for p, w in (((-24.1, 30.9), 'the first of the old family graves in the wall'), ((-20.6, 31.4), 'the second of the old family graves in the wall')): fix_('niche', p, 0., w, flush=True)
    for p, w, l, why in (((-22.3, 31.8), 1.7, 2.6, 'ivy down the high wall between the graves'), ((-17.8, 30.4), 2.8, 2.2, 'ivy down the high wall by the stairs'), ((-28., 32.9), 1.4, 1.6, 'ivy at the corner of the gate')): climb_(p, w, l, why)
    for k, (p, d) in enumerate((((-21.4, 37.4), -.9), ((-21.4, 39.2), -.5), ((-18.6, 37.2), -.3), ((-18.6, 39.4), .2))):
        q, a = against(p, d, .3, .07, .72); m = place_('headstone', q, a, 'dressing', 'old graves', 'a grave by the wall, its stone set against it', 'graves by the low wall', gap_ok=True, form=k % 3); a_ = np.radians(a); v = np.array([-np.sin(a_), np.cos(a_)]); place_('slab', np.array(q) + v * 1.22, a + 90, 'dressing', 'old graves', 'the slab lies on the grave before its stone', 'graves by the low wall', gap_ok=True)
    feet((-21.4, 40.4), [(0, 1.1), (.4, .8)], 'long grass by the graves'); feet((-18.6, 40.4), [(0, .9), (-.4, 1.2)], 'long grass by the graves'); feet((-23.2, 31.8), [(0, 1.), (.6, .8)], 'at the foot of the high wall')
# ---- the narrow walk behind the houses
def rim():
    use('back doors', -52., -36., 'who lives in the row and goes out by the back', 40.)
    for k, p in enumerate(((-39.4, -42.6), (-58.2, -34.8))):   # the other four have their back doors already
        g = seg_at(p, P.bare(*p), 4.); n = g[1]; e = np.array([n[1], -n[0]]); at = lambda u: tuple(np.array(g[0]) + e * u + np.array(n) * .5)
        fix_('backdoor', at(-1.1), 0., 'every house has a door to the walk behind it', flush=True); fix_('backwindow', at(1.), 1.15, 'a kitchen window beside the back door', flush=True, kind=1 + k)
    for k, (p, l) in enumerate((((-31.8, -42.4), ('barrel', 'bucket', 'pot')), ((-44.4, -41.6), ('firewood', 'basket', 'pot')), ((-64.8, -28.2), ('barrel', 'bucket', 'sack')))): row_(p, [dict(barrel=('barrel', 'the rain from the roof runs into this barrel', .02, 0, dict(open=True)), bucket=('bucket', 'one dips it into the rain barrel', .1), pot=('pot', 'herbs by the kitchen window', .06), sack=('sack', 'a sack of roots put out for the morning', .05), firewood=('firewood', 'wood for the winter is stacked behind the house', .02), basket=('basket', 'the basket the wood is carried in with', .06))[q] for q in l], 'dressing', 'back doors', f'rain barrel {k}', along=-.7)
    for k, (p, s_) in enumerate((((-34.4, -43.), 1.), ((-47., -40.8), .9), ((-53.4, -38.6), 1.1), ((-63., -30.6), 1.), ((-73.2, -19.4), .9))): feet(p, [(0, s_), (.45, s_ * .8), (-.5, s_ * .9)], 'grass at the foot of the houses\' backs')
# ---- the street: people sold, sat and worked in front of their doors
def street():
    use('street bench', -45.4, -32.2, 'the old people of the upper street, who sit where they see both ways', 4.)
    use('greengrocer', -43.6, -23.6, 'the greengrocer of the upper street, on the little square', 5.)
    use('cloth stall', -51., -13., 'the weaver who sells what she makes', 4.5)
    use('potter', -65., -16.8, 'the potter, who works in the corner between the houses', 5.)
    use('baker', -28.4, -33., 'the baker at the top of the street, who gets flour every week', 4.)
    row_((-29.4, -33.4), [('crate', 'a crate for the bread by the baker\'s door', .05, 5), ('sack', 'a sack of flour just set down', .06, -6), ('sack', 'and a second sack of flour', .06, 8)], 'dressing', 'baker', 'the baker', start=0)
    c = row_((-45.3, -32.3), [('pot', 'a pot at the end of the bench', .06), ('bench', 'the bench stands by the wall and looks down the street', .03)], 'dressing', 'street bench', 'the bench in the street', along=.2)
    b = c[1]; place_('basket', by(b['at'], b['turn'], .42, 0.), b['turn'] + 9, 'dressing', 'street bench', 'somebody\'s shopping stands on the bench while they talk', 'the bench in the street', on=b, scale=.8)
    row_((-43.4, -25.), [('stall', 'the stall stands against the garden house, its front to the square', .06), ('tray', 'a tray of cabbages still on the ground beside the stall', .06, 5, dict(of='heads')), ('basket', 'an empty basket waits for a customer', .06)], 'dressing', 'greengrocer', 'the greengrocer', start=0.)
    q, a = against((-46.8, -20.9), 0., 1.15, .06, 2.3); place_('handcart', q, a, 'cover', 'greengrocer', 'the grocer\'s cart is pushed against the house across from the stall', 'the greengrocer', gap_ok=True, load='sacks')
    row_((-51., -13.6), [('stall', 'the weaver\'s stall stands against the house', .06, 0, dict(of='cloth', cloth='canvas2'))], 'dressing', 'cloth stall', 'the weaver', start=.05)
    row_((-48.6, -11.8), [('basket', 'yarn in a basket round the corner of the stall', .06), ('bench', 'one sits here to choose', .04)], 'dressing', 'cloth stall', 'the weaver', start=.1)
    row_((-66., -17.6), [('jar', 'a big jar that is for sale', .04), ('table', 'the potter\'s table stands at the wall in the shade', .04), ('jar', 'a smaller jar that is for sale', .04, 0, dict(scale=.8))], 'dressing', 'potter', 'the potter', start=0.)
def street_life():
    """the same street, over the heads and along the fronts: light at the doors, boards that say who works where"""
    for m, thing, at, why in (('door', (-26.5, -24.6), (-25.3, -24.7), 'the door of the east house, where the street comes down from the top'), ('fork', (-44.6, -30.4), (-45.8, -31.9), 'here the way to the gardens leaves the street'), ('door', (-61.9, -18.8), (-62.2, -17.4), 'the door of the house at the bend'), ('fork', (-65.4, 1.2), (-64.2, 1.7), 'here the road to the quarry leaves the street')): lamp_(m, thing, at, why)
    for p, of, why in (((-28.6, -33.4), 'loaf', 'the board over the baker\'s crate says that there is bread'), ((-42.6, -25.6), 'heads', 'the greengrocer\'s board can be read from the street'), ((-51.9, -14.4), 'spool', 'the weaver\'s board hangs at the corner toward the street'), ((-65.6, -17.0), 'jar', 'the potter\'s board hangs over his table')): fix_('sign', p, 2.95, why, of=of)
    use('cooper', -69.2, -7.6, 'the cooper, who mends casks in front of his house', 5.)
    use('carter', -65., 2.4, 'the carter, whose house is the last before the crew\'s yard', 5.)
    row_((-69.2, -6.8), [('cask', 'a cask that waits for its new hoops', .04), ('bench', 'he sits here while he works on the staves', .04), ('bucket', 'the staves are wetted from this bucket', .05)], 'dressing', 'cooper', 'the cooper', start=0.)
    row_((-64.2, 1.6), [('wheel', 'a mended wheel leans at the wall till it is fetched', .02), ('sack', 'oats for the horses, just unloaded', .05, 6), ('grease', 'the grease pot for the axles', .08)], 'dressing', 'carter', 'the carter', start=-.6)
    for p, w, l, why in (((-60.8, -7.2), 1.8, 1.8, 'ivy from the eaves over the arches'), ((-37., -26.2), 1.5, 1.8, 'ivy from the eaves of the workshop')): climb_(p, w, l, why)
# ---- the two rooms inside the hill: each is one household along its walls, its middle and its doors are free
def undercroft():
    use('miners\' room', -30.3, 24.4, 'the shift that rests, eats and keeps its things in here', 6.5)
    r = g = 'miners\' room'
    with below(4.9):
        row_((-29.1, 21.9), [('pitprops', 'timber for the galleries lies dry by the gate it is carried in through', .04)], 'dressing', r, g, start=.12)
        row_((-33.9, 21.6), [('rack', 'the shift hangs up its picks when it comes off work')], 'dressing', r, g, start=.05)
        row_((-26.5, 26.), [('crate', 'candles and rope are kept in crates in the dry corner', .04, 4), ('sack', 'a sack of meal by the crates', .06, -8), ('bucket', 'the bucket for the lamps\' oil', .08)], 'dressing', r, g, start=.05)
        row_((-31.2, 26.9), [('jar', 'drinking water beside the table', .04), ('table', 'the shift eats at this table', .04), ('sack', 'the bread comes down in this sack', .06, 7)], 'dressing', r, g, start=.15)
        fix_('pegs', (-33.6, 26.2), 2.2, 'coats and ropes hang by the way out', flush=True)
def cellar():
    use('wine cellar', -38.5, -22.5, 'the three houses, which keep their wine, oil and roots down here', 6.)
    r = g = 'wine cellar'
    with below(5.8):
        row_((-41.5, -22.0), [('cask', 'wine lies along the coldest wall', .05), ('cask', 'the second cask of the same year', .05), ('cask', 'the third is the one being drunk', .05)], 'dressing', r, g, start=.0)
        row_((-35.4, -23.9), [('shelf', 'jars and bottles stand where one passes them'), ('sack', 'a sack of beans off the wet floor', .06)], 'dressing', r, g, start=.0)
        row_((-35.7, -24.9), [('tray', 'roots are kept here through the winter', .06), ('basket', 'one carries them up in this basket', .06, 0, dict(of='none'))], 'dressing', r, g, start=-.4)
        row_((-38., -20.2), [('jar', 'oil in the big jar', .04), ('jar', 'and in the smaller one', .04, 0, dict(scale=.8))], 'dressing', r, g, start=.0)
# ---- the terrace over the gorge and the ring of the observatory: here they looked at the stars, and somebody still does
def terrace():
    use('star terrace', -16.4, -3., 'whoever still reads the sky with the big telescope', 5.)
    use('pillar menders', -17.6, -11.8, 'masons who mend the terrace\'s low walls', 4.5)
    use('sky ring', -30.4, -2.2, 'who comes up here in the evening to find the stars', 5.)
    use('observatory', 0., -11.6, 'the observers, who pack their things while the hill is fought over', 7.)
    use('observatory south', 0., 12., 'the observers\' second place, on the side where the moon comes up', 7.)
    row_((-15., -4.2), [('scrolls', 'the rolled charts stand in a basket by the table', .06), ('charts', 'the table where what the telescope shows is drawn', .04), ('crate', 'the lenses are kept in this crate', .04, 5)], 'dressing', 'star terrace', 'the chart table', start=.0)
    row_((-17.0, -12.6), [('cutstone', 'a new coping stone for the low wall', .05, 4), ('mortar', 'the mortar stands where the wall is being mended', .08, -4), ('bucket', 'water to mix the mortar with', .08)], 'dressing', 'pillar menders', 'the low wall\'s menders', start=.0)
    place_('armillary', (-31.48, -1.83), 20, 'dressing', 'sky ring', 'the bronze rings stand at the foot of a pillar and show which stars are up tonight', 'the bronze rings')
    place_('bench', (-31.42, .82), 73, 'dressing', 'sky ring', 'one sits here with the pillar at one\'s back and waits for the dark', 'the bronze rings'); place_('pot', (-31.5, 2.1), 0, 'dressing', 'sky ring', 'somebody planted thyme beside the bench', 'the bronze rings')
    row_((-4.2, -11.6), [('spyglass', 'the small telescope looks out through the ring\'s window', .06), ('crate', 'its case stands open beside it', .05, -5), ('scrolls', 'the charts that belong to it', .08)], 'dressing', 'observatory', 'the small telescope', start=.0)
    row_((-3.6, 11.8), [('crate', 'instruments are packed here to be carried away', .05, 5), ('crate', 'a second crate, already shut', .05, -4), ('coil', 'the rope for the crates', .07)], 'dressing', 'observatory south', 'packed instruments', start=-.5)
    for p, l in (((-31., -4.), [(0, 1.), (.4, .8)]), ((-14.6, -8.6), [(0, 1.1), (.5, .8), (1.1, 1.)]), ((-15.2, .4), [(0, 1.), (-.4, .8)])): feet(p, l, 'grass in the joint at the foot of the wall')
# ---- the houses one walks through: each is somebody's workshop, along its two side walls
def inside(h): return below(h.mid - .3)
def workshops():
    h = H[1]; use('joiner', *h.c, 'the joiner, who makes the town\'s doors and shutters', 6.); r = g = 'joiner'; at = lambda u, v: tuple(h.w([[u, v]])[0])
    with inside(h):
        fix_('pegs', at(-3.2, .3), 2.2, 'saws and ropes hang where the joiner takes them going out', flush=True); fix_('pegs', at(3.2, .3), 2.2, 'and what is not needed every day hangs across from them', flush=True)      # the floor climbs too steeply for anything to stand on it
    h = H[3]; use('flour store', *h.c, 'the miller, who stores the town\'s flour here', 6.); r = g = 'flour store'; at3 = lambda u, v: tuple(h.w([[u, v]])[0])
    with inside(h):
        row_(at3(-3.1, 2.), [('sack', 'flour stands against the dry wall', .06, 6), ('sack', 'the second sack of the same load', .06, -5), ('sack', 'the third is already opened', .06, 8), ('barrel', 'salt is kept in the barrel', .03)], 'dressing', r, g, start=.0)
        row_(at3(3.1, -1.7), [('shelf', 'jars of oil and yeast stand on the shelf'), ('jar', 'oil in a big jar by the shelf', .04)], 'dressing', r, g, start=.0)
    h = H[8]; use('weaver\'s room', *h.c, 'the weaver, whose stall stands outside', 6.); r = g = 'weaver\'s room'; at8 = lambda u, v: tuple(h.w([[u, v]])[0])
    with inside(h):
        row_(at8(-2.4, 2.), [('loom', 'the loom stands where the light from the arch falls on it', .04), ('basket', 'yarn for the loom in reach of the hand', .06)], 'dressing', r, g, start=.0)
        row_(at8(2.4, -1.6), [('crate', 'finished cloth is kept dry in the crate', .04, -4), ('bench', 'one sits here to wind yarn', .04)], 'dressing', r, g, start=.0)
    h = H[9]; use('cooper', *h.c, 'the cooper, who makes the barrels for the cellar and the well', 6.); r = g = 'cooper'; at9 = lambda u, v: tuple(h.w([[u, v]])[0])
    with inside(h):
        fix_('pegs', at9(-2.9, .2), 2.2, 'iron hoops and the cooper\'s ropes hang here in reach', flush=True)
        row_(at9(3.0, -1.6), [('barrel', 'a barrel that is done and waits for its buyer', .03), ('barrel', 'the second barrel of the same order', .03), ('cask', 'a small cask for the cellar', .05)], 'dressing', r, g, start=.0)
# ---- between the town and the quarry: the well, the court with the red tree, the lane behind the last house
def yards():
    use('well', -49., -8., 'the whole town, which fetches its water here', 4.)
    use('court of the red tree', -43., 2.6, 'neighbours who play cards in the shade of the red tree', 4.)
    use('sawyer', -56., 2., 'the sawyer who squares the beams stacked here', 4.5)
    use('quarry face', -57.4, 16.2, 'the quarrymen, who cut the stone for all the walls here', 5.)
    use('tower foot', -78.4, 17., 'the watch that sits up in the tower', 4.)
    row_((-49.6, -5.4), [('jar', 'a jar that was filled and waits to be carried home', .06), ('bucket', 'the bucket that goes down the well', .08), ('bucket', 'and the one that is carried home', .08)], 'dressing', 'well', 'water at the well', start=.0)
    row_((-41.9, 2.), [('pot', 'a pot of herbs at the end of the bench', .06), ('table', 'cards are played at this table', .05), ('bench', 'the players sit with their backs to the wall', .04)], 'dressing', 'court of the red tree', 'the card table', start=.0)
    row_((-55.6, 1.5), [('workbench', 'the beams are marked and trimmed on the bench', .04), ('basket', 'wedges in a basket by the beams', .06, 0, dict(of='none')), ('coil', 'the rope the beams are pulled up with', .07)], 'dressing', 'sawyer', 'the sawyer', start=.4)
    row_((-59.6, 15.7), [('ashlars', 'stones that were cut this week, stacked at the face', .05), ('barrow', 'the barrow they are taken away in', .06, 4), ('coil', 'the rope that holds the stones on the crane', .07)], 'dressing', 'quarry face', 'at the quarry face', start=.0)
    row_((-78., 15.4), [('barrel', 'drinking water for the watch', .03), ('crate', 'what is pulled up into the tower waits here', .05, 5), ('coil', 'the rope it is pulled up with', .07)], 'dressing', 'tower foot', 'at the tower\'s foot', start=.0)
    for p, l in (((-41.2, .4), [(0, 1.), (.5, .8)]), ((-47., 9.), [(0, 1.1), (.4, .8), (-.5, .9)]), ((-54., 9.2), [(0, 1.), (.6, .8)]), ((-63.4, 12.4), [(0, .9), (.5, 1.1)]), ((-79.6, 13.), [(0, 1.), (.5, .8)]), ((-81., 21.), [(0, 1.1), (.4, .8)])): feet(p, l, 'grass at the foot of the wall where nobody walks')
# ---- the edge over the water, and the sunk ruin
def edge():
    use('boats', -48.4, 42.8, 'people who fish from the rocks under the rim', 5.)
    use('creels', -3.6, 33.4, 'a fisherman who mends his gear out of the wind', 4.)
    use('camp in the ruin', -9., -31.4, 'somebody without a house, who sleeps in the ruin', 5.)
    row_((-48.8, 41.6), [('nets', 'the net dries on its frame out of the wind'), ('basket', 'the basket the fish are carried in', .06, 0, dict(of='none')), ('coil', 'the line for the boat', .07)], 'dressing', 'boats', 'the nets', start=-1.)
    row_((-2.1, 34.4), [('bench', 'he sits here out of the wind and mends his line', .04), ('basket', 'bait is kept in this basket', .06, 0, dict(of='none')), ('coil', 'a line that has to be mended', .07)], 'dressing', 'creels', 'the fisherman\'s gear', start=.0)
    row_((-11., -30.7), [('cot', 'a bed in the one corner where the wind does not reach', .05), ('basket', 'all that this person owns is in the basket', .06), ('jar', 'water that was carried up from the well', .05)], 'dressing', 'camp in the ruin', 'the camp', start=.0)
PARTS = (gorge, garden_hill, garden, yard_, graves, rim, street, street_life, undercroft, cellar, terrace, workshops, yards, edge)
REST = ()
def dress(only=None):
    if not SOFT: marks()
    for f in PARTS: f()
    for b in BAD: print('NO', b)
    if not SOFT: review(); listing(os.path.dirname(os.path.abspath(__file__)) + '/../out/props.json'); json.dump(boxes(), open(os.path.dirname(os.path.abspath(__file__)) + '/../out/boxes.json', 'w'))
