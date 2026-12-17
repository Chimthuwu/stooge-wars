# Handoff: Lowline, Blackwater Lock, Vice District (2026-12-18)

## Done and committed
- Catalog v6: LOWLINE 8, BLACKWATER_LOCK 9, VICE_DISTRICT 10, CITY_TO_MOON 11, JOURNEY 12. `LEGACY_MAPS_V5` migrates old saves. 9 and 10 are in `UPCOMING_ARENAS`, so `MapCatalog.arenas()`, `is_arena()`, the menu, settings loading and the room admin "map" message never offer them.
- Settings: a saved `last_world` of -1 (unset) is no longer run through migration. Saved arena ids must pass `is_arena` or `is_open_world`.
- `lowline.gd`: full greybox (boulevard loop, roofed bus depot with two offices, night market with a bike alley, court, walkway at 7 m, radio roof at 14 m with two stair routes, two walled motor pools, expressway landmark). 12 spawns, 16 weapon spots, 9 pickups, 5 registered stair flights, separate `nav_*` and `vehicle_*` graphs. Wired in `game.gd` (`LARGE_MAPS` and the `_build_arena` arm).
- Bots: `road_only` maps (Lowline) make a bot leave its vehicle when the road ends under a target on another level (`arena_riding.gd`).
- Tests: arena_check (129/0, reserved ids asserted not offered), ramp_check (Lowline 5 flights pass both ways), menu_check 123/0, weapon_check 23/0. `weapon_check` and `weapons_overhaul_check` loop `MapCatalog.arenas()`.

## Known failures and gaps
- `tools/arena_play.gd` Lowline: the bot ends 19.5 m from the roof target (needs 9 m). Park target is the radio roof; the bot drives, dismounts, then runs out of the 60 s budget. Quarry also failed in the last run though its path is untouched (randomised). Salvage Yard and Psychosis Basin fail there too. ramp_check fails on Salvage Yard and Dustbowl. None were checked against a baseline.
- Not done: Lowline art pass (flat greybox, no screenshots reviewed), real bike and car driving tests on Lowline (`vehicle_check`, `vehicle_ride_check` are still Quarry-only), a vehicle-route harness, a menu_check v5->v6 migration case, arena_shot entries, performance numbers, multiplayer test.
- Not started: `blackwater_lock.gd` and `vice_district.gd`. Specs are in `VOLLEYOS INSTRUCTIONS.txt`. To build each: write the file, add it to `LARGE_MAPS` and the `_build_arena` chain in `game.gd`, remove its id from `UPCOMING_ARENAS`, add it to `VEHICLE_MAPS`, and add it to the MAPS lists in ramp_check and arena_play with a `_park` case.
- No Windows export or web publish was done from this change.
