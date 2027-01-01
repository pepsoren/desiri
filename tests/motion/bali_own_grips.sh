#!/usr/bin/env bash
# Closes the fingers of Bali's own hands round the shaft, see bali_own_grips.gd: tests/motion/bali_own_grips.sh [look]. Each hand by itself.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
for i in 0 1; do
	../../../tools/gate.sh timeout 150 godot --headless --path . --script res://tests/motion/bali_own_grips.gd -- $i "$dir/$i.json" "$@" > "$dir/$i" 2>&1 &
done
wait
for i in 0 1; do grep -hE "^RESULT|^[RL] lies|SCRIPT ERROR|Parse Error|^ +at: .*res://" "$dir/$i" | head -20; done
[ -s "$dir/0.json" ] && [ -s "$dir/1.json" ] || exit 0
python3 - "$dir" <<'P'
import json, sys
out = '''extends RefCounted
## How the fingers of Bali's own hands are bent round the shaft, for every slant it lies across the palm at: for the right and
## the left hand, per slant, the joints as motion/shaft_arms.gd has them in NAMES. Worked out by tests/motion/bali_own_grips.sh.
const SLANTS := [-0.40, -0.10, 0.20, 0.45, 0.66]
const HELD := [
'''
for i in (0, 1):
    out += '\t[\n' + ''.join('\t\t%s,\n' % json.dumps(row) for row in json.load(open(f'{sys.argv[1]}/{i}.json'))) + '\t],\n'
open('heroes/bali_own_grips.gd', 'w').write(out + ']\n')
P
