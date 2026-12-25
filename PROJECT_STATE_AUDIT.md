# Stooge Wars: project state audit

Written 2026-12-26 against `main` at `b466985`. This is a report, not an instruction: nothing in it is approved work
unless one of the owner's briefs asks for it.

**How things were checked.** "Tested" means a headless check drove the game and passed. "Seen" means a screenshot
from a real window. "Read" means I read the source and did not run it. Nobody has judged by playing whether any of it
is fun. The arena pictures are six standing views and one from above per map (`tools/arena_survey.gd`); in Vice
District most of the standing points fell in the sewers, so its streets are judged from the air.

## 1. Overview

Stooge Wars is playable. 18 arenas run with bots or friends, racing works on seven tracks, zombies run on 16 maps,
alien invasion on 4, and the character creator is deep. The automated checks mostly pass.

What makes it feel unfinished:

- **The arenas are very uneven.** A few have a strong identity (Fogbound, Psychosis Basin, Reactor Foundry). The big
  city maps are full of buildings but their streets are wide and bare. The oldest small maps are dim and plain.
- **Trains mostly go nowhere.** No map has two real destinations.
- **The Eye looks like two different games.** Twelve arenas get the detailed sky Eye; the six baked ones get a flat
  eye, sometimes set in a toothed ring.
- **Swarm numbers ignore map size** beyond a hand-set multiplier.
- **Each system reached some maps and not others**: weather (6 of 18), rideable trains (3), alien invasion (4).

**Build.** The desktop shortcut runs `tools\launch-stooge-wars.cmd`, which starts
`Z:\GITHUB\Arena PewPew builds\IonCircuit.exe`. Exported and launch-checked 2026-12-26 03:18 from `448332e`.

## 2. Feature inventory

| Feature | State | Evidence and notes |
|---|---|---|
| Arena vs bots, 18 maps | Complete and verified | `arena_check` 352/0, `bot_check` 13/0 |
| Weapons (22), alt fire | Complete and verified | `weapon_check` 32/0, `weapons_overhaul_check` 81/0 |
| Online rooms | Implemented but unverified | `invasion_net_check` 22/0 tests the message layer; no live room was played in this audit |
| Character creator | Complete and verified | `menu_check` 142/0; visual fit not re-reviewed |
| Racing, 7 tracks | Complete and verified | `race_check` 39/0, `redline_check` 21/0 |
| Zombie Apocalypse, 16 maps | Complete and verified | `zombie_maps_check` 153/0, `zombie_vice_check` 31/0 |
| Alien Invasion, 4 maps | Complete and verified | `invasion_check` 22/0 |
| Vehicles | Complete and verified | `vehicle_check` 78/0, `vehicle_ride_check` 52/0 |
| Liveries (paint jobs) | Complete and verified | `livery_check` 48/0, `livery_menu_check` not re-run |
| Handbrake drifting | Implemented, feel unverified | New 2026-12-26; `handling_check` 72/0. Needs the owner's hands |
| Breakable props | Partially implemented | New 2026-12-26; `destruction_check` 43/0. Baked `.glb` maps (Fogbound, Orbital) have almost none |
| Running people over | Fixed 2026-12-26 | It was off in races; `roadkill_check` 8/0 |
| Rideable trains | Partially implemented | `rail_check` 87/0 proves the ride; every line has one real station (section 5) |
| Weather | Partially implemented | Lowline, Kickflip, Neon Shores, Redline, Midnight; Jurassic has its own |
| SHADOW FOG | Planned but absent | |
| Police / wanted | Planned but absent | |
| Bayou Butchery, HOGPOCALYPSE | Planned but absent | A small feral hog pack already exists (`hellhogs.gd`, `hog_model.gd`) |
| Enemy loot drops | Planned but absent | |
| Journey | Implemented, hidden from the menu | Results in section 8 |
| City to Moon / Free Roam | Experimental, hidden from the menu | Open world is deferred |
| Jurassic survival rules | Abandoned in the menu | Code kept; its three key bindings still show in Controls |
| Deck 16 | Local prototype | See the risk in section 12 |

## 3. Arenas

Walk area is the floor reachable on foot (flood fill, 2.5 m cells). Jurassic's stopped at the 2,500,000 m² cap.
"Zones" are 60 m squares with floor. Build time was measured headless while other checks ran, so read it as a
ranking only.

