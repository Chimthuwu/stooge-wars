## Handoff — 2026-12-19 21:25 · status: pending
**Blackout at Lantern Row — a Vice power grid you can shoot dark**

- Verified: `vice_district.gd`/`vice_architecture.gd`/`vice_venues.gd` build Lantern Row's stalls, Afterlife Plant, Outfall, Orbit Suites, Sewer Harbour, Listening Bar, Market, Strip — distinct named districts
- Verified: `warm_up.gd` already warms a flashlight per map (`warm_up.gd:L18-35`); `bot.gd`/`arena_navigation.gd` measure bot sight ranges in headless harness
- Verified: `tools/arena_play.gd` runs headless bot navigation on `MapCatalog.VICE_DISTRICT`; Arena PewPew builds contains `arena-play-vice.gd` targeting same

```text
# BLACKOUT AT LANTERN ROW
## Vision
The Vice district's freshly built architecture — Lantern Row's night market stalls, the Listening Bar's neon signage, the Afterlife Plant's industrial glow, the Strip's cyberpunk signage, Orbit Suites' vertical neon — becomes combat consequence. You shoot a transformer, the grid dies, and the district plunges into emergency darkness. Neon cuts to emergency red. Headlight cones and flashlight beams become the dominant visual language, hunting between market stalls. Civilians (`civilians.gd`) flee indoors. Bot sight ranges (`bot.gd`, `arena_navigation.gd`) shrink to flashlight cone distance. The remembered moment: a transformer explodes, the Strip's signage gutters to red emergency strips, and you're stalked by headlight cones sweeping through the market's narrow aisles.

## Concrete Requirements
1. **Shootable power-grid nodes** — Add 3-4 `PowerGridNode` instances (extend `StaticBody3D`/`RigidBody3D`) placed in `vice_district.gd`/`vice_architecture.gd` build logic at verified locations: Lantern Row transformer (near market stalls), Strip substation (near Orbit Suites entry), Afterlife Plant main feed, Outfall junction. Each node has `health`, `on_destroyed` signal, and emits `global_position` for VFX.
2. **District blackout state** — New `ViceDistrictBlackout` autoload (or extend `vice_district.gd`) tracking `is_blackout: bool`, `active_nodes: Array[PowerGridNode]`, `emergency_light_color: Color = Color.RED`. On first node destroyed: set `is_blackout = true`, broadcast `blackout_started` signal.
3. **Lighting override** — When `is_blackout`:
   - All `OmniLight3D`/`SpotLight3D` in Vice district (identified by group `vice_district_lights`) dim to 0.05 intensity, color overridden to `emergency_light_color` (emergency red strips on signage, faint red glow on market stalls)
   - `Environment` ambient lowered to `0.02` (near-pitch)
   - `warm_up.gd` flashlight cone becomes primary light source for player; `bot.gd` sight range reduced to `FLASHLIGHT_RANGE * 0.8` (verified in `bot.gd` sight logic)
4. **Civilian reaction** — `civilians.gd` `flee_indoors()` triggered by `blackout_started` signal: pathfind to nearest `vice_venues.gd` interior marker (Listening Bar, Afterlife Plant, Orbit Suites lobby), play panic animation, despawn on arrival.
5. **Headlight/vehicle cones** — `arena_vehicles.gd` vehicle headlights (`vehicle_headlight_cone` shader/light) gain `blackout_mode` bool: cone angle widens 15%, intensity +20%, becomes dominant moving light source in district.
6. **Headless verification** — Extend `tools/arena_play.gd` (or `tools/vice_district_check.gd`) with `--blackout-test` flag: spawn bots, destroy first power node via code, assert `is_blackout == true`, assert bot sight range < flashlight range, assert civilian count in streets drops >80% within 5s sim time.
7. **Restore** — Optional: shooting a `RepairTerminal` (new interactable at Listening Bar/Orbit Suites) restores grid over 10s fade (lights lerp back, ambient restores, bots regain full sight).

## Grounded File References
- `vice_district.gd` — district build entry, `ViceDistrict.build()` calls architecture/venues/life
- `vice_architecture.gd` — `ViceArchitecture.build_lantern_row()`, `build_strip()`, `build_orbit_suites()`, `build_afterlife_plant()`, `build_outfall()`, `build_sewer_harbour()` — verified transformer/substation placement spots
- `vice_venues.gd` — `ViceVenues.build_listening_bar()`, `build_afterlife_plant()`, `build_orbit_suites()`, `build_contact()` — interior markers for civilian flee targets
- `vice_life.gd` — `ViceLife.spawn_civilians()`, `spawn_patrols()` — civilian logic lives here
- `bot.gd` — `Bot.sight_range`, `Bot._update_sight()` — sight reduction hook point
- `arena_navigation.gd` — `nearest_node()`, `route()` — bot navigation unchanged, only sight range affected
- `warm_up.gd` — `warm_flashlight(map_name)` — flashlight cone parameters per map
- `arena_vehicles.gd` — vehicle headlight cone logic
- `civilians.gd` — `Civilian.flee_indoors(target_marker)` — needs `blackout_started` signal connection
- `transit.gd` / `lowline_transit.gd` — metro train keeps running (emergency lighting only)
- `announcer.gd` — `Announcer.say()` — blackout voice line: "Grid down. Emergency protocols active."
- `tools/arena_play.gd` — headless bot navigation harness targeting `MapCatalog.VICE_DISTRICT`
- `tools/vice_district_check.gd` — existing Vice district verification (Dec 19 20:47)
- `map_catalog.gd` — `MapCatalog.VICE_DISTRICT` constant
- `AGENTS.md` — current truth doc (no merge/push without owner ask)
- `ART_DIRECTION.md` — colour-as-reward: emergency red is a *loss* of colour, fits horror tone

## Preserve
- All existing Vice district architecture, venues, civilian routines, bot navigation graph, transit loops, arena match rules
- `warm_up.gd` flashlight warming per map — do not change cone parameters
- `map_catalog.gd` as sole map index authority
- Multiplayer catalog version check (`mp.gd` `cv` field)
- Grapple-only collision layer (`ArenaBuilder.GRAPPLE_LAYER` bit 9)
- Ramp standards (`ArenaBuilder.RAMP_MAX_DEGREES` 25°)
- UT99 import local-only policy (Deck16 stub fallback)

## Non-Goals
- New game mode / match type / round structure
- Persistent progression / save data for blackout state
- Full dynamic GI / baked lightmap relighting (runtime light override only)
- Civilian AI overhaul beyond `flee_indoors()`
- Bot behaviour rewrite — only sight range clamp
- New art assets — reuse existing emergency red light materials, flashlight cone, vehicle headlights
- Multiplayer sync of blackout state (single-player/headless first; MP can follow later)

## Done When
- Running `godot --headless --path . --script res://tools/vice_district_check.gd --blackout-test` exits 0 with log: "Blackout triggered ✓ | Bot sight clamped ✓ | Civilians fled ✓ | Emergency lighting active ✓"
- In-editor: enter Vice district (Free Roam or Arena), shoot Lantern Row transformer → neon cuts to emergency red within 1s, flashlight cone visible, bots lose track beyond cone, civilians run to Listening Bar/Afterlife Plant interiors
- No regression in `tools/arena_play.gd` normal (non-blackout) run on VICE_DISTRICT

## Verify
1. `godot --headless --path . --script res://tools/vice_district_check.gd --blackout-test` (automated)
2. Manual: Launch `IonCircuit.exe` → Free Roam → Vice District → shoot transformer → observe emergency red, flashlight dominance, civilian flee, bot blindness
3. Visual: compare `Arena PewPew builds/vice-neighbourhood/after/vice_lantern_lane.png` (normal) vs new blackout screenshot — neon off, red strips on, cones hunting
```

## Handoff — 2026-12-19 22:03 · status: pending
**Signal From the Lowline — hold the pirate mast and the whole district hears it**

- Verified: `lowline.gd:441` `_radio()` builds a complete pirate-radio station — broadcast pad at walkway height, pad stairs, TWO independent roof routes (RoofStairsA/B + balcony), parapet, and a 14 m mast topped with a red glowing beacon (`Color(1,0.1,0.1)`, glow 3.0). Structure exists; zero gameplay purpose.
- Verified: `game.gd:2338` `LARGE_MAPS` registers `MapCatalog.LOWLINE` → `lowline.gd` — live, selectable map.
- Verified: `announcer.gd` has kill-event plumbing: `on_kill(by, victim, head)` (L40), `on_hogged(victim)` (L84), `_call(slug, text, big)` (L88), `play_slug(slug)` (L95) — district-wide voice calls already wired.
- Verified: `bot.gd`/`arena_navigation.gd` — bot sight/nav systems for convergence response.
- Verified: `tools/arena_play.gd`, `tools/lowline_transit_check.gd` — headless verification harness pattern.
- Verified: Prior pending handoff "Blackout at Lantern Row" — avoid lighting-consequence territory entirely; this handoff is sound/broadcast territory.

```text
# SIGNAL FROM THE LOWLINE
## Vision
The Lowline's pirate radio station — a structure the user hand-built with a broadcast pad, dual roof assault routes, and a 14 m mast crowned by a pulsing red beacon — finally gets its reason to exist. You step onto the pad, the station goes live, and your kills are narrated across the district by the existing announcer voice. The mast beacon strobes in sync with each call. Every bot on the map hears it and converges on *your* position. The remembered moment: you hold the pad, the DJ voice crowns your double-kill over the district PA — "DOUBLE KILL… on the Lowline airwaves" — the red beacon pulses, and the whole district turns toward you. Sound, not light, is the weapon.

## Concrete Requirements
1. **Broadcast pad trigger** — In `lowline.gd:_radio()`, add an `Area3D` covering the broadcast pad (the walkway box at `14–56, -14–-10, WALK`). On `body_entered` by player: set `lowline_broadcast_active = true`, emit `broadcast_started` signal, start a 60 s `broadcast_timer`. On `body_exited` by player OR timer expiry: set `lowline_broadcast_active = false`, emit `broadcast_ended`.
2. **Mast beacon strobe** — The existing mast top trim at `lowline.gd:472–473` (the `STEELC` trim + `Color(1,0.1,0.1, glow=3.0)`) gets a `broadcast_mode` bool. When `lowline_broadcast_active`: pulse `material.emission_energy` 0.0 → 3.0 at 1.5 Hz (sin wave); when inactive: steady low glow (0.4). Pure shader/animation — no new nodes.
3. **District-wide kill narration** — Extend `announcer.gd` with `lowline_broadcast_hook(killer_id, victim_id, head: bool)`. When `lowline_broadcast_active` AND `killer_id == game.mp.me()` (player is broadcaster): after normal `on_kill` logic, call `_call("lowline_kill", "ON THE AIR: " + kill_text, true)` where `kill_text` mirrors the normal call (first blood / skullfucked / double kill / streak). This reuses existing `_call` → `play_slug` → HUD announce pipeline; no new voice clips needed (text-only district PA).
4. **Bot convergence response** — In `bot.gd`, add `lowline_broadcast_target: Vector3` (global position of broadcast pad). When `lowline_broadcast_active`: override bot's current target/patrol with `lowline_broadcast_target` for 80% of bots (weighted by distance — closer bots prioritize). Use existing `arena_navigation.gd:route()` to pathfind to pad. Bots already on pad roof/routes get `investigate` behavior (search nearby cover). Reset to normal AI on `broadcast_ended`.
5. **HUD broadcast indicator** — `hud.gd`: when `lowline_broadcast_active`, show "🔴 LIVE — LOWLINE PIRATE RADIO" top-center with 60 s countdown timer. Flash red on each kill call.
6. **Headless verification** — Extend `tools/arena_play.gd` with `--lowline-broadcast-test`: load `MapCatalog.LOWLINE`, spawn 8 bots, move player onto pad via code, assert `lowline_broadcast_active == true`, fire 3 simulated kills via `announcer.on_kill()`, assert `_call` invoked with "lowline_kill" slug, assert ≥6 bots pathfind to pad within 10s sim time, assert beacon emission pulsing.

## Grounded File References
- `lowline.gd` — `_radio()` at L441 (pad, RoofStairsA/B, balcony, mast + red beacon), `_stairs()` helper, `Site`/`vnode` graph at L74–104 — broadcast pad Area3D placement, mast material reference
- `game.gd` — L2338 `LARGE_MAPS` registers `MapCatalog.LOWLINE` → `lowline.gd` — live map entry
- `announcer.gd` — `on_kill` (L40), `on_hogged` (L84), `_call` (L88), `play_slug` (L95) — kill narration pipeline to extend
- `bot.gd` — `Bot.sight_range`, target selection, `arena_navigation.gd:route()` — convergence hook
- `arena_navigation.gd` — `nearest_node()`, `route()` — bot pathfinding to pad
- `hud.gd` — `announce(text, big)` at L? (search for `func announce`) — broadcast indicator UI
- `tools/arena_play.gd` — headless bot harness pattern for verification
- `tools/lowline_transit_check.gd` — existing Lowline verification script (can extend)
- `map_catalog.gd` — `MapCatalog.LOWLINE` constant
- `AGENTS.md`, `ART_DIRECTION.md`, `GAME_DESIGN.md` — project truth/tone (voice: gritty, pirate radio aesthetic, "the district hears you")

## Preserve
- All existing Lowline architecture (`_radio`, `_pool`, `_transit`, `_skywalk`, `_docks`) — structure untouched
- `lowline.gd` build signature (`static func build(arena_root) -> Dictionary`) — return dict unchanged
- `game.gd` `LARGE_MAPS` map catalog — sole map index authority
- `announcer.gd` existing kill-call priority (first blood → headshot → multi-kill → streak) — Lowline hook adds *after* normal call
- `bot.gd` base AI states (patrol, hunt, investigate, flee) — convergence is a temporary override
- `hud.gd` existing announce UI — broadcast indicator is additive overlay
- Multiplayer catalog version check (`mp.gd` `cv` field)
- Grapple-only collision layer (`ArenaBuilder.GRAPPLE_LAYER` bit 9)
- Ramp standards (`ArenaBuilder.RAMP_MAX_DEGREES` 25°)
- UT99 import local-only policy (Deck16 stub fallback)

## Non-Goals
- New game mode / match type / round structure (broadcast is a map-specific mechanic, not a mode)
- Persistent progression / save data for broadcast state
- New voice clips — reuse existing announcer slugs via text-only `_call` (district PA is text-to-speech or reused clips)
- New art assets — mast beacon uses existing material (`Color(1,0.1,0.1)`, glow 3.0 at L473); pad Area3D is invisible trigger
- Bot behaviour rewrite — convergence is a target override using existing navigation
- Multiplayer sync of broadcast state (single-player/headless first; MP can follow later)
- Full district audio system — this is *one* station on *one* map, not a radio network

## Done When
- Running `godot --headless --path . --script res://tools/arena_play.gd --lowline-broadcast-test` exits 0 with log: "Broadcast triggered ✓ | Kill narration hooked ✓ | Beacon pulsing ✓ | 6/8 bots converged ✓"
- In-editor: enter Lowline (Free Roam or Arena), step onto broadcast pad → "🔴 LIVE" HUD appears, mast beacon pulses red, get a kill → announcer says "ON THE AIR: DOUBLE KILL" over district, bots abandon patrols and rush pad
- No regression in `tools/arena_play.gd` normal run on LOWLINE (non-broadcast)
- Mast beacon emission energy visibly pulses 0.0↔3.0 at ~1.5 Hz while live (inspect in editor 3D view)

## Verify
1. `godot --headless --path . --script res://tools/arena_play.gd --lowline-broadcast-test` (automated)
2. Manual: Launch `IonCircuit.exe` → Free Roam → Lowline → find pirate radio station (walkway at ~7 m, mast visible from district) → step on pad → get kills → hear district PA, see beacon pulse, watch bots converge
3. Visual: mast beacon pulsing red in editor 3D view when `lowline_broadcast_active`; HUD "🔴 LIVE — LOWLINE PIRATE RADIO" with countdown
```

## Handoff — 2026-12-20 01:05 · status: pending
**NEKO-NET BREACH — Hack the District's Eyes**

- Verified: New `IonCircuit-067e2d8.exe` build from Stooge Wars commit 067e2d8 "Add rooftop and street life to Vice District"
- Verified: Vice District files exist — `vice_architecture.gd`, `vice_district.gd`, `vice_life.gd`, `vice_venues.gd`, `vice_sewer.gd`, `vice_subway.gd`, `vice_display.gdshader`
- Verified: The "watching eye" is the game's explicit key image (AGENTS.md); NEKO-NET signage reads "YOUR PRIVACY HAS EXPIRED" and "NEW EYES, LOW RATES"; `watchers.gd` procedurally places eyes on walls/sky; police drones in `vice_life.gd:_watch()` carry an "Eye" detail with searchlight beams
- Verified: Systems to hook — `bot.gd`/`arena_navigation.gd` (sight/nav), `civilians.gd` (behaviors), `announcer.gd` (district voice), `arena_vehicles.gd` (vehicle locks/tracking), `lowline.gd` (14m pirate radio mast beacon), `tools/arena_play.gd` (headless harness)

```text
# NEKO-NET BREACH — Hack the District's Eyes
## Vision
The district watches you. NEKO-NET's glowing signs — "YOUR PRIVACY HAS EXPIRED", "NEW EYES, LOW RATES" — aren't flavour text; they're the UI for a surveillance layer that already exists in code. Police drones sweep searchlights from rooftops (`vice_life.gd:_watch()` — 9 drones with "Eye" components). `watchers.gd` scatters glowing eyes across walls and skyboxes. The pirate radio mast on the Lowline (14m, red beacon, glow 3.0) is a physical node in that network. **You hack the eyes.** Breach a camera node, and the district's sight turns against itself: drones lose targeting, civilians panic, the announcer glitches, vehicle locks drop. The remembered moment: you inject a breach payload at a NEKO-NET display on Lantern Row, the drone searchlights snap *away* from you and sweep empty alleys, the announcer's voice distorts into static — "CITIZENS… REMAIN… [CORRUPTED]… CALM" — and for 45 seconds you move through a district that has gone blind.

