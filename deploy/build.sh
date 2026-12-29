#!/usr/bin/env bash
# Builds what is committed here. Both sides must come from the same commit: build and push together.
#   deploy/build.sh [all|server|windows|linux|front|grapple]
# grapple: both systems for the grapple launcher, the data beside the program, so that an update is small:
# builds/grapple/<version>/{linux,windows}
# Server: build/server. For friends: ~/projects/hero-shooter/builds/Desiri-<version>-{windows.zip,linux.tar.gz}
set -euo pipefail
cd "$(dirname "$0")/.."
what=${1:-all}
root=~/projects/hero-shooter
gate=$root/tools/gate.sh
out=${DESIRI_BUILDS:-$root/builds}
templates=~/.local/share/godot/export_templates/4.7.2.stable
version=$(cat deploy/VERSION).$(git rev-list --count HEAD)
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  [ -n "${DESIRI_DIRTY:-}" ] || { echo "commit first: a build must be a commit"; exit 1; }
  version=$version+
fi
mkdir -p build "$out"

front() {
  (cd deploy/front && CGO_ENABLED=0 GOFLAGS=-buildvcs=false nix shell nixpkgs#go -c go build -trimpath -ldflags "-s -w" -o ../../build/front .)
  echo "build/front"
}

export_one() { # preset, file
  rm -rf "$(dirname "$2")"; mkdir -p "$(dirname "$2")"
  timeout 1500 "$gate" timeout 280 godot --headless --path . --export-release "$1" "$2" > "build/$1.log" 2>&1 || true
  if [ ! -s "$2" ] || grep -qE "SCRIPT ERROR|Parse Error|export templates.*missing|Export failed|Cannot export" "build/$1.log"; then
    grep -E "ERROR|WARNING" "build/$1.log" | head; echo "export of $1 failed, see build/$1.log"; exit 1
  fi
}

ready() { # once: templates there, project imported, version stamped
  [ -f "$templates/linux_release.x86_64" ] && [ -f "$templates/windows_release_x86_64.exe" ] || {
    echo "Godot 4.7.2 export templates missing in $templates (godotengine releases, check SHA512-SUMS.txt)"; exit 1; }
  timeout 1500 "$gate" timeout 280 godot --headless --path . --import > build/import.log 2>&1 || true
  timeout 1500 "$gate" timeout 60 godot --headless --path . --script res://tools/stamp.gd -- "$version" 2>/dev/null | grep stamped
}

server() {
  export_one Server build/server/desiri
  # it starts, and misses nothing that the export left out
  (cd build/server && timeout 9 ../front -listen 127.0.0.1:8906 -ws 127.0.0.1:8907 -game 127.0.0.1:8908 -tell 127.0.0.1:8909 -- \
    ./desiri --headless -- --server --port=8908 --front=8909 > ../started.log 2>&1) &
  sleep 7; local how; how=$(build/front -ask 127.0.0.1:8906 || true); wait
  case $how in *'"up":true'*) ;; *) echo "the built server does not start, see build/started.log"; exit 1 ;; esac
  if grep -E "ERROR" build/started.log | head -5 | grep .; then echo "the built server starts with errors, see build/started.log"; exit 1; fi
  ls -la build/server
}
windows() {
  export_one Windows build/windows/Desiri.exe
  python3 -I - "$version" "$out" <<'P'
import sys, zipfile
name = f"{sys.argv[2]}/Desiri-{sys.argv[1]}-windows.zip"
with zipfile.ZipFile(name, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
    z.write("build/windows/Desiri.exe", "Desiri/Desiri.exe")
print(name)
P
}
linux() {
  export_one Linux build/linux/Desiri.x86_64
  chmod +x build/linux/Desiri.x86_64
  # it starts, and misses nothing that the export left out (the Windows one holds the same files)
  timeout 1500 "$gate" timeout 12 build/linux/Desiri.x86_64 --headless -- --scripted --host --port=8905 > build/started.log 2>&1 || true
  if grep -E "SCRIPT ERROR|Can't open|Cannot open|Failed loading|does not exist" build/started.log | head -5 | grep .; then
    echo "the built game misses something, see build/started.log"; exit 1
  fi
  tar -C build --transform 's/^linux/Desiri/' -czf "$out/Desiri-$version-linux.tar.gz" linux/Desiri.x86_64
  echo "$out/Desiri-$version-linux.tar.gz"
}

grapple() {
  local to="$out/grapple/$version" s
  export_one LinuxGrapple build/grapple/linux/Desiri.x86_64
  export_one WindowsGrapple build/grapple/windows/Desiri.exe
  chmod +x build/grapple/linux/Desiri.x86_64
  timeout 1500 "$gate" timeout 12 build/grapple/linux/Desiri.x86_64 --headless -- --scripted --host --port=8905 > build/started.log 2>&1 || true
  if grep -E "SCRIPT ERROR|Can't open|Cannot open|Failed loading|does not exist" build/started.log | head -5 | grep .; then
    echo "the built game misses something, see build/started.log"; exit 1
  fi
  [ -e "$to" ] && { echo "$to is there already"; exit 1; }
  mkdir -p "$to"
  for s in linux windows; do cp -r --reflink=auto "build/grapple/$s" "$to/$s"; done
  ls -la "$to"/*
}

case $what in
  front) front ;;
  server) ready; front; server ;;
  windows|linux|grapple) ready; $what ;;
  all) ready; front; server; windows; linux ;;
  *) echo "all, server, windows, linux, grapple or front"; exit 2 ;;
esac
echo "version $version"
