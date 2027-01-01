#!/usr/bin/env bash
# Works out heroes/bali_own_elbows.gd, see bali_own_elbows.gd: tests/motion/bali_own_elbows.sh [move ...]. Each arm by itself, half a minute.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
for i in 0 1; do
	../../../tools/gate.sh timeout 60 godot --headless --path . --script res://tests/motion/bali_own_elbows.gd -- $i "$dir/$i.json" "$@" > "$dir/$i" 2>&1 &
done
wait
for i in 0 1; do grep -hE "^RESULT|^[a-z_]+ +[RL]  |SCRIPT ERROR|Parse Error|^ +at: .*res://" "$dir/$i" | cut -c1-${WIDE:-330}; done
[ -s "$dir/0.json" ] && [ -s "$dir/1.json" ] || { echo "nothing written"; exit 1; }
python3 - "$dir" <<'P'
import json, re, sys
path = 'heroes/bali_own_elbows.gd'
now = [{}, {}]
for line in open(path): # what is there already
    m = re.match(r'const (STANDS|AT)', line)
    if m: which = now[m[1] == 'AT']
    m = re.match(r'\t"(\w+)": (.*),$', line)
    if m: which[m[1]] = {int(k): v for k, v in json.loads(re.sub(r'(\d+): \[', r'"\1": [', m[2])).items()}
for i in (0, 1):
    for mine, new in zip(now, json.load(open(f'{sys.argv[1]}/{i}.json'))):
        for m, parts in new.items(): mine.setdefault(m, {}).update({int(k): v for k, v in parts.items()})
out = '''extends RefCounted
## Where Bali's own elbows and shoulders are, in his own view: part of a pose (heroes/bali_own.gd: ER, EL,
## SR, SL) -> [[seconds, x, y, z], ...]. Worked out by tests/motion/bali_own_elbows.sh, not written by hand.
'''
for name, its in zip(('STANDS', 'AT'), now):
    out += f'const {name} := {{\n' + ''.join('\t"%s": {%s},\n' % (m, ', '.join(f'{k}: {json.dumps(v)}' for k, v in sorted(p.items()))) for m, p in its.items()) + '}\n'
open(path, 'w').write(out)
P
