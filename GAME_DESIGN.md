# Game design

What this game is meant to be. Written from the approved plan. Edit it freely: once you do, Volley OS leaves it alone. Your newer notes in Volley OS override it.

## The request, in the user's own words
> # STOOGE WARS — Three new vehicle arenas
> **Github:**https://github.com/Chimthuwu/stooge-wars
> **Local:**Z:\GITHUB\Stooge Wars
> 
> ## Objective
> 
> Implement Lowline, Blackwater Lock and Vice District as three additional large, futuristic dystopian Arena Match maps. All must support existing hover cars, bikes, bots, multiplayer and infantry-only matches. Deliver playable maps, not just concepts or decorative blockouts.
> 
> ## 1. Repository integration
> 
> Start from current `main` in an isolated worktree. Inspect `AGENTS.md`, current branches and local changes; preserve other agents' work, especially Journey. Do not reset or clean the original worktree. Check available disk space before copying assets or exporting.
> 
> Use these existing implementations as the source of truth:
> 
> | File | Required work |
> |---|---|
> | [map_catalog.gd](https://github.com/Chimthuwu/stooge-wars/blob/main/map_catalog.gd) | Register three maps, names, descriptions and vehicle capability. Preserve existing map identity and ordering contracts. |
> | [game.gd](https://github.com/Chimthuwu/stooge-wars/blob/main/game.gd) | Add builders to `_build_arena()` dispatch and audit map constants and range checks. |
> | [quarry_expanse.gd](https://github.com/Chimthuwu/stooge-wars/blob/main/quarry_expanse.gd) / [dustbowl_divide.gd](https://github.com/Chimthuwu/stooge-wars/blob/main/dustbowl_divide.gd) | Reference geometry, spawn, vehicle and navigation metadata contracts. |
> | [arena_builder.gd](https://github.com/Chimthuwu/stooge-wars/blob/main/arena_builder.gd) | Reuse geometry, materials, collision, ramp and batching helpers. |
> | [arena_navigation.gd](https://github.com/Chimthuwu/stooge-wars/blob/main/arena_navigation.gd) | Author connected pedestrian and vehicle graphs. |
> | [arena_riding.gd](https://github.com/Chimthuwu/stooge-wars/blob/main/arena_riding.gd) / [arena_vehicles.gd](https://github.com/Chimthuwu/stooge-wars/blob/main/arena_vehicles.gd) | Reuse driving, spawning, seating, bot steering and respawn systems. |
> | [menu.gd](https://github.com/Chimthuwu/stooge-wars/blob/main/menu.gd) / [mp.gd](https://github.com/Chimthuwu/stooge-wars/blob/main/mp.gd) | Verify map selection, host/client synchronization and Vehicles toggle. |
> | [settings.gd](https://github.com/Chimthuwu/stooge-wars/blob/main/settings.gd) | Verify catalog migration for arena, last_arena and last_world. |
> 
> Create `lowline.gd`, `blackwater_lock.gd`, `vice_district.gd`. Follow the existing builder signature and returned metadata rather than inventing a parallel framework. If inserting maps before open worlds changes numeric IDs, increment the current catalog version and add a migration from the actual previous version. Preserve older migrations and the unset world sentinel. Audit hardcoded indices and multiplayer compatibility; never silently interpret an old map ID as a different map.
> 
> ## 2. Shared construction standards
> 
> Coordinates are `(X,Z)` in metres, north = negative Z; Y is elevation. Dimensions and coordinates are proposed blockout targets, not measured vehicle limits. Adapt them to real vehicle physics.
> 
> - Main roads: 14–16 m clear width; service roads: 10–12 m; initial overhead clearance: 6 m. Measure actual collision envelopes and turning radii. Chamfer corners and provide turning aprons.
> - Driving ramps: target 10–14 degrees; pedestrian ramps must satisfy the existing 25-degree standard. Provide flat approaches and flush landings. Register all pedestrian flights in existing ramp/stair metadata.
> - Each map: two protected motor pools, initially one car and two bikes each; separate pedestrian exits. Use existing `{kind, pos, yaw}` spawn format after confirming current contract.
> - Twelve initial player spawns: four near each pool and four dispersed near infantry hubs; minimum 8 m separation, safe floor, no direct enemy spawn sightline. First two spawns on opposite sides. Keep all spawns outside driving lanes.
> - Start with 14–16 weapon spots, distributed across combat hubs, with health/recovery accessible to both sides. Use existing pickup system; no new weapons required.
> - Build separate `nav_nodes`/`nav_edges` and `vehicle_nodes`/`vehicle_edges` using existing schemas. Every edge must correspond to real traversable geometry. Put nodes before and after bends, ramps and intersections; no diagonal shortcuts through walls. Keep bike-only passages out of shared car graphs unless the existing routing supports vehicle-specific filtering.
> - Infantry must have covered shortcuts and useful vertical positions. Every important perch needs two exits. No mandatory vehicle or grapple dependency for ordinary progression.
> - Use deterministic authored geometry. Batch static decoration, reuse materials and meshes, limit shadow-casting lights, use simple collision proxies. No invisible collision across roads, z-fighting, excessive bloom or random prop clutter.
> 
> ## 3. LOWLINE — Future hood
> 
> **Footprint:** 420 × 360 m. Street Y=0; walkways Y=7; rooftops Y=14.
> 
> A lived-in housing district beneath a corporate expressway: patched concrete, improvised shops, pirate radio, murals, warm apartment windows, a caged basketball court and cold surveillance lights. It should look inhabited rather than like a generic industrial warehouse.
> 
> ### Geometry and layout
> 
> | Zone | Location and construction |
> |---|---|
> | Boulevard | 16 m loop along X=±158 and Z=±125. Chamfer corners; provide clear turning aprons. |
> | Bus depot | Centre (0,-48); 12 m east–west cutoff connecting both sides of boulevard. Two separate pedestrian doors. |
> | Night market | Centre (-52,24); roughly 60 × 44 m. Covered stalls along edges; clear bike shortcut linking depot and southern street. Test chicanes with real bikes. |
> | Basketball court | Centre (54,42); roughly 32 × 22 m, surrounded by low cover and apartment entrances. Two parallel foot alleys connect market and court. |
> | Apartment blocks | Cluster around court and mark

## Player fantasy
Three new large futuristic dystopian Arena Match districts - Lowline (a lived-in hood under a dead corporate expressway), Blackwater Lock (monumental flood infrastructure at night) and Vice District (corporate nightlife after midnight) - fought on foot and in the existing hover car and bike, with bots and multiplayer.

## Pillars and intended feelings
- Playable districts, not concepts or decorative blockouts: every route is drivable, walkable and bot-tested
- Vertical and layered chases: street level, interiors/elevated walkways and underground routes
- Reuse the house systems - MapCatalog, arena_builder, arena_navigation, arena_riding, pickups, tests - never a parallel framework
- Deterministic authored geometry, batched and cheap, matching Quarry/Dustbowl performance

## Genre
Large-map arena FPS deathmatch (existing game): first-person on foot, chase camera in hover vehicles

## Camera and view
Existing first-person controller plus the existing vehicle chase camera and seat views; no new camera code

## Core loop and verbs
Spawn, grab a gun from a nearby weapon spot, contest combat hubs and pickups on foot or in a car/bike from a motor pool, trade control of the map's elevated and underground routes, first side to the existing 10 frags wins; die, respawn, go again. The maps change nothing about the rules.

## Controls
Unchanged from the game: WASD, mouse fire/alt/aim, 1-0 weapons, Space jump/glide, Shift sprint, C crouch/slide, Q grapple, E enter/leave vehicle, R seat, T vehicle camera, full rebinding and controller support in settings.gd

## The first 60 seconds
You spawn near a motor pool or an infantry hub, the map's landmark (expressway, sluice gates, neon strip) points at the fight, a weapon spot is seconds away, and you can either start a foot fight or take the car/bike parked beside you and drive the main route before your first respawn.

## Challenge, failure and recovery
Bots route the real nav and vehicle graphs; long sightlines are broken by design; the best pickups sit on contested perches (radio roof, gantry, casino roof) with two exits and equivalent counter-positions

## Winning, losing, pause and restart
win = first to the existing 10-frag target; lose = death with the existing respawn (void_y below each map's lowest floor); pause = existing pause menu; restart = existing match restart. The maps add no new end states.

## What makes it this game
- Vice District's three-level pursuit network: perimeter boulevard, central casino strip, underground bypass
- Blackwater Lock's double crossing: 16 m crest road above and a drained chamber 10 m below, joined by long ramps
- Lowline's inhabited street life - market, court, murals, warm windows - under a non-driving expressway landmark

## Progression and content
None added: power swings come from the existing pickup roster, vehicles and height advantage. No new weapons are required.

## Audio and feedback
Existing cue system on the SFX bus (guns, pickups, vehicles); each map sets only its environment via grade(); no new music

## Technical assumptions
Godot 4.7, GDScript, Compatibility renderer. Three new RefCounted builder files - lowline.gd, blackwater_lock.gd, vice_district.gd - each exposing static build(root)->Dictionary and grade(), modeled on quarry_expanse.gd/dustbowl_divide.gd. Registered in map_catalog.gd (v5 to v6, all three ids reserved at once) and game.gd's LARGE_MAPS/_build_arena dispatch. Per-map tuning numbers live as constants at the top of each map file; vehicle physics stay in arena_vehicles.gd SPECS.

## Out of scope
- No new weapons, vehicles, creatures or game modes
- No changes to Journey, City to Moon, the character system or menu structure beyond the map list
- No Co-op, no web export, no new music
- No physics rework: geometry adapts to the existing hover vehicle handling, not vice versa

## Build order
1. Catalog v6 + Lowline playable greybox: From the arena menu you can pick LOWLINE and play a complete greybox district - drive the car around the loop and through the depot, ride a bike through the market shortcut, walk the infantry routes to the rooftops, run a Vehicles-off match, watch a bot drive, and old saves still select City to Moon and Journey after the renumbering.
2. Blackwater Lock greybox: Pick BLACKWATER LOCK: both vehicle types complete the upper crest and lower chamber loops in both directions without boost, infantry cross by gantry or chamber stairs from either side, and reserved id 9 leaves UPCOMING_ARENAS with the catalog and tests still consistent.
3. Vice District greybox: Pick VICE DISTRICT: a pursuit can switch between perimeter boulevard, casino strip and underground bypass with no dead ends, bots drive the parking garage without getting stuck, infantry cross via interiors, skywalks and roofs on foot, and reserved id 10 leaves UPCOMING_ARENAS.
4. Art and lighting passes: All three districts read as finished, distinct places - inhabited Lowline, monumental Blackwater, neon Vice - confirmed in real rendered overview, street-level, interior, elevated and underground screenshots.
5. Integration, verification and delivery: The full strict suite passes on integrated main, multiplayer and performance hold up against Quarry/Dustbowl, and the human's commit/merge, export to IonCircuit.exe and desktop-shortcut verification put all three new arenas - with music and Deck 16 intact - into the played build.

## Known risks
- Renumbering City to Moon/Journey breaks old saves or rooms - mitigated by catalog v6, LEGACY_MAPS_V5, the mp version handshake and menu_check migration cases
- Reserved ids 9/10 could leak into menus, saves, tests or random picks before their maps exist - mitigated by the UPCOMING_ARENAS gate on arenas()/is_arena(), every ARENA_COUNT consumer moved to arenas() (weapon_check, weapons_overhaul_check and anything else the audit finds), validation falling back
- gitignored music/ and ut99_imported/ are absent from a fresh worktree, breaking Deck16 and the soundtrack - mitigated by copying both folders into the worktree before the baseline run and re-verifying them before any export
- Bots snapping through the underground ceiling between vertically distinct graphs - mitigated by separate node sets joined only at portal/ramp/stair nodes and arena_play park targets below street
- Ramp/clearance guesses wrong against real vehicle physics - mitigated by building to the measured envelopes (car 4.5x2.0 m, bike 2.9x0.64 m, 20-degree proven ramp limit) and driving before art
- Performance regression on 480-500 m maps - mitigated by batching per material and patch, a shadow-light budget, and measured comparison against Quarry/Dustbowl
- Agents cannot run git, Godot, tests or exports - mitigated by explicit human prerequisites (sync, worktree, gitignored asset copy, baseline suite) before any edit and human-run verification at delivery

## Guesses that nobody has approved as requirements
- The maps are inserted at indices 8-10 between DUSTBOWL and the open worlds, renumbering City to Moon to 11 and Journey to 12, with catalog v6 and one new migration
- All three ids are reserved in milestone 1 with final NAMES/ABOUT entries and an UPCOMING_ARENAS availability gate; each map becomes available as it lands
- Menu order LOWLINE, BLACKWATER LOCK, VICE DISTRICT, as listed
- The Lowline market bike shortcut is geometry only: too tight for cars and kept out of the shared vehicle graph since existing routing has no per-kind filter
- Infantry-only matches use the existing multiplayer Vehicles toggle, unchanged
- Art uses per-map grade() plus a small set of newly generated surfaces (murals, signage, stains); ArenaBuilder palettes are reused elsewhere
- Bot playtest time budgets scale with route length rather than relaxing failure thresholds

## Questions still open (with what was assumed)
- Confirm the maps go between DUSTBOWL and the open worlds, renumbering City to Moon/Journey and bumping the catalog to v6? Assumed: Yes - insert before the open worlds with a v5-to-v6 migration, as the spec's integration rules describe
- Menu order LOWLINE, BLACKWATER LOCK, VICE DISTRICT, as listed? Assumed: Yes, in the order written
- How deep should the per-map art pass go - new generated texture sets or re-tinted existing palettes? Assumed: Per-map grade() plus a small set of new generated surfaces (murals, signage, stains); reuse ArenaBuilder materials elsewhere

<!-- volley-os:design thread=42f728c31234 sha=3ce623c903e929ed -->
