# Stooge Wars — Project Map (read-only audit; no source files edited)

**Mapped:** 2026-12-20
**Repo:** `Z:\github\Stooge Wars` — branch `main` == `origin/main` at `981fc6b` (Dec 20 21:59)
**Engine:** Godot 4.7.2 (`Z:\GITHUB\Godot\godot.exe` on PATH), GDScript, Compatibility renderer
**Working tree at mapping time:** only untracked `AGENT_HANDOFF.md` and `tools/commute_check.gd.uid`
**Build:** `Z:\GITHUB\Arena PewPew builds\IonCircuit.exe` (222 MB, Dec 20 21:59); desktop shortcut `C:\Users\Serge\Desktop\Stooge Wars.lnk` → `cmd.exe /c "Z:\github\Stooge Wars\tools\launch-stooge-wars.cmd"`

---

## 1. Entry point and core runtime flow

- `Main.tscn` → Node3D `IonCircuit` with `game.gd` (`project.godot:20`, `Main.tscn`). Only autoload: `Updater` (`project.godot:34`).
- `game.gd` (4,457 lines) is the central game scene: player movement/combat, HUD, weapons, arena lifecycle, match state, integration of all subsystems.
  - `_ready()` at `game.gd:404`: settings → world lighting/sky → HUD/audio → creates `Portals`, `Extras`, player, `Multiplayer` (`mp`), `Announcer`, `Skull`, `Hellhogs`, `Riding`, `Flyover`, music, console → builds initial arena → title screen.
  - Map choice/build: `_set_arena()` `game.gd:3236`, `_start_match()` `game.gd:3364`, `_build_arena()` `game.gd:2255`, `_build_world()` `game.gd:1623`, `switch_map()` `game.gd:3335`.
  - Browsing a map with a pre-made preview does **not** build it; the real arena builds behind the loading page when starting (`game.gd:3244-3250`, `game.gd:3374-3383`).
  - `_physics_process()` `game.gd:929`, input `_unhandled_input()` `game.gd:1538`, weapons/fire `game.gd:3456+`.
- `menu.gd` (2,214 lines) is the entire front end: main menu, arena/map select, options/pause, character creator, multiplayer browser UI, results. Pages via `open()` at `menu.gd:90`; `_main_page()` at `menu.gd:624`.

## 2. Map catalog and map builders

`map_catalog.gd` is the single map-index authority. `VERSION := 6` (`:11`), 13 entries (`:13-25`), `ARENA_COUNT := 11` (`:27`), `SKY := CITY_TO_MOON` (`:28`), `LAST := JOURNEY` (`:29`). Names/descriptions `:31-61`, vehicle maps `:78`, preview images `:84-95`, save migration `:147+`.

| # | Map | Built by |
|---|---|---|
| 0 | BRIDGEWORKS | `arena_builder.gd:447` `build_bridgeworks()` |
| 1 | REACTOR FOUNDRY | `arena_builder.gd:670` `build_foundry()` |
| 2 | HELIX STATION | `extra_levels.gd:43` `build_station()` |
| 3 | SALVAGE YARD | `extra_levels.gd:458` `build_yard()` |
| 4 | PSYCHOSIS BASIN | `psychosis_basin.gd:43` `build()` |
| 5 | DECK 16 | `ut99_arena.gd:100` `build_deck16()` (local-only UT99 import; stub fallback `:290`) |
| 6 | STONE QUARRY | `quarry_expanse.gd:81` `build()` |
| 7 | DUSTBOWL DIVIDE | `dustbowl_divide.gd` (loaded via `LARGE_MAPS`) |
| 8 | LOWLINE | `lowline.gd:117` `build()` |
| 9 | BLACKWATER LOCK | `blackwater_lock.gd:36` `build()` |
| 10 | VICE DISTRICT | `vice_district.gd:41` `build()` |
| 11 | CITY TO MOON | `sky/city_world.gd` |
| 12 | JOURNEY | `sky/hell_world.gd` (same shared world, different entry/rules) |

