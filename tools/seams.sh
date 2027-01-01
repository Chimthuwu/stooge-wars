#!/usr/bin/env bash
# After a map has changed: finds the surfaces that share a plane and ranks their materials in seams.json (seams.gd).
#   bash tools/seams.sh 8 10        these maps (needs a window: it opens on the second screen)
# The platformer (23) is scanned in five parts. What it prints as "still level" is left to fix by hand.
set -u
cd "$(dirname "$0")/.."
T="${TMPDIR:-/tmp}/seams"; mkdir -p "$T"
dump() { MAP=$1 BOX="$3" LEAST=$4 godot --screen 1 --path . --script res://tools/zfight_dump.gd -- "$(cygpath -m "$T/$2")" 2>&1 | grep -E 'DUMP|SCRIPT ERROR'; }
for m in "$@"; do
	if [ "$m" = 23 ]; then
		i=0; list=""
		for b in "30,105,-103,150,-27,210,104,150" "-66,318,-85,150,-68,424,-84,150" "-30,532,104,150,68,648,-83,150" "-63,818,87,150,0,1500,0,420" "-116,155,319,120,182,260,-316,120,0,-400,0,400"; do
			i=$((i + 1)); dump 23 "23_$i" "$b" 0.05; list="$list,$(cygpath -m "$T/23_$i")"
		done
		python tools/zfight_find.py "${list#,}" 20; mv "$T/23_1.ranks" "$T/23.ranks"
	else
		dump "$m" "$m" "" 0.02; python tools/zfight_find.py "$(cygpath -m "$T/$m")" 20
	fi
	python tools/seams_put.py "$m" "$(cygpath -m "$T/$m.ranks")"
done
