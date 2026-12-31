#!/usr/bin/env bash
# Lejen for the game: ./lejen_game.sh <checkout>   body (thinner), three arms, pistol, holds -> art/
cd "$(dirname "$0")"; J=$(realpath "$1") || exit 2; [ -d "$J/art" ] || exit 2; B=/nix/store/537ypgh95iqbybx14nbqy7c0g76kjia3-blender-5.1.1/bin/blender
rm -f out/lejen_game_rigged.glb; [ "$2" = arms ] && cp "$J/art/lejen_rigged.glb" out/lejen_game_rigged.glb || NOPIC=1 ./rigs.sh lejen_game
[ -f out/lejen_game_rigged.glb ] || { echo "no body"; exit 1; }
OMP_NUM_THREADS=1 nice -n 19 timeout 110 $B -b -t 1 --factory-startup -P build/lejen_game.py -- "$J/art" > out/build-lejen_game.log 2>&1; grep -hE "^ARMS|Error|line " out/build-lejen_game.log
cp out/lejen_game_rigged.glb "$J/art/lejen_rigged.glb"; ls -la "$J"/art/lejen*.glb
