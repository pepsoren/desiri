#!/usr/bin/env bash
# The city's look out of the city's layout: map/city/look.glb, sails.glb and lamps.json. Run it after any change of map/map_data.gd.
# About a minute. RAYS=12 for a quick look (48 is the finished one). PY: a python with numpy, scipy, shapely and embreex.
set -e; cd "$(dirname "$0")"; PY=${PY:-~/projects/hero-shooter/work/hill/.venv/bin/python}
nice -n 19 godot --headless --path ../.. -s res://tools/city/dump.gd > /dev/null
nice -n 19 "$PY" city.py; nice -n 19 godot --headless --path ../.. --import > /dev/null 2>&1; ls -la ../../map/city