- Dispatch is `game.gd:2287-2317`; large vehicle maps loaded lazily through `LARGE_MAPS` (`game.gd:2356`) and `_build_large()`.
- World selection is just `SKY_WORLDS[arena_choice - SKY]` (`game.gd:14`, `:2287-2289`).
- `menu.gd:16-30` duplicates map names/about text. Names currently match; **Quarry and Dustbowl descriptions are stale** compared to `map_catalog.gd:54-55` (comment claims a check enforces agreement; none found in `arena_check.gd` or `menu_check.gd`).
- Arenas expose `arena_info` (`spawns`, `pickups`, `weapon_spots`, `nav_nodes`/`nav_edges`, `pads`, `ramps`, `void_y`, etc.), consumed by `game.gd`, `bot.gd`, `arena_navigation.gd`, `arena_riding.gd`. `arena_check.gd` builds every arena and checks spawns, pickups, ramps, nav graph, void line.
- Shared arena helpers: `arena_builder.gd` (`add_ramp`, `add_ramp_x`, `add_grapple_box`, `quake_material`), `arena_site.gd` (`Site`, `info()`), `arena_navigation.gd` (graph routing, `BOT_SPEED`), `extras.gd`, `lava.gd`, `texture_factory.gd`, `warm_up.gd`, `build_clock.gd`.

## 3. Open world / Journey ("same world, two entries")

- Class chain: `sky/base.gd` → `sky/tower_city.gd` → `sky/city_world.gd` → `sky/hell_world.gd`.
- `sky/base.gd` (1,224 lines): streamed world, chunking (`CHUNK := 44x14x44`, `:22`), `setup()` `:177`, streaming `_stream()` `:793`, `build_chunk()` `:847`, cut-box/streaming logic `_fit_cut()` `:548`, biome air blending `_blend_air()` `:424`, loot `add_loot()` `:271`, creature spawning `creature_pool()`/`request_creature()` `:288-295`.
- `sky/tower_city.gd` (1,439 lines): Tower City generator — per-tower determinism (`tower()` `:54`), `fill_chunk()` `:114`, hall interiors/rooms `_room()` `:907`, lifts, bridges/stones, forest towers `_forest_tower()` `:344`, dark-city bends `_bend_skin()` `:528`, far skyline, sky giants `_build_giants()` `:1340`.
- `sky/city_world.gd` (365 lines): City to Moon rules/layout — `CORE`, `EDGE`, rail rows, highway scale (`:22-27`), `SPECIAL_SITES` (`:198`), special biome platforms (`:206-252`), descent pad (`:253`), car bay (`:290`), setup (`:382`), `hostile() == false` (`:52`), `room_worlds()` only offers City to Moon (`map_catalog.gd:123-124`).
- `sky/hell_world.gd` (292 lines): Journey campaign overlay — `campaign`, `level`, `weather`, `horizon`, `visions`, `psychosis`, `eyes`, `director`, `percussion`; `setup()` `:62`, `_wake()` `:161`, `_blend_air()` `:250`, `hostile()` true outside rooms (`:43`). It is single-player; Journey is never an MP room world.
- Supporting open-world modules: `sky/depths.gd` (1,005 lines, Depths/Black Gate/Hell/platform route), `sky/hell_level.gd` (1,463), `sky/hell_campaign.gd`, Journey encounter modules (`hell_climb_places.gd`, `hell_routes.gd`, `hell_ascent.gd`, `hell_expanse.gd`, `hell_reality.gd`, `hell_percussion.gd`, `hell_director.gd`, `hell_build.gd`, `hell_visions.gd`, `hell_psychosis.gd`, `hell_tricks.gd`, `hell_audio.gd`, `hell_weather.gd`, `hell_eyes.gd`, `hell_gore.gd`, `hell_profane.gd`, `hell_castles.gd`, `hell_toys.gd`), creature/combat modules (`sky/critters.gd`, `sky/creature.gd`, `sky/hell_ai.gd`, `sky/hell_beasts.gd`, `sky/hell_bugs.gd`, `sky/hell_ape.gd`, `sky/enemy_kinds.gd`), transport/life (`sky/highways.gd`, `sky/city_vehicles.gd`, `sky/city_train.gd`, `sky/city_life.gd`, `sky/biomes.gd`, `sky/paths.gd`, `sky/far.gd`, `sky/batch.gd`, eye modules), plus appearance modules (`sky/beauty.gd`, `sky/figure_mesh.gd`, `sky/body_motion.gd`, `sky/sculpt.gd`).
- `sky/critters.gd:16`: `ONLY_BOSSES := true` — ordinary creatures are currently disabled; only the big flying bosses spawn in the ambient open-world critter system. Hell campaign encounters are separate (`hell_level.gd`, `hell_campaign.gd`).
- Biome transformation contract: `BIOME_TRANSFORMATIONS.md`; special platforms are in `city_world.gd:198`; `sky/biomes.gd` defines biome IDs/behaviour.

