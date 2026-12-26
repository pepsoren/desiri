"""work/night/sounds/listen.html: every finished sound by hero, and the recorded match, all inside the page.
A button with several takes plays the next one each time, as the game does.   . ./env.sh; $PY listen.py"""
import base64, html, os
from heroes import S, OUT, files
HERE = os.path.dirname(os.path.abspath(__file__)); TO = os.path.join(HERE, '..', 'work', 'night', 'sounds')
G = [
 ('Sunday', dict(swing='swing', swing_hit='hit', ring_windup='ring coming', ring_up='ring', ring_hit='shot stopped', ring_down='ring ends', bell_throw='bell thrown', bell_fall='bell falling', bell_land='bell lands', bell_hit='bell shot at', bell_break='bell broken', toll_windup='toll coming', toll='toll', staggered='staggered', fall_sunday='falls')),
 ('Ines', dict(ines_shot='rifle', ines_shot_far='rifle, far', ines_reload='reload', ines_miss='miss hangs', ines_recall='recall coming', ines_line='a line tightens', ines_volley='recall', ines_reel='reel', ines_ult='all at once, coming', ines_ult_go='all at once', fall_ines='falls')),
 ('Koshen', dict(claw_swing='claws', claw_hit='claws hit', rubble_lift='grabs rubble', rubble_throw='throws', rubble_hit='rubble hits', dig_scrape='digs', dig_under='digs, far end', hole_open='hole opens', hole_in='in', hole_knock='someone coming', hole_out='out', listen_plant='sign planted', listen_ping='he listens for you', ripple='a step felt', cave_start='cave-in starts', cave_rumble='cave-in coming', cave_drop='cave-in', held='stuck', fall_koshen='falls')),
 ('Merjensy', dict(beam_on='beam on', beam_loop='beam', beam_off='beam off', lamp_throw='lamp thrown', lamp_on='lamp lights', lamp_hum='lamp hum', lamp_break='lamp broken', overload_start='overload', overload_whine='overload coming', overload_burst='lamp bursts', every_light_buzz='every light coming', every_light_on='every light', seen_through='they see you', fall_merjensy='falls')),
 ('Morra', dict(bolt_fire='charge', bolt_hit='charge hits', cloth_flap='kite', stake_windup='stake coming', stake_in='stake in', stake_out='stake out', ride_windup='ride coming', ride_up='ride', sail_crack='full cloth coming', sail_open='full cloth', kite_snap='kite down', kite_up='kite back', fall_morra='falls')),
 ('Plain gun', dict(shot='shot', shot_far='shot, far', reload='reload', empty='empty', fall_gun='falls')),
 ('You', dict(hit='hit', hit_small='small hit', kill='kill', hurt='hurt', hurt_small='small hurt', near_miss='near miss', low_health='low health', ult_ready='ultimate ready')),
 ('Steps', {f'step_{h}_{s}': f'{w}, {s}' for h, w in dict(heavy='Sunday', boots='boots', paws='Koshen', thin='Merjensy').items() for s in ('stone', 'wood', 'water')} | dict(jump='jump', land_heavy='Sunday lands', land_boots='boots land', land_paws='Koshen lands', land_thin='Merjensy lands')),
 ('Match', dict(captured_us='point ours', captured_them='point theirs', stolen_us='we steal', stolen_them='they steal', tunnels='tunnels open', round_won='round won', round_lost='round lost', round_none='round, nobody', match_won='match won', match_lost='match lost', cart_loop='cart', capture_loop='capturing', ambient='air')),
]
left = set(S) - {n for _, d in G for n in d}; assert not left, left
uri = lambda p, t='ogg': f'data:audio/{t};base64,' + base64.b64encode(open(p, 'rb').read()).decode()
out = []
if os.path.exists(f'{TO}/match.mp3'): out.append(f'<h2>A match</h2><audio controls src="{uri(TO + "/match.mp3", "mpeg")}"></audio>')
for title, d in G:
    out.append(f'<h2>{title}</h2>' + ''.join(f'<button{" data-loop" if S[n]["loop"] else ""} data-src="{"|".join(uri(f"{OUT}/{f}.ogg") for f in files(n))}">{html.escape(w)}</button>' for n, w in d.items()))
open(f'{TO}/listen.html', 'w').write('''<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Sounds</title>
<style>body{background:#16181c;color:#e8e6e0;font:16px system-ui,sans-serif;max-width:820px;margin:auto;padding:20px}h2{font-size:15px;font-weight:600;margin:26px 0 10px}
button{font:inherit;color:inherit;background:#262a31;border:1px solid #3a3f48;border-radius:5px;padding:9px 14px;margin:0 6px 6px 0;cursor:pointer}button:focus-visible{outline:2px solid #e8e6e0}button.on{background:#3a5f86;border-color:#7fa6d0}audio{width:100%}</style>
''' + ''.join(out) + '''<script>
document.querySelectorAll('button').forEach(b=>{const src=b.dataset.src.split('|');let i=0,a
b.onclick=()=>{if('loop'in b.dataset&&a&&!a.paused){a.pause();b.classList.remove('on');return}
if(a)a.pause();a=new Audio(src[i++%src.length]);a.loop='loop'in b.dataset;a.play();b.classList.add('on');a.onended=()=>b.classList.remove('on')}})
</script>''')
print(os.path.getsize(f'{TO}/listen.html') // 1024, 'KB')
