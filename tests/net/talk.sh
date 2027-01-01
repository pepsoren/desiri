#!/usr/bin/env bash
# Friends hear the same words at the same moment, and nothing the other crew says but its ultimates. A dedicated
# server with a match going on and three people. Headless, about 70 s.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
run() { nice -n 19 timeout 115 godot --headless --audio-driver Dummy --path . res://tests/net/talk_test.tscn -- --role="$1" > "$dir/$1" 2>&1 & }
run server; run ana; run bo; run cy
wait
grep -hE '^server:|^never|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$dir"/*
python3 - "$dir" <<'PY'
import re, sys
failed = 0
def check(ok, what):
    global failed
    failed += not ok
    print(("  ok    " if ok else "  FAIL  ") + what)
told = [(int(a), float(b), c) for a, b, c in re.findall(r"^told (\d) ([\d.]+) (\S+)$", open(sys.argv[1] + "/server").read(), re.M)]
crews = {}
for role in ("ana", "bo", "cy"):
    t = open(f"{sys.argv[1]}/{role}").read()
    m = re.search(r"^crew (\d)", t, re.M)
    if m and "\ndone" in t:
        crews.setdefault(int(m[1]), []).append((role, [(float(a), b) for a, b in re.findall(r"^heard ([\d.]+) (\S+)$", t, re.M)]))
check(sorted(map(len, crews.values())) == [1, 2], f"three people got in, on both crews { {c: len(v) for c, v in crews.items()} }")
for crew, people in crews.items():
    small = [[(t, s) for t, s in heard if "_ult" not in s] for _, heard in people]
    own = [s for c, _, s in told if c == crew]
    for (role, _), heard in zip(people, small):
        words = [s for _, s in heard]
        check(len(words) >= 1 and set(words) <= set(own), f"{role}, crew {crew}: heard {len(words)} of the {len(own)} things said, all of them its own crew's")
    if len(people) == 2:
        a, b = small
        same = [(x, y) for x in a for y in b if x[1] == y[1] and abs(x[0] - y[0]) < 0.4]
        off = max((abs(x[0] - y[0]) for x, y in same), default=9)
        check(len(same) >= max(len(a), len(b)) - 1, f"the two friends heard the same: {len(same)} lines of {len(a)} and {len(b)}, at most {off:.2f} s apart")
        ults = [sorted(s for _, s in heard if "_ult" in s) for _, heard in people]
        check(ults[0] and ults[0] == ults[1], f"and the same calls of ultimates ({len(ults[0])})")
print(f"talk: {failed} failed")
sys.exit(bool(failed))
PY
code=$?
grep -qE "SCRIPT ERROR|Parse Error" "$dir"/* && code=1
exit "$code"
