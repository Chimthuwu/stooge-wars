#!/usr/bin/env bash
# Runs every strict test headless and exits 1 if any fails or hangs.
#   bash tools/run_tests.sh            (set GODOT to the engine binary if it is not `godot`)
# Diagnostics (city_perf, city_shot, gun_shot, arena_shot, map, train_probe) are not run here.
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.." || exit 1
TESTS="jurassic_dino_check living_vice_check zombie_vice_check zombie_body_check menu_check beauty_check pickup_check weapon_check bot_check portal_gun_check city_probe depths_collision_check hell_check journey_check journey_recovery journey_branches journey_spiral hell_monkey_check bug_check hell_play descent_check highway_drive city_walk jungle_city_check city_biome_check arena_check jurassic_check vault_check retro_cycle_check validate_vault arena_play ramp_check body_motion_check weapons_overhaul_check energy_check journey_world_check percussion_check deck16_import_check deck16_play deck16_lift_check continuous_check five_guns_check match_rules_check vehicle_check vehicle_ride_check vehicle_air_drift_check flight_controls_check handling_check weather_check lowline_transit_check roadkill_check swarm_check lowline_walk_check kickflip_walk_check neon_walk_check spaceport_check dustbowl_clock_check invasion_check invasion_net_check invasion_maps_check hog_check invasion_roster_check jurassic_survival_check jurassic_ost_check third_person_check race_check redline_check zombie_maps_check midnight_check arena_life_check civil_traffic_check corpse_check livery_check livery_menu_check rail_check horizon_check surface_check ghost_check destruction_check hog_lines_check metro_check ruin_check dream_plan_check dream_check dream_moves dream_gates_check dream_down dream_climb"
# Shards use separate user profiles. Default remains one real-time process.
bad=0
index=0
args=()
if [ -n "$TEST_FIXED_FPS" ]; then args+=(--fixed-fps "$TEST_FIXED_FPS"); fi
for t in $TESTS; do
  if (( index++ % ${TEST_SHARDS:-1} != ${TEST_SHARD:-0} )); then continue; fi
  echo "RUN $t"
  out=$(timeout 900 "$GODOT" "${args[@]}" --headless --path . --script "res://tools/$t.gd" 2>&1)
  code=$?
  echo "$out" | grep -E "^RESULT" | tail -1
  if [ $code -ne 0 ] || grep -q "SCRIPT ERROR" <<< "$out"; then echo "FAILED $t (exit $code)"; echo "$out" | grep -E "CHECK FAIL|^FAIL |SCRIPT ERROR" | head -5; bad=1; fi
done
[ $bad -eq 0 ] && echo "ALL STRICT TESTS PASSED" || echo "SOME TESTS FAILED"
exit $bad