| Map | Walk m² | Zones | Spawns | Vehicles | People | Breakable | Build s | Judgement |
|---|---|---|---|---|---|---|---|---|
| Bridgeworks | 13,788 | 4 | 8 | 0 | 0 | 8 | 0.3 | Basic: dim, little identity at eye height |
| Reactor Foundry | 11,369 | 4 | 8 | 0 | 0 | 10 | 0.5 | Finished for its size |
| Helix Station | 26,406 | 4 | 12 | 0 | 0 | 0 | 0.4 | Playable, dim, repetitive panels |
| Salvage Yard | 14,831 | 4 | 8 | 0 | 2 | 32 | 0.6 | Playable, dim |
| Psychosis Basin | 7,831 | 12 | 8 | 0 | 0 | 0 | 0.3 | Finished, strong identity |
| Deck 16 | 6,650 | 4 | 14 | 0 | 0 | 0 | 0.2 | Prototype: placeholder materials |
| Stone Quarry | 132,275 | 48 | 18 | 8 | 33 | 48 | 5.6 | Underdeveloped: long bare sand |
| Dustbowl Divide | 191,206 | 80 | 18 | 10 | 94 | 150 | 6.9 | Good shape, much bare ground |
| Lowline | 104,606 | 36 | 12 | 8 | 291 | 142 | 22.6 | Dense, but washed out by day; slow to build |
| Blackwater Lock | 188,838 | 64 | 12 | 8 | 35 | 193 | 4.5 | Underdeveloped: flat walls, empty tarmac, weak horizon |
| Vice District | 218,531 | 80 | 12 | 8 | 465 | 349 | 30.5 | Dense from above; the sewers repeat; very slow to build |
| Orbital Siege | 23,875 | 16 | 6 | 0 | 0 | 1 | 0.4 | Small and flat; its eye sits in a gear |
| Kickflip District | 130,788 | 48 | 6 | 6 | 96 | 99 | 3.6 | Good streets; bare roads; 6 spawns is few |
| Neon Shores | 396,219 | 122 | 6 | 7 | 752 | 481 | 5.0 | Underdeveloped: empty promenades, flat shop rows, 6 spawns |
| Fogbound | 53,406 | 24 | 6 | 0 | 80 | 9 | 0.7 | Finished: the best atmosphere in the game |
| Jurassic Island | 2,500,000+ | 881+ | 12 | 22 | 0 | 65 | 4.5 | Lush and huge; very sparse |
| Redline City | 715,181 | 252 | 10 | 8 | 1,705 | 5,540 | 9.1 | Dense buildings, wide bare roads |
| Midnight Interchange | 917,800 | 270 | 12 | 13 | 1,024 | 2,353 | 11.8 | Good roads and views; thin off the roads |

Common to all of them: one connected walking graph each (`nav_parts` 1), and weapons spread over the map with no
ammunition boxes (arena guns are unlimited by design). Interiors are accessible on the city maps; the large ones
(Quarry, Dustbowl, Blackwater, Jurassic) have few. Civil traffic runs on Neon Shores, Redline and Midnight only.

Removed arenas: nothing of the old ones remains in the menu or the catalog (`map_catalog.gd`).

## 4. Sky, horizon and the Eye (seen, read)

- Every outdoor arena except Helix and Deck 16 has a sky and horizon profile (`horizon/`). `horizon_check` 165/0.
- **Sky Eye** (`sky/eyes.gd` `celestial`, placed by `watchers.gd`): the detailed one, with veins, a slit pupil and
  lids of cloud. Not on Quarry, Dustbowl or Jurassic by design.
- **The six baked arenas never get it** (`game.gd` skips `Watchers` for `MapCatalog.VAULT`). They use the flat
  `Eyes.mounted` shader: Neon Shores 29 m inside a ring of 48 boxes, Orbital 17 m inside a gear, Redline 14 m,
  Midnight 22 m hung in the air, Kickflip and Fogbound small ones on walls.
- Blackwater's horizon is flat silhouettes behind a slab wall.

## 5. Railways (read, plus `rail_check`)

| Map | What runs | Real destinations | Verdict |
|---|---|---|---|
| Neon Shores | `rail/train.gd`, three cars, seats, doors | Bayside only | Fails: rides out and comes back |
| Kickflip District | same, Canal Line | Kickflip only | Fails the same way |
| Lowline | `transit.gd` shuttle with `rail/fitout.gd` | Two stops 50 m apart on one platform | Fails: one station |
| Vice District | `vice_life.gd` train | Vice Central only; then it vanishes | Fails |
| Fogbound | a ghost ferry, scenery | not a train | |

No other map has rails. `rail/train.gd` already takes several `stops` on one line, so Neon and Kickflip need stations
and schedules, not a new system. Three separate train systems exist.

## 6. Vehicles (tested)

- Entering, seats, cameras, weapons while driving, damage, wrecks and rooms pass their checks.
- **Handbrake:** rebuilt 2026-12-26 as a flown drift. Measured: a 90° turn, a 180°, a held powered drift at 40 to 57°,
  an S-bend and gradual recovery. The owner's earlier playtests were of builds without it.