## 4. Multiplayer and server

- Client: `mp.gd` (1,060 lines) `extends Node`. Server URL `mp.gd:9` (`wss://stooge-wars-rooms.chimske.workers.dev/ws`), room state, peers/bots, scoring, teams (`TEAM_NAMES`/`TEAM_COLORS` `:25-27`), host authority, admin list, vehicles sync, ping.
  - Key entry points: `join()` `:589`, `leave()` `:610`, `send()` `:644`, `configure()` `:344`, `refresh()` `:367`, `_receive()` `:810`, `_check_catalog()` `:720`, `can_start()` `:729`.
  - Catalog mismatch protection: every client sends `"cv": MapCatalog.VERSION`; `mp.gd:720-728` blocks start on mismatch.
- Server: `server/worker.js` — Cloudflare Worker, one Durable Object `Room` per room + `Lobby` object; `server/wrangler.jsonc` binds `ROOMS`/`LOBBY`.
  - `MAX_ROOM = 6`, `MAX_PAYLOAD = 4096`, explicit `CLIENT_TYPES` whitelist, `HOST_ONLY` message set, token-bucket rate limit `RATE=160`, `BURST=320`.
  - HTTP endpoints: `/ws` (room websocket), `/rooms` (lobby listing), `/seen`, `/info`. Password lock is SHA-256 of `name:password`, set by first entrant in an empty room.
- Web hosting helper: `server/publish-web.js` compresses `index.wasm` into `.gz` and rewrites `index.html` with a browser-side decompressor so Cloudflare Pages accepts the >25 MiB file. `README.md:77-83` lists manual publish commands; `tools/release.sh` automates the whole release/publish flow.

## 5. Front end, characters, settings, audio

- `menu.gd`: main page `_main_page()` (`:624`), map/arena page (`_play_page` `:1637`, `_kind_tabs` `:475`, `_fighter_panel` `:1504`), multiplayer browser (`_multiplayer_page` `:1731`, `_join` `:1905`, `show_rooms` `:1810`), options pages (`_sound_page` `:1942`, `_graphics_page` `:1969`, `_controls_page` `:2022`), character creator (tabs and controls from `:682` onward; preview mount `:1246`; preview sampling `:1407`), finished/pause pages (`:2146`, `:2236`).
- **Current menu visibility differs from docs:** `menu.gd:629-630` hides the `JOURNEY` entry (`journey.visible = false`) and `menu.gd:642` hides `FREE ROAM` (`free_roam.visible = false`). The live main menu shows Arena singleplayer, Multiplayer Arena, disabled Co-op ("NOT BUILT YET"), Options, Character, Exit. Journey/Free Roam code still exists and is reachable by tests/direct calls.
- Character system: `fighter.gd` (1,423 lines) defines the append-only appearance schema, bodies/figures/species/clothing/expressions; `sky/beauty.gd`, `sky/figure_mesh.gd`, `sky/body_motion.gd`, `sky/sculpt.gd` build meshes, weighting, poses and secondary motion. Look data is saved in `settings.gd` (`look`, `characters`, saved designs); `menu.gd` creator edits it; `mp.gd` sends look data over the wire. Tests: `beauty_check.gd`, `menu_check.gd`, `body_motion_check.gd`.
- Settings: `settings.gd` (`user://settings.cfg`, `:4`) handles audio buses/volumes, display, resolution, vsync, frame cap, graphics presets/quality/MSAA/view distance/city detail, key and joypad bindings, sensitivity/deadzone/vibration, Hell distortion/flashes, last arena/world, saved character looks and saved characters (`MAX_CHARACTERS = 24` at `:107`). `apply_audio()` `:156`, `apply_graphics()` `:295`, `load_file()` `:355`, `load_match()` `:405`, `save()` `:444`.
- Audio/extras: `music.gd` (ambient track loop), `announcer.gd` (kill/streak/multi-kill callouts, 13 voice MP3s in `voice/`), `hellhogs.gd` + `hog_model.gd`, `skull.gd` (skull objective), `console.gd` (dev console/cheats, secret `DEV_SECRET_CODE` in `game.gd:83`), `portals.gd`, `gore.gd`, `vehicle_blast.gd`, `lava.gd`, `watchers.gd` / `sky/eyes.gd` / `sky/hell_eyes.gd` (watching-eye motif), `civilians.gd`, `transit.gd`, `lowline_transit.gd`, `port_expansion.gd`, `spaceport_bars.gd`.
- Music: 18 local `music/track*.mp3` files exist on disk, but `music/` is gitignored (`README.md:73-75`, `.gitignore`), so fresh clones lack the soundtrack until supplied. `tools/voice_gen.py` generates voice lines.

