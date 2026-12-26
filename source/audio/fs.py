"""Freesound (CC0 only) search and fetch of individual recordings, sliced into takes.
  fs.py search "query|query" [maxdur]     list candidates
  fs.py get <category> <max slice s> <id> [id...]   download those files into parts/<category>/
"""
import json, os, sys, time, urllib.parse
sys.path.insert(0, '~/projects/moba-art/audio/freesound')
import fetch as F   # get() (holds the key), slices(), render()
HERE = os.path.dirname(os.path.abspath(__file__))
FIELDS = 'id,name,username,license,duration,num_downloads,avg_rating,num_ratings,tags,previews,url'


def api(path, **params):
    d = json.loads(F.get(f'https://freesound.org/apiv2/{path}?' + urllib.parse.urlencode(params)))
    time.sleep(1.1)
    return d


def search(q, maxdur=30):
    return api('search/text/', query=q, page_size=15, sort='score', fields=FIELDS,
               filter=f'license:"Creative Commons 0" duration:[0.05 TO {maxdur}]').get('results', [])


if __name__ == '__main__':
    if sys.argv[1] == 'search':
        for q in sys.argv[2].split('|'):
            print('##', q)
            for r in search(q, float(sys.argv[3]) if len(sys.argv) > 3 else 30)[:12]:
                print(f"  {r['id']:7} {r['duration']:6.2f}s dl={r['num_downloads']:5} r={r['avg_rating']:.1f} {r['name'][:60]}")
    else:
        cat, take = sys.argv[2], float(sys.argv[3])
        d = os.path.join(HERE, 'parts', cat); os.makedirs(d, exist_ok=True)
        mp = os.path.join(HERE, 'meta', cat + '.json')
        meta = json.load(open(mp)) if os.path.exists(mp) else {}
        for fsid in sys.argv[4:]:
            r = api(f'sounds/{int(fsid)}/', fields=FIELDS)
            if 'publicdomain/zero' not in r['license'] and r['license'] != 'Creative Commons 0':
                print('NOT CC0, skipped', fsid, r['license']); continue
            raw = os.path.join(d, f'{fsid}_src.mp3')
            if not os.path.exists(raw):
                with open(raw, 'wb') as f: f.write(F.get(r['previews']['preview-hq-mp3']))
            takes = []
            if take > 0:
                F.TAKES = 8
                for n, (s, l) in enumerate(F.slices(raw, r['duration'], take)):
                    base = os.path.join(d, f'{fsid}_{n + 1}'); F.render(raw, s, l, base)
                    if os.path.exists(base + '.wav'): takes.append(os.path.basename(base + '.wav')); os.remove(base + '.mp3')
            meta[fsid] = {'name': r['name'], 'user': r['username'], 'url': r['url'], 'license': r['license'], 'dur': r['duration'], 'takes': takes}
            print(cat, fsid, len(takes), r['name'][:50])
            json.dump(meta, open(mp, 'w'), indent=1)