- **Destruction:** `destruction/`. Cones to lamp posts to small trees break by weight and speed; walls never do.
  Restored each round; the host decides in a room. Remaining: baked art, Helix, Deck 16, Basin.
- **Paint:** liveries with finishes and underglow (`livery/`).
- Decorative civil traffic cannot be entered. It is separate from drivable vehicles by design.
- Vehicle arenas: Quarry, Dustbowl, Lowline, Blackwater, Vice, Kickflip, Neon, Jurassic, Redline, Midnight.

## 7. Menu (seen, read)

Current:

- SINGLEPLAYER: Arena, Swarms (Zombie Apocalypse, Alien Invasion), Racing. *Journey hidden.*
- MULTIPLAYER: Arena, Swarms, Racing. *Free Roam hidden.*
- OPTIONS: Sound, Graphics, Controls, Character
- EXIT

The main page is already clean. The clutter is one level down:

- Graphics carries a block of retro filter switches (nearest filtering, dithering, colour depth, scanlines, vertex
  jitter and more) among ordinary settings.
- Controls lists Jurassic survival keys for a mode that is off the menu.
- Zombie picks its map with a stepper; Invasion uses a list of buttons.
- "Character" sits under OPTIONS.

Suggested, for approval (nothing has been changed):

- SINGLEPLAYER: Arena, Swarms, Racing (and Journey, when wanted back)
- MULTIPLAYER: Arena, Swarms, Racing
- CHARACTER
- OPTIONS: Sound, Graphics (retro filters folded into one "Retro look" page), Controls (only keys for live modes)
- EXIT

## 8. Journey and co-op

Checked 2026-12-26 before the run was stopped for low memory: `hell_check` 24/0, `journey_world_check` 52/0,
`continuous_check` 6/0, `journey_check` 46/1 (a hallucination that did not "end by itself"; not investigated).
`ramp_check` 783/15: all "walking back down" a jump kicker (Kickflip, Neon), a Dustbowl ramp or a Midnight
stair. Not confirmed to be older than this session. **Not run:** journey_branches (stopped part way),
journey_recovery, journey_spiral, hell_monkey, bug, hell_play, pickup, portal_gun, beauty, weather, arena_play.

Co-op today is Swarm: Zombies (with downs, revives and a shared pool of lives) and Alien Invasion (30 s respawn), both
host-run. There is no Journey co-op and none is built toward.

## 9. Swarm (read)

Two separate directors with separate population rules:

- `invasion.gd`: `6 + 3 × wave` aliens, at most `min(8 + 2 × wave, 30)` at once. Nothing about map size or players.
- `zombie_director.gd`: wave size from the wave number, a per-map `scale`, +55% per extra player; a live cap from
  `zombie/profiles.gd` (22 to 56), never above 84. After 40 s it turns stragglers ambient and counts them killed.

Solo wave 1 is about 9 aliens on any map, and about 11 to 20 zombies. Redline (715,000 m²) has a *lower* zombie cap
(44) than Vice (56). Neither drops loot.

## 10. Performance and stability

- Slow arena builds: Vice about 30 s, Lowline about 23 s, Midnight about 12 s (headless, loaded machine).
- Physics and traversal checks pass; `ramp_check` takes longer than 15 minutes.
- Midnight: one of seven bots does not move off (`midnight_check`), on the old code too.
- The flashlight's first-use stall was fixed earlier with a warm-up; not re-measured.
- No frame-rate measurement was taken in this audit.

## 11. Open world (assessment only)

`sky/` holds a working streamed city (City to Moon) and Journey on the same map; both are hidden but compile and are
tested. It is isolated from the arenas and shares only the player, weapons and net code. Joining arenas into districts
is not practical now: each builds its own world at its own origin, with no streaming, no saved state and three train
systems. Before reconsidering: one transit system, one swarm and encounter system, one weather system over every map,
build times in seconds, and a finished set of arenas.

## 12. Technical debt and risks

- **Deck 16 ships in the build.** `export_presets.cfg` includes `ut99_imported/dm_deck16/*.scn`, converted from
  Epic's map, and `tools/release.sh` publishes that export. The project notes call it a local prototype until there
  are rights to it.
- **A test can leave its data in your settings.** The saved fighter name is "TestName That Ru", from
  `tools/menu_check.gd`, which restores settings only if it reaches its end.
- `game.gd` is 5,300 lines and nearly every system hooks into it.
- Duplicates: three train systems; two swarm directors; two weather paths besides `weather/`; four eye shaders.
- `tools/stunt_check.gd` has one stale check (mid-air flip), failing before the recent work, and is not in the suite.
- Old notes (`to-do.md`, `PLAN-SKYWORLD.md`, `TASK_REGISTER.md`, handoff files) claim things as done; this file was
  not built from them.