## 6. Vehicles and large-map tech

- `arena_vehicles.gd` (2,155 lines): hover car/bike physics, probes, ramps, overturn/flip handling, explosion/clearances.
- `arena_riding.gd` (811 lines): seat/boarding, driving ownership and multiplayer sync, chase camera, driver cannon, run-over/knockback, vehicle damage, bot vehicle errands (`BOT_PACE`, `CHASE`, `GUN`).
- `arena_site.gd`: shared site/room/ramp/node builder for the large vehicle arenas. `vehicle_playground.gd`: ramps, pads, crates, barrels for vehicle maps. `vehicle_blast.gd`: blast/explosion handling.
- `MapCatalog.has_vehicles()` true for `QUARRY`, `DUSTBOWL`, `LOWLINE`, `BLACKWATER_LOCK`, `VICE_DISTRICT` (`map_catalog.gd:78`). City to Moon has its own traffic/vehicles in `sky/highways.gd`, `sky/city_vehicles.gd`, `sky/city_train.gd`; MP rooms disable driving (`README.md:52`).
- Tests: `vehicle_check.gd`, `vehicle_ride_check.gd`, drive/walk/ramp checks, `playground_check.gd` (exists on disk, not in suite), `lowline_transit_check.gd`, `spaceport_check.gd`.

## 7. Tests and verification commands

- Main suite: `bash tools/run_tests.sh`. It runs **40** strict scripts headless with a 900 s timeout each, greps `RESULT` lines, exits 1 on any failure. Override engine with `GODOT=...`.
- All listed tests are on disk. 11 test-like scripts exist on disk but are **not** in `run_tests.sh`: `astra_play`, `civilian_routines_check`, `commute_check`, `gore_check`, `load_check`, `match_controls_check`, `playground_check`, `skull_check`, `stunt_check`, `update_check`, `vice_district_check`.
- Representative single runs:
  - `godot --headless --path . --script res://tools/menu_check.gd`
  - `godot --headless --path . --script res://tools/beauty_check.gd`
  - `godot --headless --path . --script res://tools/arena_check.gd`
  - `godot --headless --path . --script res://tools/city_walk.gd`
  - `godot --headless --path . --script res://tools/hell_play.gd`
  - `godot --headless --path . --script res://tools/load_check.gd`
- Strict tests emit `CHECK PASS` / `CHECK FAIL` and `RESULT <name> passed=N failed=M`; `FORCE_FAIL=1` adds a deliberate failure. Diagnostic tools (`*_shot.gd`, `city_perf.gd`, `arena_shot.gd`, etc.) are visual/perf capture, not pass/fail.
- **The suite was not run during this mapping pass.** Existing `.testruns` logs are stale (Dec 19), and two show failures: `check_ramp_check.log` (`passed=358 failed=1`) and `check_vehicle_ride_check.log` (`passed=51 failed=1`); other stale logs pass (`beauty_check` 95/0, `vice_district_check` 61/0, `playground_check` 12/0). Treat current green/red status as unknown until rerun.

## 8. Build, release, and launcher

- Export presets (`export_presets.cfg`):
  - `Windows Desktop` → `../Arena PewPew builds/IonCircuit.exe`; embeds `.pck`; includes `version.txt` and local `ut99_imported/dm_deck16` assets.
  - `Web` → `../Arena PewPew builds/web/index.html`; excludes `_attached`, `server`, `music`, raw UT99 textures.
  - `Windows Desktop CLAUDE` test preset.
- Launcher: `tools/launch-stooge-wars.cmd` starts `Z:\GITHUB\Arena PewPew builds\IonCircuit.exe` with that working directory. Desktop shortcut `C:\Users\Serge\Desktop\Stooge Wars.lnk` → `cmd.exe /c "Z:\github\Stooge Wars\tools\launch-stooge-wars.cmd"`, working dir `Z:\GITHUB\Arena PewPew builds`; target file exists.
- Release: `bash tools/release.sh "notes"` requires clean pushed `main`, stamps `version.txt` from commit count, exports Windows+Web from a clean archive, runs `load_check`, swaps `IonCircuit.exe`/`IonCircuit-previous.exe`, runs `server/publish-web.js`, deploys web with wrangler, zips Windows build, creates GitHub release tag `build-<count>-<sha>`.
- Self-update: `updater.gd` polls `https://api.github.com/repos/Chimthuwu/stooge-wars/releases/latest`, asset `StoogeWars-windows.zip`, checks SHA-256, unpacks to `<exe>.new`, swaps on exit/menu restart. Only runs on Windows non-editor non-headless with `version.txt` present.
- **Suspected bug:** `updater.gd:14` `PAGE := "https://stooj-wars.pages.dev"` looks like a typo for `stooge-wars.pages.dev` (README says `https://stooge-wars.pages.dev`). This only affects the fallback "get it from …" message, not auto-update.

