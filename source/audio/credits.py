"""The Sounds part of CREDITS.md, from what the installed sounds were really made of. Leaves the rest of the file alone.
  . ./env.sh; $PY credits.py [CREDITS.md]"""
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
to = sys.argv[1] if len(sys.argv) > 1 else HERE + '/../work/join/sounds/CREDITS.md'
from heroes import S
info = {k: v for k, v in json.load(open(HERE + '/built/heroes.json')).items() if k in S}
old = json.load(open(HERE + '/meta/build.json')); info |= {k: old[k] for k in ('click', 'vote')}
assert not set(S) - set(info)
urls = {}
for name, v in info.items():
    for url, user in v['sources'].items(): urls.setdefault(url, [user, set()])[1].add(name)
lines = ['## Sounds', '', 'Everything in `sounds/` is layered and processed (by `audio/build.py` and `audio/heroes.py`) from these Freesound recordings,',
         'all CC0 1.0 (public domain, https://creativecommons.org/publicdomain/zero/1.0/).', '']
lines += [f'- {u} by {user} ({", ".join(sorted(n))})' for u, (user, n) in sorted(urls.items(), key=lambda x: (x[1][0].lower(), x[0]))]
s = open(to).read(); i = s.index('## Sounds'); j = min(k for k in (s.find('\n### ', i), s.find('\n## ', i + 5), len(s)) if k > 0)
open(to, 'w').write(s[:i] + '\n'.join(lines) + '\n' + s[j:]); print(len(urls), 'recordings by', len({u for u, _ in urls.values()}), 'people')
