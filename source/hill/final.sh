#!/usr/bin/env bash
# build with fine shadow, import, all pictures, the map from above. -> view/shots, out/final.txt
cd "$(dirname "$0")"; export OMP_NUM_THREADS=1
RAYS=${RAYS:-48} nice .venv/bin/python build/build.py > out/b.log 2>&1; tail -1 out/b.log; cp out/look.glb test/map/hill/look/; cmp out/solid.bin test/map/hill/solid.bin || echo "GROUND DIFFERS"
timeout 100 nice -n 19 godot --headless --path test --import 2>&1 | grep -E "SCRIPT|SHADER|Parse"
./shoot.sh 1 2 3 4 5 6 7 8 9 s1 s2 t1 t2 t3 t4 t5 t6 p1 p2 h1 h2 h3 h4 h5 b1 v1 v2 v3
EXTRA="--map=$PWD/out/map.jpg" ./shoot.sh none | tail -1