## 9. Main risks, drift, and unknowns

1. **Docs are behind the code.** `README.md` (lines 9-23) still says the main menu has four choices, six maps, Journey available; `AGENTS.md:77-79` still says "Six maps" and old indices (`CITY_TO_MOON 6`, `JOURNEY 7`) with `VERSION 3`. Actual code: 13 catalog entries, 11 arenas, 2 open worlds, `VERSION 6`, map indices 0–12 (`map_catalog.gd`). Also `AGENTS.md:274` still references the old shortcut target `Z:\GITHUB\stooge-characters\.godot\StoogeWars.exe`, while the later shortcut section and actual shortcut use the launcher cmd → `Arena PewPew builds\IonCircuit.exe`. Trust `map_catalog.gd`, `game.gd`, `project.godot`, and the actual files, not the older prose.
2. **Hidden menu entries vs tests/docs.** Journey and Free Roam are hidden in `menu.gd:629-630`, `:642`, but still implemented and tested. Any UI task should first decide whether the owner still wants them hidden.
3. **`menu.MAPS` duplicated descriptions are stale** for Quarry/Dustbowl (`menu.gd:23-24` vs `map_catalog.gd:54-55`), and the claimed enforcement check is missing.
4. **Untracked `AGENT_HANDOFF.md`** (65 KB) is a pending proposal for "Blackout at Lantern Row" in Vice District, not implemented code; some file references inside it are aspirational or stale (e.g. mentions `arena-play-vice.gd`, `ViceDistrict.build()`). Do not treat it as current state without verifying against source.
5. **Test coverage gaps:** 11 test-like scripts are outside `run_tests.sh` (`commute_check.gd` is documented in AGENTS as a strict test but absent from the runner; its `.uid` is also untracked). Latest `.testruns` logs are stale and include failures. Run the suite before changing shared systems.
6. **Concurrency rule in `AGENTS.md`:** only one person/agent at a time should edit `game.gd`, `sky/base.gd`, `sky/tower_city.gd`, `sky/city_world.gd`, or `sky/paths.gd`; they form connected runtime contracts. Deterministic world generation (seed/RNG per position/ID) is mandatory.
7. **Local-only assets:** `ut99_imported/` and `music/` are gitignored; Deck16 falls back to a stub without `ut99_imported/dm_deck16`; music is required locally for release builds (18 MP3s are currently present). `_attached/` is also ignored reference material.
8. **Large files/performance sensitivity:** `game.gd` 4,457 lines, several arena files 2,000+ lines; recent commits focus on streaming/perf (`a9d7f5e`, `4b00977`, `c6074be`), and `AGENTS.md` records that naive changes to chunk streaming cause severe frame drops. Measure with the existing perf/shot tools rather than assuming.

## 10. Quick verification path for the next agent

1. `git status --short --branch` and `git rev-parse HEAD origin/main` (sync main before editing).
2. Read `map_catalog.gd` first, then `game.gd:404` (`_ready`), `:2255` (`_build_arena`), `:3364` (`_start_match`), and the relevant map script for the task.
3. For UI work read `menu.gd` around `_main_page` (`:624`) and note the hidden Journey/Free Roam lines; for open-world work read `sky/base.gd:177`/`:548`/`:793` and `sky/city_world.gd` or `sky/hell_world.gd`; for MP read `mp.gd:589-729` plus `server/worker.js`.
4. Run the relevant strict tools headless (`bash tools/run_tests.sh` for full coverage; individual scripts for focused work) before and after any change; use `tools/*_shot.gd` only for visual diagnostics.
5. Build/verify through the existing launcher: `Z:\github\Stooge Wars\tools\launch-stooge-wars.cmd` → `Z:\GITHUB\Arena PewPew builds\IonCircuit.exe`; keep `IonCircuit-previous.exe` before replacing.
