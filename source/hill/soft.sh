#!/usr/bin/env bash
# ./soft.sh 1 2 t1 ... : the same pictures drawn by the processor (4 threads, lowest priority), for when the card's memory is taken. No timings.
cd "$(dirname "$0")/test"; IFS=, ; only="$*"; unset IFS; S=$PWD/../view/shots; exec 9>/tmp/hill-soft.lock; flock -n 9 || exit 3
run=$(mktemp -d); printf '#!/usr/bin/env bash\necho $$ > %q\nexport VK_ICD_FILENAMES=/run/opengl-driver/share/vulkan/icd.d/lvp_icd.x86_64.json VK_DRIVER_FILES=/run/opengl-driver/share/vulkan/icd.d/lvp_icd.x86_64.json LP_NUM_THREADS=4\nexec nice -n 19 godot --path %q --windowed --resolution 160x90 --audio-driver Dummy res://tests/hill/views.tscn -- --quick --only=%q --out=%q --size=%q > %q 2>&1\n' "$run/pid" "$PWD" "$only" "$S" "${SIZE:-900}" "$S/soft.txt" > $run/go; chmod +x $run/go
trap 'kill $(cat $run/pid) 2>/dev/null; rm -r $run' EXIT
hyprctl dispatch "hl.dsp.exec_cmd(\"$run/go\", { workspace = \"5 silent\" })" >/dev/null; sleep 2
for i in $(seq ${SECS:-110}); do kill -0 $(cat $run/pid) 2>/dev/null || break; sleep 1; done; grep -E "Vulkan|rror:| ms," $S/soft.txt | head -20
