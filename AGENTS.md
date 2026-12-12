# Working on Stooge Wars: current state and rules

This is the source of truth for the current state. Where an older document disagrees, this one wins:

- `PLAN-SKYWORLD.md` and `to-do.md` are largely history.
- `OPEN_WORLD_DESIGN.md` is the owner's direction for the open world.

## Where the work is

- **Branches:** `main` and `city-recovery` are at the same commit. The old hand-built city (`sky/city_moon.gd`) is gone from both.
  - Check `git status` before editing. Never reset, clean, stash or overwrite someone's uncommitted changes.
  - Don't merge, rebase, push to `main`, publish or deploy unless the owner asks.
- **Engine:** Godot 4.7, GDScript, Compatibility renderer. Entry point: `Main.tscn` → `game.gd`.

## The front end (menu)

- **Main menu** (`menu.gd`): SINGLEPLAYER (Journey = Crawling Out of Hell alone; Arena = bots only), MULTIPLAYER (Arena; Co-op; Free Roam), OPTIONS (Sound, Graphics, Controls), EXIT (asks first). The old standalone Open World entry is gone; the city is the Free Roam world.
- **Journey is deliberately untitled in the game.** The menu and loading page say JOURNEY, with no "Crawling Out of Hell" anywhere a player can see (owner's call: more mysterious). The name survives in code comments and docs only.
- **Starting Journey from the menu:** the city behind the menu is replaced by the new world, and the old one used to get one more frame, saw the player far below it and threw them in from the sky over the fire (a minute-long fall). `_build_arena` now disables the old root before freeing it; `_restore_player_spawn` also resets the sky world's fall height. `menu_check` presses the real button with the city built behind it and fails without the fix.
- **Co-op is not built.** It is shown, disabled and labelled. Journey has no networking, no shared campaign state and no respawn-on-teammates rule behind it. Don't make the button live until the campaign has them.
- **Multiplayer pages** reuse the existing room/lobby (`mp.gd`): `mp_kind` "arena" or "roam" filters the room list and the map a new room plays. `menu.maps_of()` never offers map 11 (Journey). Free Roam has team or free-for-all and the host's start button; it has **no spawn configuration**.
- **Settings** (`settings.gd`, `user://settings.cfg`): audio buses Master/Music/SFX/Ambient (made by `Settings.ensure_buses`; game effects play on SFX, Hell weather on Ambient), display mode, resolution, v-sync, frame limit, quality preset plus shadows, effects, lighting, textures, MSAA, render scale (all applied in `apply_graphics`), controller sensitivity, deadzone, vibration and joypad bindings in the same InputMap as the keys. The right stick has its own `look_*` actions, read by `game._look_with_stick`. A key conflict asks (swap / unbind / cancel). One settings system, shared by the pause menu.
- **Background:** `menu_flyover.gd` is the real City to Moon from the air in heavy rain. The game builds the city behind the main menu (`menu_city`, off in headless tests), a camera drifts round a closed loop over the core, the player is parked under it so the world streams, and rain, a storm grade and lightning sit on top. The arena setup pages show the chosen arena (it is built when you pick it), not the flyover. The city's own materials are not made wet: no puddles or reflections.
- Tests: `tools/menu_check.gd` (strict, in `run_tests.sh`; saves and restores the settings file); `tools/menu_shot.gd` (windowed screenshots).

## The two modes

### Arena Match

- Ten maps: `arena_builder.gd`, `deadhall_level.gd`, `extra_levels.gd` and `ut_levels.gd`.
- Guns are unlimited. Arenas put out no ammo boxes.
- Keep arena work separate from the open world.
- **The three UT-inspired arenas are original maps.** Don't rebuild them as copies of the Unreal Tournament levels: no copying their floor plans or item tables.

### Open worlds: City to Moon and Crawling Out of Hell (first slice)

**Crawling Out of Hell** (`sky/hell_world.gd`, `sky/hell_level.gd`, `sky/hell_campaign.gd`, map index 11): a separate, single-player mode that starts on the Furnace Throne platform (-1000) with no grapple until platform zero.
- **Built, with collision:** the Meat Tunnel (walls, roof, nook), the Ossuary (two upper ledges by hops), the Chainworks (chain to an elite's island, then a chain to the domain), the Drowned Chamber island, the Guardian's Domain (Archfiend), a 41-platform spiral that rises when the Archfiend dies, then **20 landings of 146 m each to platform 0**. Each landing rises when you stand on the one below; a pad on each throws you 188 m up, the next landing is 36-45 m to one side, so you rise clear of it and fly across. The last landing is a 30 m stone dais laid over platform 0's own 7 m deck.
- **Enemies:** `hostile()` is true here only when not in a room; `Critters.authored` allows any kind on request; ambient spawning stays off. Encounters open by position and count as done through `Critters.died`. Kinds: the older ones (doll, lanky, bomber, tall_one, lancer, crow, ember, fiend, boss_hell) plus the ten rigged Hell kinds from the art pass below. The Chainworks elite is an abomination with imps, not a Tall One.
- **Grapple:** `game.grapple_unlocked` is set only by `campaign._arrive()`, when the player lands on the platform-0 dais with the campaign at stage "ascent". There is no public unlock call.
- **Mode rules** (all `hell_mode` in `sky/depths.gd`): the fire and a fall of 90 m below the last landing return you to the last landing you stood on; the Depths' biome rules (gravity, ice, glitch) are off, but its **reversed-controls zone (platforms -400..-600, landings 8 to 11) stays on** as a deliberate hazard; random Depths scenery is cleared from the start area and from a 125 m lane along the climb; the city's sky giants are disabled; the moon is hung at 1480 m (the base left it at the origin, a 140 m collider under platform 0).
- **Art pass (procedural, no external assets):**
  - Bestiary: ten rigged creatures (`sky/hell_beasts.gd`, built with `sky/sculpt.gd`; one shared lit material). Three are **giant bugs** (owner's call): `hell_crawler` is a tarantula with a burning pentagram that rears before it jumps, `hound` is a horned cockroach with a skull on its shield and wing cases that part, `spitter` is a blood tick with an infant's face. The kind names are older than the looks. The rest: imp, flayed, abomination, stalker, mourner, priest and the Archfiend (a goat). Part names are a contract with `animate()` and `collapse()`. AI is in `sky/hell_ai.gd`; hound, mourner and priest reuse crawl, lurk and gob. They are not new behaviours.
  - Gore: `sky/hell_gore.gd` (pools, drag trails, wall bleeds, bone heaps, impaled stakes, hanging cages, growths, altar), placed in `HellLevel._gore()`, one mesh per room.
  - Storm: `sky/hell_weather.gd` (one controller: lightning of four kinds with delayed thunder, rain, ash, embers, key-light flashes). Audio is synthesized in `sky/hell_audio.gd`. Creature voices are not hooked to attacks yet.
  - Horizon: `sky/hell_castles.gd` ring of ruined castles 480-1020 m out. The mode hides the Depths' pillar ring so the fire reaches them.
  - Screenshot tools: `tools/beast_shot.gd`, `tools/storm_shot.gd` (windowed). Looks are unfinished: the castles read only as dim silhouettes, creatures are dark in the base lighting.
- **Journey starts in the Undercrypt, standing, with no fall** (owner's call: no descent sequence; fades in from black over about 4 s, `hell_world._wake`). The vaulted crypt is `sky/hell_crypt.gd`, split into nine masonry meshes because the Compatibility renderer lights a mesh with about 8 lamps. Doors not yet in use are bricked or barred until the Ossuary gate opens. The gore and the satanic set pieces are `sky/hell_profane.gd`.
- **The player is losing their mind** (`sky/hell_visions.gd`): fits (something behind you, a ring of figures, writing, a blackout full of eyes, a rush, an ape, a cymbal monkey, a troop of them, the stick monkey) come at random and more often the further you get. Nothing in a fit can be shot or can hurt, and the confusing ones stay off while a live creature is within 45 m. The Hell distortion setting scales the screen distortion and the breathing stone, and 0 turns those off; the figures and the sounds still come. The toys are `sky/hell_toys.gd`: original designs, not copies of any game's monkey.
- **Eyes** (`sky/hell_eyes.gd`): clusters in the walls and on every landing that follow the camera and blink, and the Great Eye in its broken rings over the climb, which moves only while you are not looking at it.
- **Hell monkeys on the climb** (`sky/creature.gd` kind `HELL`, look in `sky/hell_ape.gd`, numbers in `hell_level.troop_for`, spawned by `hell_campaign._troops`): 2 on landings 1-6, 3 on 7-13, 4 on 14-19, with alphas from landing 4 and two from 18. They are spawned when you stand on the landing (after a breath of 1.1 s), put away beyond 120 m, and the dead stay dead. They chase, spread out, wind up where you can see it, and charge, two at most at a time; a step aside beats the charge. A hit throws you at the nearest edge (18 m/s; an alpha 23). A fall returns you to the last landing. Shots are measured from the body (`struck`), not from the feet as for the jungle kind, which is unchanged.
- **Not built, and not to be claimed:** new enemy behaviours beyond the existing acts (hound, mourner and priest reuse crawl, lurk and gob), creature voices on attacks (ambience and thunder exist), moving or collapsing platforms, hazards other than the fire and the zone, a Blood Citadel or Bone Heights that is more than recoloured landings with four corner towers, a visual reveal beyond a lighting change, hidden rooms. Screenshots (`tools/hell_shot.gd`) show the Chainworks reads well, and the ascent views and the platform-0 dais are dark and hard to read. Treat the look as unfinished.

### Open World: City to Moon

- `sky/city_world.gd` extends `sky/tower_city.gd`: the bounded Tower City generator.
- Layout:
  - A dense core (rings 0–3).
  - A transition ring (to ring 6). Only railway-corridor blocks keep towers past it.
  - A skyline silhouette beyond.
- Halls: up to 60% of eligible core towers. Current seed: 36 core towers, 15 halls.
- Transport:
  - Two highway loops at 548 m and 572 m (`sky/highways.gd`), with traffic you can take over.
  - A car bay on loop 1.
  - A two-station train at 492 m (`sky/city_train.gd`).
- Five landmarks: Giza, Eiffel, Big Ben, Needle, Colosseum.
- **The Jungle city** (the owner's requirement; there is **no Tree Park**, and none is to come back):
  - Landing on a Jungle-biome platform turns the whole city into a forest; leaving it restores the plain city. This is the existing biome flow (`enter()`, `_blend_air()`, `Batch.set_look()`), not a second trigger.
  - Near: every tower chunk carries a round bark trunk, ribs, vines, boughs with leaf clusters, buttress roots under the lowest chunk and a layered canopy over the roof (`_forest_tower` in `sky/tower_city.gd`). Hall rooms and the railway slot are left open (no trunk there). Parts have no collision.
  - They are built from three shared unit shapes in the shared tree materials, so each chunk merges them into a few batches; the `tree_grow` group hides them unless Jungle is on.
  - Far: `sky/far.gd` shapes the far layer's towers into the same trunks and crowns (a subdivided `tower_box` mesh and a jungle vertex profile), and the outer skyline ring uses the same layer.
  - Rewards: the Railgun and a health pack are `fixed` pickups on the two tallest roofs of the old park blocks (3..4, -1..0).
  - Fixed rewards (`add_loot(..., fixed=true)`) bypass ambient thinning, the 700-place cap and `extras.swap()`. Paths' route-end prizes use it.
- Paths are on at 16% (`path_chance() == 0.16`).
- Not present:
  - No hostiles (`hostile() == false`); `sky/critters.gd` is kept for later.
  - No NPCs or crowd: `city_crowd.gd` was deleted.
  - No space chapter (`uses_space() == false`).
- Kept from before:
  - The direct moon climb from the home roof (600 m).
  - The Depths: platform 0, the Black Gate at −666, Hell from −800.
- Pickups:
  - Open-world guns have limited ammo. The rifle never runs out.
  - `ammo` tops up every limited gun you hold, and stays put when they're all full.
  - `energy` is its own pickup kind.
  - An unknown kind logs a warning and isn't taken.

## Rules

- World generation stays deterministic: seed every random number generator from position or IDs.
- Don't turn on enemies across the whole city. Combat goes in deliberate challenge spaces first (see `OPEN_WORLD_DESIGN.md`).
- Don't raise path density without measuring first.
- Only one person or agent at a time edits `game.gd`, `sky/base.gd`, `sky/tower_city.gd`, `sky/city_world.gd` or `sky/paths.gd`. They form connected runtime contracts.
- Don't recreate other games' levels, characters, art or music. SkyJump3D is the owner's own project and is fine to follow.

## Tests: what they prove

Run them all with `bash tools/run_tests.sh`: it exits 1 if any strict test fails.

**Strict tests.** Each prints `CHECK PASS` / `CHECK FAIL`, then `RESULT <name> passed=N failed=M`. Each exits **1** on a failed check, a failed prerequisite, a timeout or when nothing ran. `FORCE_FAIL=1` adds a deliberate failure, to prove the exit code (proved for all of them).

| Script | Kind | What it proves |
|---|---|---|
| `tools/city_walk.gd` | natural input | Picked skybridges (core and transition ring), walked end to end in both directions with the real controller, in plain and with the jungle forest on. Then a hall: from the balcony, walk in through the doorway. The player starts on the bridge's near end or the balcony, **not on the home roof**. Timeouts are game time. |
| `tools/jungle_city_check.gd` | system + physics | Landing on a real Jungle-tagged platform enters Jungle and the blend rises, landing on a plain one takes it back (two round trips). Towers in the core, a hall, the transition ring and the lowest/middle/roof chunks have trunks, roots and canopies, merged into few batches; the same chunk builds identically twice and in reverse order; chunks streamed in while Jungle is on are drawn at once and stay hidden after leaving; three round trips leave no extra nodes; trees add no collision; the Tree Park is gone and its rewards are on roofs. Headless: says nothing about how it looks. |
| `tools/city_probe.gd` | system probe (teleports) | World composition, ring bounds, moon climb, landmarks, highway traffic. Bay car drive, hijack, train ride between stations, descent pad, moon. It does **not** prove a player can reach these things. |
| `tools/highway_drive.gd` | probe (drives the car directly) | A full lap of each loop with and against the traffic, within 150 s. |
| `tools/pickup_check.gd` | logic | Every pickup kind's effect. Ammo refill amount and cap for every limited gun. Unknown kinds. No ammo boxes in arenas. |
| `tools/bot_check.gd` | logic + physics | Bots pick up guns (and skip ones they own), go and get one when holding only the rifle, swap by range (sniper far, shotgun near, launcher between), every gun they can hold fires, and a bot with a target well above hooks something overhead, is pulled up and lets go. Headless: says nothing about how they play. |
| `tools/depths_collision_check.gd` | physics | The Depths' big scenery is solid: mushroom stalk and cap, Sump drain pipes, the Ossuary skull, black shards, Hell spires (one StaticBody3D per chunk, shapes sized from the drawn pieces). A body falls onto a cap and a pipe and stays at the drawn top, is stopped by a stalk and a pipe, falls through while the Depths are locked, is held once they open, loses it all when the chunk is freed, the same key builds the same shapes, and lights and ribs are not solid. Headless: says nothing about how it looks. |
| `tools/hell_check.gd` | physics + logic | Crawling Out of Hell: selectable, builds, starting a match puts the player on the -1000 platform and they stand there, the descent is open, the grapple is locked and nothing public unlocks it, the fire returns you to the start, City to Moon and the arenas keep the grapple. |
| `tools/journey_check.gd` | natural input + logic | The start: on your feet, never falling; the sealed doors are solid; five routes through the crypt walked with the real controller; every kind of fit starts, ends and cleans up; no picture distortion with the setting at 0. |
| `tools/hell_monkey_check.gd` | physics + logic | The hell monkeys: numbers per landing, spawned only when you are there, chase, spacing, wind-up, dodge, shove off the edge, return to the landing, the dead stay dead, rifle kill, the jungle monkey unchanged. The player is put on the landings. |
| `tools/hell_play.gd` | natural input | Crawling Out of Hell played start to finish with the real controller, never teleported: tunnel, Ossuary (hops to the ledge), Chainworks elite, the Archfiend; the ascent rises (41 platforms with collision) and is climbed; then each of 20 landings: fight its encounter, walk onto the pad, brake and steer in the air (turning round in the reversed zone), land on the next; landing on the platform-0 dais unlocks the grapple, and it was locked on every landing before. About 12 min wall time for the whole suite. Health is topped up every frame (damage counted) and shots use `_fire_selected()`; `SKIP=1`/`SKIPK=n` are debug shortcuts that teleport and are never used by the suite. Headless: nothing about looks or feel. |
| `tools/weapon_check.gd` | logic | Every gun damages a bot; every arena puts out guns. |
| `tools/portal_gun_check.gd` | logic | Portal gun pickup, left and right placement, replacement, reset. |
| `tools/fred_check.gd` | logic | Fred's launcher is offered somewhere, fires, and the grenade bounces past 90 times and goes off before 300 s. |
| `tools/ut_check.gd` | static | UT-inspired arena geometry: support, headroom, nav graph. It only sees box collision shapes, and a connected nav graph doesn't prove every edge is walkable. |
| `tools/ut_play.gd` | bots in arenas | Bots spawn, each moves at least 5 m and is never still for 20 s; the teleport pad reaches its target. The pad probe teleports the player. Pass `-- high` for a diagnostic run with no movement gates. |

**Diagnostics (no pass/fail):** `journey_shot` (crypt, climb, fits, eyes, toys) and `beast_shot` (every Hell creature), both windowed, `hell_shot` (eight views of Hell in a real window; views 6-8 set the campaign state directly), `city_perf` (start-area FPS only), `city_shot`, `gun_shot`, `ut_shot`, `map`, `city_map`, `train_probe` (teleports into a carriage).

Run one: `godot --headless --path . --script res://tools/<name>.gd`. A test that builds an arena sets `arena_choice` itself: the settings file remembers the last mode played.

**Car tests run in `_physics_process`.** Called from `_process`, `move_and_slide()` uses the frame time instead of the physics step, so distances depend on machine load. Never drive vehicles from `_process` in a test.

### Not yet tested by natural input

- Walking from the home roof to a hall or a skybridge (`city_walk` starts on the bridge or balcony).
- Going through a hall's floors.
- Boarding the train through its doors.
- Entering the car bay on foot.
- Reaching the descent pad.
- The moon climb.

Jungle city cost (RX 6600, 1280x720, `tools/city_perf.gd`, build with the forest vs `c35581e`): start roof 36 fps plain / 37 jungle (was 41 / 43; draw calls 667 plain, 899 jungle, was 664); dense core and overview 60 fps both; hall interior 57 fps jungle (was 60), 910 draw calls. Triangles in the plain city are unchanged (the tree-shaped far mesh is used only while Jungle is on). The start-roof frame rate fell about 5 fps in both looks (more nodes: ~31.6k vs 27.5k, from the batched tree parts). There's no multi-scene performance baseline yet. The only measurement is `tools/city_perf.gd`'s short start-area run: 42 fps on the desktop build, and the web build hasn't been measured.

## Publishing (only when the owner asks)

1. Build from a clean worktree of the commit, with `music/` copied in.
2. Windows:
   - Export to `Z:\GITHUB\Arena PewPew builds\IonCircuit.exe`. The desktop shortcut `Stooge Wars.lnk` points there.
   - Zip the exe as `StoogeWars/StoogeWars.exe` into `StoogeWars-windows.zip`.
   - Run `gh release create build-<sha> <zip> --target <full sha> --latest`. That release feeds the stooj-wars download page.
3. Web:
   - Export to `<builds>/web`.
   - Run `node server/publish-web.js <builds>/web`.
   - Run `npx wrangler@4 pages deploy <builds>/web --project-name stooge-wars --branch main`.
