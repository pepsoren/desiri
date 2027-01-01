#!/usr/bin/env bash
# Only whether the scripts parse: tests/motion/check.sh [files...]   One turn at the gate for all of them.
export XDG_DATA_HOME="${TEST_HOME:-/tmp/desiri-tests}" # a test never touches the settings and card sets of whoever plays here
cd "$(dirname "$0")/../.."; [ -n "$GATED" ] || GATED=1 exec ../../../tools/gate.sh tests/motion/check.sh "$@"
[ $# -gt 0 ] || set -- motion/*.gd desiri_look/figure.gd heroes/*_body.gd
for f in "$@"; do echo "- $f"; timeout 40 godot --headless --path . --check-only --script "res://$f" 2>&1 | grep -E "ERROR|at:" | grep -v "leaked\|resources still\|cleanup" | head -12; done
