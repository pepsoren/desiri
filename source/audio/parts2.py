"""Fetch CC0 parts (never finished sounds) from Freesound for the heroes' sounds and keep the slices CLAP
thinks fit their role. Same method as moba-art/audio/build/parts.py, which stays as it is.

  . ./env.sh; $PY parts2.py [category ...]      writes parts2/<category>/*.wav and meta2.json
"""
import json, os, sys
sys.path.insert(0, '~/projects/moba-art/audio/freesound'); sys.path.insert(0, '~/projects/moba-art/audio/clap')
import fetch as F
HERE = os.path.dirname(os.path.abspath(__file__))
KEEP, SOURCES = 12, 11
BAD = [w for w in F.GLOBAL_BAD if w not in ('bell', 'male', 'female', 'grunt')] + ['cartoon', 'transition', 'riser', 'cinematic', 'synth', 'loop music', 'trailer', 'kick drum']
ANTI = ['a retro arcade video game sound', 'a synthesizer sound effect', 'a magical sparkling chime', 'a person talking', 'music playing', 'birds chirping']

# category: (queries, longest source s, longest slice s, what it should be, words that rule a source out)
CATS = {
    # Sunday
    'church_bell': (['church bell single strike', 'big church bell toll', 'large bell strike close', 'cathedral bell'], 25, 7.0, 'one deep strike of a big church bell', ['bicycle', 'door', 'hand', 'jingle', 'sleigh', 'cow', 'school']),
    'bell_dull': (['cracked bell hit', 'old ship bell', 'brass bell muted strike', 'iron bell hit', 'temple bell strike'], 12, 3.0, 'a heavy cracked iron bell struck once', ['bicycle', 'door', 'jingle', 'sleigh', 'reception', 'desk']),
    'bell_hum': (['bell resonance hum', 'singing bowl low', 'bell bowed', 'gong rub low hum'], 25, 4.0, 'the low humming resonance of a big bell', ['meditation music']),
    'chain_heavy': (['heavy chain drop', 'anchor chain', 'heavy chain drag', 'big chain rattle metal'], 15, 1.2, 'a heavy iron chain rattling', ['necklace', 'key']),
    'iron_drop': (['heavy metal drop concrete', 'heavy iron impact floor', 'large metal object falls', 'manhole cover drop', 'anvil drop'], 10, 1.5, 'a very heavy iron object slamming onto stone', ['coin', 'spoon', 'cutlery']),
    'metal_break': (['cast iron break', 'metal breaking crash', 'metal debris fall', 'scrap metal crash'], 10, 1.5, 'heavy metal cracking apart and pieces falling', ['glass', 'car crash']),
    'metal_groan': (['metal groan', 'metal stress creak', 'ship hull creak', 'steel beam bending'], 15, 2.0, 'heavy metal groaning under load', []),
    # Ines
    'rifle_old': (['mosin nagant shot', 'musket shot', 'bolt action rifle shot', 'hunting rifle gunshot', 'black powder rifle', 'mauser rifle shot'], 10, 1.6, 'one shot of a powerful old rifle', ['machine', 'burst', 'pistol', 'far', 'battle']),
    'rifle_tail': (['gunshot echo canyon', 'rifle shot echo', 'gunshot outdoor reverb tail', 'rifle shot valley'], 12, 2.5, 'a rifle shot echoing away in the open', ['machine', 'battle']),
    'bolt_action': (['bolt action rifle cycle', 'rifle bolt cocking', 'mosin nagant bolt', 'lever action rifle cock', 'rifle bolt open close'], 10, 0.8, 'the bolt of an old rifle worked by hand, metal clacks', ['shotgun pump', 'pistol']),
    'rifle_load': (['loading rifle cartridge', 'insert bullet rifle', 'stripper clip load', 'loading rounds into magazine'], 12, 0.6, 'a cartridge pushed into an old rifle', []),
    'cable_tight': (['steel cable tension', 'cable stretch creak', 'wire rope tension', 'metal wire twang', 'guy wire hit'], 12, 1.5, 'a steel cable pulled tight until it hums', ['guitar', 'bass', 'violin']),
    'winch': (['winch cable', 'fishing reel fast', 'winch motor pull', 'cable reel spinning', 'zip line'], 15, 1.5, 'a winch reeling in a steel cable fast', []),
    'bullet_by': (['bullet whiz by', 'bullet flyby', 'bullet pass by', 'bullet ricochet'], 8, 0.7, 'a bullet whizzing close past', []),
    'bullet_hit': (['bullet impact concrete', 'bullet impact metal', 'bullet hit stone', 'bullet impact dirt'], 8, 0.5, 'a bullet striking stone', []),
    # Koshen
    'claw_scrape': (['scratch stone', 'claws scratching', 'scrape rock', 'nails scraping concrete', 'scratching wood claws'], 12, 0.5, 'claws scraping hard over stone', ['chalkboard', 'vinyl', 'dj', 'record']),
    'dig_dirt': (['digging dirt', 'shovel dig gravel', 'digging hands soil', 'dog digging', 'shovel stones'], 15, 0.5, 'fast digging in dirt and stones', []),
    'stone_smash': (['rock smash', 'stone impact break', 'rock hit rock', 'brick smash', 'stone break crumble'], 8, 0.7, 'a stone smashing to pieces', ['glass', 'pottery']),
    'rubble_fall': (['rubble falling', 'rocks falling', 'stone debris fall', 'rockslide small', 'bricks collapse'], 15, 2.0, 'rubble and stones tumbling down', []),
    'collapse': (['building collapse', 'cave in rocks', 'wall collapse rubble', 'rock avalanche', 'landslide'], 20, 4.0, 'the ground caving in with heavy rocks and rubble', []),
    'rock_crack': (['rock cracking', 'ice crack deep', 'stone crack', 'concrete cracking', 'ground crack'], 12, 1.2, 'solid rock cracking open', ['egg', 'nut', 'knuckle']),
    'quake': (['earthquake rumble', 'deep ground rumble', 'underground rumble', 'thunder low rumble', 'rockslide rumble'], 25, 4.0, 'the ground shaking with a deep rumble', []),
    'sheet_metal': (['sheet metal hit', 'metal sign hit', 'street sign hit', 'metal plate wobble', 'sheet metal shake'], 10, 1.2, 'a flat metal sign being hit and wobbling', []),
    'beast_breath': (['creature breath', 'animal snort', 'pig snort', 'boar grunt', 'bear huff', 'horse snort'], 10, 0.7, 'a big animal snorting and huffing', ['sleep']),
    'paw_step': (['barefoot steps stone', 'animal paws walking', 'barefoot footstep', 'dog walking on floor paws', 'bear footsteps'], 12, 0.3, 'one soft heavy footstep of a barefoot creature', []),
    'under_thump': (['footsteps upstairs', 'footsteps from below muffled', 'muffled thump through floor', 'heavy thud muffled'], 12, 0.6, 'muffled thumps heard through the floor', []),
    # Merjensy
    'mains_hum': (['transformer hum', 'electric hum buzz', 'power line hum', 'neon light buzz', 'fluorescent light hum'], 30, 6.0, 'the electric hum of an old transformer', []),
    'arc_buzz': (['electric arc', 'arc welding', 'welding buzz', 'jacob ladder', 'high voltage arc buzz'], 25, 5.0, 'an electric arc buzzing and crackling', []),
    'spark': (['electric spark', 'short circuit spark', 'high voltage spark', 'tesla coil zap', 'static discharge'], 8, 0.5, 'one sharp crack of a strong electric spark', []),
    'spark_shower': (['electrical explosion', 'transformer explosion', 'fuse blow', 'electric short circuit', 'sparks falling'], 10, 1.5, 'an electric transformer blowing up in sparks', []),
    'contactor': (['contactor switch', 'big relay click', 'circuit breaker throw', 'industrial switch', 'knife switch', 'stadium light switch'], 8, 0.5, 'a heavy electrical contactor slamming shut', []),
    'tube_flicker': (['fluorescent light flicker', 'fluorescent tube start', 'neon light flicker', 'light bulb flicker buzz'], 12, 1.2, 'an old fluorescent tube flickering on with buzzes and ticks', []),
    'glass_break': (['light bulb break', 'lamp smash', 'lantern glass break', 'glass jar smash'], 6, 0.9, 'a glass lamp smashing', []),
    'lantern_clank': (['lantern metal', 'metal lamp put down', 'metal can set down', 'lantern handle squeak', 'metal bucket put down'], 8, 0.6, 'a metal lantern set down with a clank', []),
    'flash_charge': (['camera flash charge', 'capacitor charging', 'flash recharge whine'], 12, 2.0, 'the rising whine of a charging camera flash', []),
    'thin_metal_step': (['robot footstep mechanical', 'metal prosthetic step', 'metal footstep light', 'mechanical joint click', 'metal stilts walking'], 10, 0.35, 'a thin metal leg stepping, light mechanical clank', []),
    'servo': (['servo motor short', 'small electric motor', 'printer motor move', 'robot arm servo'], 10, 0.5, 'a small servo motor moving', []),
    # Morra
    'coil_shot': (['coilgun', 'rail gun', 'nail gun shot', 'pneumatic shot', 'electromagnet clunk', 'air rifle shot'], 6, 0.4, 'a pneumatic machine firing once, dry and hard', ['far']),
    'rope_tight': (['rope tension creak', 'rope stretch', 'sailing rope creak', 'mooring rope creak'], 12, 1.2, 'a thick rope creaking under tension', []),
    'pulley': (['pulley rope', 'rope through pulley', 'sail hoist winch', 'sailboat winch', 'block and tackle'], 12, 1.5, 'a rope running fast through a pulley', []),
    'sail': (['sail flapping', 'sail luffing wind', 'big flag flapping wind', 'tarp flapping wind', 'tent canvas wind'], 20, 1.5, 'a big sail flapping in the wind', []),
    'sail_snap': (['sail snap', 'canvas snap', 'parachute open', 'flag snap wind', 'tarp snap crack', 'umbrella open'], 8, 0.8, 'a big sail filling with a loud crack', []),
    'big_rip': (['canvas rip', 'fabric tear long', 'cloth rip heavy', 'tearing sheet'], 6, 0.9, 'heavy canvas ripping', []),
    # everyone
    'boot_heavy': (['heavy boots footsteps', 'giant footstep', 'heavy armor footstep', 'monster footstep stomp'], 12, 0.4, 'one very heavy boot stomping down', []),
    'boot_stone': (['boots footsteps concrete', 'footsteps stone boots', 'footsteps gravel concrete boots', 'leather boots pavement'], 15, 0.32, 'one boot footstep on stone with grit', []),
    'boot_wood': (['footsteps wood boots', 'boots wooden floor', 'footsteps planks'], 15, 0.3, 'one boot footstep on wooden planks', []),
    'boot_water': (['footsteps puddle', 'footsteps shallow water', 'walking in water', 'splash footstep'], 15, 0.4, 'one boot footstep in shallow water', []),
    'body_fall': (['body fall floor', 'body drop', 'body falling ground thud', 'person collapse'], 8, 0.9, 'a body falling to the ground', []),
    'gear_fall': (['gear drop', 'backpack drop heavy', 'equipment rattle fall', 'rifle drop ground'], 8, 0.8, 'heavy gear dropped on the ground', []),
    'thud_dull': (['heavy thud', 'dull thump low', 'sandbag drop', 'punching bag heavy hit'], 6, 0.5, 'one heavy dull thud', []),
    'dynamo': (['hand crank generator', 'dynamo spin', 'flywheel spin up', 'motor start up heavy', 'generator start'], 20, 2.5, 'an old generator being cranked up to speed', []),
    'lever': (['heavy lever pull', 'metal lever clunk', 'industrial lever', 'big latch metal clunk'], 8, 0.7, 'a heavy metal lever thrown with a clunk', []),
    # second round, for what came back thin
    'iron_slam': (['metal door slam', 'iron gate close', 'vault door', 'container door', 'prison door', 'deadbolt'], 12, 0.9, 'a heavy iron door latch slamming shut', ['car', 'wood', 'fridge', 'microwave']),
    'iron_big': (['sledgehammer metal', 'metal beam', 'anvil hit', 'steel impact', 'metal plate drop', 'heavy metal hit'], 10, 0.9, 'one heavy blow on a big piece of iron', ['guitar', 'plastic', 'coin']),
    'chain_big': (['anchor chain', 'heavy chain', 'chain drop', 'chain drag', 'chain hoist', 'metal chain'], 25, 1.0, 'a heavy iron chain rattling', ['necklace', 'key', 'bike', 'bicycle', 'dog']),
    'wire_song': (['fence wire contact microphone', 'long wire vibration', 'guy wire', 'bridge cable', 'wire fence hit', 'overhead cable wind', 'barbed wire', 'contact mic wire', 'suspension cable', 'steel wire bowed', 'metal wire tension'], 25, 2.5, 'a long taut steel wire humming and singing under tension', ['guitar', 'laser', 'zip', 'bed', 'usb', 'piano', 'violin', 'synth', 'drone music']),
    'wire_slide': (['zip line', 'cable slide metal', 'wire pulled metal', 'steel on steel slide', 'cable pulley fast', 'metal scrape long', 'flying fox zipline'], 20, 1.5, 'a steel cable running fast over a steel wheel', ['guitar', 'laser', 'jacket', 'zipper', 'bed', 'usb', 'sword']),
    'cable': (['steel cable', 'wire rope', 'metal wire', 'cable snap', 'fence wire', 'metal spring'], 15, 1.0, 'a steel cable snapping tight', ['guitar', 'laser', 'zip', 'bed', 'usb']),
    'winch2': (['hand winch', 'winch', 'ratchet strap', 'crane hoist', 'windlass', 'metal ratchet'], 25, 1.5, 'a mechanical winch winding up a cable', ['zipper', 'luggage', 'car', 'party', 'toy']),
    'sail_big': (['tarp', 'sail', 'blanket shake', 'sheet flap', 'canvas flap', 'spinnaker'], 20, 1.0, 'a big heavy sail cracking in the wind', ['paper', 'metal', 'car', 'ship horn']),
    'blow_up': (['short circuit', 'fuse', 'capacitor discharge', 'electric explosion', 'transformer', 'welding spark'], 12, 1.2, 'an electric short circuit blowing with a bang and sparks', ['bomb', 'firework', 'dynamite', 'hum', 'robot', 'synth']),
    'engine_old': (['diesel engine start', 'old engine start', 'steam engine', 'generator start', 'hand crank', 'flywheel'], 30, 3.0, 'an old heavy machine starting to turn', ['car', 'motorcycle', 'boat', 'scooter']),
    'rope2': (['rope creak', 'ship creak rope', 'rope pull', 'hammock creak', 'rope tension', 'mooring'], 20, 1.0, 'a thick rope creaking under a heavy load', ['rubber', 'door', 'chair']),
    'pulley2': (['pulley', 'rope slide', 'flagpole rope', 'zipline', 'halyard', 'rope friction'], 20, 1.4, 'a rope running fast through a pulley', ['gate']),
    'breaker': (['circuit breaker', 'relay', 'contactor', 'electrical switch', 'solenoid', 'big switch'], 10, 0.4, 'a heavy electric switch slamming over', ['keyboard', 'mouse', 'camera']),
    'servo2': (['servo', 'robot arm', 'stepper motor', 'dc motor', 'small motor'], 10, 0.5, 'a small electric motor moving a robot joint', ['car', 'boat', 'tram', 'sharpener', 'synth']),
    'bell_big': (['church bell', 'bell tower strike', 'large bell', 'bell toll', 'temple bell', 'bell strike'], 45, 7.0, 'one deep strike of a huge bell', ['bicycle', 'door', 'hand', 'jingle', 'sleigh', 'cow', 'school', 'synth']),
    'low_horn': (['ship horn', 'fog horn', 'low horn blast', 'war horn', 'conch shell horn'], 12, 3.5, 'one long blast of a deep old horn', ['car', 'truck', 'train', 'bike']),
}