## 13. Earlier requests, reconciled

| Request | Status |
|---|---|
| Connected train stations | Not done |
| Rideable public transport | Partly: riding works, nowhere to go |
| Vehicle paint jobs | Done |
| Handbrake drifting | Rebuilt, needs a playtest |
| Destructible environments | Done on most maps |
| Ambient traffic | Three maps |
| NPC and venue activity | Present on the city maps; thin on Neon's promenades |
| Arena completion passes | Neon, Redline and Midnight had passes; all three still read as sparse |
| Sky and horizon | Done; Blackwater's is weak |
| The Eye | Inconsistent (section 4) |
| Weather | Six maps; no SHADOW FOG |
| Weapon pickup distribution | Done (`arena_check`) |
| Menu organisation | Main page done; settings cluttered |
| Co-op | Swarm only |
| Swarm scaling by map | Not done |

## 14. Roadmap

Authorised by the current briefs, in the order I will take them:

1. Shared swarm base: population by walkable area and players, between-wave recovery, loot drops.
   (The vehicle batch of the Bayou brief, drifting and running people over, is already built and waits
   for a playtest.)
2. The Eye on every map; Blackwater's horizon.
3. Railway stations: Neon Shores, Kickflip District, Lowline, Vice.
4. Neon Shores completion.
5. SHADOW FOG.
6. Bayou Butchery and HOGPOCALYPSE NOW! (environment, factions, cavalry, waves, systems).
7. Police in Redline and Midnight.

Recorded but not authorised:

- **Stabilise:** Midnight bot, test settings backup, stale stunt check, Deck 16 in releases.
- **Complete:** Quarry, Dustbowl, Jurassic and Bridgeworks detail; Orbital; destruction on baked maps.
- **Polish:** dim small arenas, Lowline's daylight, menu settings pages, build times.
- **Expand:** open world, last.

## Progress since the audit (2026-12-26)

- **Swarm base (done, `efdeda6`):** waves sized by walkable area and players, loot drops, 20 s breaks with
  supplies, Enter for the next wave. `swarm_check` 22/0, invasion 22/0, invasion_net 22/0, zombie_maps 153/0,
  zombie_vice 31/0. Frame rate with the bigger waves not yet measured.
- **The Eye:** baked maps now get the sky Eye; wall eyes use the same drawing with skin lids; the Neon Shores
  ring, Kickflip's hoops and Orbital's turning blocks are gone. Seen in screenshots. Blackwater's horizon not done.
- **Railways:** Neon Shores has three stations and Kickflip two, with street stairs. `rail_check` (Neon) 46/0,
  `kickflip_walk` 62/0. Lowline and Vice still have one destination each.

- **Swarm overhaul brief (2026-12-26):** central starts, multi-side spawns, much larger waves, shared minimap
  and compass, compact Bayou in toxic water, sized breaks with ready-up, SHADOW FOG covering the far scenery,
  zombie wall paint fitted to its wall, Combat Race as the only race with animals left on the road, a
  next-checkpoint pointer, weather in Match Controls, diseased swamp hogs that flinch and squeal.
- **Weapons:** the glaive, thumper, arc chain, sticky mines, saw and grenade/plasma blasts never reached swarm
  aliens or hogs (nor island animals); fixed (`f58be46`), with `hog_check` throwing the glaive at real hogs.
- **Not done:** frame rate not re-measured since zombie density went up and the hogs got new meshes; none of
  this has had a hands-on playtest; extra storytelling props in the Bayou; bosses and special waves.

- **Bayou enemy art (2026-12-26):** the old family was one orange-overalled body under a smooth pink toy pig
  head, repeated, and the hogs were pink, red-eyed and all one shape. Now: ten built faces over varied bodies with
  their own postures and twitches, seven boar variants with a saddle for steeds, riders seated on the saddle,
  hog deaths that fold, and made voices. All of it is real-time 3D; the game has no sprites.
  Sheet: `docs/bayou/enemies_before_after.jpg`. `hog_check` 26/0, invasion 22/0, invasion_net 22/0,
  `invasion_maps` (18) 0 failed, swarm 22/0, zombie_vice 31/0.
  Frame rate with 30/60/90/130 hogs at 1280x720, two runs each: 131/101/74/51 before, 127/84/56/45 after.
  Seen at night and in SHADOW FOG only (the Bayou has no day or rain). Not hand-played, voices not heard.
  Still weak: a rider on a mangy steed is lost among its bristles; boar teeth read as separate pegs.

## 15. Limits of this audit

No hands-on play, no live two-machine room, no frame-rate figures, and arenas judged from fixed viewpoints. Survey
numbers are approximations from the walking graph and collision.
