#!/usr/bin/env bash
# One sheet for each hero from the pictures of tests/vfx/shots.tscn: a row for each effect, start to end.
#   tests/vfx/sheets.sh <folder> [hero...]      -> <folder>/<hero>.png
# Where the effect is far off, the middle of the picture is cut out and shown larger.
cd "$(dirname "$0")/../.." || exit 1
out=$(realpath "$1"); shift
font=$(find ui art -name "*.ttf" | head -1)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
declare -A rows
rows[sunday]="own_swing seen_swing own_ring seen_ring own_drop seen_drop seen_bell bell_break own_toll seen_toll"
rows[ines]="own_shot own_wall seen_shot own_recall seen_recall own_reel own_bore seen_bore faced_bore"
rows[merjensy]="own_beam seen_beam own_lamp seen_lamp seen_feed lamp_break seen_overload seen_light"
rows[koshen]="own_claws seen_claws own_rubble seen_rubble seen_dig seen_hole seen_listen seen_cave seen_held"
rows[morra]="own_bolt seen_bolt seen_kite seen_stake seen_ride kite_down seen_cloth"
rows[people]="kill spawn land run"
rows[world]="cart_hit captured stolen water_shot water_fall water_wade through"
for hero in "${@:-sunday ines merjensy koshen morra people world}"; do for h in $hero; do
	n=0
	for r in ${rows[$h]}; do
		files=$(ls screens/vfx/"${h}_${r}"_[0-9][0-9][0-9].png 2>/dev/null | head -6)
		[ -n "$files" ] || continue
		cut=(-gravity center -crop 620x349+0-20 +repage)
		case $r in own_*|*light|*cloth|*toll|captured|stolen) cut=();; esac
		n=$((n + 1))
		(
			i=$(printf %02d $n)
			magick montage ${font:+-font "$font"} $files -resize 50% "${cut[@]}" -resize 480x270 -tile 6x1 -geometry +3+3 -background '#0d1214' -depth 8 "$tmp/p$i.png"
			magick -background '#0d1214' -fill '#e9e2d2' ${font:+-font "$font"} -pointsize 26 label:" ${r//_/ }" "$tmp/n$i.png"
			magick "$tmp/n$i.png" "$tmp/p$i.png" +repage -background '#0d1214' -append "$tmp/$i.png"
		) &
		[ $(jobs -r | wc -l) -ge 3 ] && wait -n
	done
	wait
	[ $n -gt 0 ] && magick "$tmp"/[0-9][0-9].png +repage -background '#0d1214' -append -bordercolor '#0d1214' -border 14 "$out/$h.png"
	rm -f "$tmp"/*.png
done; done