def main():
    cats = sys.argv[1:] or list(CATS)
    mp = os.path.join(HERE, 'meta2.json')
    meta = json.load(open(mp)) if os.path.exists(mp) else {}
    todo = {}
    for cat in cats:                     # first all downloads, then CLAP once
        queries, maxdur, take, target, bad = CATS[cat]
        d = os.path.join(HERE, 'parts2', cat); os.makedirs(d, exist_ok=True)
        seen, srcs = set(), []
        lists = []
        for q in queries:
            try: lists.append(F.search(q, maxdur))
            except Exception as e: print('search failed', q, type(e).__name__)
        for rank in range(12):           # the best of each query in turn
            for li in lists:
                if rank < len(li) and len(srcs) < SOURCES:
                    r = li[rank]; text = (r['name'] + ' ' + ' '.join(r.get('tags', []))).lower()
                    if r['id'] in seen or any(b in text for b in bad + BAD): continue
                    seen.add(r['id']); srcs.append(r)
        out = []
        for r in srcs:
            raw = os.path.join(d, f"{r['id']}_src.mp3")
            try:
                if not os.path.exists(raw):
                    data = F.get(r['previews']['preview-hq-mp3'])
                    with open(raw, 'wb') as f: f.write(data)
                for n, (s, l) in enumerate(F.slices(raw, r['duration'], take)):
                    base = os.path.join(d, f"{r['id']}_{n + 1}"); F.render(raw, s, l, base)
                    if os.path.exists(base + '.mp3'): os.remove(base + '.mp3')
                    if os.path.exists(base + '.wav'): out.append((base + '.wav', r))
            except Exception as e: print('skip', r['id'], type(e).__name__)
        todo[cat] = out
        print(cat, len(srcs), 'sources', len(out), 'slices', flush=True)
    from clap_score import Clap
    c = Clap()
    for cat, sl in todo.items():
        if not sl: continue
        rows = c.scores([p for p, _ in sl], [CATS[cat][3]] + ANTI)
        ranked = sorted(((row[0] - max(row[1:]), row[0], p, r) for row, (p, r) in zip(rows, sl)), key=lambda x: -x[0])
        meta[cat] = [{'file': os.path.relpath(p, HERE), 'fsid': r['id'], 'user': r['username'], 'url': r['url'], 'name': r['name'], 'score': round(m, 3), 'target': round(t, 3)}
                     for m, t, p, r in ranked[:KEEP * 2]]
        print(f"## {cat}: best {ranked[0][0]:.3f} {ranked[0][3]['name'][:40]!r}, 12th {ranked[min(11, len(ranked) - 1)][0]:.3f}", flush=True)
        json.dump(meta, open(mp, 'w'), indent=1)


if __name__ == '__main__':
    main()