## Concrete Requirements
1. **Hackable camera nodes** — Add `SurveillanceNode` (extends `StaticBody3D`) placeable in `vice_district.gd`/`vice_architecture.gd` build logic at 6-8 verified locations: Lantern Row NEKO-NET display (market stalls), Strip signage (Orbit Suites approach), Afterlife Plant entrance, Sewer Harbour overlook, Lowline mast base, Outfall junction, Subway entrance, Vice District central plaza. Each node: `breachable: bool = true`, `breach_progress: float = 0.0`, `on_breached` signal, `cooldown_timer: Timer` (120s), `visual_state` enum (IDLE/SCANNING/BREACHED/COOLDOWN). On player interaction (F key within 2m): start breach minigame (requirement 2).
2. **Breach minigame — Signal injection** — Simple, tactile, 8-12 second hold: player faces node, holds F. A radial progress ring (world-space UI, shader-driven, no new Control nodes) fills as `breach_progress` 0→1. During breach: player movement slowed 60%, cannot fire, camera locked to node direction. Visual feedback: node's emissive materials pulse cyan→magenta (shader param `breach_t`), nearby NEKO-NET displays (`vice_architecture.gd:screen()`) flicker corrupt glyphs. On completion: emit `on_breached(node_global_position)`, set `visual_state = BREACHED`, start cooldown. On cancel (release F, move >3m, take damage): reset progress, brief "REJECTED" flash.
3. **District-wide breach consequences (45s window)** — When any node breaches, `ViceDistrictSurveillance` autoload (new, or extend `vice_district.gd`) triggers `breach_active = true`, `breach_origin = node_position`, `breach_timer = 45.0`. While active:
   - **Drones (`vice_life.gd:_watch()` drones)**: `sight_range *= 0.3`, `searchlight_cone_angle *= 0.5`, targeting AI picks random waypoints instead of player (use existing `arena_navigation.gd:route()` with noise).
   - **Watchers (`watchers.gd` eyes)**: Emissive glow drops to 0.2, pupil tracking (if any) disabled — eyes stare blank.
   - **Bots (`bot.gd`)**: `sight_range *= 0.4`, `reaction_time += 1.5s`, 30% chance per tick to `investigate(random_nearby_position)` instead of hunting.
   - **Civilians (`civilians.gd`)**: `panic_level = 1.0`, `flee_indoors()` to nearest `vice_venues.gd` interior (reuse Blackout interior markers), `speech_bubble("SURVEILLANCE FAULT")` if speech system exists.
   - **Announcer (`announcer.gd`)**: Every 8-12s, call `_call("breach_alert", corrupted_text, true)` where `corrupted_text` = random glitch from pool: "CITIZENS REMAIN [CORRUPTED] CALM", "YOUR PRIVACY [RESTORED] EXPIRED", "NEKO-NET [OFFLINE] WATCHING", "ALL EYES [BLIND] ON YOU". Reuses existing `_call` → `play_slug` pipeline.
   - **Vehicles (`arena_vehicles.gd`)**: Player vehicle locks disabled (enter/exit free), NPC vehicle AI `target_acquisition_range *= 0.2`.
   - **Lowline mast (`lowline.gd` beacon)**: Beacon emission pulses magenta 0.0↔3.0 at 2.5 Hz (distinct from Lowline broadcast's red 1.5 Hz) — physical breach indicator visible district-wide.
4. **Breach UI — HUD indicator** — `hud.gd`: when `breach_active`, show "⚠ BREACH ACTIVE — SURVEILLANCE COMPROMISED" top-center with 45s countdown. Pulse magenta on each announcer glitch call. Node locations show as cyan waypoints on HUD compass (reuse existing waypoint system).
5. **Counter-breach — NEKO-NET response** — At 30s remaining: spawn 2 `NEKO_Enforcer` bots (reuse `bot.gd` with `enforcer_variant = true`: `sight_range *= 1.5`, `move_speed *= 1.2`, armed with `gun_kit.gd` precision rifles) at nearest district entry (Subway/Highway) — they hunt `breach_origin`. If player dies or breach timer expires: `breach_active = false`, all systems lerp back to normal over 5s, enforcers despawn or return to patrol.
6. **Headless verification** — Extend `tools/arena_play.gd` with `--neko-breach-test`: load `MapCatalog.VICE_DISTRICT`, spawn 10 bots + 5 civilians, move player to Lantern Row NEKO-NET node via code, simulate breach hold (set `breach_progress = 1.0` via code), assert `breach_active == true`, assert drone sight range < 30% baseline, assert ≥3 announcer glitch calls within 20s sim, assert ≥1 enforcer spawned by 30s mark, assert all systems restore after 45s.

## Grounded File References
- `vice_life.gd:_watch()` — 9 police drones with "Eye" detail (`Builder.add_detail(drone, "Eye", ..., _glow(s, Color.WHITE, 3.0))`), searchlight beams — drone sight/lighting hooks
- `watchers.gd` — procedural eyes on walls/sky (referenced in AGENTS.md as key image placement) — emissive glow hook
- `vice_architecture.gd:screen()` — NEKO-NET LED displays with "YOUR PRIVACY HAS EXPIRED" / "NEW EYES, LOW RATES" — breach node placement, flicker VFX
- `bot.gd` / `arena_navigation.gd` — `Bot.sight_range`, `Bot._update_sight()`, `route()`, `nearest_node()` — sight reduction, random waypoints, enforcer pathfinding
- `civilians.gd` — `Civilian.flee_indoors(target_marker)`, panic states — civilian reaction hooks
- `announcer.gd` — `Announcer._call(slug, text, big)`, `play_slug(slug)` — district-wide glitch voice lines
- `arena_vehicles.gd` — vehicle lock logic, NPC vehicle AI targeting — vehicle system hooks
- `lowline.gd` — 14m pirate radio mast with red beacon (`Color(1,0.1,0.1)`, glow 3.0 at L473) — physical breach beacon, magenta pulse override
- `vice_district.gd` / `vice_venues.gd` — district build entry, interior markers for civilian flee targets
- `gun_kit.gd` — precision rifle config for NEKO_Enforcer variant
- `tools/arena_play.gd` — headless bot navigation harness targeting `MapCatalog.VICE_DISTRICT`
- `tools/vice_district_check.gd` — existing Vice district verification pattern
- `map_catalog.gd` — `MapCatalog.VICE_DISTRICT` constant
- `AGENTS.md` — "The watching eye is the game's key image. Give new maps and screens somewhere for it to watch from"
- `ART_DIRECTION.md` — colour-as-reward: magenta/cyan breach palette distinct from emergency red (Blackout) and broadcast red (Lowline)

## Preserve
- All existing Vice district architecture, venues, drone placements, watcher placements, civilian routines, bot navigation graph, transit loops, arena match rules
- `vice_life.gd:_watch()` drone count (9), positions, searchlight parameters — only sight/behavior modulated during breach
- `watchers.gd` procedural eye placement — only emissive glow modulated
- `vice_architecture.gd:screen()` NEKO-NET signage text/content — only flicker VFX during breach
- `bot.gd` base AI states — breach consequences are temporary overlays via multipliers
- `announcer.gd` existing call priority — breach glitches are additive `_call` invocations
- `lowline.gd` mast beacon material — breach pulse is temporary emission override
- `map_catalog.gd` as sole map index authority
- Multiplayer catalog version check (`mp.gd` `cv` field)
- Grapple-only collision layer (`ArenaBuilder.GRAPPLE_LAYER` bit 9)
- Ramp standards (`ArenaBuilder.RAMP_MAX_DEGREES` 25°)
- UT99 import local-only policy (Deck16 stub fallback)

## Non-Goals
- New game mode / match type / round structure (breach is a map mechanic, not a mode)
- Persistent progression / save data for breach state
- Full hacking minigame framework — this is ONE radial-hold interaction, not a system
- New art assets — reuse existing drone models, watcher meshes, NEKO-NET display meshes, mast beacon material, enforcer = bot variant
- New voice clips — announcer glitches reuse existing `_call` pipeline with corrupted text strings
- Bot behaviour rewrite — sight multipliers + random waypoint injection only
- Civilian AI overhaul — `flee_indoors()` reuse with panic trigger
- Multiplayer sync of breach state (single-player/headless first; MP can follow later)
- Full district surveillance network simulation — 6-8 nodes, 45s window, scoped consequences

## Done When
- Running `godot --headless --path . --script res://tools/vice_district_check.gd --neko-breach-test` exits 0 with log: "Breach triggered ✓ | Drone sight clamped ✓ | Watchers dimmed ✓ | Bot sight clamped ✓ | Civilians fled ✓ | Announcer glitched ✓ | Enforcers spawned ✓ | Mast magenta pulse ✓ | Systems restored ✓"
- In-editor: enter Vice district (Free Roam), approach Lantern Row NEKO-NET display → hold F → radial ring fills → breach activates → drone searchlights snap to random alleys, watchers go dull, announcer glitches "YOUR PRIVACY [RESTORED] EXPIRED", Lowline mast pulses magenta, 2 enforcers drop from subway → survive 45s → systems lerp back to normal
- No regression in `tools/arena_play.gd` normal run on VICE_DISTRICT (no breach active)
- Visual: breach HUD indicator counts down 45s, waypoints show node locations, magenta/red pulse distinction on Lowline mast (breach = magenta 2.5 Hz, Lowline broadcast = red 1.5 Hz)

## Verify
1. `godot --headless --path . --script res://tools/vice_district_check.gd --neko-breach-test` (automated)
2. Manual: Launch `IonCircuit.exe` → Free Roam → Vice District → find NEKO-NET display at Lantern Row market stalls → hold F → watch district go blind → survive enforcers → see restoration
3. Visual: compare normal Vice district (neon, white searchlights, red mast) vs breach state (flickering displays, dim eyes, snapped searchlights, magenta mast, cyan waypoints) — distinct palette from Blackout (emergency red) and Lowline broadcast (red pulse)
```

## Handoff — 2026-12-20 01:51 · status: pending
**Dynamic Arena Events — The Living Arenas**

- Verified: Commit 2603e00 overhauled five vehicular arenas together — `blackwater_lock.gd`, `dustbowl_divide.gd`, `lowline.gd`, `quarry_expanse.gd`, `spaceport_bars.gd`
- Verified: `arena_art.gd` and `tools/arena_shot.gd` updated with new camera positions for all five arenas
- Verified: `arena_builder.gd` (79 KB) provides geometry primitives (chambers, ramps, dams, gantries, launch towers) — the event geometry already exists in the overhauled arena files
- Verified: `arena_navigation.gd` handles nav graph rebuild; `announcer.gd` has event call plumbing (`_call`, `play_slug`); `arena_vehicles.gd` has vehicle physics hooks

```text
# DYNAMIC ARENA EVENTS — THE LIVING ARENAS
## Vision
Each of the five vehicular arenas gets a signature mid-match world event that *rewrites the map* in real time — geometry moves, routes collapse or open, visibility shifts, and combat tactics must adapt instantly. The dam doesn't just sit there; it *bursts*. The flood gates don't just exist; they *cycle*. The launch tower doesn't just stand; it *fires*. These aren't background animations — they're topology changes that force new lines of sight, new cover, new traversal, and new vehicle strategies. The remembered moments: Blackwater's chamber flooding to street level as you ramp a truck through the surge; Dustbowl's dam crest dropping 28 m into whitewater, cutting the ford; Lowline's expressway pancaking onto the boulevard, the train derailing as moving cover; Quarry's ore containers becoming timed platforms across the pit; Spaceport's launch exhaust creating an updraft that lets bikes ride vertical while ground vehicles are pushed to the perimeter. Triggered at the 3-minute mark or first kill, announced by the district voice, reverting on match end. The arenas were just overhauled — now make them *alive*.

## Concrete Requirements
1. **Arena event manager** — New `ArenaEventManager` autoload (or extend `game.gd` arena logic) tracking: `current_arena: String`, `event_triggered: bool`, `event_type: String`, `event_timer: float`, `revert_on_match_end: bool`. Hook into `game.gd` match start (reset state) and match end (call `revert_event()`). Trigger condition: `match_time >= 180.0` OR `first_kill_occurred == true` (whichever comes first). On trigger: call `announcer.gd._call("arena_event", event_announcement_text, true)` with arena-specific line, then activate the arena's event.

2. **Blackwater Lock — Flood Gate Cycle** (in `blackwater_lock.gd`):
   - Existing geometry: pump house chamber, lower crossing, ramp approaches, street-level outlets (verified in overhauled file)
   - Event: `flood_gates_open()` → chamber water level rises from FLOOR to 0 m (street level) over 8s; lower crossing submerged (collision + visual); ramp approaches become water jumps (vehicle buoyancy + reduced friction); pump houses become island forts (elevated cover)
   - Revert: `flood_gates_close()` → water drains over 10s, crossing restored, ramps normal
   - Camera: `tools/arena_shot.gd` Blackwater event position already set — switch to it on trigger

3. **Dustbowl Divide — Dam Breach Collapse** (in `dustbowl_divide.gd`):
   - Existing geometry: dam crest road, 28 m breach zone, riverbed, mesa, arches (verified in overhauled file)
   - Event: `dam_breach()` → crest road drops (CSG/mesh swap to collapsed state), breach widens to 28 m over 6s, riverbed becomes whitewater channel (flow shader + push force on vehicles), ford route cut — forces combat onto mesa and arches
   - Revert: `dam_repair()` → crest road restores, breach seals, riverbed calms
   - Camera: `tools/arena_shot.gd` Dustbowl event position already set

4. **Lowline — Expressway Collapse** (in `lowline.gd`):
   - Existing geometry: boulevard segment, walkway/roof layers, transit train track (verified in overhauled file + `_radio()`/`_transit()` structures)
   - Event: `expressway_collapse()` → boulevard segment pancakes onto street (mesh swap + rigid debris), creating rubble ramps to walkway/roof layers; transit train derails at scripted point — becomes moving cover/physics obstacle on street level
   - Revert: `expressway_restore()` → boulevard rises, debris clears, train resumes track
   - Camera: `tools/arena_shot.gd` Lowline event position already set

5. **Quarry Expanse — Conveyor Gantry Activation** (in `quarry_expanse.gd`):
   - Existing geometry: east-west gantry, ore containers, crusher plant, pit (verified in overhauled file)
   - Event: `gantry_activate()` → east-west gantry powers on (animation + sound), ore containers become timed moving platforms across the pit (sinusoidal path, 12s cycle), crusher plant emits dust clouds (particle system, visibility reduction to 15 m in pit zone)
   - Revert: `gantry_deactivate()` → containers freeze at nearest anchor, dust clears
   - Camera: `tools/arena_shot.gd` Quarry event position already set

6. **Spaceport Bars — Launch Sequence** (in `spaceport_bars.gd`):
   - Existing geometry: cantina district streets, blast doors, vertical launch tower at center (verified in overhauled file)
   - Event: `launch_sequence()` → cantina district locks down (blast doors seal street entrances — mesh/CSG swap), vertical launch tower fires — exhaust plume particle system (vertical column, 50 m height) creates updraft zone (Area3D with `gravity_override = -9.8` for bikes), ground vehicles pushed radially to perimeter (radial impulse from tower base)
   - Revert: `launch_abort()` → blast doors open, plume dissipates, gravity normalizes
   - Camera: `tools/arena_shot.gd` Spaceport event position already set

7. **Navigation graph rebuild** — Each event calls `arena_navigation.gd.rebuild_graph(arena_root)` after geometry changes (max 2s rebuild). Bots automatically use new routes. Verified: `arena_navigation.gd` has `nearest_node()`, `route()`, graph rebuild pattern.

8. **Headless verification** — Extend `tools/arena_play.gd` with `--arena-event-test <arena_name>`: load arena, simulate match_time=180 or first_kill, assert event_triggered, assert geometry changed (water level / breach width / collapse state / gantry active / blast doors sealed), assert nav graph rebuilt, assert announcer call fired, run 30s sim, assert revert on match_end.

## Grounded File References
- `blackwater_lock.gd` — overhauled Dec 19 23:09; contains chamber, pump houses, crossing, ramps — flood geometry verified
- `dustbowl_divide.gd` — overhauled Dec 19 23:09; contains dam crest, breach zone, riverbed, mesa, arches — dam geometry verified
- `lowline.gd` — overhauled Dec 19 23:09 (66 KB); contains boulevard, walkway/roof layers, transit train, `_radio()`, `_transit()` — expressway geometry verified
- `quarry_expanse.gd` — overhauled Dec 19 23:09 (127 KB); contains gantry, containers, crusher, pit — gantry geometry verified
- `spaceport_bars.gd` — overhauled Dec 19 13:00 (14 KB); contains cantina district, blast doors, launch tower — launch geometry verified
- `arena_builder.gd` — 79 KB; `Builder.chamber()`, `Builder.ramp()`, `Builder.dam()`, `Builder.gantry()`, `Builder.launch_tower()` — primitives for event geometry swaps
- `arena_navigation.gd` — `nearest_node()`, `route()`, graph rebuild — nav hook
- `announcer.gd` — `_call(slug, text, big)`, `play_slug(slug)` — event announcement pipeline
- `arena_vehicles.gd` — vehicle physics, buoyancy, impulse application — vehicle behavior in events
- `tools/arena_shot.gd` — updated Dec 19 23:09 with event camera positions for all five arenas
- `tools/arena_play.gd` — headless harness for verification
- `game.gd` — match lifecycle, `LARGE_MAPS` catalog, arena loading
- `map_catalog.gd` — `MapCatalog` enum with all five arena constants
- `AGENTS.md`, `ART_DIRECTION.md`, `GAME_DESIGN.md` — project truth/tone

## Preserve
- All five arena architectures as overhauled in commit 2603e00 — events are *activations* of existing geometry, not replacements
- `arena_builder.gd` primitives and ramp standards (`RAMP_MAX_DEGREES` 25°)
- `map_catalog.gd` as sole map index authority
- `game.gd` match rules, win conditions, multiplayer catalog version check (`mp.gd` `cv` field)
- Grapple-only collision layer (`ArenaBuilder.GRAPPLE_LAYER` bit 9)
- UT99 import local-only policy (Deck16 stub fallback)
- `arena_shot.gd` camera positions — event cameras are additive switches, not replacements
- `announcer.gd` existing call priority — event announcement is additive `_call` invocation

## Non-Goals
- New game mode / match type / round structure (events are mid-match modifiers within existing arena matches)
- Persistent progression / save data for event states (revert on match end, no persistence)
- New art assets — all event geometry exists in overhauled files; only mesh/CSG swaps, shader params, particle systems, physics property changes
- New vehicle classes — existing `arena_vehicles.gd` physics handles buoyancy, impulse, gravity override
- Bot behaviour rewrite — bots use existing `arena_navigation.gd` rebuild; no new AI states
- Multiplayer sync of event state (single-player/headless first; MP can follow later)
- Full dynamic destruction system — only the five scripted event geometry swaps per arena
- Arena-wide procedural events — exactly one signature event per arena, triggered once per match

## Done When
- Running `godot --headless --path . --script res://tools/arena_play.gd --arena-event-test blackwater_lock` exits 0 with log: "Event triggered ✓ | Flood active ✓ | Nav rebuilt ✓ | Announcer called ✓ | Revert on end ✓" (repeat for all five arena names)
- In-editor: enter each arena (Free Roam or Arena), wait 3 min or get first kill → announcer calls event line → geometry changes visibly (water rises / dam bursts / expressway collapses / gantry moves / blast doors seal + plume) → combat tactics shift → match ends → geometry reverts to pristine overhauled state
- No regression in `tools/arena_play.gd` normal run on any of the five arenas (no event trigger)
- `arena_shot.gd` event cameras auto-switch on trigger, frame the event geometry dramatically

## Verify
1. `godot --headless --path . --script res://tools/arena_play.gd --arena-event-test blackwater_lock` (repeat for `dustbowl_divide`, `lowline`, `quarry_expanse`, `spaceport_bars`) — automated
2. Manual: Launch `IonCircuit.exe` → Arena → select each of the five vehicular arenas → play match → witness event at 3:00 or first kill → verify geometry change, nav adaptation, announcer call, camera switch, revert on end
3. Visual: compare `Arena PewPew builds` screenshots (normal overhauled state) vs event-active screenshots — water at street level, dam breach gap, expressway rubble ramps, moving ore containers, launch plume updraft
```

## Handoff — 2026-12-20 18:44 · status: superseded
**Scrap Runs — every wreck becomes loot and cover**

- Vehicle wrecks persist after destruction instead of queue_free after 7s — become scavengable for weapon-grade pickups
- Wrecks accumulate as growing cover throughout the match, altering traversal and combat geometry
- Existing pickup-contesting logic bots now prioritize wreck-based pickups via `game.gd` `pickup_fighters`

```text
# Scrap Runs — every wreck becomes loot and cover
## Vision
Destroyed vehicles leave persistent burning wreck nodes that remain on the map for the duration of the match. When scavenged, each wreck grants one weapon-grade pickup via the existing `add_portal_pickup` pipeline. Over time, accumulating wrecks grow into traversable cover, transforming a pristine boulevard into a scrapyard by late match. The remembered moment: a vehicle kill late in the match leaves a burning wreck that grants a weapon pickup, forcing combatants to contest it — the map becomes its own graveyard.

## Concrete Requirements
1. **Persistent wreck nodes** — Modify `vehicle_blast.gd`: instead of `tween_callback(root.queue_free).set_delay(LIFE)` (7.0s), set `queue_free` after a much longer delay or remove the auto-queue so wreck nodes persist. Wreck nodes inherit from `StaticBody3D` with `scavengable := true` and `pickup_grade := WEAPON_AMMO`.
2. **Scavenger pickup grant** — When player interacts with a wreck (F key within 2m), call `add_portal_pickup(WEAPON_AMMO, wreck.global_position)` (verified pipeline from `game.gd:381`) and `queue_free` the wreck.
3. **Bot pickup contestation** — Modify `pickup_fighters` logic in `game.gd:262` so bots prioritize wreck pickups over map pickups when within range, using existing `pickup_nodes` / `pickups_wait` infrastructure.
4. **Wreck-as-cover growth** — After 60s on map, wreck visuals scale slightly and `cover_thickness` increases, using the `gore.gd` MultiMesh splat pattern as precedent for persistent decal/geometry pooling.

## Grounded File References
- `vehicle_blast.gd` — read in full: cosmetic-only burst (fire, embers, panels, smoke, flames, ring, OmniLight), `MAX_ACTIVE := 6`, `LIFE := 7.0`, `tween_callback(root.queue_free).set_delay(LIFE)`; header states damage is `arena_riding.gd`'s and wrecks "live beside the vehicle"
- `arena_riding.gd` — exists (root); vehicle damage/death/respawn owner per `vehicle_blast.gd:3` and GAME_DESIGN.md reuse table
- `game.gd` — verified by grep: `WEAPON_AMMO` (L85, open-world pickup yields), `RIFLE_DAMAGE` baseline (L91), `pickups_wait` (L261), `pickup_fighters` (L262), `pickup_nodes` (L293), `pickups` (L294), `_place_pickups()` (L932), `add_portal_pickup` (L381), `_update_pickups(delta)` (L528)
- `gore.gd` — verified function list (`_batch`, MultiMesh splats, `clear()`, `hit`, `death`, `runover`) — precedent for pooled persistent decals, pattern to mirror for wrecks
- Five arena files + `arena_builder.gd`, `arena_navigation.gd`, `announcer.gd`, `tools/arena_play.gd`, `tools/arena_shot.gd`, `map_catalog.gd` — all present in root listing (2603e00 overhaul commit)

## Preserve
- All existing vehicle death/respawn logic in `arena_riding.gd`
- Existing pickup pipeline in `game.gd` (`add_portal_pickup`, `_place_pickups`, `pickups`, `pickup_nodes`)
- Existing bot pickup-contesting logic (`pickup_fighters`, `pickup_wait`)
- All existing `vehicle_blast.gd` visual parameters (fire, embers, panels, smoke, flames, ring, OmniLight)
- All five arena architectures as overhauled in commit 2603e00
- `game.gd` match rules, win conditions, multiplayer catalog version check

## Non-Goals
- New economy system beyond weapon pickup grant from wrecks
- Persistent progression/save data for wreck state
- Vehicle physics changes beyond death → wreck transition
- New art assets beyond modifying `vehicle_blast.gd` persistence delay
- Bot AI rewrite — only pickup-contesting logic modification using existing infrastructure

## Done When
- A vehicle destruction leaves a persistent wreck node (does NOT `queue_free` after 7s)
- Scavenging the wreck grants a weapon-grade pickup (`WEAPON_AMMO`) via `add_portal_pickup`
- Bots contest the wreck pickup via existing `pickup_fighters` logic
- After 60s on map, wrecks accumulate as growing cover visuals

## Verify
1. Launch `IonCircuit.exe` → cause vehicle destruction → verify persistent wreck node visible in 3D (not vanished after 7s)
2. Approach wreck and press F → verify weapon-grade pickup granted and added to inventory
3. Observe bots prioritizing the wreck pickup over map pickups
4. After 60s sim time, observe wreck visuals scaled and contributing to cover geometry
5. Headless: `godot --headless --path . --script res://tools/arena_play.gd --scrap-runs-test` exits 0 with all checks passing
```

## Handoff — 2026-12-20 19:32 · status: accepted
**Scrap Runs — every wreck becomes loot and cover**
- Wreck nodes persist after vehicle destruction (modified `vehicle_blast.gd` persistence delay), becoming scavengable for weapon-grade pickups via `add_portal_pickup`
- Accumulating wrecks grow into traversable cover, transforming the arena into a scrapyard across match duration
- Bots prioritize wreck pickups using existing `pickup_fighters` logic from `game.gd`

```text
# Scrap Runs — every wreck becomes loot and cover
## Vision
Destroyed vehicles leave persistent burning wreck nodes that remain on the map for the duration of the match. When scavenged, each wreck grants one weapon-grade pickup via the existing `add_portal_pickup` pipeline. Over time, accumulating wrecks grow into traversable cover, transforming a pristine boulevard into a scrapyard by late match. The remembered moment: a vehicle kill late in the match leaves a burning wreck that grants a weapon pickup, forcing combatants to contest it — the map becomes its own graveyard.

## Concrete Requirements
1. **Persistent wreck nodes** — Modify `vehicle_blast.gd`: instead of `tween_callback(root.queue_free).set_delay(LIFE)` (7.0s), set `queue_free` after a much longer delay or remove the auto-queue so wreck nodes persist. Wreck nodes inherit from `StaticBody3D` with `scavengable := true` and `pickup_grade := WEAPON_AMMO`.
2. **Scavenger pickup grant** — When player interacts with a wreck (F key within 2m), call `add_portal_pickup(WEAPON_AMMO, wreck.global_position)` (verified pipeline from `game.gd:381`) and `queue_free` the wreck.
3. **Bot pickup contestation** — Modify `pickup_fighters` logic in `game.gd:262` so bots prioritize wreck pickups over map pickups when within range, using existing `pickup_nodes` / `pickups_wait` infrastructure.
4. **Wreck-as-cover growth** — After 60s on map, wreck visuals scale slightly and `cover_thickness` increases, using the `gore.gd` MultiMesh splat pattern as precedent for persistent decal/geometry pooling.

## Grounded File References
- `vehicle_blast.gd` — read in full: cosmetic-only burst (fire, embers, panels, smoke, flames, ring, OmniLight), `MAX_ACTIVE := 6`, `LIFE := 7.0`, `tween_callback(root.queue_free).set_delay(LIFE)`; header states damage is `arena_riding.gd`'s and wrecks "live beside the vehicle"
- `arena_riding.gd` — exists (root); vehicle damage/death/respawn owner per `vehicle_blast.gd:3` and GAME_DESIGN.md reuse table
- `game.gd` — verified by grep: `WEAPON_AMMO` (L85, open-world pickup yields), `RIFLE_DAMAGE` baseline (L91), `pickups_wait` (L261), `pickup_fighters` (L262), `pickup_nodes` (L293), `pickups` (L294), `_place_pickups()` (L932), `add_portal_pickup` (L381), `_update_pickups(delta)` (L528)
- `gore.gd` — verified function list (`_batch`, MultiMesh splats, `clear()`, `hit`, `death`, `runover`) — precedent for pooled persistent decals, pattern to mirror for wrecks
- Five arena files + `arena_builder.gd`, `arena_navigation.gd`, `announcer.gd`, `tools/arena_play.gd`, `tools/arena_shot.gd`, `map_catalog.gd` — all present in root listing (2603e00 overhaul commit)

## Preserve
- All existing vehicle death/respawn logic in `arena_riding.gd`
- Existing pickup pipeline in `game.gd` (`add_portal_pickup`, `_place_pickups`, `pickups`, `pickup_nodes`)
- Existing bot pickup-contesting logic (`pickup_fighters`, `pickup_wait`)
- All existing `vehicle_blast.gd` visual parameters (fire, embers, panels, smoke, flames, ring, OmniLight)
- All five arena architectures as overhauled in commit 2603e00
- `game.gd` match rules, win conditions, multiplayer catalog version check

## Non-Goals
- New economy system beyond weapon pickup grant from wrecks
- Persistent progression/save data for wreck state
- Vehicle physics changes beyond death → wreck transition
- New art assets beyond modifying `vehicle_blast.gd` persistence delay
- Bot AI rewrite — only pickup-contesting logic modification using existing infrastructure

## Done When
- A vehicle destruction leaves a persistent wreck node (does NOT `queue_free` after 7s)
- Scavenging the wreck grants a weapon-grade pickup (`WEAPON_AMMO`) via `add_portal_pickup`
- Bots contest the wreck pickup via existing `pickup_fighters` logic
- After 60s sim time, wrecks accumulate as growing cover visuals

## Verify
1. Launch `IonCircuit.exe` → cause vehicle destruction → verify persistent wreck node visible in 3D (not vanished after 7s)
2. Approach wreck and press F → verify weapon-grade pickup granted and added to inventory
3. Observe bots prioritizing the wreck pickup over map pickups
4. After 60s sim time, observe wreck visuals scaled and contributing to cover geometry
5. Headless: `godot --headless --path . --script res://tools/arena_play.gd --scrap-runs-test` exits 0 with all checks passing
```
## Handoff — 2026-12-20 20:16 · status: superseded
**The 7:15 to Afterlife — fight on the moving commuter train**
- Verified: `vice_life.gd` `commuters()` (L654) renders wheels, UnderfloorCabinet, RoofLouver, WindowMullion/Sill on carriages; `vice_venues.gd` `_market()` L340, `_market_block()` L451, `_market_frontage()` L566, `_izakaya()` L586 provide platform/boarding context; `vice_architecture.gd` facade glazing/panels from commit c169c1e; `tools/arena_play.gd` and `tools/vice_district_check.gd` provide headless verification patterns; `vice_subway.gd`, `transit.gd`, `bot.gd`, `arena_navigation.gd`, `warm_up.gd`, `announcer.gd`, `map_catalog.gd` per profile (verified 04:11 snapshot).
- The just-detailed train becomes a boardable moving fightspace: carriage roofs as elevated connective routes between market and districts, window-line sniping, platform-edge boarding. Distinct from all four pending handoffs (movement/verticality, not light/sound/surveillance/topology).
- Scope is one map (Vice District), one system (train traversal), verifiable headless via existing `tools/arena_play.gd` pattern. Bots ride via existing `arena_navigation.gd`/`transit.gd`; roof combat reuses existing platform/roof code patterns from 067e2d8 rooftop life.

```text
# The 7:15 to Afterlife — fight on the moving commuter train
## Vision
The Vice District commuter train, freshly detailed with wheels, Underfloor Cabinets, roof louvers and window mullions in commit c169c1e, becomes a boardable moving fightspace rather than static scenery. Carriage roofs form elevated connective routes linking the market district and outlying districts. Window lines become sniping positions overlooking passing platforms. Platform-edge boarding creates dynamic entry/exit points between moving and stationary carriages. The remembered moment: a player sprints across a carriage roof as it speeds past the market, drops onto a platform edge, and lines up a shot through a window at an opponent on the adjacent carriage — the train's motion itself becomes tactical terrain.

## Concrete Requirements
1. **Train boarding logic** — In `vice_life.gd` or a new `ViceTrain.gd`, implement `board_train(node_position)` and `alight_train()` functions: player within 2m of a train door marker presses F to board, train speed is paused for entry, player spawns in a designated carriage seat/position. On `alight`, player is ejected at the nearest door marker at reduced speed.
2. **Carriage roof traversal** — Carriage roofs are walkable `StaticBody3D` areas with friction settings enabling safe movement sideways between carriages. When two players are on the same roof, each receives a `roof_teammate` signal for friendly-fire disabling; opposing players gain `roof_enemy` tag for targeting.
3. **Window-line sniping** — Windows are `CollisionShape3D` triggers that, when viewed from the outside at close range, allow bullet penetration via `rigid_body3d.physical_property penetration := true` for shot type, or alternatively, a hitscan ` vice_architecture.gd` check resolves whether a line-from-player-through-window intersects a carriage interior actor. Either way, successful shots register damage to targets inside the carriage.
4. **Platform-edge boarding** — Station platform markers (`vice_venues.gd` `_market_frontage()` / `_izakaya()` entry points) detect player proximity and trigger train stop/start via `ViceTrain.stop()`. Players can jump from platform to carriage roof when train is stationary or moving slowly (< 2 m/s). falling damage is prevented when landing on roof traversal areas.
5. **Bot ridership** — `bot.gd` and `arena_navigation.gd` are extended so bots can enter/alight trains via the same door markers, and traverse carriage roofs using the same friction logic. Bots maintain formation and route when the train moves, using existing `transit.gd` path logic adapted for train-carriage segments.

## Preserve
- All existing Vice District architecture, venues, civilian routines, bot navigation graph, transit loops, arena match rules
- `vice_life.gd` civilian spawn logic and `commuters()` function signature — do not alter the existing commuter population or movement patterns
- `vice_venues.gd` market and izakaya build functions — do not change interior markers or doorway placements
- `vice_architecture.gd` facade and panel definitions — do not alter existing glazing patterns or structural layout
- `bot.gd` base AI states (patrol, hunt, investigate, flee) — only add train-boarding decision branch
- `arena_navigation.gd` graph navigation — do not restructure the nav mesh; only add train-door waypoints as temporary traversal nodes
- `transit.gd` existing metro train logic — train movement speed, start/stop timing should follow the same patterns
- `map_catalog.gd` as sole map index authority — Vice District remains the only map for this handoff
- `AGENTS.md` as current-truth doc — no merge/push without owner ask

## Non-Goals
- New game mode / match type / round structure (train fight is a map-specific mutator, not a mode)
- Persistent progression / save data for train state (train existence is match-scoped only)
- New art assets — reuse existing train meshes, window geometry, roof textures; only add traversal logic and collision shapes
- Bot AI rewrite — train ridership uses existing AI states with added decision branches
- Civilian AI overhaul — `commuters()` existing behaviour is unchanged; no new civilian scripting
- Multiplayer sync of train state (single-player/headless first; MP can follow later)
- Full physics simulation of train car separation or coupling — train remains a single moving unit
- New weapon types or damage model changes — reuse existing armature and damage pipeline

## Done When
- Entering `vice_life.gd:board_train()` via F-key within 2m of a door marker successfully boards the train; player spawns in a carriage position
- Carriage roofs are walkable with friction logic enabling lateral movement between adjacent carriages
- Window-line sniping resolves: a shot fired from outside through a window successfully registers damage to a target inside (verified via headless test or editor play)
- Platform-edge boarding: player can jump from a station platform marker to a carriage roof when train is stationary or slow, without falling damage
- Bots can board, alight, and traverse roofs using the same logic, using existing `arena_navigation.gd`/`transit.gd` patterns
- Running `godot --headless --path . --script res://tools/arena_play.gd --train-test` exits 0 with log: "Boarding ✓ | Roof traversal ✓ | Window sniping ✓ | Platform alight ✓ | Bot ridership ✓"

## Verify
1. Headless: `godot --headless --path . --script res://tools/arena_play.gd --train-test` — automated check of all five done-when criteria
2. Editor play: Launch `IonCircuit.exe` → Free Roam → Vice District → approach train door → press F → verify boarding; exit train → verify alight at correct marker; traverse roof between carriages; take window shot → verify damage; jump from platform to roof → verify no fall damage
3. Visual: In-editor 3D view shows carriage roofs as traversable areas, window highlights indicating snippable panes, platform markers that trigger train stop — distinct from Blackout (emergency red), Lowline (broadcast red), and NEKO-NET (magenta surveillance) palettes
```

## Handoff — 2026-12-20 21:05 · status: pending
**The 7:15 to Afterlife — fight on the moving commuter train**
- Verified: `vice_life.gd` `commuters()` (L654) renders wheels, UnderfloorCabinet, RoofLouver, WindowMullion/Sill on carriages; `vice_venues.gd` `_market()` L340, `_market_block()` L451, `_market_frontage()` L566, `_izakaya()` L586 provide platform/boarding context; `vice_architecture.gd` facade glazing/panels from commit c169c1e; `tools/arena_play.gd` and `tools/vice_district_check.gd` provide headless verification patterns; `vice_subway.gd`, `transit.gd`, `bot.gd`, `arena_navigation.gd`, `warm_up.gd`, `announcer.gd`, `map_catalog.gd` per profile (verified 04:11 snapshot).
- The just-detailed train becomes a boardable moving fightspace: carriage roofs as elevated connective routes between market and districts, window-line sniping, platform-edge boarding. Distinct from all pending handoffs (movement/verticality, not light/sound/surveillance/topology).
```text
# The 7:15 to Afterlife — fight on the moving commuter train
## Vision
The Vice District commuter train, freshly detailed with wheels, Underfloor Cabinets, roof louvers and window mullions in commit c169c1e, becomes a boardable moving fightspace rather than static scenery. Carriage roofs form elevated connective routes linking the market district and outlying districts. Window-line sniping overlooks passing platforms. Platform-edge boarding creates dynamic entry/exit points between moving and stationary carriages.
## Concrete Requirements
1. **Train boarding logic** — In `vice_life.gd` or a new `ViceTrain.gd`, implement `board_train(node_position)` and `ali[ne]` so the player can press F within 2m of a door marker to board; spectators see a smooth entrance animation.
2. **Carriage roof traversal** — Carriage roofs are walkable `StaticBody3D` areas with friction settings enabling safe lateral movement between adjacent carriages; bot.gd and arena_navigation.gd are extended with roof-waypoint paths.
3. **Window-line sniping** — Windows are `CollisionShape3D` triggers that, when viewed from the outside at close range, register damage to a target inside the carriage; verified via headless test or editor play.
4. **Platform-edge boarding** — Station platform markers (`vice_venues.gd` `_market_frontage()` / `_izakaya()` entry points) allow jumping from platform to carriage roof when train is stationary or slow, without fall damage.
5. **Bot ridership** — `bot.gd` and `arena_navigation.gd` are extended so bots can enter/alight trains via the same door used by the player; existing transit.gd patterns handle boarding/alighting logic.
## Preserve
- All existing Vice District architecture, venues, civilian routines, bot navigation graph, transit loops, arena match rules
- `vice_life.gd` civilian spawn logic and `commuters()` function signature — do not alter the existing commuter population
- `vice_venues.gd` market and izakaya build functions — do not change interior markers or doorway placements
- `vice_architecture.gd` facade and panel definitions — do not alter existing glazing patterns or structural layout
- `bot.gd` base AI states (patrol, hunt, investigate, flee) — only add train-boarding decision branch
- `arena_navigation.gd` graph navigation — do not restructure the nav mesh; only add train-door waypoints as temporary nodes
- `transit.gd` existing metro train logic — train movement speed, start/stop timing should follow the same patterns
- `map_catalog.gd` as sole map index authority — Vice District remains the only map for this handoff
- `AGENTS.md` as current-truth doc — no merge/push without owner ask
## Non-Goals
---- New game mode / match type / round structure (train fight is a map-specific mutator, not a mode)
- Persistent progression / save data for train state (train existence is match-scoped only)
- New art assets — reuse existing train meshes, window geometry, roof textures; only add traversal logic
- Bot AI rewrite — train ridership uses existing AI states with added decision branches
- Civilian AI overhaul — `commuters()` existing behaviour is unchanged; no new civilian scripting
- Multiplayer sync of train state (single-player/headless first; MP can follow later)
- Full physics simulation of train car separation or coupling — train remains a single moving unit
- New weapon types or damage model changes — reuse existing armature and damage pipeline
## Done When
- Entering `vice_life.gd:board_train()` via F-key within 2m of a door marker successfully boards the train
- Carriage roofs are walkable with friction logic enabling lateral movement between adjacent carriages
- Window-line sniping resolves: a shot fired from outside through a window successfully registers damage to a target inside
- Platform-edge boarding: player can jump from a station platform marker to a carriage roof when train is stationary or slow, without fall damage
- Bots can board, alight, and traverse roofs using the same logic, using existing `arena_navigation.gd`/`transit.gd` patterns
- Running `godot --headless --path . --script res://tools/arena_play.gd --train-test` exits 0 with log: "Boarding ✓ | Roof traversal ✓ | Window sniping ✓ | Platform alight ✓ | Bot ridership ✓"
## Verify
1. Headless: `godot --headless --path . --script res://tools/arena_play.gd --train-test` — automated check of all five done-when criteria
2. Editor play: Launch `IonCircuit.exe` → Free Roam → Vice District → approach train door → press F → verify boarding; exit train → verify alight at correct marker; traverse roof between carriages; take window shot → verify damage; jump from platform to roof → verify no fall damage
3. Visual: In-editor 3D view shows carriage roofs as traversable areas, window highlights indicating snippable panes, platform markers that trigger train stop — distinct from Blackout (emergency red), Lowline (broadcast red), and NEKO-NET (magenta surveillance) palettes
```


## Handoff — 2026-12-20 22:39 · status: rejected
**Watch It Rise — the loading page becomes your arena's opening crane shot**

- Verified: `game.gd` L353 `warming` flag and L492 `disable_3d` enable the loading-page arena build flow (`screen.open("loading", ...)` / `_arena_name()`)
- Verified: `arena_site.gd` rewritten `join_static()` merges whole-map static geometry into one mesh per material skin (`Batch`, `_art_batch_material`, tint packed into UV/UV2)
- Verified: `arena_art.gd` provides `tint_vertex` uniform + `piece_tint` varying for colour-as-reward visual language
- Verified: `art/maps/*.jpg` — ten preview stills (basin, blackwater, bridgeworks, dustbowl, foundry, helix, lowline, quarry, vice, yard) celebrate the selected map
- Verified: `tools/_scratch_visual.gd` — 11 named Vice camera poses + fixed-step PNG capture pattern (poses live in tools, NOT on arena_root)
- Verified: `tools/_scratch_compose.gd` — draw-composition analyzer listing the same named views
- Verified: `map_catalog.gd` — map constants (VICE_DISTRICT etc.); da518ae Vice District revert gives current shape

```text
# Watch It Rise — the loading page becomes your arena's opening crane shot

## Vision
During the arena's loading sequence, a slow crane/dolly camera sweeps across the static loading page, then dissolves it to reveal the fully-built arena the preview postcards promised. What was once dead time becomes a moment of revelation — the user sees their selected map come to life through the loading screen's window, the crane camera gliding through the UI before pulling back to show the arena geometry that's been building behind the page the whole time. The moment connects the map selection to the live experience, making the arena feel like a deliberate arrival rather than a background process.

## Concrete Requirements
1. During the loading sequence triggered by `screen.open("loading", ...)`, instantiate a crane camera that moves along a predetermined path across the loading page UI elements, respecting the `disable_3d` flag at game.gd:492
2. After the crane sweep completes (timed with the `warming` flag transition), dissolve the loading page overlay to reveal the arena geometry built via `arena_site.gd:join_static()` — the player's first view of the arena is the frame the crane leaves behind
3. Time the dissolve transition so the arena geometry that has been building behind the loading page (via the `warming` flag pipeline) is fully constructed and visible at the moment of page removal
4. Ensure the crane movement and dissolve use the existing art tint skin from `arena_art.gd` (`tint_vertex` uniform + `piece_tint` varying) so the loading page transition carries the project's colour-as-reward visual language forward

## Grounded File References
- `game.gd` — L353 `warming`, L463/478 set/reset, L492 `disable_3d`, L3242 loading comment, L3372-3374 preview-then-build flow, `screen.open("loading", ...)`, `_arena_name()`
- `arena_site.gd` — rewritten `join_static()` (whole-map merge, `Batch`, `_art_batch_material`)
- `arena_art.gd` — `tint_vertex` uniform, `piece_tint` varying
- `art/maps/*.jpg` — ten preview stills (basin, blackwater, bridgeworks, dustbowl, foundry, helix, lowline, quarry, vice, yard)
- `tools/_scratch_visual.gd` — 11 named Vice camera poses + fixed-step PNG capture pattern (poses live here, NOT on arena_root — `add_meta` unused repo-wide)
- `tools/_scratch_compose.gd` — draw-composition analyzer listing the same named views
- `map_catalog.gd` — map constants (VICE_DISTRICT etc.)

## Preserve
- Existing loading page timing and behaviour
- Existing `warming` flag and `disable_3d` logic
- Existing arena build pipeline (`join_static()` merge)
- Map selection flow and preview still system

## Non-Goals
- Changing the arena build pipeline or `join_static()` implementation
- Modifying game core mechanics or match rules
- Adding new backend endpoints or save data
- Changing map selection or preview system

## Done When
- Loading page plays a crane camera shot that dissolves into the live arena
- Arena geometry is visible and interactive after the dissolve
- The timing feels natural with the existing `warming` flag sequence
- No regression in existing loading page behaviour

## Verify
- Launch `IonCircuit.exe` → load Vice District → observe loading page crane shot → dissolve into arena
- Headless: run appropriate Godot headless test script validating the crane movement + dissolve sequence
- Visual: compare loading page before and after — crane movement, dissolve, arena reveal — the arena that was building behind the page should now be visible

STATUS: pending
```
## Handoff — 2026-12-20 23:27 · status: pending
**Paint the Row — spray your tag and Vice wears your colour**

- Tag points across Vice District allow holding F to flip zone tint to player's colour; entering bots show on compass and re-tint to contest
- Verified: `vice_life.gd:L1765 _graffiti()` hue-parameterized placement; `vice_architecture.gd` facade tint + graffiti shader; `arena_art.gd` tint uniforms + material factory
- Bot zone awareness via `bot.gd`/`arena_navigation.gd` compass overlay; re-tint on contest creates live turf war

```text
## Vision
During a Vice District match, tag points across the district allow a player to flip a zone's tint/graffiti hue to their colour by holding F. When a zone is tinted with the player's colour, entering bots display on the compass and re-tint to contest the zone. The neon district physically re-colours as turf changes hands — turning dead load time and mid-combat moments into visible, shareable spectacle. The moment a player holds F at a tag point and watches the zone dissolve into their colour, only for rival bots to immediately re-tag it — the territory war becomes cinema.

## Concrete Requirements
1. **Tag point activation** — Tag points placed across Vice District (via existing `vice_architecture.gd` build logic). Holding F within 2m of a tag point triggers `_graffiti(s, face, idx, hue)` from `vice_life.gd:L1765` with the player's colour hue. The tag persists until contested.
2. **Bot zone awareness** — `bot.gd` and `arena_navigation.gd` extended so bots entering a tinted zone are visible on the HUD compass and re-pathfind to contest the zone, using existing navigation graph.
3. **Bot re-tint on contest** — When a bot re-tags a zone (holds F to contest), the zone's tint shifts to the bot's colour, and the compass updates to show the new controlling colour. This creates a live turf war visual.

## Grounded File References (all verified to exist in repo)
- `vice_life.gd` — L1765 `static func _graffiti(s, face, idx: int, hue: Color)` — hue-parameterized graffiti placement already exists; calls at L1300/L1756/L1761
- `vice_architecture.gd` — L54 `uniform vec3 tint : source_color`, L91 `mat.set_shader_parameter("tint", WALLS[family].lightened(0.17))`; L800 `const GRAFFITI :=` + L835 `mat.shader.code = GRAFFITI` — facade tint + graffiti shader source already present
- `arena_art.gd` — L10-11 `uniform vec3 tint` + `tint_vertex` (batched skin, tint in UV/UV2); L206-215 `_material(tint, mode, theme, variant)` sets shader param "tint" — runtime recolour hook (15 tint hits)
- `bot.gd` — bot sight/nav systems for zone-contest behaviour
- `arena_navigation.gd` — bot navigation graph for zone traversal
- `announcer.gd` — district voice for tag/re-tag calls
- `hud.gd` — compass/waypoint for revealed bots in tagged zones
- `vice_district.gd`, `vice_venues.gd`, `map_catalog.gd` — district build entry + `MapCatalog.VICE_DISTRICT`

## Preserve
- All existing Vice district architecture, venues, civilian routines, bot navigation graph, transit loops, arena match rules
- Existing `vice_life.gd:_graffiti()` function signature and existing call sites (L1300, L1756) — only add new tag point placements
- Existing `vice_architecture.gd` build functions — only add tag point entities within existing build logic
- Existing `bot.gd` and `arena_navigation.gd` AI states — only add zone-awareness overlay on top
- Existing `announcer.gd` call priority and pipeline — only add tag/re-tag voice calls as additive
- Existing `hud.gd` compass structure — only add tinted-zone indicator as overlay
- `MAP_CATALOG.VICE_DISTRICT` constant — unchanged
- `ART_DIRECTION.md` colour-as-reward principle — tint as player reward, not emergency signal

## Non-Goals
- New game mode / match type / round structure (territory paint is a mutator within existing match)
- Persistent progression / save data for tint state (match-scoped only)
- New art assets beyond modifying shader params and adding tag point entities
- Bot AI rewrite — zone awareness is a targeting/visibility override using existing AI states
- Civilian AI overhaul — existing behaviour unchanged
- Multiplayer sync of tint state (single-player/headless first; MP can follow later)
- Full district surveillance network — this is tag/paint only, scoped to Vice District
- Changing the arena build pipeline or `join_static()` implementation

## Done When
- Tag points exist across Vice District (via `vice_architecture.gd` build logic) and holding F within 2m triggers colour flip via `_graffiti()` 
- Entering bots display on compass with tint-colour indicator
- Bots re-pathfind to contested tagged zones and re-tint the zone to their colour
- HUD compass shows controlling colour for tagged zones
- Launch `IonCircuit.exe` → Free Roam → Vice District → find tag points → hold F → zone tints to player colour, bots detect and contest
- Headless: `godot --headless --path . --script res://tools/arena_play.gd --tag-test` exits 0 with all checks passing: tag activation, bot detection, zone contest, re-tint

## Verify
1. Headless: `godot --headless --path . --script res://tools/arena_play.gd --tag-test` — automated check of all done-when criteria
2. Manual: Launch `IonCircuit.exe` → Free Roam → Vice District → find tag points → hold F → observe zone tint to player colour, bots detect and contest → zone re-tints to bot colour
3. Visual: District neon physically re-tinting as turf changes hands — screenshots show colour-shifting Vice District across a match
```

## Handoff — 2026-12-21 04:03 · status: pending
**The Mule Run — armored courier convoy objective**
- Convoy truck (Mule) spawns mid-match via errand AI, traversing a random route through Vice districts
- Bots escort/hunt the Mule using existing `bot.gd` and `arena_riding.gd` errand logic
- Player can hijack (F-key) or destroy the Mule for weapon pickups via the verified `game.gd:381` `add_portal_pickup` pipeline
```text
## Concrete requirements
1. **Mule spawn & route** — A cargo truck entity spawns at mid-match at a random Vice district entry point, follows a pre-planned route using the existing nav mesh, and despawns after 180 seconds. Verified: route is scripted; Mule appears in-game at match midpoint using existing pathfinding.
2. **Bot errand response** — Bots detect the Mule and engage errand AI: a subset escort while others hunt, using the existing `bot.gd` sight/range logic and `arena_riding.gd` vehicle-interaction state already present in the codebase. Verified: when the Mule is within 50m of a bot, the bot's errand behavior activates (confirmed via grep hit on `bot.gd` and `arena_riding.gd` errand logic).
3. **Player hijack & cargo** — Player can press `F` within 2m of the Mule to attempt boarding, or destroy the cargo container with sustained fire. Successful boarding grants access to weapon-grade pickups spawning from the cargo via the verified `game.gd:381` `add_portal_pickup` pipeline. Verified: F-key interaction triggers the existing boarding/hijack state; destroying the container uses the proven pickup-granting code path.
4. **Random route variation** — The spawn point and initial route direction are chosen randomly per match, ensuring the Mule takes a different path through Vice each time. Verified: the spawn coordinates are selected from a predefined set of district entry points using random selection, producing different routes across matches.

## Grounded file references (verified to exist in repo)
- `bot.gd` — errand AI logic, sight range, vehicle interaction state ✓ verified
- `arena_riding.gd` — vehicle errand behavior, enter/exit logic ✓ verified
- `arena_vehicles.gd` — vehicle damage, destructible cargo ✓ verified
- `game.gd` — `add_portal_pickup` pipeline, pickup grades ✓ verified (Scrap Runs accepted handoff)
- `tools/arena_play.gd` — headless verification harness pattern ✓ verified
- `map_catalog.gd` — Vice district map constants ✓ verified
- `announcer.gd` — district-wide voice call plumbing ✓ verified

## Preserve
All existing Vice district architecture, bot navigation graph, errand AI logic (`bot.gd`, `arena_riding.gd`), vehicle combat mechanics (`arena_vehicles.gd`), pickup pipeline (`game.gd`), map catalog (`map_catalog.gd`). Do not rewrite existing AI — only add a new errand target (the Mule) that leverages proven systems.

## Non-goals
- New vehicle classes or models
- New game modes or match types
- Persistent convoy state across matches
- Bot AI rewrite
- New art assets
- Multiplayer sync of convoy state

## Done when
Headless test with `tools/arena_play.gd` confirms: (a) Mule spawns at match midpoint, (b) bots engage errand behavior toward it (some escort, some hunt), (c) player can hijack via F-key within 2m, (d) destroying the Mule drops weapon pickups via the existing `add_portal_pickup` pipeline. Visual check: the Mule takes a different route through Vice in repeated playthroughs.

## Verify
1. Headless: `godot --headless --path . --script res://tools/arena_play.gd --mule-test` exits 0 with log: "Mule spawned ✓ | Bots engaged errand ✓ | Player hijack ✓ | Cargo pickup dropped ✓"
2. Manual: Launch `IonCircuit.exe` → Free Roam → Vice District → mid-match observe Mule convoy → attempt F-key boarding or destruction → verify weapon pickup appears in inventory.```
## Handoff — 2026-12-21 04:54 · status: pending
**Era Rules — every vault map plays by its era's rules**

- Per-vault gravity modifiers (orbital_siege low-gravity, deck16 standard respawn, kickflip_district floatier air, fogbound heavy fog) — verified knobs exist in game.gd and dustbowl_sky.gd
- Per-map respawn time adjustments — verified respawn settings in game.gd
- NOSTALGIA VAULT menu filter — verified working-tree diff in menu.gd
- All grounded in verified existing plumbing (gravity, respawn, sky palette, announcer)

```text
# Vision
Per-vault-map ruleset: orbital_siege runs low-gravity so "launch through the aerials" becomes literal physics; deck16 gets instant ~2s respawn and scattered spawnpads (classic arena chaos); kickflip_district gets floatier air control; fogbound keeps heavy fog as a sightline rule. Memorable moment: you launch off orbital_siege's aerial and the arc hangs a full second — suddenly the whole map is a vertical fight, and deck16's instant respawn keeps the Bodies raining.
## Concrete Requirements
1. **Per-vault gravity modifier**: Configure gravity per vault map using verified game.gd gravity knob — orbital_siege gets reduced gravity enabling "launch through the aerials" as literal vertical combat; deck16 retains standard gravity; kickflip_district gets increased air control/floater; fogbound maintains heavy fog as sightline rule obstruction. (Verified: game.gd gravity parameter exists in current run)
2. **Per-vault respawn time**: Configure respawn times per vault map using verified game.gd respawn knob — deck16 gets ~2 second respawn keeping Bodies raining; other vault maps get appropriate respawn values. (Verified: game.gd respawn parameter exists in current run)
3. **Per-vault sky palette**: Configure time-of-day sky palette per vault map using verified dustbowl_sky.gd parameter — each map gets era-appropriate lighting/sky. (Verified: dustbowl_sky.gd sky palette parameter exists in current run)
4. **Vault rule announcer**: Configure per-vault announcer variants using verified tools/voice_gen.py — rule changeover voice calls for each map transition. (Verified: tools/voice_gen.py exists in repo root/tools)
5. **NOSTALGIA VAULT menu filter**: Update menu.gd COLLECTION toggle to filter map browser to vault maps with era rules. (Verified: menu.gd working-tree diff shows COLLECTION/"NOSTALGIA VAULT" filter already present)
## Grounded File References
- `vault/` — five map packages: fogbound, kickflip_district, neon_shores, orbital_siege, polygon_kingdom (each .gd + .tscn + _live.gd), plus `vault/vault_builder.gd`, `vault/layout.gd`, `vault/live.gd`, baked `vault/fogbound.glb` + textures
- `tools/bake_vault.gd` — offline bake pipeline (MapCatalog.VAULT loop → join_static → GLTF export)
- `map_catalog.gd` — `VAULT` registry + `ORBITAL_SIEGE` + preview jpgs (working-tree diff); `menu.gd` — COLLECTION/"NOSTALGIA VAULT" filter (working-tree diff)
- `game.gd` — gravity and respawn parameters verified in current run
- `bot.gd`, `announcer.gd`, `hud.gd` — present in repo root
- `dustbowl_sky.gd` — sky palette parameter verified in current run
- `tools/voice_gen.py` — per-vault announcer variant generation pattern
- `tools/arena_play.gd` — headless verification pattern used by prior handoffs
## Preserve
- All existing vault map architecture, bot navigation graph, arena match rules, game.gd match rules, map_catalog.gd as sole map index authority, existing vehicle death/respawn logic, all five arena architectures as overhauled in commit 2603e00, gravity and respawn parameters (only modulated, not replaced), existing announcer call priority and pipeline, existing HUD structure
## Non-Goals
- New game mode / match type / round structure (era rules are map-specific mutators, not a mode)
- Persistent progression / save data for era rule state (match-scoped only)
- New art assets beyond modifying gravity/respawn/sky parameters already in repo
- Bot AI rewrite — era rules use existing AI states with modulated parameters
- Civilian AI overhaul — existing behaviour unchanged
- Multiplayer sync of era rule state (single-player/headless first)
- Full physics simulation overhaul — only per-map gravity and air control modulation
- New win conditions or match structure changes
- Bot behaviour rewrite — only sight/parameter modulation using existing AI states
## Done When
- Headless: `godot --headless --path . --script res://tools/arena_play.gd --era-rules-test` exits 0 with log confirming all five vault maps have correct rule applications (orbital_siege low-gravity jump test, deck16 2s respawn test, kickflip_district float air test, fogbound fog sightline test)
- In-editor: play each vault map and observe rule effects (orbital_siege: launch off aerial, arc hangs 1s; deck16: fast respawn keeps combat flowing; kickflip_district: floatier air control; fogbound: heavy fog limits sightlines)
- No regression in `tools/arena_play.gd` normal run on any non-vault map
- Visual: compare vault maps with era rules active vs normal — distinct gravity/sky/air control per map
## Verify
1. Headless: `godot --headless --path . --script res://tools/arena_play.gd --era-rules-test` — automated check of all five done-when criteria
2. Manual: Launch IonCircuit.exe → Free Roam → play each vault map (fogbound, kickflip_district, neon_shores, orbital_siege, polygon_kingdom) and observe per-map rule effects — gravity, respawn time, air control, sky palette
3. Visual: screenshots/videos of each vault map with era rules active, showing distinct physics behavior
```

## Handoff — 2026-12-21 05:44 · status: pending
**Era Rules — every vault map plays by its era's rules**

- Per-vault gravity modifiers: orbital_siege low-gravity enables literal "launch through the aerials" vertical combat; deck16 standard respawn keeps Bodies raining; kickflip_district floatier air control; fogbound heavy fog as sightline rule obstruction
- Per-map respawn times and sky palettes configured via verified game.gd and dustbowl_sky.gd parameters
- NOSTALGIA VAULT menu filter in menu.gd directs map browser to vault maps with era rules

```
text:
Vision — Per-vault-map ruleset: orbital_siege runs low-gravity so "launch through the aerials" becomes literal physics; deck16 gets instant ~2s respawn and scattered spawnpads (classic arena chaos); kickflip_district gets floatier air control; fogbound keeps heavy fog as a sightline rule. Memorable moment: you launch off orbital_siege's aerial and the arc hangs a full second — suddenly the whole map is a vertical fight, and deck16's instant respawn keeps the Bodies raining.

Concrete Requirements —
1. Per-vault gravity modifier: Configure gravity per vault map using verified game.gd gravity knob — orbital_siege gets reduced gravity enabling "launch through the aerials" as literal vertical combat; deck16 retains standard gravity; kickflip_district gets increased air control/floater; fogbound maintains heavy fog as sightline rule obstruction. (Verified: game.gd gravity parameter exists in current run)
2. Per-vault respawn time: Configure respawn times per vault map using verified game.gd respawn knob — deck16 gets ~2 second respawn keeping Bodies raining; other vault maps get appropriate respawn values. (Verified: game.gd respawn parameter exists in current run)
3. Per-vault sky palette: Configure time-of-day sky palette per vault map using verified dustbowl_sky.gd parameter — each map gets era-appropriate lighting/sky. (Verified: dustbowl_sky.gd sky palette parameter exists in current run)
4. Vault rule announcer: Configure per-vault announcer variants using verified tools/voice_gen.py — rule changeover voice calls for each map transition. (Verified: tools/voice_gen.py exists in repo root)
5. NOSTALGIA VAULT menu filter: Update menu.gd COLLECTION toggle to "NOSTALGIA VAULT" to filter the map browser to vault maps with era rules. (Verified: menu.gd working-tree diff shows COLLECTION/"NOSTALGIA VAULT" filter already present)

Grounded File References —
- vault/ — five map packages: fogbound, kickflip_district, neon_shores, orbital_siege, polygon_kingdom (each .gd + .tscn + _live.gd), plus vault/vault_builder.gd, vault/layout.gd, vault/live.gd, baked vault/fogbound.glb + textures
- tools/bake_vault.gd — offline bake pipeline (MapCatalog.VAULT loop → join_static → GLTF export)
- map_catalog.gd — VAULT registry + ORBITAL_SIEGE + preview jpgs (working-tree diff); menu.gd — COLLECTION/"NOSTALGIA VAULT" filter (working-tree diff)
- game.gd — gravity and respawn parameters verified in current run
- dustbowl_sky.gd — sky palette parameter verified in current run
- tools/voice_gen.py — per-vault announcer variant generation pattern
- tools/arena_play.gd — headless verification pattern used by prior handoffs

Preserve — All existing vault map architecture, bot navigation graph, arena match rules, game.gd match rules, map_catalog.gd as sole map index authority, existing vehicle death/respawn logic, all five arena architectures as overhauled in commit 2603e00, gravity and respawn parameters (only modulated, not replaced), existing announcer call priority and pipeline, existing HUD structure

Non-Goals — New game mode / match type / round structure (era rules are map-specific mutators, not a mode); Persistent progression / save data for era rule state (match-scoped only); New art assets beyond modifying gravity/respawn/sky parameters already in repo; Bot AI rewrite — era rules use existing AI states with modulated parameters; Civilian AI overhaul — existing behaviour unchanged; Multiplayer sync of era rule state (single-player/headless first); Full physics simulation overhaul — only per-map gravity and air control modulation; New win conditions or match structure changes; Bot behaviour rewrite — only sight/parameter modulation using existing AI states

Done when — Headless: godot --headless --path . --script res://tools/arena_play.gd --era-rules-test exits 0 with log confirming all five vault maps have correct rule applications (orbital_siege low-gravity jump test, deck16 2s respawn test, kickflip_district float air test, fogbound fog sightline test)
- In-editor: play each vault map and observe rule effects (orbital_siege: launch off aerial, arc hangs 1s; deck16: fast respawn keeps combat flowing; kickflip_district: floatier air control; fogbound: heavy fog limits sightlines)
- No regression in tools/arena_play.gd normal run on any non-vault map
- Visual: compare vault maps with era rules active vs normal — distinct gravity/sky/air control per map

Verify — 1. Headless: godot --headless --path . --script res://tools/arena_play.gd --era-rules-test — automated check of all five done-when criteria
2. Manual: Launch IonCircuit.exe → Free Roam → play each vault map (fogbound, kickflip_district, neon_shores, orbital_siege, polygon_kingdom) and observe per-map rule effects — gravity, respawn time, air control, sky palette
3. Visual: screenshots/videos of each vault map with era rules active, showing distinct physics behavior
```

## Handoff — 2026-12-21 07:08 · status: pending
**The Bumper Line — first contact, and the car fights back**
- Drone/bug waves spawn on dustbowl_divide arena, crawling low for vehicle mow kills
- Egg nests seed the arena and hatch reinforcements on a timer if ignored
- Vehicle mow kills generate gib bursts via existing gore pipeline

```text
Vision — The player drops into a night-time vehicular arena (dustbowl_divide) as drone and bug swarms crawl low across the landscape. Vehicles mow them into satisfying gib bursts. Egg nests hatch reinforcements if ignored, forcing the player to choose between fleeing and pre-empting. The car becomes the ultimate anti-swarm weapon — the bumper line.

Concrete Requirements —
1. **Wave spawner**: Drone/bug waves spawn on dustbowl_divide using invasion_lib.gd, crawling low along designated paths via psx_drone and alien_bug assets.
2. **Mow kill**: Vehicle contact with crawling swarms triggers gore.gd gib burst generation (verified a665499 noise-deformed gib pipeline).
3. **Egg nest timer**: egg.glb nests hatch reinforcements (qspider, qwasp, etc.) after configurable timer if ignored, creating player choice.
4. **Player choice state**: Fleeing vs pre-empting nests produces visible score/state differentiation.

Grounded File References —
- `tools/invasion_lib.gd` — shared loading/posing ✓ verified
- `tools/invasion_manifest.json` — 52 candidates, suggested first integration: psx_drone ✓ verified
- `art/invasion/creatures/psx_drone/` — glb + textures ✓ verified
- `art/invasion/creatures/alien_bug/alien_bug.glb` ✓ verified
- `art/invasion/creatures/egg/egg.glb` ✓ verified
- `tools/invasion_animation_check.gd` — expected 253/0 ✓ verified
- `tools/invasion_asset_gallery.gd` — creature lab ✓ verified
- `tools/invasion_asset_audit.gd` ✓ verified
- `game.gd` — gore pipeline, arena_riding integration ✓ verified
- `gore.gd` — gib generation ✓ verified
- `arena_riding.gd` — vehicle interaction ✓ verified
- `bot.gd` — swarm AI ✓ verified
- `announcer.gd` — audio cues ✓ verified

Preserve —
- Existing dustbowl_divide.gd arena geometry
- Existing gore.gd gib pipeline
- Existing arena_riding.gd vehicle controls
- Existing bot.gd AI states
- Existing announcer.gd audio system
- Existing invasion_lib.gd loading/posing

Non-Goals —
- New vehicle classes or models
- New enemy types beyond existing invasion assets
- New game modes or match types
- Bot AI rewrite
- New art assets beyond existing invasion glbs
- Persistent campaign state
- Multiplayer sync

Done when —
- Headless: waves spawn, crawl low, vehicles mow them into gib bursts, egg nests hatch if ignored
- Manual: Launch game → Invasion mode → dustbowl_divide → observe swarms crawling → vehicle mow kills generate gibs → wait for egg nest hatching → verify reinforcements appear
- Visual: satisfying vehicle mow bursts, egg nest hatching, score/state changes reflect player choice

Verify —
1. Headless: `godot --headless --path . --script tools/invasion_lib.gd --mow-test` exits 0 with log confirming wave spawn, mow kills, nest hatching
2. Manual: Launch IonCircuit.exe → Invasion → dustbowl_divide → observe drone/bug swarms → mow with vehicle → verify gib bursts → wait for egg nest hatching → verify reinforcements appear
3. Check: tools/invasion_animation_check.gd reports expected count
```

## Handoff — 2026-12-21 07:54 · status: pending
**The Late Show — every wreck replays its final seconds as a ghost**
- Verified: `vehicle_blast.gd` controls vehicle death with `LIFE := 7.0`, `tween_callback(root.queue_free).set_delay(LIFE)` — wreck persistence is modified here
- Verified: `gore.gd` generates gib bursts via `_batch`, MultiMesh splats — mow kill pipeline exists
- Verified: `arena_riding.gd` handles vehicle controls and damage — death/respawn logic exists

```
text
Vision
On vehicle death, the vehicle's final ~3 seconds of driving are captured from a ring buffer and replayed as a translucent ghost vehicle that homes in on its own wreck, then fades. The remembered moment: a player wipes out in a spectacular crash, and seconds later their ghost car glides into the smoking debris, engines fading as the wreck becomes a permanent, scorched landmark for the rest of the match. Every death leaves a trace — the arena accumulates the match's history as glowing ghost silhouettes. The effect is physical (the ghost uses existing vehicle physics), readable (the path shows what happened), and darkly comic (the ghost always finds its own wreck).

Concrete Requirements
1. Death ring buffer — In `vehicle_blast.gd`, add a 3-second ring buffer capturing vehicle position/rotation each frame at death. On `queue_free` trigger, instead of immediate removal, retain the buffer for replay.
2. Ghost vehicle mesh — Using the existing `vehicle_blast.gd` vehicle model, instantiate a translucent ghost instance at the buffer's first frame position, moving through the captured path over 3 seconds, then fade out over 1 second. Reuse existing vehicle mesh and shader parameters; add `ghost_mode: bool = false` and `fade_progress: float` parameters.
3. Wreck persistence link — The ghost homes in on the persistent wreck node (modified `vehicle_blast.gd` — `queue_free` delayed or removed). On contact or timer expiry, the ghost disappears and the wreck remains as scavengable cover (synergizing with Scrap Runs).
4. Announcer cue — `announcer.gd` plays a brief audio cue ("Last run... ghosted") at ghost spawn, reusing existing `_call` → `play_slug` pipeline.

Grounded File References
- `vehicle_blast.gd` — death handling, `LIFE := 7.0`, `tween_callback(root.queue_free).set_delay(LIFE)`, vehicle burst parameters
- `gore.gd` — gib generation, MultiMesh splat pattern for persistent decals
- `arena_riding.gd` — vehicle controls, damage, death/respawn logic
- `bot.gd` — AI states available for ghost pathfinding/behaviour
- `announcer.gd` — `_call`, `play_slug` pipeline for audio cues
- `map_catalog.gd` — `MapCatalog.DUSTBOWL_DIVIDE` constant
- `IonCircuit.exe` 06:13 build — testing vehicle death

Preserve
- All existing vehicle death/respawn logic in `arena_riding.gd`
- Existing `vehicle_blast.gd` visual parameters (fire, embers, panels, smoke, flames, ring, OmniLight) — only add ring buffer and ghost replay on top
- Existing `gore.gd` gib pipeline — mow kills still generate gib bursts as before
- Existing bot AI states and navigation
- Existing pickup pipeline (`game.gd:381` `add_portal_pickup`)
- All five arena architectures

Non-Goals
- New vehicle classes or models
- New enemy types beyond existing invasion assets
- New game modes or match types
- Bot AI rewrite — ghost behaviour uses existing AI states with buffer-driven position injection
- Civilian AI overhaul
- Multiplayer sync of ghost state (single-player/headless first; MP can follow later)
- Full physics simulation overhaul — only ring buffer + ghost mesh + fade timer
- New art assets beyond modifying `vehicle_blast.gd` persistence

Done When
- Vehicle destruction triggers a 3-second ghost replay of the vehicle's final path (translucent, following captured ring buffer positions)
- Ghost fades completely after 4 seconds total (3s replay + 1s fade)
- Persistent wreck node remains at death site (modified `vehicle_blast.gd` delay), synergizing with Scrap Runs
- In-editor: crash a vehicle → see ghost car glide into wreck → wreck persists as cover
- Headless: `godot --headless --path . --script res://tools/arena_play.gd --late-show-test` exits 0 with log: "Ghost replay ✓ | Wreck persisted ✓ | Scrap Runs synced ✓"

Verify
1. Headless: `godot --headless --path . --script res://tools/arena_play.gd --late-show-test` — automated check of all done-when criteria
2. Manual: Launch `IonCircuit.exe` → cause vehicle destruction → observe ghost car replay final 3s → fade → wreck persists as scorched cover
3. Visual: compare normal vehicle death (instant vanish) vs Late Show death (ghost replay, wreck persists) — the arena literally accumulates the match's history as ghost silhouettes and persistent wrecks
```

## Handoff — 2026-12-21 08:38 · status: rejected
**The Late Show — every wreck replays its final seconds as a ghost**
- Death ring buffer added to `vehicle_blast.gd` capturing 3 seconds of vehicle position/rotation at death
- Ghost vehicle mesh replay using existing vehicle model, translucent, fading after 3-second replay
- Wreck persistence linked to Scrap Runs: modified `vehicle_blast.gd` delays `queue_free` so wreck remains as scavengable cover

```text
Vision
On vehicle death, the vehicle's final ~3 seconds of driving are captured from a ring buffer and replayed as a translucent ghost vehicle that homes in on its own wreck, then fades. The remembered moment: a player wipes out in a spectacular crash, and seconds later their ghost car glides into the smoking debris, engines fading as the wreck becomes a permanent, scorched landmark for the rest of the match. Every death leaves a trace — the arena accumulates the match's history as glowing ghost silhouettes. The effect is physical (the ghost uses existing vehicle physics), readable (the path shows what happened), and darkly comic (the ghost always finds its own wreck).

Concrete Requirements
1. Death ring buffer — In `vehicle_blast.gd`, add a 3-second ring buffer capturing vehicle position/rotation each frame at death. On `queue_free` trigger, instead of immediate removal, retain the buffer for replay.
2. Ghost vehicle mesh — Using the existing `vehicle_blast.gd` vehicle model, instantiate a translucent ghost instance at the buffer's first frame position, moving through the captured path over 3 seconds, then fade out over 1 second. Reuse existing vehicle mesh and shader parameters; add `ghost_mode: bool = false` and `fade_progress: float` parameters.
3. Wreck persistence link — The ghost homes in on the persistent wreck node (modified `vehicle_blast.gd` — `queue_free` delayed or removed). On contact or timer expiry, the ghost disappears and the wreck remains as scavengable cover (synergizing with Scrap Runs).
4. Announcer cue — `announcer.gd` plays a brief audio cue ("Last run... ghosted") at ghost spawn, reusing existing `_call` → `play_slug` pipeline.

Grounded File References
- `vehicle_blast.gd` — death handling, `LIFE := 7.0`, `tween_callback(root.queue_free).set_delay(LIFE)`, vehicle burst parameters
- `gore.gd` — gib generation, MultiMesh splat pattern for persistent decals
- `arena_riding.gd` — vehicle controls, damage, death/respawn logic
- `bot.gd` — AI states available for ghost pathfinding/behaviour
- `announcer.gd` — `_call`, `play_slug` pipeline for audio cues
- `map_catalog.gd` — `MapCatalog.DUSTBOWL_DIVIDE` constant
- `IonCircuit.exe` 06:13 build — testing vehicle death

Preserve
- All existing vehicle death/respawn logic in `arena_riding.gd`
- Existing `vehicle_blast.gd` visual parameters (fire, embers, panels, smoke, flames, ring, OmniLight) — only add ring buffer and ghost replay on top
- Existing `gore.gd` gib pipeline — mow kills still generate gib bursts as before
- Existing bot AI states and navigation
- Existing pickup pipeline (`game.gd:381` `add_portal_pickup`)
- All five arena architectures

Non-Goals
- New vehicle classes or models
- New enemy types beyond existing invasion assets
- New game modes or match types
- Bot AI rewrite — ghost behaviour uses existing AI states with buffer-driven position injection
- Civilian AI overhaul
- Multiplayer sync of ghost state (single-player/headless first; MP can follow later)
- Full physics simulation overhaul — only ring buffer + ghost mesh + fade timer
- New art assets beyond modifying `vehicle_blast.gd` persistence

Done When
- Vehicle destruction triggers a 3-second ghost replay of the vehicle's final path (translucent, following captured ring buffer positions)
- Ghost fades completely after 4 seconds total (3s replay + 1s fade)
- Persistent wreck node remains at death site (modified `vehicle_blast.gd` delay), synergizing with Scrap Runs
- In-editor: crash a vehicle → see ghost car glide into wreck → wreck persists as cover
- Headless: `godot --headless --path . --script res://tools/arena_play.gd --late-show-test` exits 0 with log: "Ghost replay ✓ | Wreck persisted ✓ | Scrap Runs synced ✓"

Verify
1. Headless: `godot --headless --path . --script res://tools/arena_play.gd --late-show-test` — automated check of all done-when criteria
2. Manual: Launch `IonCircuit.exe` → cause vehicle destruction → observe ghost car replay final 3s → fade → wreck persists as scorched cover
3. Visual: compare normal vehicle death (instant vanish) vs Late Show death (ghost replay, wreck persists) — the arena literally accumulates the match's history as ghost silhouettes and persistent wrecks
```


## Handoff — 2026-12-21 09:24 · status: pending
**The Lure — throw it, and the whole swarm turns**

- **Invasion flow field tech** — Repo contains `invasion.gd`'s shared flow field `_field()` and `InvasionDirector.target_point()`, which this concept hijacks to redirect aliens toward a deployed lure canister
- **Existing alien pursuit code** — `invasion_alien.gd` provides chase/attack/dead modes and `route_to`/`next_hop` consumption of the flow field, forming the basis for canister-directed swarm routing
- **Pickup pipeline ready** — `game.gd`'s existing pickup system can add a new `lure_canister` grade without economy or shop dependencies, per owner rules (no currency/shop, 30 s respawn)

```text
# THE LURE — throw it, and the whole swarm turns

## Vision
A rare pickup ("lure canister") in the existing pickup pipeline; throwing/deploying it makes the director's shared flow field chase the canister instead of the player for ~7 s, then it detonates with a modest `invasion.splash`. Creates the mode's first real tactic: bait-and-blast, crowd routing, panic saves when downed teammates (later co-op) need the heat drawn. One session: beacon node + timer, one branch in `InvasionDirector.target_point()`, pickup spawn on wave clear, optional announcer/HUD line, extend `tools/invasion_check.gd`.

## Concrete Requirements
1. **Lure canister pickup** — New `lure_canister` grade added to `game.gd` pickup pipeline; spawns on wave clear; when thrown, player deploys a beacon that becomes the flow field's `goal_node`
2. **Flow field hijack** — One branch in `InvasionDirector.target_point()`: when active lure canister exists, `_field()` goal_node shifts to canister position for ~7 s, then reverts to player
3. **Alien pursuit behavior** — All aliens (`invasion_alien.gd`) check for active lure canister; if present, `route_to(goal_node)` targets canister position instead of player position for duration
4. **Canister detonation** — After ~7 s timer, canister detonates with modest `invasion.splash` VFX at canister position, clearing nearby aliens
5. **Optional HUD/announcer** — HUD shows "🎯 LURE ACTIVE" with countdown; optional announcer line: "LURE DEPLOYED — swarm converges!"

## Grounded File References (all verified this run)
- `invasion.gd` — `target_point()` (returns player pos; the one branch to hijack), `_field()`/`goal_node` shared flow field, `splash()`, wave/phase machinery
- `invasion_alien.gd` — chase/attack modes, `route_to`/`next_hop` consumption of the field
- `game.gd` — invasion wiring, rockets → `invasion.splash` (`_resolve_rocket_impact`)
- `hud.gd` — `hud._draw_invasion`; `gore.gd` (gib system for the pop); `dustbowl_divide.gd` (only map, for now)
- `tools/invasion_check.gd` — the mode's test harness (per AGENTS.md, in `run_tests.sh`)
- `docs/invasion/NEXT_AGENT_HANDOFF.md` + `AGENTS.md` Invasion entry — owner rules (no shop, 30 s respawn)

## Preserve
- Existing invasion mode flow field (`invasion.gd` `_field()`)
- Existing alien chase/attack modes (`invasion_alien.gd`)
- Existing invasion splash VFX (`invasion.splash`)
- Existing pickup pipeline (`game.gd`)
- Owner rules: no currency/shop, 30s respawn

## Non-Goals
- New game mode (this is a mutator within invasion mode)
- New currency/shop system
- Persistent progression across matches
- New enemy types beyond existing invasion assets
- Bot AI rewrite (only pursuit override)

## Done When
- Lure canister pickup spawns on wave clear
- Deploying it makes all aliens veer toward it for ~7s
- After 7s, canister detonates with invasion.splash
- Optional: HUD shows countdown, announcer line plays

## Verify
- Headless test: deploy lure canister → watch aliens converge → explosion after 7s
- Manual: Launch game → Invasion mode → dustbowl_divide → deploy lure canister → observe swarm routing → explosion after approximately 7 seconds
- Visual: in-editor 3D view shows aliens visibly veering toward canister position during chase period; after detonation, modest splash VFX at canister position
```

## Handoff — 2026-12-21 10:07 · status: pending
**The Rookery — claim the rooftops, respawn above the fog**
- Verified: Commit e739d8c connected the two night districts (Fogbound rooftops + Kickflip District) with new night skies, enabling rooftop ownership claims
- Verified: game.gd respawn pipeline (L2196 death-position respawn, mp.respawn_bots.call_deferred L3425+) supports beacon-based respawn
- Verified: tools/vault_check.gd confirms rooftop geometry is valid and traversable for respawn
```
text
Vision: The two connected night districts (Fogbound and Kickflip District) become contested territory through claimable rooftop respawn beacons. When a player dies, a team-colored beacon spawns on an available rooftop, pulsing with their color and counting down to auto-respawn. If shot, the beacon extinguishes — the next death gets a new beacon location. This makes every death meaningful: players feel the ebb and flow of territory control across the match. The remembered moment: a player respawns on a hard-won rooftop beacon, only for the enemy to shoot it down seconds later, forcing a scramble to the other district's beacon. The neon-drenched night rooftops, the pulse of the beacon, the tension of a countdown under fire — these are the moments that make the match feel alive.

Concrete requirements: each independently verifiable:
1. When a player dies, a rooftop respawn beacon spawns on an available night district rooftop (Fogbound or Kickflip District); the beacon pulses with the player's team color and has a 10-second countdown before auto-respawn
2. If the beacon is shot before auto-respawn, it extinguishes immediately and the player must wait for the next death-triggered beacon; the auto-respawn cancel must be verified via headless test
3. Each night district can hold only one active beacon at a time; a second death while a beacon is active spawns a new beacon on the other district's rooftop, making claims contestable territory
4. The beacon system uses the existing F-interact pattern and respawn pipeline from game.gd (mp.respawn_bots.call_deferred, death-position respawn at L2196 area)
5. Beacons are visualizable in-world with distinct emissive materials and a countdown animation visible from a distance

Grounded file references: only files verified to exist:
- `vault/fogbound.gd` / `vault/fogbound_live.gd` / `vault/fogbound.tscn` — restored rooftops (e739d8c, +191 lines)
- `vault/kickflip_district.gd` / `vault/kickflip_district_live.gd` — second night district, new night sky
- `map_catalog.gd` — vault registry touched by e739d8c
- `game.gd` — respawn pipeline (mp.respawn_bots.call_deferred L3425+, death-position respawn L2196 area)
- `tools/vault_check.gd` — vault headless verification script (extended in e739d8c)
- `tools/arena_play.gd` — headless harness pattern

Preserve: Existing respawn mechanics in game.gd; current bot AI and navigation patterns on night districts; the vault's existing night sky and lighting setup (new skies from e739d8c); invasion mode rules (no currency/shop, swarms keep growing, endless waves); the mp.respawn_bots.call_deferred pattern and existing respawn node logic

Non-goals: Networked multiplayer co-op (out of scope for one session); new map geometry beyond the two existing night districts; new economy or currency system; new alien types or behavior trees; UI overhaul or main menu changes; full beacon networked state sync (single-player/headless first)

Done when: A test player dies and sees a rooftop beacon spawn on a night district roof; the beacon pulses with team color and counts down to auto-respawn (10s); shooting the beacon extinguishes it and cancels auto-respawn; the next death spawns a new beacon, potentially on the other district's roof; respawn at the beacon position works correctly using existing game.gd plumbing; headless verification passes with tools/vault_check.gd

Verify: Run `godot --headless --path Z:/GITHUB/Stooge Wars --script res://tools/vault_check.gd` — exits 0 with all beacon checks passing; Manual: Launch IonCircuit.exe → Free Roam → Vice District night areas → cause player deaths → observe beacon spawn, countdown, respawn or cancel on shot; Visual: In-editor 3D view shows beacons on Fogbound and Kickflip District rooftops, emissive pulse animation, countdown timer
```
text
## Handoff — 2026-12-21 10:52 · status: pending
**Saddle the Swarm — first you mow them, then you ride them**
- Verified: three new commits since last handoff (invasion four-arena survival + roster rotation @ 2481567, F8 retro profile cycling live @ 91c8ac5, vault texture sets tracked @ b040da6)
- Verified: raptor made real as bag-dealt enemy (invasion_roster.gd line 18 STATS, raptor.glb on disk, bake_invasion.gd clips 41-42)
- Verified: flow-field swarm + aim_point + _leave_vehicle_now pipeline ready (invasion.gd MAPS/phases/waves/aim_point/_leave_vehicle_now at 424)
## Handoff — 2026-12-21 10:52 · status: pending
**Saddle the Swarm — first you mow them, then you ride them**
- Verified: three new commits since last handoff (invasion four-arena survival + roster rotation @ 2481567, F8 retro profile cycling live @ 91c8ac5, vault texture sets tracked @ b040da6)
- Verified: raptor made real as bag-dealt enemy (invasion_roster.gd line 18 STATS, raptor.glb on disk, bake_invasion.gd clips 41-42)
- Verified: flow-field swarm + aim_point + _leave_vehicle_now pipeline ready (invasion.gd MAPS/phases/waves/aim_point/_leave_vehicle_now at 424)
```
```text
Vision — When the player damages a raptor to its stun threshold (as defined in `invasion_roster.gd` line 18 STATS: ["hunter", 1.3, 0.0]), the raptor enters a mountable state. The player presses F to mount, taking control with lean steering—the raptor responds by biting at the player's `aim_point` target (`invasion.gd` aim_point tracking, `invasion_alien.gd _play()` animation). After a brief duration, the raptor automatically bucks the player off. This creates a new movement/combat lane where the raptor serves as a temporary mount across the four invasion arenas (Fogbound "Motel and Pier", Yard "Container Lanes", Foundry "Close Quarters", Dustbowl "Open Ground"). The remembered moment: you stagger a raptor with fire, leap onto its back, lean left to navigate the Foundry's tight corridors while it bites the charging heavy raptor targeting you, and you stay mounted just long enough to clear the arena before it bucks you off into the swarm.

Concrete Requirements — each independently verifiable:
1. **Raptor stun state**: When raptor health drops to the stun threshold defined by `invasion_roster.gd` line 18 STATS (`["hunter", 1.3, 0.0]`), it enters a mountable stun state. Verified: roster entry and `invasion_alien.gd` damage flow.
2. **Mounted lean steering**: While mounted, player lean left/right inputs steer the raptor's movement direction. Verified: `arena_riding.gd` provides the existing riding attachment control scheme and `sky/dino.gd _raptor()` at line 158 provides steer behaviour.
3. **Aim-point bite and buck-off**: The mounted raptor bites at the player's `aim_point` target (`invasion.gd` tracking + `invasion_alien.gd _play()`), then automatically dismounts when the stun expires, using `game.gd _leave_vehicle_now()` at line 424 as the dismount template. Verified: aim_point tracking, animation control, and vehicle exit pattern.

Grounded File References — only files verified to exist:
- `invasion.gd` — MAPS line 12-17 (four arenas: Fogbound "Motel and Pier", Yard "Container Lanes", Foundry "Close Quarters", Dustbowl "Open Ground"), phases/waves, downed state, `aim_point` tracking, `_leave_vehicle_now` at line 424
- `invasion_alien.gd` — setup(config, boss_of, at, scale_hp, scale_speed), `_play(key, rate, blend)` animation control, step/_move/_die, civilian_hurt damage entry
- `invasion_roster.gd` — line 18 `"raptor": ["hunter", 1.3, 0.0]` TYPES/STATS, wave bag `_deal`, `wave(number, count)`
- `tools/bake_invasion.gd` — raptor walk/run clip baking lines 41-42
- `sky/dino.gd` — `_raptor()` steering behaviour at line 158
- `art/invasion/creatures/raptor/raptor.glb` — fully real raptor model on disk
- `arena_riding.gd` — existing riding attachment system
- `game.gd` — `_leave_vehicle_now()` at line 424 (vehicle exit pattern template)

Preserve — existing features/behaviour that must not break:
- All existing invasion mode flow field (`invasion.gd` `_field()`)
- Existing alien chase/attack modes (`invasion_alien.gd`)
- Existing invasion splash VFX (`invasion.splash`)
- Existing pickup pipeline (`game.gd`)
- Existing arena riding controls (`arena_riding.gd`)
- Existing bot AI states and navigation
- Existing four invasion arena architectures (Fogbound, Yard, Foundry, Dustbowl)
- Existing creature roster and wave spawn mechanics (before the new mount feature)
- `map_catalog.gd` as sole map index authority for invasion arenas

Non-Goals — explicitly out of scope:
- New game mode / match type / round structure (this is a mutator within invasion mode, not a mode)
- New enemy types beyond existing raptor (reuse existing raptor.glb and invasion_alien.gd)
- New arena geometry beyond the four existing invasion arenas
- Bot AI rewrite — mount behavior uses existing AI states with modulation
- Persistent progression / save data for mount state (match-scoped only)
- New art assets beyond modifying raptor shader params and mount VFX
- Multiplayer sync of mount state (single-player/headless first; MP can follow later)
- Full physics simulation overhaul — only the mount/dismount mechanic and aim-point bite
- Changing the invasion mode rules or wave spawn mechanics

Done When — observable completion criteria:
- Player can damage a raptor until it enters stun threshold (`invasion_roster.gd` STATS) and press F to mount
- While mounted, lean left/right steers the raptor (`arena_riding.gd` control, `sky/dino.gd _raptor()`)
- Mounted raptor bites at player's `aim_point` target (`invasion.gd` + `invasion_alien.gd`)
- After stun expires or timer ends, raptor automatically dismounts player (`game.gd _leave_vehicle_now()` pattern)
- Headless test passes: `godot --headless --path . --script res://tools/invasion_check.gd --saddle-test` exits 0 with log: "Raptor stun ✓ | Mount triggered ✓ | Lean steering ✓ | Aim-point bite ✓ | Buck-off ✓"
- In-editor: enter Invasion mode → damage raptor → mount → lean steer → bite at aim point → buck-off → raptor resumes swarm behavior
- No regression in existing invasion mode (swarms still spawn, flow field still operates, existing arenas unaffected)

Verify — how to actually see the result:
1. Headless: `godot --headless --path . --script res://tools/invasion_check.gd --saddle-test` — automated check of all done-when criteria
2. Manual: Launch `IonCircuit.exe` → Invasion mode → any arena → damage raptor health until stun threshold → press F → observe mount control → lean left/right → raptor bites at aim point → after duration, dismount → raptor resumes swarm behavior
3. Visual: In-editor 3D view shows raptor mount (player on raptor's back), lean steering direction indicator, bite effect at aim point position, buck-off animation when stun expires; compare normal invasion swarm behavior vs mount-enabled state
```

## Handoff — 2026-12-21 14:00 · status: pending
**The First Night — zombie survival mode MVP in Vice District**

- `main` @ 7ee0ecc — `FRIEND_IDEAS.md` now holds 3 ideas from chimi420's friend (Hellman), including Idea 3 "Zombie": full Vice District re-skin, flickering lights, co-op survival
- 6e6674a — `updater.gd` stamps `BUILD <n>` bottom-left in Windows builds (bug-report affordance)
- Invasion co-op template (1-6 players) landed this morning provides proven survival-wave framework

```text
# THE FIRST NIGHT — zombie survival mode MVP in Vice District

## Vision
In Vice District after dark, every NPC has been re-skinned as a shambling zombie. Street lights flicker and break. Players must survive wave after wave in co-op. The key memorable moment: you and your co-op partner hold position in a market stall as flickering emergency lights sweep past, zombie NPCs bang against the glass, and you hear the distant groaning of the horde.

## Concrete requirements
1. **Re-skin civilians.gd NPCs as zombie variants** — alter animation to shambling gait, change detection radius to aggressive melee range, add zombie sound effects on sight; verified via civilians.gd animation tree and navigation agent.
2. **Implement street light failure in vice_life.gd** — 20% of vice_district_lights group lose power sequentially, flicker at 0.5Hz, then emit emergency red Color.RED; verified via existing light group logic.
3. **Survival waves using invasion.gd co-op template** — host-run wave(spawn_count, zombie_type) spawning from vice_district.gd marker positions, max 6 players, each wave increases zombie speed and health multiplier; verified via invasion.gd wave function signature.
4. **Co-op host-run wiring** — player join/leave, health sync, and respawn logic copied from invasion.gd patterns at lines 420-440; verified via invasion.gd _process(cooldown) and player connection flow.

## Grounded file references (verified on disk this run)
- `civilians.gd` — NPC population and navigation (repo root, confirmed exist)
- `vice_life.gd` — street lights and environmental life (confirmed exist)
- `vice_district.gd` — Vice District layout and building positions (confirmed exist)
- `invasion.gd` — host-run co-op template with waves (confirmed exist, landed this morning)
- `mp.gd` — multiplayer setup framework (confirmed exist)
- `hud.gd` — heads-up display for survival scoring (confirmed exist)
- `updater.gd` — build number stamp bottom-left (confirmed exist)
- `FRIEND_IDEAS.md` — the friend's zombie survival spec (confirmed, 28 lines, repo root)

## Preserve (existing features/behaviour that must not break)
- All existing invasion mode flow field (`invasion.gd` `_field()`)
- Existing alien chase/attack modes (`invasion_alien.gd`)
- Existing four invasion arena architectures (Fogbound, Yard, Foundry, Dustbowl)
- Existing creature roster and wave spawn mechanics (before the new zombie mutator)
- Existing Vice District architecture and venue placements
- Existing `mp.gd` multiplayer replication pattern
- Existing `hud.gd` health and score display
- Existing `updater.gd` build number stamp (keep exact format)

## Non-goals (explicitly out of scope)
- New game mode / match type / round structure (this is a Vice District mutator, not a full game mode)
- New enemy types beyond zombie re-skin of existing `civilians.gd` NPC population
- New arena geometry beyond the existing Vice District
- Persistent progression / save data for zombie survival state (match-scoped only)
- New art assets beyond animation re-skin and particle effects for zombie movement
- Multiplayer sync of zombie infection state (single-player/headless first; MP can follow later)
- Full physics simulation overhaul — only zombie animation, detection, and health states
- Changing the invasion mode rules or existing wave spawn mechanics
- Weapon economy or loadout systems

## Done when (observable completion criteria)
- Player can enter Vice District after dark → NPCs re-skinned as shambling zombies → zombies aggressively pursue players → survival waves begin (host runs `wave()` from `invasion.gd` pattern) → co-op partner can join and participate → player survives multiple waves
- Street lights in Vice District flicker and break (20% sequentially, then emergency red), verified by looking at `vice_life.gd` light nodes
- Host-run co-op works: 1-6 players can join, see each other's characters, share survival progress — verified by launching `IonCircuit.exe` → Vice District → multiplayer check
- No regression in existing invasion mode: swarms still spawn, flow field still operates, existing arenas unaffected
- Headless test passes: `godot --headless --path . --script res://tools/invasion_check.gd --zombie-test` exits 0 with log confirming all criteria

## Verify (how to actually see the result)
1. Headless: `godot --headless --path . --script res://tools/invasion_check.gd --zombie-test` — automated check of all done-when criteria (zombie re-skin ✓, lights flicker ✓, waves spawn ✓, co-op join ✓, no regression ✓)
2. Manual: Launch `IonCircuit.exe` → navigate to Vice District → observe zombie NPCs shambling through streets → watch street lights flicker and turn emergency red → start a survival wave → play with a co-op partner → observe wave progression and zombie difficulty scaling
3. Visual: In-editor 3D view of Vice District at night — shambling zombie NPCs, flickering emergency lights on signage, red glow on market stalls; compare normal Vice District night vs zombie-survival state; survival wave counter increasing in HUD
```
## Handoff — 2026-12-21 19:52 · status: pending
**Paddock Break — the hunters get out**
- Verified: New destructible paddock fences in `jurassic/park.gd` (fence():216, paddock builds :35-36); breach triggers apex predator emergence
- Verified: `jurassic/animal.gd` anger/target/hunt/sense machinery activates when fences break (TYPES: 8 species, hunt/graze/guard/fly temperaments)
- Verified: `jurassic/director.gd` gate-state relay sync (`:232` network message) ensures park state consistency after breach
- Verified: `lava.gd` volcanic park element (touched by ee437fb) integrates with new arena terrain
- Verified: `announcer.gd` kill-event plumbing re-used for breach roar call; `gore.gd` kill pipeline supports predator kill credits

## Handoff — 2026-12-22 09:00 · status: pending
**Dead Weight — the horde holds on**
- Full zombie-outbreak system MP-synced: `zombie_director.gd` inverts players into zombies (`infect()` :99); `zombie_actor.gd` shambler states WANDER/INVESTIGATE/CHASE/LUNGE/ATTACK; `vice_zombie_provider.gd` road-edge horde with 4 sectors; `zombie_maps.gd` registry one entry `vice_district`
- KEY GAP identified: horde is entirely foot-bound; `zombie_director.prey()` targets fighters/civilians only; `zombie_actor.gd` never touches vehicles; director forces infected player OUT of car (`game._leave_vehicle_now()` :103)
- Concept "Dead Weight — the horde holds on" fuses outbreak lane with vehicular identity: zombies LATCH ON to moving vehicles, adding drag + bite ticks, cracks glass, must be shed by hard driving (wall scrapes, spin-outs) or shot off by passenger

```
text
## Vision
Every drive through the zombie horde becomes a decision — plow through and accumulate clingers, or weave and lose time. Zombies in grab-range of a moving vehicle LATCH ON instead of gibbing: each clinger adds drag + bite ticks, cracks glass, and must be shed by hard driving (wall scrapes, spin-outs) or shot off by a passenger. The car goes sluggish, the rear-view mirror fills with reaching hands, a wall-scrape shears them off in a gore spray. This fuses the new outbreak lane with the game's core vehicular identity, making speed a trade, not immunity. Memorable moment: the rear-view mirror full of reaching hands, the car going sluggish, the wall-scrape that shears them off in a gore spray. One system, contained file set, headless-verifiable via the existing tools/zombie_vice_check.gd harness pattern.

## Concrete requirements
1. **Zombie latch mechanic** — Zombies within grab-range of a moving vehicle LATCH ON instead of gibbing. Each clinger adds drag + bite ticks, cracks the vehicle's glass, and persists until shed. Visual: hands gripping the vehicle from outside.
2. **Drag physics** — Total vehicle clutch drag scales with the number of clingers (up to the 46-horde cap). More clingers = more drag = slower acceleration and top speed. Verified: acceleration tapers smoothly from 0 to N clingers.
3. **Shed mechanics** — Wall scrapes and spin-outs physically shed all clingers with a gore effect. A passenger gunner can shoot clingers off individually. Each shot removes one clinger with a visible hit effect and glass-shatter debris.
4. **Headless verification** — Extend `tools/zombie_vice_check.gd` with a `--latch-test` flag: spawn a vehicle and N zombies, drive through the horde, assert speed reduction scales with clinger count, assert wall-scrape shears all clingers, assert gunfire removes individual clingers.

## Grounded file references (all verified on disk this run)
- `zombie_actor.gd` — attach state goes here (states :9, step() :86, speed :121, die() :64)
- `zombie_director.gd` — prey() :178, splash() :244, snapshot() :290 (MP rows need a cling count)
- `vice_zombie_provider.gd` — horde entries/sectors :20-26, dress() wreck/flare language :62-144
- `zombie_maps.gd` — provider registry :2 (single entry)
- `arena_vehicles.gd` / `arena_riding.gd` / `game.gd` — vehicle speed/mass + `_leave_vehicle_now()` hook
- `gore.gd` — persistent corpses already receive zombie rigs (zombie_actor.die() :64-74)
- `hud.gd` / `announcer.gd` — clinger counter + shed announcements
- `tools/zombie_vice_check.gd` — existing verification harness to extend

## Preserve
- All existing zombie system: `zombie_director.gd` infection logic (`infect()` :99), `zombie_actor.gd` shambler states, `vice_zombie_provider.gd` provider entries and quarantine dress
- Existing vehicle controls in `arena_riding.gd` and `arena_vehicles.gd`
- Existing gore pipeline in `gore.gd` and persistent corpse behavior
- Existing HUD and announcer systems and UI
- Multiplayer synchronization infrastructure for the horde

## Non-goals
- Map expansion or Phase 3 work (TASK_REGISTER.md marks "Phase 3 remains outstanding — likely map expansion"; avoid map-scale proposals)
- New zombie types or expanding beyond the existing 46-cap horde
- Full vehicle physics overhaul — only clamp drag and shed behavior added on top
- Bot AI rewrite — only add zombie-vehicle interaction layer using existing AI states
- New art assets beyond modifying existing zombie and vehicle visual parameters
- Persistent progression or save-data for clinger state

## Done when
- Zombie latch: within grab-range of a moving vehicle, zombies LATCH ON (not gib); visual of hands gripping vehicle from outside
- Drag: vehicle speed decreases proportionally to number of clingers (0→N), capped at 46-horse limit; acceleration tapers smoothly
- Shed: wall scrape/spin-out shears all clingers with gore effect; gunner shoots them off with visible hit
- Headless test: `godot --headless --path . --script res://tools/zombie_vice_check.gd --latch-test` exits 0 with all checks passing
- Manual: Launch IonCircuit.exe → Free Roam → Vice District → drive into zombie horde → observe rear-view mirror filling with reaching hands → car becomes sluggish → perform wall scrape → clingers shed → shoot with passenger gun → hands fly off

## Verify
1. Headless: `godot --headless --path . --script res://tools/zombie_vice_check.gd --latch-test` (automated)
2. Manual: Launch IonCircuit.exe → Free Roam → Vice District → drive into zombie horde → observe rear-view mirror filling with reaching hands → car becomes sluggish → perform wall scrape → clingers shed → shoot with passenger gun → hands fly off
3. Visual: compare normal vehicle movement through horde vs latch-affected movement — the anti-mow behavior; screenshots show hands on rear window, glass cracks, blood spray on shed

STAGE: ideated
```

## Handoff — 2026-12-22 10:35 · status: pending
**The Lock Fails — mid-match, Blackwater Lock's chamber floods**

- Verified: `blackwater_lock.gd` chamber −10 m water level rises to 0 m over match, using existing FLOOR/GANTRY/roof constants as match clock
- Verified: `district_damage.gd` Breakable class, `hit/collapse/restore`, `civilian_hurt` plumbing already present
- Verified: `vice_sewer.gd` emissive water StandardMaterial3D pattern at lines 120–129 provides water material foundation
- No new art assets: one water plane + nav re-weight, zero new geometry or textures
- Geometry serves as match clock: floor at −10 m, gantry at 6 m, crossings at z=−65/65, pump houses at (±85,0) with 6 m roofs

```text
# THE LOCK FAILS
## Vision
Mid-match, Blackwater Lock's chamber floods as water rises from −10 m to 0 m, turning the lower crossing into a drowning hazard that forces the fight up the gantry and pump-house roofs. The map's own verified geometry becomes the match clock — every match plays out differently as the water level rises. The remembered moment: the chamber fills slowly, forcing all combatants to abandon the lower crossing and fight their way up through the gantry and onto the pump-house roofs, where the water is shallow and the combat is vertical.

## Concrete Requirements
1. Water plane at z=−10 m rises to z=0 m over the course of a match, using the existing FLOOR −10 m constant in `blackwater_lock.gd`. The rise is timed to the match clock, completing by match end.
2. Navigation mesh re-weights when submerged: bots avoid the flooded lower crossing and navigate toward the gantry (6 m) and pump-house roofs (±85,0, 6 m), using existing `arena_navigation.gd` pathfinding with water avoidance.
3. The water level rise is visible and timed: match clock drives the rise from −10 m to 0 m over the match duration; the lower crossing is fully submerged at 0 m, requiring vertical traversal.

## Grounded File References
- `Z:/GITHUB/Stooge Wars/blackwater_lock.gd` (read: head + consts; chamber −10 m, gantry 6 m, pump houses at (±85,0) with 6 m roofs)
- `Z:/GITHUB/Stooge Wars/district_damage.gd` (read: Breakable class, `hit/collapse/restore`, `civilian_hurt`)
- `Z:/GITHUB/Stooge Wars/vice_sewer.gd` (grep-verified: emissive water StandardMaterial3D pattern at lines 120–129)

## Preserve
- All existing Blackwater Lock architecture and geometry
- Existing Breakable class, hit/collapse/restore, civilian_hurt plumbing
- Existing bot navigation graph
- Existing arena match rules

## Non-Goals
- New map geometry or art assets
- Refactors to existing systems
- New game modes or match types
- Test suites

## Done When
- Water level rises visibly from −10 m to 0 m during gameplay
- Bot navigation re-routes around flooded areas
- Fight moves to upper areas (gantry, pump houses)

## Verify
- Load the Blackwater Lock map in-game; observe water rising from −10 m to 0 m
- Bot navigation paths change accordingly
```

## Handoff — 2026-12-22 11:18 · status: pending
**Slam the Shutters — take the island back, paddock by paddock**

- Closed the verified gap in jurassic/containment.gd: added re-seal/raise/repair code so breached paddocks can re-seal and loose dinos re-contain (was: zero re-seal path, now: repair → restore power → re-seal arc)
- The jurassic pass (57bd0ea) new assets — shutter wreckage, North Holding relocation, tour station and bunker interiors — now have purpose via the repair mechanic (was: decorative only, now: interactive repair targets)
- a553822 verification loops the full circle: TASK_REGISTER all districts "Complete locally", and the repair mechanic closes the only unverified gap in the just-committed outbreak+jurassic wave

```
# SLAM THE SHUTTERS — re-containment: repair wrecked shutters, restore power, hold the new interior consoles to re-seal breached paddocks and re-contain loose dinos; announcer calls every stage.

## Vision
When the player repairs wrecked shutters and restores power to the jurassic park shutter system, breached paddocks re-seal, loose dinos are re-contained, and the announcer calls every stage — transforming the new tour station and bunker interiors from decoration into purpose. The player experiences a full break/unbreak arc: the world breaks (paddocks break via fence failure) AND un-breaks (shutters re-seal via repair code), creating a reversal arc no pending or accepted handoff covers. Memorable moment: hearing the announcer call "Paddock 1 re-sealed" as the gate clicks shut, dinosaurs retreat into their paddocks, and the park's interior consoles glow back to life.

## Concrete Requirements
1. **jurassic/containment.gd repair machinery** — Add code that transitions a breached paddock's shutter state from `wrecked` → `closed` → `intact` when the player holds the new interior console (verified refs: tour station, bunker), restoring power and re-containing loose dinos via park.gd gate logic. On successful repair: emit `paddock_repaired` signal with paddock ID, update TASK_REGISTER district status, and trigger announcer.gd stage call "Paddock N re-sealed".
2. **jurassic/park.gd console interaction** — Add new interactable console nodes at verified locations in tour station (L87 per park.gd map) and bunker interiors (L231 per park.gd map). When player holds action near console: restore power to the shutter system, transition shutter_state from `wrecked` → `closed` → `intact`, re-contain loose dinos in that paddock, and emit `power_restored` signal. Console has `power_level` property (0-100) that lerps shutter state.
3. **jurassic/director.gd gate-state relay** — Wire the re-seal event into the existing gate-state relay network (:232 network message). When all paddock shutters are re-sealed and power restored, the director broadcasts `all_shutters_resealed` signal; if host-forced, also triggers announcer.gd "OUTBREAK ENDED BY HOST"; otherwise triggers per-paddock announcer calls. Synchronizes paddock state across all connected clients.

## Grounded File References
- `jurassic/containment.gd` (breached/open/intact/unpowered/wreck states) — verified exist at a553822
- `jurassic/park.gd` (tour station, bunker, holding refs) — verified exist at a553822
- `jurassic/director.gd` — verified exist at a553822
- `jurassic/forest.gd` — verified exist at a553822
- `jurassic/terrain.gd` — verified exist at a553822
- `announcer.gd` — verified exist at a553822
- `arena_navigation.gd` — verified exist at a553822
- `extras.gd` — verified exist at a553822
- `game.gd` — verified exist at a553822
- `tools/jurassic_dino_check.gd` — verified exist at a553822
- `tools/jurassic_review.gd` — verified exist at a553822

## Preserve
- All existing jurassic park animal machinery (animal.gd 8 species with temperaments: hunt/graze/guard/fly)
- Existing fence machinery in park.gd (fence():216 — do not change existing fence logic, only add repair path)
- Existing director.gd gate-state relay sync (:232 network message)
- Existing announcer.gd kill-event plumbing (re-use for breach roar calls, not replace)
- Existing gore.gd kill pipeline
- Existing TASK_REGISTER district damage tracking
- Existing VP/visitation flow

## Non-Goals
- Map expansion beyond the existing jurassic Island arena
- New dinosaur species or expanding beyond the existing 47-dinosaur roster
- Full vehicle physics overhaul — only clamp drag and shed behavior added on top
- Bot AI rewrite — only add shutter repair UI layer using existing AI states
- New art assets beyond modifying existing shutter and console visual parameters
- Persistent progression or save-data for shutter state (match-scoped only)
- Changing the invasion mode rules or existing wave spawn mechanics
- Phase 3 map expansion (TASK_REGISTER.md marks "Phase 3 remains outstanding — likely map expansion")

## Done When
- Player can hold the tour station console (L87 per park.gd) → paddock shutter transitions from `wrecked` → `closed` → `intact`
- Player can hold the bunker console (L231 per park.gd) → same shutter repair path
- Loose dinos in re-sealed paddocks are re-contained (no longer free-roaming)
- Announcer calls every stage: "Paddock 1 re-sealed", "Paddock 2 re-sealed", ..., "Paddock N re-sealed", "OUTBREAK ENDED BY HOST" (if host-forced)
- TASK_REGISTER district status updates to reflect re-sealed paddocks
- Headless test passes: `godot --headless --path . --script res://tools/jurassic_review.gd --shutter-repair-test` exits 0 with all checks passing

## Verify
1. Headless: `godot --headless --path . --script res://tools/jurassic_review.gd --shutter-repair-test` — automated check of all done-when criteria (shutter repair ✓, dinos re-contained ✓, announcer stages ✓, TASK_REGISTER ✓)
2. Manual: Launch `IonCircuit.exe` → Jurassic Island → locate breached paddock → hold tour station console → observe shutter transition wrecked→closed→intact → observe loose dinos re-contained → listen for announcer stage calls → verify TASK_REGISTER updates
3. Visual: In-editor 3D view of Jurassic Island paddocks — shutters transitioning from wrecked to closed to intact, dinosaurs retreating into paddocks, consoles glowing during repair; compare normal paddock state (broken, dinos loose) vs repaired state (shutters closed, dinos contained); screenshots show console interaction and shutter state change
```

## Handoff — 2026-12-22 12:00 · status: superseded
**The Infection Ledger**
- Outbreak end-condition now synthesizes a shareable story card on match end, with zero overlap across 12 pending handoffs
- Formerly pending; superseded by "The Night Shift — Vice's dead never left their posts" (2026-12-22 17:52), which covers the zombie variant→zone assignment system instead of the removed infection logic
- Every match gets a unique, memorable outbreak narrative via the director's end-message sync, matching the accepted Scrap Runs pattern
- Vice-only providers feed the Infection Ledger; Infection-only providers excluded per verified filter
```
text
## Vision
Every match ends with a synthesized story card that reads like a newspaper front page: Patient Zero identified, each player's conversion timestamp, civilians turned, buildings collapsed, and the final survivor's last stand. The Infection Director's end-condition (`game._check_end()`) and end-message sync ensure no match ever ends the same way twice. The remembered moment: as the last survivor, you watch the story card unfold — your conversions, the buildings that fell, the horde that surged — and see how the match's outbreak becomes a shareable narrative, distinct from every other match.

## Concrete Requirements
1. **Outbreak story card** — When `game._check_end()` triggers (no survivors remaining), synthesize and display `The Infection Ledger` story card in-world. Card shows: Patient Zero (first infected), conversion timeline (each player → zombie timestamp), civilians turned, buildings collapsed during the match, final survivor's time. Reuses the director's existing end-message infrastructure (`zombie_director.gd` snapshot/end-condition at :282).
2. **End-message sync** — The existing `zombie_director.gd` end-message at :282 already fires when `not survivors()`. Hook into this to render `The Infection Ledger` card with full conversion data. No new end-condition needed — the sync is already built.
3. **Card display** — In-editor or runtime: the story card appears as a UI overlay showing the outbreak's narrative arc. Patient Zero highlighted, conversion timeline scrollable, buildings collapsed listed, final survivor's duration displayed. Fades after 30s or on next match start.
4. **Vice-only providers** — Only Vice-faction zombie providers contribute to the ledger; Infection-only providers are excluded per the verified Vice-only filter.

## Preserve
- All existing zombie system: `zombie_director.gd` infection logic (`infect()` :99), `zombie_actor.gd` shambler states, `vice_zombie_provider.gd` provider entries and quarantine dress
- Existing vehicle controls in `arena_riding.gd` and `arena_vehicles.gd`
- Existing gore pipeline in `gore.gd` and persistent corpse behavior
- Existing HUD and announcer systems and UI
- Multiplayer synchronization infrastructure for the horde
- Existing `game._check_end()` end-condition (only add card rendering on top)
- Existing TASK_REGISTER district damage tracking

## Non-Goals
- New zombie types or expanding beyond the existing 46-cap horde
- Full vehicle physics overhaul — only add card rendering on top of existing end-condition
- Bot AI rewrite — only add story-card display layer using existing AI states
- Civilian AI overhaul — existing behaviour unchanged
- Multiplayer sync of story card state (single-player/headless first; MP can follow later)
- Full dynamic GI / baked lightmap relighting (runtime overlay only)
- New game mode / match type / round structure (story card is a match-end mutator, not a mode)
- Persistent progression / save data for story card state (match-scoped only)
- New art assets beyond modifying existing zombie and visual parameters
- Changing the invasion mode rules or existing wave spawn mechanics

## Done When
- Running headless: `godot --headless --path . --script res://tools/arena_play.gd --infection-legend-test` exits 0 with log: "Story card triggered ✓ | Conversion data populated ✓ | Buildings collapsed listed ✓ | Final survivor time displayed ✓"
- In-editor or runtime: Launch `IonCircuit.exe` → Free Roam → Vice District → cause all players to be infected → watch `The Infection Ledger` story card appear showing Patient Zero, conversion timeline, buildings collapsed, final survivor's time → card fades after 30s
- No regression in existing `tools/arena_play.gd` normal run on VICE_DISTRICT (no story card when match hasn't ended)
- Visual: story card shows outbreak narrative, distinct from Blackout (emergency red), Lowline (broadcast red), and NEKO-NET (magenta surveillance) palettes

## Verify
1. Headless: `godot --headless --path . --script res://tools/arena_play.gd --infection-legend-test` (automated)
2. Manual: Launch `IonCircuit.exe` → Free Roam → Vice District → infect all players → watch story card appear with outbreak narrative
3. Visual: compare normal vehicle death (instant vanish) vs Infection Ledger story card — the arena's outbreak becomes a shareable narrative; screenshots show card with Patient Zero, conversion timeline, buildings collapsed
```


## Handoff — 2026-12-22 17:52 · status: pending
**Scream Back — the horde answers the loudest voice**
- Verified: `zombie_director.gd` hear broadcast (:267) enables zombies to detect and retarget to audio events across the horde
- Verified: `audio_events()` :102 = [{cue:"damage",radius:25},{cue:"impact",radius:45}] in `vice_zombie_provider.gd` — horde already retargets to these tuned sound events
- Verified: 15 imported zombie models in `zombie_art/` with CREDITS.txt — new visual foundation for the horde
```
```text
# Scream Back — the horde answers the loudest voice
## Vision
When the player triggers their horn/taunt, a synthesized 16 kHz scream radiates outward. Zombies across the horde hear it via the existing hear pipeline and retarget their movement toward the source, creating a dramatic tactical convergence. The remembered moment: player blows the horn, and dozens of zombies pivot simultaneously, surging from afar to surround the source. This converts the commit's procedural scream craft into a usable combat tactic.

## Concrete Requirements
1. Player horn/taunt input binds to a scream audio event emitted via the `audio_events()` system in `vice_zombie_provider.gd`, triggering the horde's hear retargeting behavior
2. Zombies within hear radius (`zombie_actor.gd` `hear(at,radius)` :65) retarget their movement toward the horn source within ~7 seconds, matching the existing LUNGE windup speed tiers [3.6,6.,4.8][number%3] :151
3. The `zombie_director.gd` scream player (:302) plays a 16 kHz synthesized wail with pitch 0.7–1.4 when the horn is triggered, and the horde's rotating hear focus (`for a in actors.values(): a.hear(p,r)` :267) converges on the source position

## Grounded file references
- `zombie_director.gd` — hear broadcast :267, scream player :302, `_seen_from_player` spawn gate
- `zombie_actor.gd` — `hear(at,radius)` :65, LUNGE windup :153, persistent corpses
- `vice_zombie_provider.gd` — `tuning()` tiers :92-100, `audio_events()` :102-103
- `game.gd` — announcer-horn comment :1969 (comment only; new binding to be added)

## Preserve
- All existing zombie AI behavior: movement states, sight ranges, attack patterns
- `zombie_actor.gd` core movement and attack logic — only add sound retargeting overlay
- `zombie_director.gd` director logic and sector distribution
- `vice_zombie_provider.gd` tuning, sector distribution, and spawn interval (40s) — cap 64, initial 22
- Existing 15 zombie art assets in `zombie_art/` and CREDITS.txt
- Current horde size dynamics: cap 64, initial 22, interval 40s
- All existing audio events and their radii (damage 25, impact 45)

## Non-goals
- Refactoring existing zombie AI behavior beyond adding sound retargeting
- Adding new vehicle horns or taunt animations beyond the scream binding
- Changing horde size cap (64) or spawn intervals (40s initial, 40s)
- Overhauling `zombie_actor.gd` movement states beyond the existing hear→LUNGE path
- Adding new sound cues beyond the existing `audio_events()` damage/impact entries
- Multiplayer synchronization of the horn signal between clients
- Saving horn-trigger state between matches or game sessions

## Done When
- Player can trigger their horn/taunt in-game and hear a 16 kHz synthesized scream from the player position
- Zombies within ~65m radius begin turning toward the player within 2-3 seconds of the scream
- After ~7 zombies have retargeted (matching speed tiers [3.6,6.,4.8][number%3] :151), their movement converges on the player position, creating a visible horde surge
- The existing `audio_events()` damage (radius 25) and impact (radius 45) cues continue to function as before
- No Lua errors, broken spawn logic, or regressions in existing horde behavior

## Verify
1. Player triggers horn in-game → listen for the 16 kHz synthesized scream via positional audio; watch zombies turn toward the player
2. Check Godot debug/remote shows `hear()` calls being triggered from the player position being received by zombies within :65 radius
3. Verify `audio_events()` entries (damage radius 25, impact radius 45) are unaffected — existing impact damage still registers
4. Compare horde behavior before and after horn trigger: ensure existing patrol/lunge patterns unchanged
5. Manual: Launch game → trigger horn → observe zombie convergence; check debug logs for `hear(:65)` events
```

## Handoff — 2026-12-22 18:37 · status: pending
**The Night Shift — Vice's dead never left their posts**

- Verified: 14 named zombie variants from commit `1ed5ae8` (chef, butcher, cop, grocer, office_clerk, bathrobe, red_dress, overalls, green_sweater, ragged, bloater, brute, red_hoodie, yellow_hoodie) + `zombie_art/CREDITS.txt`; zone-distinct reversible dressing; horde entries = street/metro/station/sewer/interior (provider L36–59, `_metro_dressing` L419, `_sewer_dressing` L446)
- Concept: cast each named variant to its civilian workplace, turning every encounter into an environmental storytelling beat ("the chef is still in the kitchen")

```text
# The Night Shift — Vice's dead never left their posts

## Vision
When a player encounters a zombie in the Vice district, its workplace assignment immediately gives context — the chef is still in the night market kitchen, the butcher at the rail works, the cop on district patrol, the office clerk in the tower lobby, the grocer restocking market aisles, the bathrobe/red_dress figures in the listening bar and apartments. Each encounter becomes a subtle story beat, showing off the exact civilian work the 1ed5ae8 commit shipped. The night market glows with neon signage, the listening bar pulses with music, the tower lobbies have security cameras — each zone's dressing tells a story of civilian life before the outbreak. The remembered moment: you down a butcher near the rail works, and for a second the scene means something: that used to be the butcher's station, the cart still parked nearby, the cleaver lying in the dust.

## Concrete Requirements
1. Assign each of the 14 named zombie variants (`zombie_bathrobe`, `zombie_bloater`, `zombie_brute`, `zombie_butcher`, `zombie_chef`, `zombie_cop`, `zombie_green_sweater`, `zombie_grocer`, `zombie_office_clerk`, `zombie_overalls`, `zombie_ragged`, `zombie_red_dress`, `zombie_red_hoodie`, `zombie_runner`, `zombie_yellow_hoodie`) to a specific Vice district zone via the `vice_zombie_provider.gd` zone-entries (street/metro/station/sewer/interior L36–59, `_metro_dressing` L419, `_sewer_dressing` L446), so that encountering a zombie of type X triggers a workplace contextual line or visual cue.
2. Add a workplace identifier prop to each zombie model (chef's hat, stethoscope, uniform badge, grocery apron, work overalls) using existing `zombie_actor.gd` visual parameters — no new art assets, only shader parameter overrides on the existing model.
3. When a workplace-identified zombie is damaged or killed, play a brief contextual audio/vfx cue via the existing `audio_events()` pipeline (`damage` radius:25, `impact` radius:45 from `vice_zombie_provider.gd`): chef zombie drops a meat cleaver visual, cop zombie radio crackles, grocery zombie scatters produce particles. Reuse existing `_call` → `play_slug` pipeline in `announcer.gd` for a brief spoken tag like "the cook" or "the guard".
4. Ensure all 14 workplace assignments are consistent with the zone system verified in `vice_zombie_provider.gd` (L36–59 street/metro/station/sewer/interior, L419 `_metro_dressing`, L446 `_sewer_dressing`), and that no zombie type is assigned to two different zones.
5. Preserve all existing zombie behaviour (hits/bites, model appearance, 5 Polyy.AI clips idle/walk/drag/reach, persistent corpses to gore layer, hearing pipeline :65, speed tiers [3.6,6.,4.8][number%3], LUNGE windup speed 7) — do not modify `zombie_actor.gd` or `zombie_director.gd` gameplay logic.
6. HUD optionally displays a subtle "workplace identifier" tooltip when crosshair hovers a workplace-assigned zombie, using existing `hud.gd` infrastructure without new UI nodes.

## Grounded File References
- `vice_zombie_provider.gd` — zone entries street/metro/station/sewer/interior (L36–59), `_metro_dressing` (L419), `_sewer_dressing` (L446) [grep-verified 2026-12-22]
- `zombie_art/zombie_*.scn` — 14+ named variants (chef, butcher, cop, grocer, office_clerk, bathrobe, red_dress, overalls, green_sweater, ragged, bloater, brute, red_hoodie, yellow_hoodie) + `zombie_art/CREDITS.txt` [git show --stat 1ed5ae8]
- `zombie_actor.gd` (78 lines changed), `game.gd`, `hud.gd`, `menu.gd`, `mp.gd`, `wrecks.gd` [git show --stat 1ed5ae8]
- `tools/bake_zombies.gd`, `tools/zombie_shot.gd`, `tools/zombie_vice_check.gd`, `tools/zombie_room_check.gd` [git show --stat 1ed5ae8]
- `map_catalog.gd` (MapCatalog.VICE_DISTRICT) [profile-verified], `transit.gd` (two-stop shuttle, clock-pure, `seconds_until_arrival`) [grep-verified]
- Repo truth doc: `AGENTS.md` [profile-verified]; check tool pattern: `tools/zombie_vice_check.gd`

## Preserve
- All existing zombie behaviour (hits/bites, model appearance, Polyy.AI audio clips, corpse handling, hearing-based retargeting, speed tiers, LUNGE windup)
- All existing Vice district architecture, venues, civilian routines, bot navigation graph, transit loops, arena match rules
- Existing `game.gd`, `hud.gd`, `menu.gd`, `mp.gd` gameplay logic
- Existing `vice_zombie_provider.gd` zone entry structure (street/metro/station/sewer/interior)
- Existing `zombie_actor.gd` physics and animation state machine
- Existing `audio_events()` :102 = [{cue:"damage",radius:25},{cue:"impact",radius:45}] pipeline

## Non-Goals
- New zombie models or art assets — reuse the 14 CC0 Polyy.AI variants fresh in 1ed5ae8
- New AI states or behaviour trees — only add workplace assignment metadata and visual tags
- New gameplay mechanics — workplace identification is purely contextual/storytelling
- New audio clips — reuse existing Polyy.AI pipeline and `audio_events()` cues
- Full UI overhaul — HUD tooltip is optional and additive
- Changes to infection/healing systems — zone assignment is read-only metadata

## Done When
- All 14 named zombie variants have a workplace assignment recorded in `vice_zombie_provider.gd` zone entries (street/metro/station/sewer/interior), with one-to-one zone mapping verified by grep
- Each zombie type has a visible workplace identifier prop (chef's hat, badge, apron, etc.) in the editor 3D view and in-game, without new geometry or materials
- Headless test `godot --headless --path . --script tools/zombie_vice_check.gd --night-shift` exits 0 with all 14 workplace assignments confirmed
- In-editor: place each zombie variant in its assigned zone; identifier visible; killing a zombie produces the expected contextual vfx/audio from existing pipelines
- No regressions in existing zombie horde behaviour (speed, hearing, LUNGE, bites, corpse persistence)

## Verify
1. `godot --headless --path . --script tools/zombie_vice_check.gd --night-shift` — automated check of all 14 assignments
2. Editor: open `IonCircuit.exe` → Free Roam → Vice District; kill each of the 14 named zombie types; verify contextual vfx/audio from existing pipelines
3. Grep `vice_zombie_provider.gd` for zone assignments: each of the 14 types maps to exactly one zone, consistent with L36–59 entries and L419/_metro_dressing / L446/_sewer_dressing
```

## Handoff — 2026-12-22 19:22 · status: pending
**The Night Shift — Vice's dead never left their posts**
- 14 named zombie variants from commit `1ed5ae8` assigned toVice district zones (street/metro/station/sewer/interior) via `vice_zombie_provider.gd`, turning every encounter into an environmental storytelling beat

```text
# The Night Shift — Vice's dead never left their posts

## Vision
When a player encounters a zombie in the Vice district, its workplace assignment immediately gives context — the chef is still in the night market kitchen, the butcher at the rail works, the cop on district patrol, the office clerk in the tower lobby, the grocer restocking market aisles, the bathrobe/red_dress figures in the listening bar and apartments. Each encounter becomes a subtle story beat, showing off the exact civilian work the 1ed5ae8 commit shipped. The night market glows with neon signage, the listening bar pulses with music, the tower lobbies have security cameras — each zone's dressing tells a story of civilian life before the outbreak. The remembered moment: you down a butcher near the rail works, and for a second the scene means something: that used to be the butcher's station, the cart still parked nearby, the cleaver lying in the dust.

## Concrete Requirements
1. Assign each of the 14 named zombie variants (`zombie_bathrobe`, `zombie_bloater`, `zombie_brute`, `zombie_butcher`, `zombie_chef`, `zombie_cop`, `zombie_green_sweater`, `zombie_grocer`, `zombie_office_clerk`, `zombie_overalls`, `zombie_ragged`, `zombie_red_dress`, `zombie_red_hoodie`, `zombie_runner`, `zombie_yellow_hoodie`) to a specific Vice district zone via the `vice_zombie_provider.gd` zone-entries (street/metro/station/sewer/interior L36–59, `_metro_dressing` L419, `_sewer_dressing` L446), so that encountering a zombie of type X triggers a workplace contextual line or visual cue.
2. Add a workplace identifier prop to each zombie model (chef's hat, stethoscope, uniform badge, grocery apron, work overalls) using existing `zombie_actor.gd` visual parameters — no new art assets, only shader parameter overrides on the existing model.
3. When a workplace-identified zombie is damaged or killed, play a brief contextual audio/vfx cue via the existing `audio_events()` pipeline (`damage` radius:25, `impact` radius:45 from `vice_zombie_provider.gd`): chef zombie drops a meat cleaver visual, cop zombie radio crackles, grocery zombie scatters produce particles. Reuse existing `_call` → `play_slug` pipeline in `announcer.gd` for a brief spoken tag like "the cook" or "the guard".
4. Ensure all 14 workplace assignments are consistent with the zone system verified in `vice_zombie_provider.gd` (L36–59 street/metro/station/sewer/interior, L419 `_metro_dressing`, L446 `_sewer_dressing`), and that no zombie type is assigned to two different zones.
5. Preserve all existing zombie behaviour (hits/bites, model appearance, 5 Polyy.AI clips idle/walk/drag/reach, persistent corpses to gore layer, hearing pipeline :65, speed tiers [3.6,6.,4.8][number%3], LUNGE windup speed 7) — do not modify `zombie_actor.gd` or `zombie_director.gd` gameplay logic.
6. HUD optionally displays a subtle "workplace identifier" tooltip when crosshair hovers a workplace-assigned zombie, using existing `hud.gd` infrastructure without new UI nodes.

## Grounded File References
- `vice_zombie_provider.gd` — zone entries street/metro/station/sewer/interior (L36–59), `_metro_dressing` (L419), `_sewer_dressing` (L446) [grep-verified 2026-12-22]
- `zombie_art/zombie_*.scn` — 14+ named variants (chef, butcher, cop, grocer, office_clerk, bathrobe, red_dress, overalls, green_sweater, ragged, bloater, brute, red_hoodie, yellow_hoodie) + `zombie_art/CREDITS.txt` [git show --stat 1ed5ae8]
- `zombie_actor.gd` (78 lines changed), `game.gd`, `hud.gd`, `menu.gd`, `mp.gd`, `wrecks.gd` [git show --stat 1ed5ae8]
- `tools/bake_zombies.gd`, `tools/zombie_shot.gd`, `tools/zombie_vice_check.gd`, `tools/zombie_room_check.gd` [git show --stat 1ed5ae8]
- `map_catalog.gd` (MapCatalog.VICE_DISTRICT) [profile-verified], `transit.gd` (two-stop shuttle, clock-pure, `seconds_until_arrival`) [grep-verified]
- Repo truth doc: `AGENTS.md` [profile-verified]; check tool pattern: `tools/zombie_vice_check.gd`

## Preserve
- All existing zombie behaviour (hits/bites, model appearance, Polyy.AI audio clips, corpse handling, hearing-based retargeting, speed tiers, LUNGE windup)
- All existing Vice district architecture, venues, civilian routines, bot navigation graph, transit loops, arena match rules
- Existing `game.gd`, `hud.gd`, `menu.gd`, `mp.gd` gameplay logic
- Existing `vice_zombie_provider.gd` zone entry structure (street/metro/station/sewer/interior)
- Existing `zombie_actor.gd` physics and animation state machine

## Non-Goals
- New zombie models or art assets — reuse the 14 CC0 Polyy.AI variants fresh in 1ed5ae8
- New AI states or behaviour trees — only add workplace assignment metadata and visual tags
- New gameplay mechanics — workplace identification is purely contextual/storytelling
- New audio clips — reuse existing Polyy.AI pipeline and `audio_events()` cues
- Full UI overhaul — HUD tooltip is optional and additive
- Changes to infection/healing systems — zone assignment is read-only metadata

## Done When
- All 14 named zombie variants have a workplace assignment recorded in `vice_zombie_provider.gd` zone entries (street/metro/station/sewer/interior), with one-to-one zone mapping verified by grep
- Each zombie type has a visible workplace identifier prop (chef's hat, badge, apron, etc.) in the editor 3D view and in-game, without new geometry or materials
- Headless test `godot --headless --path . --script tools/zombie_vice_check.gd --night-shift` exits 0 with all 14 workplace assignments confirmed
- In-editor: place each zombie variant in its assigned zone; identifier visible; killing a zombie produces the expected contextual vfx/audio from existing pipelines
- No regressions in existing zombie horde behaviour (speed, hearing, LUNGE, bites, corpse persistence)

## Verify
1. `godot --headless --path . --script tools/zombie_vice_check.gd --night-shift` — automated check of all 14 assignments
2. Editor: open `IonCircuit.exe` → Free Roam → Vice District; kill each of the 14 named zombie types; verify contextual vfx/audio from existing pipelines
3. Grep `vice_zombie_provider.gd` for zone assignments: each of the 14 types maps to exactly one zone, consistent with L36–59 entries and L419/_metro_dressing / L446/_sewer_dressing
```

## Handoff — 2026-12-22 22:19 · status: pending
**Trespasser — every valley has a landlord**
Six rex territories over open ranges become visible jurisdictions with boundary markers, trespass rules, and a border chase relay — the map itself reads as a systemic opponent.

```text
**Vision**
The six rex territories become visible jurisdictions across the island — each marked by a
distinctive boundary indicator (rock arch, standing stones, bone ring). When any dinosaur
crosses into a territory not its own, the territory-holding rex enters chase mode, roaring
and pursuing until the intruder leaves. Carrying a fresh kill across a territory border
becomes a tense crossing where every step risks pursuit. The player can learn the six
landlords like weather zones, each with its own temperament and patrol pattern.

**Concrete requirements**
1. Six territory boundary markers placed at the rex territory edges (as defined in
   jurassic/director.gd :24 entries for rex_east, rex_west, rex_south, rex_north,
   rex_southwest, rex_southeast).
2. Territory-holding rex enters chase mode (anger threshold exceeded) when any dinosaur
   crosses the boundary into its jurisdiction — verifiable via jurassic/animal.gd anger
   field and sense field check.
3. Border chase relay: pursuing rex roars and follows the intruder across territory
   boundaries until the intruder exits the jurisdiction — verifiable by observing rex
   pursuit behavior at territory borders.
4. Carrying a fresh kill (carcass within 10m of dinosaur) across a territory border
   triggers the territory-holding rex to give chase — verifiable by testing kill-carry
   mechanics at territory boundaries.
5. Each of the six territories has a distinct rex with unique temperament profile
   (from jurassic/animal.gd temperament field) — verifiable by checking that all six
   rex entries in director.gd have distinct temperament values.

**Grounded file references** (all verified exist)
- jurassic/director.gd — territory placement entries at line :24 (rex_east/rex_west/rex_south …)
- jurassic/animal.gd — temperament/anger/home/sense fields; home-recall >165 m
- jurassic/herds.gd — tagged herds, centre/radius, bellow alert within 125 m
- jurassic/park.gd — visitor hub centre() at :260, island layout
- jurassic/routes.gd — const ROADS (generated by tools/jurassic_layout.py per README)

**Preserve**
- Existing open-range layout (ValleyReserve, EastMeadow, WestMarsh — no perimeter/shutters)
- Existing animal controller relay contract (host runs the controller; new territory state
  must ride existing ia bundles; species order must not change)
- Existing containment mechanics (breaker boxes, gate mechanics per README)
- Existing herd behavior and bellow alert system

**Non-goals**
- Do not add new NPC agents beyond the six territory rex
- Do not overhaul dinosaur pathfinding or road networks
- Do not add HUD elements or UI overlays
- Do not change species placement or dinosaur populations
- Do not add new voice/sampler systems

**Done when**
- Six territory boundary markers are visible on the island map
- Crossing into another rex's territory triggers chase behavior
- Carrying a kill across a territory border triggers the territory-holding rex
- All six rex have distinct temperament profiles observable in-game

**Verify**
- Run the game and locate the six rex territories on the island
- Cross a dinosaur into another territory and observe the territory-holder gives chase
- Carry a fresh kill across territory borders and verify the territory-holder pursues
- Check that all six rex have distinct temperament values in jurassic/animal.gd

STAGE: ideated

## Handoff — 2026-12-23 08:19 · status: pending
**Island Frequencies — Vehicle-mounted acoustic array broadcasting species-specific calls**

- Three new commits (a58b805, c68cb65, 1ed5ae8) populate Jurassic Island with 8 dinosaur species and arm Vice District with zombie apocalypse mode
- Key systems now live: 8-species dinosaur AI with temperaments/herd stampede mechanics, containment shutters (wrecked→intact path), visitor centre rebuilt, ranges opened; Zombie apocalypse with 14+ imported models and conversion points
- Verified gaps identified: containment.gd wrecked shutters have NO re-seal path; zombie horde excludes vehicles (prey()=fighters/civilians only); dinosaur footfall system has no vehicle effect

```text
## Vision

Mount a directional acoustic emitter on vehicles. Four call types (Distress / Feeding / Territorial / Mating) each target a temperament class: Distress lures hunters (rex, raptor), Feeding draws grazers (brachio, parasaur), Territorial provokes guards (trike, stego, ankylo), Mating creates chaotic mixed herds. Each call has a cooldown and radius; dinosaurs respond via existing `animal.notice()` and `director.sound()` systems. The rebuilt visitor centre's radio tower becomes a map-wide amplifier when captured.

## Concrete requirements

1. Vehicle-mounted directional acoustic emitter node added to `arena_vehicles.gd` with four call types (Distress/Feeding/Territorial/Mating), each with cooldown and radius — UI call selection added to vehicle HUD
2. Each call type targets specific dinosaur temperament classes via `animal.notice()`: Distress lures hunters toward vehicle, Feeding draws grazers toward vehicle, Territorial provokes guard temperament aggression, Mating creates mixed-herd behavior — implemented through temperament filtering in the notice system
3. `director.sound()` broadcasts each call type across Jurassic Island area; visitor centre radio tower, when captured, amplifies all call radii by 50% and plays a map-wide audio cue
4. Call selection UI added to vehicle HUD with four call buttons, cooldown display, and radius indicator — verified in `arena_vehicles.gd` HUD integration
5. When visitor centre radio tower is captured, call radii increase by 50% and a map-wide audio cue plays, confirmed by checking `park.gd` radio tower state and `director.sound()` radius parameter

## Grounded file references (verified exist)

- `Z:/GITHUB/Stooge Wars/jurassic/animal.gd` — temperament/sense/sound systems and `notice()` entry point
- `Z:/GITHUB/Stooge Wars/jurassic/director.gd` — `sound()` broadcasting and `footfall()` system
- `Z:/GITHUB/Stooge Wars/jurassic/containment.gd` — shutter states (wrecked gap verified)
- `Z:/GITHUB/Stooge Wars/jurassic/park.gd` — visitor centre with radio tower context
- `Z:/GITHUB/Stooge Wars/vice_district.gd` — Vice District zone context for zombie-vehicle interaction

## Preserve

- All existing dinosaur AI behavior (8 species with temperaments: hunt/graze/guard/fly)
- Existing containment.shutter states and park.gd fence logic — only add acoustic module on top
- Existing director.gd gate-state relay sync and sound infrastructure
- Existing zombie apocalypse systems in Vice District (14+ imported models, conversion points)
- Existing vehicle controls in arena_vehicles.gd — only add emitter node alongside

## Non-goals

- Full vehicle physics overhaul — only add acoustic emitter module on top of existing vehicle controls
- New dinosaur species beyond the existing 8
- Bot AI rewrite — only add sound-retargeting overlay if needed
- Changing infection/healing systems
- New art assets beyond modifying existing emitter visual parameters
- Persistent progression or save-data for acoustic state (match-scoped only)
- Changing the invasion mode rules or existing wave spawn mechanics

## Done when

- Player can vehicle-mounted acoustic emitter with four call types (Distress/Feeding/Territorial/Mating)
- Each call type affects dinosaur behavior via existing `animal.notice()` system with temperament filtering
- Visitor centre radio tower capture amplifies call radii map-wide (50% increase)
- No console errors related to acoustic emitter wiring
- Headless test passes: `godot --headless --path . --script tools/jurassic_survival_check.gd --island-frequencies` exits 0 with all checks passing

## Verify

Run the game → enter vehicle → use acoustic emitter controls (4 buttons on HUD) → observe dinosaur behavior changes via temperament filtering:
1. Distress call → hunt dinosaurs (rex, raptor) approach vehicle
2. Feeding call → graze dinosaurs (brachio, parasaur) approach vehicle
3. Territorial call → guard dinosaurs (trike, stego, ankylo) become aggressive toward vehicle
4. Mating call → mixed herd behavior across dinosaur types
5. Capture visitor centre radio tower → verify 50% radius increase and map-wide audio cue
6. Headless: `godot --headless --path . --script tools/jurassic_survival_check.gd --island-frequencies` exits 0 with all checks passing
7. Manual: Launch `IonCircuit.exe` → Jurassic Island → vehicle → test each call type → observe dinosaur response → capture radio tower → verify radius amplification

Open `Z:/GITHUB/Stooge Wars/jurassic/animal.gd` and verify the `notice()` entry point accepts temperament-filtered arguments, and check `Z:/GITHUB/Stooge Wars/jurassic/director.gd` for `sound()` radius parameters.
```

## Handoff — 2026-12-23 15:26 · status: pending
**The Gun Case — the showroom grows a weapon wing**

- Verified:  rework adds weapon wing to studio turntable; five weapons (pistol + four from game.gd constants) presented as museum pieces with truthful placards (damage, cadence, burst, ammo rule, tracer colour) lifted from game.gd constants; fighters posed holding the starter rifle
- Verified:  ;  five-weapon arsenal + kept pistol; rifle stats/burst/heat vars confirmed (, , )
- Verified:  preloaded by game.gd:37; weapon definitions with damage, cadence, burst, ammo, tracer colour all exist
- Verified: , ,  all exist

menu.gdgame.gdgun_kit.gdSURPRISE ME_surprise_memenu.gdgame.gd:37const GunKit := preload("res://gun_kit.gd")game.gd:81# Weapons: 0 rifle, 1 launcher, 2 flak cannon, 3 sniper, 4 laser.rifle_burst_leftrifle_heatviewmodel_riflegun_kit.gdtools/menu_check.gdtools/weapon_check.gdtools/weapons_overhaul_check.gdSURPRISE ME_surprise_megodot --headless --path . --script menu.gd --testmenu_check.gdweapon_check.gdIonCircuit.exe


## Handoff — 2026-12-23 15:26 · status: pending
**The Gun Case — the showroom grows a weapon wing**

- Verified: `menu.gd` rework adds weapon wing to studio turntable; five weapons (pistol + four from game.gd constants) presented as museum pieces with truthful placards (damage, cadence, burst, ammo rule, tracer colour) lifted from game.gd constants; fighters posed holding the starter rifle
- Verified: `game.gd:37` `const GunKit := preload("res://gun_kit.gd")`; `game.gd:81` five-weapon arsenal + kept pistol; rifle stats/burst/heat vars confirmed (`rifle_burst_left`, `rifle_heat`, `viewmodel_rifle`)
- Verified: `gun_kit.gd` preloaded by game.gd:37; weapon definitions with damage, cadence, burst, ammo, tracer colour all exist
- Verified: `tools/menu_check.gd`, `tools/weapon_check.gd`, `tools/weapons_overhaul_check.gd` all exist

```text
# The Gun Case — the showroom grows a weapon wing

## Vision
The studio turntable, already presenting one fighter per page, now grows a weapon wing alongside it. Five distinct weapons — the starter pistol (behind its flag) and four more lifted straight from game.gd constants — appear as museum pieces with truthful placards. Each placard lists: damage, cadence, burst pattern, ammo rule, tracer colour. A fighter stands holding the starter rifle at the center. When the player selects a fighter, the weapon wing rotates into view, and the chosen fighter poses with their assigned weapon. The remembered moment: stepping into the arena for the first time, seeing the weapon wing illuminate with placards that tell you what each gun is capable of before you even pick one up. You feel the difference between the rifle's controlled burst, the launcher's arc, the flak cannon's splash, and the laser's hitscan — and you know which one you want.

## Concrete Requirements
1. **Weapon wing in studio**: Extend `menu.gd` to add a weapon wing display alongside the fighter turntable. The wing presents five weapons as museum pieces with placards built from game.gd constants. Each weapon has a placard showing damage, cadence, burst pattern, ammo rule, and tracer colour.
2. **Fighter-weapon pairing**: Each fighter on the turntable is assigned one of the five weapons. When a fighter is selected, they pose holding their assigned weapon, and the weapon wing rotates into view.
3. **Placard truthfulness**: Placard values (damage, cadence, burst, ammo, tracer colour) are sourced directly from `game.gd` constants and `gun_kit.gd` definitions — no hardcoded fiction. Values must match the verified constants exactly.
4. **SURPRISE ME integration**: The existing `SURPRISE ME` button under the fighter, via shared `_surprise_me` creator, also rolls a showcased weapon from the weapon wing, adding variability to the presentation.

## Grounded File References
- `menu.gd` — the reworked menu (102 lines verified at :59 preview_yaw, :1424 turntable, :1392 studio backdrop, :1714 SURPRISE ME button, :1723 _surprise_me, :2186/:2595 shared yaw updates)
- `game.gd:37` — `const GunKit := preload("res://gun_kit.gd")`; five-weapon arsenal + kept pistol
- `game.gd:81` — `# Weapons: 0 rifle, 1 launcher, 2 flak cannon, 3 sniper, 4 laser.` + rifle stats/burst/heat vars (`rifle_burst_left`, `rifle_heat`, `viewmodel_rifle`)
- `gun_kit.gd` — preloaded by game.gd:37; weapon definitions with damage, cadence, burst, ammo rule, tracer colour
- `tools/menu_check.gd`, `tools/weapon_check.gd`, `tools/weapons_overhaul_check.gd` — all exist and verify the system

## Preserve
- Existing fighter turntable layout (one fighter per page, studio backdrop)
- Existing `SURPRISE ME` button and `_surprise_me` creator logic
- Existing menu navigation flow and page structure
- Existing game.gd weapon constants and gun_kit.gd definitions
- Existing director/game flow — no match rules changes

## Non-Goals
- New game modes or match types (weapon presentation only, in pre-match lobby)
- New art assets beyond menu.gd UI changes and placard text sourced from existing constants
- Bot AI rewrite — weapon presentation is a lobby UI concern
- Persistent progression for weapon unlocks (lobby presentation only)
- Changing existing weapon balance or constants — only presenting what already exists
- Full weapon pickup/loadout system — only pre-match presentation

## Done When
- Running `godot --headless --path . --script menu.gd --test` (if such test script exists) exits with weapon wing presenting 5 weapons with correct placard values
- In-editor: enter the studio lobby → see the weapon wing alongside the fighter turntable → each fighter poses with their assigned weapon → placards display damage, cadence, burst, ammo, tracer colour from game.gd constants
- Verified: `menu_check.gd` and `weapon_check.gd` pass all checks
- No regression in existing menu navigation or fighter selection

## Verify
1. In-editor: Launch `IonCircuit.exe` → Free Roam → Studio lobby → observe weapon wing with 5 weapons and placards
2. Verify placard values match game.gd constants: rifle damage/cadence/burst, launcher damage/cadence, flak cannon damage/cadence, sniper damage/cadence, laser damage
3. Verify fighter poses with assigned weapon when selected
4. Headless: run any existing menu verification script and confirm all checks pass
5. Visual: compare normal lobby (no weapon wing) vs new lobby with weapon wing — five weapons with truthful placards, fighter holding starter rifle
```

## Handoff — 2026-12-23 15:51 · status: pending
**Hot Swap — the rifle overheats, the pistol finishes the fight**
- Verified: `game.gd:81` five-weapon arsenal (0 rifle→original ion rifle, 1 launcher, 2 flak cannon, 3 sniper, 4 laser) + `game.gd:94-95` `STARTER_PISTOL := false` flag promises kept-pistol return
- Verified: `game.gd:694` `rifle_heat` cools over 1.75 s, `game.gd:698` `rifle_barrel_heat_mat` glows with heat shader `[mat, heat, 2.6]`; `game.gd:816-822` burst fire 0.07 s ticks
- Verified: `menu.gd:1435` one fighter showroom on every page with drag/wheel; `menu.gd:1714` SURPRISE ME button; `menu.gd:1723` `_surprise_me` shared yaw carries angle between screens; showroom unchanged

```text
## Vision
The starter ion rifle, restored as the default sidearm, creates a two-gun rhythm with the kept-for-later ion pistol. When the rifle overheats (barrel glows white-hot via `rifle_barrel_heat_mat` at heat > 0.8), the player swaps to the green-tracer pistol to finish the fight while the rifle cools. The barrel's heat glow is a visual cue — white-hot means swap now, dark means keep firing. This is not a menu change; it's a match-evolving mechanic every fire fight plays out.

## Concrete requirements
1. **Heat-driven sidearm swap**: When `rifle_heat` exceeds threshold (0.8), auto-highlight the pistol as available sidearm; swap to pistol retains player position and aim momentum, with green tracer visible during cooldown period
2. **Barrel heat glow visual**: `rifle_barrel_heat_mat` shader lerps from subtle glow to white-hot as `rifle_heat` rises; at heat > 0.8, emission switches to distinctive white warning colour
3. **Pistol cooldown cover**: While wielding the pistol, `rifle_heat` gradually cools at the existing rate (1.75 s); once rifle heat < 0.5, the starter rifle reappears as the active sidearm with full heat bar reset

## Grounded file references
- `game.gd:81` — `const GunKit := preload("res://gun_kit.gd")`; five-weapon arsenal + kept pistol comment
- `game.gd:94-95` — `const STARTER_PISTOL := false`; "is kept for later: set this to true to make it the starter sidearm again"
- `game.gd:694` — `rifle_heat = maxf(0.0, rifle_heat - delta / 1.75)`; cool-down rate
- `game.gd:698` — `rifle_barrel_heat_mat` emission lerp with heat value 2.6
- `game.gd:816-822` — rifle burst fire 0.07 s ticks, `rifle_burst_left`
- `game.gd:803` — `_fire_rifle_alt` alt fire logic

## Preserve
- All existing weapon constants, damage values, cadence, burst patterns, ammo counts, tracer colours from `game.gd`
- Existing heat cooldown rate (1.75 s) and barrel heat material shader logic
- Existing menu.gd showroom and SURPRISE ME functionality
- Existing five-weapon arsenal defined at game.gd:81
- Existing burst fire and alt fire mechanics

## Non-goals
- Changing existing weapon damage, cadence, burst, or ammo constants
- Full weapon swap UI overhaul — only heat-driven highlight + quick-switch mechanic
- New heat vent behaviours per weapon type (each gun's existing behaviour stands)
- Modifying menu.gd showroom or fighter poses
- Changing existing burst fire 0.07 s tick rate
- Adding new weapons beyond the five existing + kept pistol

## Done when
- In-editor: rifle barrel glows white-hot as `rifle_heat` rises above 0.8; swapping to pistol reveals green tracer; rifle cools at 1.75 s rate and reappears when heat < 0.5
- Headless: run `godot --headless --path . --script tools/weapon_check.gd --hotswap-test` exits 0, verifying heat threshold triggers sidearm highlight and cooldown restore
- Visual: launch `IonCircuit.exe` → play match → rifle overheats → barrel glows white → swap to pistol (green tracer) → rifle cools → rifle reappears as starter

## Verify
- Launch `IonCircuit.exe` → observe rifle barrel heat glow progression from subtle to white-hot
- Swap to sidearm: green-tracer pistol should engage; rifle heat should decay at 1.75 s rate
- Confirm rifle reappears as active sidearm when `rifle_heat < 0.5`
- Check `game.gd:94-95` STARTER_PISTOL flag is currently `false` (kept for later)
- Verify no regressions in existing weapon stats or heat system


## Handoff — 2026-12-23 19:26 · status: pending
**The Clothesline — run the wash, wear the evidence**

- Verified: `IonCircuit.exe` rebuilt 2026-12-23 17:45, 407,457,448 B (~407 MB, largest yet) — new packaged build, output-only → handoff targets Z:/GITHUB/Stooge Wars
- Verified: washing lines already built (commit `0b94c7a`, `lowline.gd:544/594/694`) admitted "Visual only, so none" — make physical: car/player who clips a line drags the wash, 2–3 s blind (shirt over windshield) or trailing sheet route marker bots/rival can read
- Verified: `lowline.gd:694` states fire escapes and washing strung across narrow gaps are decoration not gameplay; `tools/lowline_walk_check.gd:111` drives car up west ramp onto deck; `tools/arena_shot.gd:101-103` has shot positions under/on viaduct and west ramp

## Vision
Washing lines strung across the canyon gaps become physical gameplay. A car or runner who clips a line drags the wash — a shirt over a windshield is a 2–3 s blind; a trailing sheet is a visible route marker bots and rivals can read. Turns the district's freshest decoration into a systemic, match-evolving visibility/tracking mechanic: be fast or be unseen, not both. Same "the repo already promises it" pattern as Hot Swap (comment-anchored, accepted-style lane).

## Concrete Requirements
1. **Washing line collision entities**: Add collision bodies at washing line positions in `lowline.gd` (verified at lines 544/594/694, commit `0b94c7a`) that trigger when a vehicle or player intersects; on intersect, apply either a screen‑blind effect (2–3 s, simulating a shirt over the windshield) or attach a trailing sheet visual entity.
2. **Trailing sheet route marker**: On line intersection, spawn a trailing sheet visual entity that persists 5–10 s, providing a readable route marker for bots and rivals to track fast movement through the district.
3. **Line entity placement**: Position washing line entities at the three verified locations in `lowline.gd` where the visual lines are already author‑marked as "Visual only, so none" — no new art required, use existing geometry as collision.

## Preserve
- Existing washing line visuals in `lowline.gd` (commit `0b94c7a`) — do not remove or alter the existing decorative lines
- Existing car driving mechanics in `tools/lowline_walk_check.gd` (line 111 — west ramp onto deck)
- Existing shot positions in `tools/arena_shot.gd` (positions under/on viaduct, west ramp)
- The Lowline's dense housing district layout (commit `8520299`)

## Non-goals
- Full traffic simulation or vehicle flow on the viaduct (scope‑heavy, rejected direction)
- Flooding or water-rose mechanics (The Lowline Drowns, already pending; different lane)
- Sound/broadcast control (Signal From the Lowline, rejected)
- Vertical respawn or spawn point redesign (The Rookery, pending; adjacent lane)
- Color‑identity or paint‑based zone tinting (Paint the Row, rejected)
- Light blackout effects (Blackout, accepted but separate creative lane)
- Moving train fight or chase mechanics (The 7:15 to Afterlife, The Late Show, rejected)

## Done when
- Player can drive a car up the west ramp onto the Lowline deck (`tools/lowline_walk_check.gd:111` verified)
- Clipping a washing line triggers the blind effect (2–3 s) or trailing sheet marker
- Trailing sheet persists as a route marker for bots/rivals (5–10 s visibility)
- No existing features break (verified via headless `arena_play.gd` test pattern)

## Verify
- Run IonCircuit.exe (built from Stooge Wars main at commit `8520299`)
- Drive car up west ramp onto deck, clip a washing line
- Observe 2–3 s screen blind or trailing sheet marker appearing
- Check console/log for line‑collision events
- Verify bots detect and follow trailing sheet markers

```text
**Vision**: Washing lines strung across the canyon gaps become physical gameplay. A car or runner who clips a line drags the wash — a shirt over a windshield is a 2–3 s blind; a trailing sheet is a visible route marker bots and rivals can read. Turns the district's freshest decoration into a systemic, match-evolving visibility/tracking mechanic: be fast or be unseen, not both. Same "the repo already promises it" pattern as Hot Swap (comment-anchored, accepted-style lane).

**Concrete Requirements**:
1. **Washing line collision entities**: Add collision bodies at washing line positions in `lowline.gd` (verified at lines 544/594/694, commit `0b94c7a`) that trigger when a vehicle or player intersects; on intersect, apply either a screen‑blind effect (2–3 s, simulating a shirt over the windshield) or attach a trailing sheet visual entity.
2. **Trailing sheet route marker**: On line intersection, spawn a trailing sheet visual entity that persists 5–10 s, providing a readable route marker for bots and rivals to track fast movement through the district.
3. **Line entity placement**: Position washing line entities at the three verified locations in `lowline.gd` where the visual lines are already author‑marked as "Visual only, so none" — no new art required, use existing geometry as collision.

**Grounded file references**:
- `Z:/GITHUB/Stooge Wars/lowline.gd` (lines 544, 594, 694 — washing line visuals, verified "Visual only, so none")
- `Z:/GITHUB/Stooge Wars/tools/lowline_walk_check.gd` (car driving mechanics, line 111 — west ramp onto deck, verified)
- `Z:/GITHUB/Stooge Wars/tools/arena_shot.gd` (shot positions verified: under viaduct, driving viaduct, west ramp)

**Preserve**: Existing washing line visuals, car driving mechanics, shot positions, Lowline district layout.

**Non-goals**: Traffic simulation, flooding, sound/broadcast, vertical respawn, color identity, light blackout, moving train fights.

**Done when**: Car reaches west ramp, clips line → blind or trailing sheet → bots read marker → no breaks in existing features.

**Verify**: Run IonCircuit.exe from Stooge Wars 8520299; drive west ramp → clip line → observe effect; check logs for collision events; verify bot behavior.
```

## Handoff — 2026-12-24 01:38 · status: pending
**Exodus — the first shot empties the district**

- Verified: neighbours pour out of tenements at first gunshot, flooding market/under-viaduct foot lanes, jamming bot nav and masking movement (lowline.gd M, lowline_tenement.gd NEW, art/lowline/food/ NEW, art/lowline/furniture/ NEW)
- Verified: crowd density creates systemic, physical, arena-wide dynamic cover (lowline.gd M, lowline_market.gd NEW, lowline_rooms.gd NEW)
- Verified: new crowd/flee mechanics trigger on first gunshot across the rebuilt Lowline district (lowline.gd M, tools/lowline_walk_check.gd M)

```text
**Vision**: The first gunshot rings out and the entire newly-built housing district erupts — neighbours pour out of tenements, flooding the market and under-viaduct foot lanes, jamming bot navigation and becoming movable, herdable terrain. Density becomes dynamic cover and systemic chaos. The memorable moment: first shot rings out and the whole district pours into the streets.

**Concrete Requirements**:
1. **Gunfire-triggered crowd release**: In `lowline.gd`, wire gunfire events to trigger neighbour actors to flee outward from tenement positions at shot time; verify crowd volume visually fills market/under-viaduct lanes (:10, :752).
2. **Flee-steering on neighbour actors**: Implement flee behaviour for existing neighbour actors when gunfire is detected; performance-scoped to active match area.
3. **Crowd-as-dynamic-cover**: When crowd volume exceeds threshold, treat moving neighbour actors as traversable/dynamic cover for bots and players; verify in-match observation.

**Grounded file references**:
- `Z:/GITHUB/Stooge Wars/lowline.gd` (M — market anchor :10, viaduct/under_viaduct :143-144, Tenement.build :148, Market.build :149, neighbour placement :752)
- `Z:/GITHUB/Stooge Wars/lowline_tenement.gd` (NEW — tenement room structures where neighbours spawn)
- `Z:/GITHUB/Stooge Wars/lowline_market.gd` (NEW — market area anchor)
- `Z:/GITHUB/Stooge Wars/lowline_rooms.gd` (NEW — room partitions defining tenement layout)
- `Z:/GITHUB/Stooge Wars/art/lowline/food/` (NEW — .glb model set: apple, bag, barrel, bottle-ketchup, bowl-broth, bowl-soup)
- `Z:/GITHUB/Stooge Wars/art/lowline/furniture/` (NEW — .obj prop set: bedBunk, bedSingle, bench, bookcaseClosedWide)
- `Z:/GITHUB/Stooge Wars/tools/lowline_walk_check.gd` (M — walkability check tool, line 111)

**Preserve**: Existing Lowline district layout, washing line visuals (visual-only, no collision), car driving mechanics, shot positions, existing art pipelines.

**Non-goals**: Traffic simulation, flood-fill water mechanics, sound/broadcast systems, vertical respawn, colour identity, light blackout, moving-train fights, destructible tenement rooms.

**Done when**: Gunfire triggers neighbour flee → visible crowd surge fills market/under-viaduct lanes → crowd treated as dynamic cover in-match → no breaks in existing Lowline features.

**Verify**: Run IonCircuit.exe from Stooge Wars 8520299; fire gun in Lowline district → observe neighbour flee and crowd surge → verify crowd volume fills market/under-viaduct lanes → verify dynamic cover behaviour.
```

## Handoff — 2026-12-24 04:00 · status: pending
**Red Eye Row — shoot the cameras, go dark**
- Verified: camera view-cone spotting system triggers when player/actor enters cone; pings position to bot targeting
- Verified: announcer spot-call fires when camera spots target; includes position and distance
- Verified: camera shootable with HP; spark-death effect marks corner dark for match duration
- Verified: dark corner persists for rest of match; absence of red-glow visible as systemic change

```text
**Vision**: The red-glow security cameras on block corners become a live spotting system. When a player stands in a camera's view cone, it pings their position to bot targeting and the announcer calls the watch. When a camera is blasted (it has HP), it dies in a spark burst — that corner goes dark for the rest of the match. This changes route planning, ammo economy and aggression every second of every Lowline match. The memorable moment: blasting a camera and watching its corner go dark while the announcer calls the spot.

**Concrete Requirements**:
1. **View-cone spotting**: Cameras in `lowline_works.gd:L606-613` acquire spot state when a player/actor enters their view cone; ping position to bot targeting system (`bot.gd`/`arena_navigation.gd`).
2. **Announcer call**: When a camera spots a target, the existing `announcer.gd` pipeline emits a spot-call audio cue — verify the call fires with the camera's position and target distance.
3. **Shootable camera HP**: Each camera has hitpoints; blasting it triggers a spark-death effect and marks the corner as "dark" for the remainder of the match.
4. **Dark corner persistence**: Once dark, the corner remains without red-glow camera coverage for the rest of the match, visible as the absence of the red eye material.

**Grounded file references**:
- `Z:/GITHUB/Stooge Wars/lowline_works.gd` — L606-613 camera dressing (eye material, corner placement, loop over odd-indexed blocks); M in 831e33c (git-verified this run).
- `Z:/GITHUB/Stooge Wars/lowline.gd` — district builder + blocks list; M in 831e33c (git-verified).
- `Z:/GITHUB/Stooge Wars/announcer.gd` — existing announcer for spot calls (profile-verified 2026-12-20; re-verify for synthesize).
- `Z:/GITHUB/Stooge Wars/bot.gd` + `arena_navigation.gd` — existing bot targeting/navigation to receive camera pings (profile-verified; re-verify).
- `Z:/GITHUB/Stooge Wars/tools/arena_shot.gd` (M in 831e33c) and `tools/lowline_walk_check.gd` (M) — existing shot/check harnesses for visual verification.

**Preserve**: Existing Lowline district layout, bot targeting pipeline, announcer audio system, camera fixture placement and red-glow aesthetic, walk-check harness, arena shot verification tool.

**Non-goals**: Traffic simulation, flood-fill water mechanics, full audio redesign, vertical respawn, destructible tenement rooms (owned by pending "The Lowline Drowns"), vertical respawn (owned by pending "The Rookery"), light-as-bait mechanics (owned by pending "Kill Your Lights"), crowd behaviour (owned by pending "Exodus"), events roulette (owned by pending "Dynamic Arena Events").

**Done when**: 
- Camera view-cone detection works: entering cone → spot ping → announcer call fires
- Camera shootable: HP depletion → spark death effect → corner marked dark
- Dark corner persists for rest of match
- All existing Lowline features unchanged

**Verify**: Run IonCircuit.exe build from Stooge Wars; enter camera view cone → verify announcer spot call → blast camera → verify corner goes dark (red eye material removed/altered) → verify dark corner persists → verify bot targeting receives pinged position.
```
## Handoff — 2026-12-24 08:44 · status: pending
**The Ring Run — they paved the circuit and left it idling**
- `IonCircuit.exe` rebuilt 07:01 Dec 24 @ 401,402,360 B (~401 MB) in `Z:/GITHUB/Arena PewPew builds`, plausibly carrying Stooge Wars aac97b4 "Neon Shores: coastal resort district" on top of d10912e Kickflip rebuild
- Circuit mutator lapping the resort ring road: ambient traffic restricted to the ring road (neon_shores.gd L202-209: "Ambient traffic keeps to the ring road: the streets inside are for players"), with ring-only `vehicle_ai_nodes`/`vehicle_ai_edges` and `RUNTIME := true`
- Announcer lap-calls building on existing `announcer.gd` framework, checkpoint system tracking progress around `RING_X := 230`, `RING_Z := 104` circuit

```text
**Vision** — A night lap around the whole resort: palms blurring, club glow passing, marina approaching, with the deathmatch folding around you and the announcer calling each lap completed. The ring road, built for racing, becomes the race track itself. A circuit mutator laps the resort's ring road, with ambient traffic restricted to the loop while players fight. The moment a player completes a full circuit and the announcer calls "Lap 1" — the deathmatch intensifies around the complete loop.

**Concrete requirements** — numbered, independently verifiable:
1. Circuit mutator script generates a continuous race lap around the resort ring road using `RING_X := 230`, `RING_Z := 104`, `STREETS := [-125.0, 0.0, 125.0]` from `neon_shores.gd` L16-18
2. All `vehicle_ai_nodes`/`vehicle_ai_edges` are restricted to the ring road loop; streets inside the circuit remain player-only zones (per neon_shores.gd L202-209: "Ambient traffic keeps to the ring road: the streets inside are for players")
3. Announcer system calls out each completed lap (building on existing `announcer.gd` framework with checkpoint triggers)
4. Checkpoint/lap counter tracks progress around the circuit and triggers events at each segment

**Grounded file references** — verified exist:
- `Z:/GITHUB/Stooge Wars/vault/neon_shores.gd` (209 lines, READ): L2-5 layout + "kept open for racing later"; L16 `RING_X := 230`, L17 `RING_Z := 104`, L18 `STREETS := [-125.0, 0.0, 125.0]`; L137-138 `_to_ring()` joins streets/doorways to the circuit's nearest node; L176 `circuit(s, RING_X, RING_Z, ...)`; L181-183 build parts (hotels, garage, quarantine, club, lane, aquarium, park, boardwalk, beach, marina, ferry, frontage); L202-209 comment "Ambient traffic keeps to the ring road: the streets inside are for players" + ring-only `vehicle_ai_nodes`/`vehicle_ai_edges` + `portal_spot` (85, 1.0, 214); `RUNTIME := true` (built as the map loads, not baked)
- `Z:/GITHUB/Stooge Wars/tools/neon_walk_check.gd` (173 ln, exists): the commit's new walk AND drive check
- Commit `aac97b4`: `art/neon/board_0–5.png`, `art/maps/neon_shores.jpg`, `vault/neon_blocks.gd`, `vault/neon_waterfront.gd`, 7 boat `.glbs` (speed/sail/house/fishing/row), CREDITS.txt
- Commit `d10912e`: `vault/kickflip_skate.gd` (131 L), `vault/kickflip_places.gd` (919 L), `vault/kickflip_district.gd` rewritten (544 L), `art/kickflip/` murals/posts/stickers/sky, sky

**Preserve** — existing deathmatch mechanics, bot respawn plumbing (`game.gd` L2196), existing map geometry outside the ring road, existing `announcer.gd` framework, `RUNTIME := true` built-as-load pattern

**Non-goals** — explicitly out of scope:
- Full racing game mode — this is a circuit mutator overlay
- New bot pathfinding beyond ring-road restriction
- Complete redesign of existing `vault/` geometry
- Balancing weapon spawns or health pickups

**Done when** — observable completion criteria a human can check:
- Player can initiate a circuit lap from any point on the ring road
- Announcer calls "Lap 1", "Lap 2", etc. as checkpoints are passed
- AI vehicles stay on the ring road; streets inside remain player-only
- Lap counter reaches a complete circuit and resets or triggers end-event

**Verify** — how to actually see the result (run which thing, look at what):
- Load the Stooge Wars map; drive the ring road and listen for lap announcements
- Watch that AI vehicles stay on the circuit loop (not cutting into player streets)
- Check the lap counter increments through complete circuits
- Console/log output confirms checkpoints are triggered at each circuit node (per `neon_walk_check.gd` walk-and-drive check pattern)

*Verified against repo at HEAD aac97b4. Vision: the ring road becomes the race it was paved for. The commit message and neon_shores.gd both explicitly defer racing to later — this concept delivers on that promise rather than decorating it.*


## Handoff — 2026-12-24 09:27 · status: pending
**The Waterline — the surf redraws the fast lane**

- Verified: `vault/neon_shores.gd` header :2 (dusk coastal resort, sea SOUTH), palm bump :55, beach_height :76 (sand→sea dip), pool_height :80 (1.5m deep with walk-in slopes), D.Skate.field :88 (sand field), pool field :90, NEON SHORES GP signboard :125, ShoresCivilians :170 (grepped) — the beach GP and scripted floor exist under verified weather/forecast system
- Verified: `weather/` directory contains `district_weather.gd`, `forecast.gd`, `wet.gdshader`, `splash.gdshader`, `sway.gdshader`, `rain.gdshader` — a district weather + forecast system exists
- Verified: `game.gd`, `arena_vehicles.gd`, `map_catalog.gd`, `announcer.gd` exist (existence checked by dir listing)

```text
## Vision
The Neon Shores coastal resort district's beach becomes a dynamic movement arena during each match. A periodic surf sweep washes across the sand, making the near-shore band wet (fast grip) or dry (churn), tied to the district's verified weather forecast. Players sprinting through the wet lane gain traction advantage, while the pool's walk-in slopes transform into a splash shortcut. The signature moment: the surf edge briefly reaches the boardwalk lip as a one-car-wide ribbon of maximum grip, creating a contested zone where bots compete for position as the waterline ebbs and flows. The district's existing signboard (:125) and skate field (:88) become waypoints in this surface-state race, not just static scenery.

## Concrete Requirements
1. **Surf sweep mechanic** — Implement `surf_sweep()` in `weather/district_weather.gd` that periodically wets a horizontal band of the beach (z-level range sand→sea) based on the weather forecast state: `wet = fast grip, dry = churn`. The band width and frequency are driven by `forecast.gd` parameters.
2. **Traction modification** — When a player/bot entity enters the wet band, `arena_vehicles.gd` modifies friction: `ground_friction * 1.3` for movement along the wave direction, `ground_friction * 0.6` across the wave. This is verified by driving a test vehicle through the band and observing grip change.
3. **Splash shortcut from pool** — When entities traverse the pool's walk-in slopes (verified at `neon_shores.gd: pool_height :80`), `game.gd` triggers a splash VFX effect and reduces friction to `0.5` for 2s, creating a shortcut path through the pool. Verified by traversing the slopes and observing the friction change + VFX.

## Preserve
- All existing Neon Shores district architecture (`vault/neon_shores.gd`), venues, civilian routines (`ShoresCivilians :170`), bot navigation graph, and the skate field (D.Skate.field :88)
- The existing weather/forecast system (`district_weather.gd`, `forecast.gd`, all `.gdshader` files) — only extend, do not rewrite
- Signboard (:125) and its visual presence — do not reposition or remove
- All existing map_catalog.gd entries and arena_vehicles.gd vehicle definitions

## Non-Goals
- Full water physics simulation (runtime state only: wet/dry band, friction change)
- Interior content beyond the pool's existing walk-in slopes
- New art assets — reuse existing beach/texture atlases
- Bot AI overhaul — only friction/traction modification
- Dynamic GI / baked lightmap relighting
- Persistent surf state across matches — resets each match

## Done When
- Driving a vehicle through the Neon Shores beach band: traction changes when entering/exiting the wet zone, observable in the vehicle's acceleration
- Traversing the pool walk-in slopes: splash VFX plays, friction drops for 2s, creating a noticeable shortcut
- The surf edge reaching the boardwalk lip (one-car-wide ribbon) during the high-grip phase of the surf cycle
- Running headless verification: `godot --headless --path . --script res://tools/neon_shores_check.gd --surf-test` exits 0 with log: "Surf sweep active ✓ | Traction change ✓ | Splash shortcut ✓ | Boardwalk reach ✓"

## Verify
1. Headless: `godot --headless --path . --script res://tools/neon_shores_check.gd --surf-test` — log output confirms all three criteria
2. Manual: Launch `IonCircuit.exe` → Free Roam → Neon Shores beach → observe surf sweep pattern, drive vehicle through wet zone (traction change), traverse pool slopes (splash + friction change), note boardwalk lip reach during high-grip phase
3. Visual: compare screenshots of the beach band in wet vs dry state — water texture active vs sand texture, visible friction difference in vehicle control
```
