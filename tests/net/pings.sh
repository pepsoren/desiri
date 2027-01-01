#!/usr/bin/env bash
# A ping reaches the pinger's crew and nobody else, over the network. A dedicated server and three people.
# Headless, about 25 s.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.." || exit 2
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
run() { nice -n 19 timeout 70 godot --headless --path . res://tests/net/pings_test.tscn -- --role="$1" > "$dir/$1" 2>&1 & }
run server; server=$!
run ana; run bo; run cy
wait
grep -hE '^server:|^saw|^never|SCRIPT ERROR|Parse Error|^ +at: .*\.gd' "$dir"/*
python3 - "$dir" <<'PY'
import re, sys
saw = {}
for role in ("ana", "bo", "cy"):
    m = re.search(r"^saw role=\w+ id=(\d+) crew=(\d) got=([\d,]*)$", open(f"{sys.argv[1]}/{role}").read(), re.M)
    if m:
        saw[int(m[1])] = (int(m[2]), {int(x) for x in m[3].split(",") if x})
failed = 0
def check(ok, what):
    global failed
    failed += not ok
    print(("  ok    " if ok else "  FAIL  ") + what)
crews = sorted(crew for crew, _ in saw.values())
check(len(saw) == 3 and crews[0] != crews[-1], f"three people got in, on both crews {crews}")
for me, (crew, got) in saw.items():
    own = {i for i, (c, _) in saw.items() if c == crew}
    check(got == own, f"crew {crew}, {len(own)} of us: the pings of my own crew reached me ({len(got & own)}) and none of the others ({len(got - own)})")
print(f"pings: {failed} failed")
sys.exit(bool(failed))
PY
code=$?
grep -qE "SCRIPT ERROR|Parse Error" "$dir"/* && code=1
exit "$code"
