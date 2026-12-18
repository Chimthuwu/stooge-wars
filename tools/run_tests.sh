#!/usr/bin/env bash
# Runs every strict test headless and exits 1 if any fails or hangs.
#   bash tools/run_tests.sh            (set GODOT to the engine binary if it is not `godot`)
# Diagnostics (city_perf, city_shot, gun_shot, arena_shot, map, train_probe) are not run here.
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.." || exit 1
TESTS="menu_check beauty_check pickup_check weapon_check bot_check portal_gun_check city_probe depths_collision_check hell_check journey_check journey_recovery journey_branches journey_spiral hell_monkey_check bug_check hell_play descent_check highway_drive city_walk jungle_city_check city_biome_check arena_check arena_play ramp_check body_motion_check weapons_overhaul_check journey_world_check percussion_check deck16_import_check deck16_play deck16_lift_check continuous_check five_guns_check match_rules_check vehicle_check vehicle_ride_check flight_controls_check lowline_transit_check spaceport_check dustbowl_clock_check"
bad=0
for t in $TESTS; do
  out=$(timeout 900 "$GODOT" --headless --path . --script "res://tools/$t.gd" 2>&1)
  code=$?
  echo "$out" | grep -E "^RESULT" | tail -1
  if [ $code -ne 0 ]; then echo "FAILED $t (exit $code)"; echo "$out" | grep -E "CHECK FAIL|SCRIPT ERROR" | head -5; bad=1; fi
done
[ $bad -eq 0 ] && echo "ALL STRICT TESTS PASSED" || echo "SOME TESTS FAILED"
exit $bad
