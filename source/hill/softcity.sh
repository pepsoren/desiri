#!/usr/bin/env bash
# ./softcity.sh <game folder> <out folder> names... : tests/look/views.gd drawn by the processor
g=$(realpath $1); o=$(realpath -m $2); shift 2; mkdir -p $o; exec 9>/tmp/hill-soft.lock; flock -n 9 || exit 3
run=$(mktemp -d); I=/run/opengl-driver/share/vulkan/icd.d/lvp_icd.x86_64.json
printf '#!/usr/bin/env bash\necho $$ > %q\nexport VIEW_W=960 VK_ICD_FILENAMES=%s VK_DRIVER_FILES=%s LP_NUM_THREADS=4\nexec nice -n 19 godot --path %q --windowed --resolution 160x90 --audio-driver Dummy --script res://tests/look/views.gd -- %q %s > %q 2>&1\n' $run/pid $I $I $g $o "$*" $o/soft.txt > $run/go; chmod +x $run/go
trap 'kill $(cat $run/pid) 2>/dev/null; rm -r $run' EXIT
hyprctl dispatch "hl.dsp.exec_cmd(\"$run/go\", { workspace = \"5 silent\" })" >/dev/null; sleep 2
for i in $(seq ${SECS:-80}); do kill -0 $(cat $run/pid) 2>/dev/null || break; sleep 1; done; grep -E "rror|saved" $o/soft.txt | head
