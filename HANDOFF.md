# Handoff: Lowline, Blackwater Lock, Vice District (2026-12-18)

## Done and committed
- Catalog v6: LOWLINE 8, BLACKWATER_LOCK 9, VICE_DISTRICT 10, CITY_TO_MOON 11, JOURNEY 12. `LEGACY_MAPS_V5` migrates old saves. 9 and 10 are in `UPCOMING_ARENAS`, so `MapCatalog.arenas()`, `is_arena()`, the menu, settings loading and the room admin "map" message never offer them.
- Settings: a saved `last_world` of -1 (unset) is no longer run through migration. Saved arena ids must pass `is_arena` or `is_open_world`.
- `lowline.gd`: full greybox (boulevard loop, roofed bus depot with two offices, night market with a bike alley, court, walkway at 7 m, radio roof at 14 m with two stair routes, two walled motor pools, expressway landmark). 12 spawns, 16 weapon spots, 9 pickups, 5 registered stair flights, separate `nav_*` and `vehicle_*` graphs. Wired in `game.gd` (`LARGE_MAPS` and the `_build_arena` arm).
- Bots: `road_only` maps (Lowline) make a bot leave its vehicle when the road ends under a target on another level (`arena_riding.gd`).
- Tests: arena_check (129/0, reserved ids asserted not offered), ramp_check (Lowline 5 flights pass both ways), menu_check 123/0, weapon_check 23/0. `weapon_check` and `weapons_overhaul_check` loop `MapCatalog.arenas()`.

## Update: all three arenas now exist
- `blackwater_lock.gd` and `vice_district.gd` are built (shared bookkeeping in `arena_site.gd`) and registered in `game.gd`, `map_catalog.gd` (`UPCOMING_ARENAS` is empty, all three are in `VEHICLE_MAPS`), `tools/ramp_check.gd` and `tools/arena_play.gd`.
- arena_check 153/0 across all 11 arenas; menu_check 123/0; ramp_check: every Lowline, Blackwater and Vice flight walks up and down; the only failures are the old Salvage Yard and Dustbowl ones.
- arena_play: Vice District passes. Lowline and Blackwater bots stopped short before the last graph fixes (nodes added under the radio balcony and under the upper bridge); not re-run.
- Lowline's motor pools used to face their own walls; fixed (yaw).

## Still not done
- No art pass or screenshots reviewed on any of the three; they are flat greyboxes with lit windows and a few signs.
- No real car or bike driven on them (`vehicle_check` and `vehicle_ride_check` are still Quarry-only), no vehicle-route harness, no multiplayer test, no performance numbers.
- Vice District has no hotel podium or widened parking hub (the bypass is a plain 14 m tunnel with parked boxes and two stairwells).
- Blackwater's pump houses are boxes with two doors; the chamber has no water.
- menu_check has no v5 to v6 migration case.
- No Windows export or desktop shortcut refresh.
