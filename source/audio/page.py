"""audio/listen.html: one button per shipped sound and the ten-second fight, everything inside the page."""
import base64, html, json, os
HERE = os.path.dirname(os.path.abspath(__file__))
info = json.load(open(os.path.join(HERE, 'meta', 'build.json')))
GROUPS = [
    ('Your gun', ['shot_1', 'shot_2', 'shot_3', 'shot_4', 'reload', 'empty']),
    ('Other guns', ['shot_far_1', 'shot_far_2', 'shot_far_3']),
    ('Hits', ['hit', 'kill', 'hurt_1', 'hurt_2', 'hurt_3']),
    ('Feet', [f'step_{s}_{i}' for s in ('water', 'stone', 'wood') for i in (1, 2, 3, 4)] + ['jump', 'land_1', 'land_2']),
    ('Cart and point', ['cart_loop', 'capture_loop']),
    ('Good news', ['captured_us', 'stolen_us', 'round_won', 'match_won']),
    ('Bad news', ['captured_them', 'stolen_them', 'round_lost', 'match_lost']),
    ('Other news', ['tunnels', 'round_none']),
    ('Menu and air', ['click', 'vote', 'ambient']),
]
assert sorted(n for _, g in GROUPS for n in g) == sorted(info), 'page and sound list differ'


def uri(path):
    return 'data:audio/ogg;base64,' + base64.b64encode(open(path, 'rb').read()).decode()


def button(name, path, label=None):
    loop = ' data-loop' if name.endswith('_loop') or name == 'ambient' else ''
    return f'<button{loop} data-src="{uri(path)}">{html.escape(label or name.replace("_", " "))}</button>'


parts = ['<section><h2>Ten players, ten seconds</h2>' + button('fight', os.path.join(HERE, 'meta', 'fight.ogg'), 'the fight') + '</section>']
for title, names in GROUPS:
    parts.append(f'<section><h2>{title}</h2>' + ''.join(button(n, os.path.join(HERE, '..', 'game', 'sounds', n + '.ogg')) for n in names) + '</section>')
page = '''<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Hero shooter sounds</title>
<style>body{background:#16181c;color:#e6e6e6;font:16px system-ui,sans-serif;max-width:760px;margin:auto;padding:16px}
h2{font-size:14px;color:#9aa0a8;margin:22px 0 8px}button{font:inherit;color:inherit;background:#262a31;border:1px solid #3a3f48;border-radius:6px;padding:9px 14px;margin:0 6px 6px 0;cursor:pointer}
button.on{background:#2563c0;border-color:#3d8bfd}</style>
''' + ''.join(parts) + '''
<script>
let playing = new Set()
document.querySelectorAll('button').forEach(b => b.onclick = () => {
  const loop = 'loop' in b.dataset
  if (b.audio && !b.audio.paused && (loop || b.textContent === 'the fight')) { b.audio.pause(); b.classList.remove('on'); return }
  const a = loop ? (b.audio ||= new Audio(b.dataset.src)) : (b.audio = new Audio(b.dataset.src))
  a.loop = loop; a.currentTime = 0; a.play(); b.classList.add('on')
  a.onended = () => b.classList.remove('on')
})
</script>
'''
open(os.path.join(HERE, 'listen.html'), 'w').write(page)
print(len(page) // 1024, 'KB')
