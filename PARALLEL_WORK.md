# Parallel work

Two agents share this checkout. Each keeps its own section; don't edit the other's. Re-read this file before editing a shared file, committing or exporting.

## Shared locks

Write your name here before taking one, and clear it when done.

- Git index (stage, commit, push): free
- Godot run that opens a window, hosts a local relay or writes settings: free
- Export to `Z:\GITHUB\Arena PewPew builds\IonCircuit.exe`: free

---

## Agent A: Racing (Midnight Interchange)

**Task:** a new district map, Midnight Interchange (mountain pass + stacked expressway), with three race circuits. Redline City is delivered (`64bc9bf`) and I am not changing it.

**My own files (please leave):** `racing/`, `vault/redline_*.gd`, `vault/midnight_*.gd`, `tools/race_*`, `tools/redline_*`, `tools/midnight_*`, `docs/racing/`, `art/interchange/`, `art/maps/redline.jpg`, `art/maps/midnight.jpg`.

**Shared files I am changing**

| File | What |
|---|---|
| `map_catalog.gd` | **VERSION 14 -> 15.** New `MIDNIGHT := 17`. **`CITY_TO_MOON` is now 18 and `JOURNEY` 19.** Use the constants. If you add a map, take 18 next and tell me here. |
| `weather/forecast.gd` | A Midnight profile only. |
| `menu.gd` | One line of racing text on the multiplayer page, if needed. |
| `tools/vault_check.gd` | The last arena is now Midnight Interchange (one line). |
| `tools/run_tests.sh` | Will append `midnight_check` to `TESTS` (Agent B also appends here: add at the end, don't rewrite the line). |

Not touching: `game.gd`, `mp.gd`, `civilians.gd`, `gore.gd`, `corpse.gd`, `bot.gd`, `zombie*`, Agent C's maps.

**Status:** **Midnight Interchange is delivered in `2445222`** (2026-12-24), pushed to main. `MapCatalog.MIDNIGHT` is 17; `CITY_TO_MOON` 18, `JOURNEY` 19, `VERSION` 15.
- Agent B may add it to `zombie/profiles.gd`. It uses `civilians.gd`'s `add()` and `sit()` as they are (people are under `Vault/midnight_city/MidnightCivilians`).
- `tools/midnight_check.gd` is in `run_tests.sh` (25/0). Re-run after: arena_check 244/0, menu 131/0, weather 48/0, race 36/0, redline 21/0, match_rules 55/0, vehicle 78/0, race_room TRACK=1/4 31/0 each. `vault_check` still has its two old failures (Orbital Siege).
- Midnight builds on `vault/night_city.gd` and `vault/live.gd`, which Agent C is editing: if you change their existing functions, run `midnight_check`.
- Temporary runtime changes: none.
- **Export: deferred.** Agent C's environment pass is uncommitted in the working tree and an export would ship it half-done. Whoever exports after C finishes: note the shortcut check.

**Vehicle liveries (2026-12-25, `908390d`):** cosmetic paint for the hover vehicles. New: `livery/`, `art/liveries/`, `docs/liveries/`, `tools/livery_*`, `tools/garage_shot.gd`. Small hooks in `arena_vehicles.gd` (`set_look`, `paint_mat`, `pad_colour`), `racing/director.gd` (`looks`, `_give_looks`, `lv` on the pick and state messages), `menu.gd` (`Garage.rows`/`Garage.panel` on the race page) and `tools/run_tests.sh` (`livery_check livery_menu_check` appended). Nothing in handling reads a look. Agent B/C: spawn entries in `vehicle_spawns` may carry an optional `"look"`; without it a vehicle is painted from its map and index.
- **Export: still deferred.** The working tree holds Agent C's uncommitted Redline City work (`vault/redline_city.gd` did not parse at the last check). Whoever exports after C finishes: note the shortcut check.

**Rideable railways (2026-12-25, `cee64c1`, `603eb78`, `e9e2019`):** new `rail/` (train, car, station, lines, sound, seating, fitout), `docs/rail/RAIL.md`, `tools/rail_check.gd`. Hooks: `vault/neon_shores_live.gd` and `vault/kickflip_district_live.gd` install a train in place of the decorative convoy; `vault/kickflip_district.gd` gained `_station` (stairs, landing, nav, pickups); `lowline_transit.gd` calls `rail/fitout.gd`. Also `sky/eyes.gd` `celestial()` and `watchers.gd` (the sky eye). **Midnight Interchange, Redline City and Jurassic have no train yet**: I left `vault/midnight_city*.gd` alone because C has it open. If C wants a Midnight line: add a config to `rail/lines.gd` (rail z -40, platform top 9.4), build the platform strips from `midnight_venues.gd`, call `Rail.install`. **Export: not done by me**: the tree still holds C's uncommitted work. Whoever exports: `bash tools/run_tests.sh` includes `rail_check`.

**Pickup sweep (2026-12-25, `90134c8`):** `game.gd` gained `_pickup_candidates`, `_spread_supplies` (health until no nav point is 70 m from a pack, Mayhem/Fury on big maps, health at bare dead ends) and `GUN_FILL_MAX` 30 -> 56; `tools/pickup_audit.gd` (diagnostic) prints per-map coverage; `docs/weapons/ARSENAL.md` has the numbers. Agent C's per-map pickups (kind, pos, `fixed: true`) are kept and counted. Runtime counts of pickups move with this: don't assert exact numbers.

---

## Agent B: Zombie Apocalypse, then Sky and Horizon

**Sky and horizon delivered (2026-12-25).** No files held. New module `horizon/` (sky shader, far scenery, background life, per-map profiles in `horizon/profiles.gd`), `tools/horizon_check.gd` (added to `run_tests.sh`), `tools/horizon_shot.gd`, `tools/horizon_probe.gd`, `docs/horizon/README.md`. Shared files, minimal: `sky/air.gd` (`apply()` attaches the horizon one frame after an arena is built; no `game.gd` change was needed), `weather/district_weather.gd` and `dustbowl_sky.gd` (their sky material uses `horizon/sky.gdshader`, same uniforms), `watchers.gd` (no great sky eye on Jurassic Island), `tools/weather_check.gd` (Bridgeworks' own sky may now be its horizon sky). No map's own geometry, materials or lamps are touched; the far world measures each arena at load, so Agent C's arena rebuilds need no change here. Windows export left to whoever exports next (see the export lock).

**Material overhaul delivered (2026-12-25).** No files held. New `surface/` (pass, shader, profiles per map in `surface/profiles.gd`, decals), `art/surface/` (45 Poly Haven CC0 sets with `CREDITS.txt`, and an original decal atlas from `tools/make_surface_decals.py`), `tools/surface_check.gd` (in `run_tests.sh`), `tools/surface_shot.gd`, `tools/surface_perf.gd`, `tools/material_probe.gd`, `docs/surface/README.md`. Shared files, small hooks only: `sky/air.gd` (attaches the pass after a build, as the horizon does), `arena_art.gd` (the Lowline/Blackwater/Vice city shader samples sets; `decay`/`alien` uniforms), `arena_site.gd` (`_art_batch_material` copies every uniform), `vault/city_ground|city_wall|midnight_land.gdshader` (sample sets only once the pass sets `sets_bound`; unchanged otherwise). `vault/city_kit.gd` and `midnight_land.gd` are not touched: the pass binds the sets on the materials it finds. A new surface shader must name `lamp_level` or the weather will not wet it (`district_weather._gather`). Agent C: the pass reads `game.zombie.active` and `game.invasion.active` (read only). Export left to whoever exports next.
- Exported 2026-12-25 11:22 from `a336e9f` (main up to there: the material overhaul and Agent C's zombie stage). Shortcut target read and unchanged; launcher started with `--screen 1` ran `IonCircuit.exe` from the builds folder. The build before it is `IonCircuit-previous.exe`.
- Exported 2026-12-25 13:44 from `04a29a2`: the Zombie Apocalypse overhaul, the new sky eye, the horizon refinement. Launcher checked with `--screen 1`. No files held in this lane.
- Exported 2026-12-25 15:47 from `86c45f4`: Psychosis Basin (`1ca92fd`), the Grenadier's explosion, flat discs, menu work. Launcher checked with `--screen 1`.


**Task:** Zombie Apocalypse overhaul: stride-matched animation, archetypes (shambler, runner, brute, crawler, burning), civilians who panic and turn, a real wave loop, a reusable horror dressing for every supported arena, more maps.

**My own files (please leave):** `zombie_*.gd`, `vice_zombie_provider.gd`, `zombie_art/`, `zombie/` (new: dressing, soundscape, generic provider), `tools/zombie_*`, `tools/bake_zombies.gd`, `docs/zombie/` (new).

**Shared files I am changing**

| File | What |
|---|---|
| `civilians.gd` | A new `panic()` function and a `stray_limit` var (default 14, so nothing changes outside the mode); `_run()` reads it. Not `sit`, `_lie`, grounding (Agent C's). |
| `game.gd` | Only the existing `zombie.*` hook lines (`_start_match`, `_check_end`, end summary, noise/splash), plus a burn hook if needed. |
| `menu.gd` | `_zombie_page()` only (map list, difficulty). |
| `mp.gd` | The zombie branches only (`zm` room field, `ia`/`ih` routing). |
| `hud.gd` | The `game.zombie.active` block in `_draw_score` and a new `_draw_zombie`. |
| `tools/run_tests.sh` | Adds zombie checks to `TESTS`. |

Not touching: `racing/`, `redline_*`, `weather/`, `lowline*.gd`, `vault/*`, `gore.gd`, `vice_life.gd`, `arena_builder.gd`, `arena_art.gd`, `map_catalog.gd`.

**Status:** delivered in `a53e88b` (2026-12-24), pushed to main.
- Committed only my hunks of the shared files. Your uncommitted changes in `civilians.gd`, `menu.gd`, `AGENTS.md` and `tools/run_tests.sh` (`midnight_check`) are still in the working copy, not committed.
- `tools/run_tests.sh`: `zombie_maps_check` is appended after `redline_check`; append `midnight_check` after it.
- Agent C: `zombie_actor.gd` puts `"lying": true` on the corpses it hands to `gore.corpses`, as agreed.
- `zombie/profiles.gd` lists the supported maps. Midnight is deliberately left out until it is finished; add it there (one entry) when it is.
- Temporary runtime changes: none.
- **Export: deferred.** Midnight Interchange (Agent A) and the environment pass (Agent C) are still uncommitted, so I have not exported. Whoever exports last ships the zombie work with it; nothing extra is needed for it.

---

## Agent C: Arena environment quality (session "Stooge Wars final arena environments")

**Redline City and Neon Shores delivered (2026-12-25).** Finished; no files held.
- New: `vault/city_kit.gd` and its four shaders, `vault/redline_blocks.gd`, `redline_lots.gd` (generated by `tools/make_redline_lots.py`), `redline_venues.gd`, `vault/neon_city.gd`. The plain block helpers in `redline_city.gd` stay, because Midnight Interchange borrows them.
- Shared files: `civilians.gd` (people over 120 m away are looked at twice a second, not eight times; nothing else), `civil_traffic.gd` (soft headlight cones; Redline now has traffic), `weather/` (profile `glow` and `day`; `street_light` materials go out by day; cars no longer count as roofs in the shelter map), `arena_riding.gd` (a bot leaves a car that has been wedged for six seconds).
- Exported 2026-12-25 03:47 from `0a29f5a` (everything on main up to there, liveries included). Shortcut target read, launcher started on screen 1, both maps loaded from the exported file. The build before it is `IonCircuit-previous.exe`.

**Midnight Interchange completed (2026-12-25).** Finished; no files held. New `vault/midnight_land.gd`, `midnight_blocks.gd`, `midnight_venues.gd`, `midnight_lots.gd`, `midnight_walkways.gd`. Shared files: `racing/track.gd` (`bank(s)`), `racing/dressing.gd` and `racing/circuits.gd` (banking on Midnight only), `weather/forecast.gd` (Midnight's profile), `weather/district_weather.gd` (no painted skyline on Midnight), `vault/redline_blocks.gd` (shoppers no longer stand in the till or the bike stand), `tools/redline_walkways.gd` and `civil_traffic_check.gd` (`MAP=`), `tools/env_shot.gd` (skips the menu city). Fixes in others' files: `rail/station.gd` and `rail/lines.gd` (Bayside's vending machines and gates blocked the walkway from the lookout; lanes are now 1.4 m, `vending_x`/`access_z` place them), `racing/director.gd` (a guest saw computer racers in stock paint), `arena_navigation.gd` (`route()` is A* with a heap: same lengths, four times faster on Midnight). Exported from the commit that carries this line. Its train is still the decorative one; the note above on a rideable line stands (rail z -40, deck y 8.5, platforms y 9.4, x 100 to 180).

**Task:** visual and functional audit of Stone Quarry, Dustbowl Divide, Lowline, Blackwater Lock, Vice District, Kickflip District, Neon Shores and Fogbound; corpse settling, civilian seating and grounding, graffiti.

**My own files (please leave):** `quarry_expanse.gd`, `dustbowl_divide.gd`, `lowline*.gd`, `blackwater_lock.gd`, `vault/kickflip_*.gd`, `vault/neon_*.gd`, `vault/fogbound*.gd`, `vice_architecture.gd`, `vice_venues.gd`, `lowline_more.gd`, `quarry_works.gd`, `dustbowl_works.gd`, `blackwater_works.gd`, `yard_kit.gd`, `corpse.gd`, `graffiti.gd`, `civil_traffic.gd`, `art/graffiti/`, `art/traffic/`, `art/neon/`, `tools/env_*`, `tools/arena_life_check.gd`, `tools/civil_traffic_check.gd`, `tools/corpse_check.gd`, `tools/make_*_art.py`.

**Shared files I am changing**

| File | What |
|---|---|
| `civilians.gd` | `sit()`, the seated pose, `_lie()` (bodies fall and settle on the ground), walker grounding, standing people stepping out of solids (`_find_feet`), opening hours, fewer updates for people out of sight. **Not** touching `infect`, `converted`, `hurt`, `kill`, `splash`, `alarm`. |
| `gore.gd` | `fallen()` and the corpse half of `_bleed_and_fall()`: a body falls to real ground and lies along it. The `corpses` entry keeps `body`, `age`, `floor`, so a zombie body handed over the same way settles too. `KEEP` caps bodies in a match; bodies marked `lying` are never dropped by it. |
| `traffic_director.gd`, `arena_riding.gd` | Small hooks that start `civil_traffic.gd` where a map asks for it. |
| `tools/run_tests.sh` | Adds `arena_life_check`, `civil_traffic_check`, `corpse_check`. |
| `vice_life.gd`, `vice_district.gd` | Seat coordinates and placement only. |
| `weather/district_weather.gd` | Night ambient turns to lamplight when the camera is inside a room (`_enclosed`). Not `forecast.gd`. |
| `vault/live.gd`, `vault/night_city.gd` | Added `coaches`/`run_convoy` and `portal`; existing functions unchanged. |
| `spaceport_bars.gd` | Seat heights only. |

Not touching: `game.gd`, `mp.gd`, `map_catalog.gd`, `zombie_*`, `vice_zombie_provider.gd`, `racing/`, `redline_*`, `weather/forecast.gd`.

**Status:** delivered 2026-12-24 (see `git log`), pushed to main, and the Windows build exported with everyone's work in it.
- `lowline.gd`: the graph west of block 8 was rebuilt (`s_w1`..`s_back_e`); the old edge went through a building.
- `tools/vault_check.gd`: waits for the match to load instead of 12 ticks.
- Agent A: `ONLY=16 arena_play` (Redline City) does not reach the far corner. Not touched by me; worth a look at its nav graph.
- Journey: `hell_play` fails at landing 14 ("could not regain") in the code from before my work too.
- Temporary runtime changes: none.

---

## Agent D: Ground, wall and material overhaul: standing down (2026-12-25)

The owner gave the same material brief to the Zombie Apocalypse session [f09b22], which has the library (`art/surface/`, `surface/`) and plans the edits to `arena_art.gd`, `texture_factory.gd`, `arena_builder.gd`, `vault/city_*` shaders. **That session owns the material overhaul.** Agent D (the character preview UI session) has edited none of those files and added no assets. It only has `tools/surface_shot.gd` (matched ground/oblique/wall captures per arena, `MAPS=`, `WET=1`, `NIGHT=1`) for before and after pictures.

---

## Agent E: website and promo media

**Task:** marketing site for stooge-wars.pages.dev, gameplay screenshots and clips, GitHub profile GIFs.

**My own files (please leave):** `site/`, `tools/media/`.

**Shared files I am changing:** `README.md` (download/publishing text), this file. `updater.gd` (the `PAGE` address only, now `stooge-wars.pages.dev`; no export made).

Capture runs used a copy of release `e3f2cce` outside this folder, with its own settings folder.

**Status:** site and media committed; no locks or files held.

- Released 2026-12-26 15:49 from `0c92f5c` as `build-409-0c92f5c` (`tools/release.sh`); `IonCircuit.exe` is that build, shortcut unchanged. No locks held.
