# Game design

What this game is meant to be. Written from the approved plan. Edit it freely: once you do, Volley OS leaves it alone. Your newer notes in Volley OS override it.

## The request, in the user's own words
> The screen is still a red-black gradient with a bright horizon band and no arena geometry. Trace the camera, WorldEnvironment, sky, fog, near/far clip planes and spawn position in game.gd and arena_builder.gd, then fix whatever source-identifiable cause hides the arena.
> The view looks like a dark procedural sky with a red horizon, which suggests fog or the sky is covering everything. Check the Environment setup for fog density, background mode, tonemap and exposure, and set values so the floor and walls clearly show. Do an audit of the entire code. 
> 
> 
> ---------------- ------ 
> 
> We need to start to build levels that resemble Quake and UT. 
> The textures , the level design and the gameplay must have the classic boomer shooter vibe to it.. It might even be worthwhile to build some enemies and some single player maps , because why not.  Design enemies. Design how our bullets look when our gun fires.
> 
> ## Expanded brief, agreed by the writer and reviewer
> Build a complete first version now. Anything marked as later can wait for a later round.
> 
> I'm working on a Godot arena shooter (project folder: Arena PewPew). Right now the game is broken. The screen is a red-black gradient with a bright red horizon band and no arena geometry at all (see the attached screenshot, `_attached/media/image-8c18.png`). The HUD works. It shows health 100, a rifle with 40 ammo, a score of "YOU 0 — 4 RIVAL", an "ELIMINATED — RESPAWNED" message and a crosshair. The 3D world is invisible. Please do this in two parts: first fix the visibility bug and audit the code, then start building the classic boomer-shooter content.
> 
> **Existing features to preserve.** The project already has multiple arenas, a rival opponent, and established movement and weapon controls, including the grapple and weapon switching (1/2/3 for rifle, launcher, flak). Everything new, both the level and the gameplay changes, must integrate with these and keep them working. Only change or replace an existing feature if it is necessary, and tell me what you changed and why. Read the project first so you build on what is there instead of duplicating it.
> 
> **Part 1: Fix the invisible arena and audit the whole codebase**
> 
> 1. Trace the whole rendering path in `game.gd` and `arena_builder.gd`, and anywhere else it touches. That means the camera (current camera, position, rotation, FOV, near/far clip planes), the WorldEnvironment and Environment resource, the sky, fog, and the spawn position. Find the source-identifiable cause of the arena being hidden and fix it.
> 2. The view looks like a dark procedural sky with a red horizon. My suspicion is that fog or the sky is covering everything. Check the Environment setup for fog density and colour, background mode, sky material, tonemap mode, exposure and ambient light, and set values so the floor and walls clearly show. Also check for other likely causes. Examples are the spawn point being outside or under the geometry, the camera facing the wrong way, geometry that is never added to the tree, wrong collision or mesh sizes, missing materials or lights, and a far clip plane that is too short.
> 3. **Audit the entire codebase**, not just the files above. Look for bugs, null references, bad node paths, signal wiring mistakes, and respawn or score logic problems. The "ELIMINATED — RESPAWNED" message already shows while the score is "YOU 0 — 4 RIVAL", so check that the respawn, score and spawn flow is correct. Fix what you can verify from the source. List anything you only suspect separately.
> 4. Preserve working Godot settings, resource conventions and `project.godot`. If a source-verified fix needs a change there (for example the rendering or input settings), make it and explain what you changed and why. Do not rewrite things that work.
> 
> **Part 2: Quake / Unreal Tournament boomer-shooter content**
> 
> I want to start building levels that resemble Quake and UT. The textures, level design and gameplay must all have that classic boomer-shooter vibe. Designing enemies and designing how our bullets look are part of this request. Everything below is a proposal in that direction. Use your judgment, keep the spirit, and tell me where you deviate.
> 
> **Enemy designs: do this now.** Before or alongside the build, write up a short enemy roster as a design document (a markdown file in the project, plus a summary in your report). Suggested roles are a hitscan grunt, a fast melee charger, a rocket or projectile thrower, and a heavy or boss type. For each, give a distinct silhouette and colour palette, health, speed, damage, attack behaviour, the states it uses (patrol, notice, chase, attack, pain, die), and a sound cue per state. Say which ones fit the existing rival and arenas. Only the grunt gets built in the first playable. Building the rest is optional and comes after I confirm.
> 
> **Build order.** Steps 1 to 4 are the first playable version. Steps 5 and 6 are optional and come after, if I confirm.
> 
> 1. **A Quake/UT-style level.** Blocky, brush-like architecture. Ideas: several rooms joined by corridors, vertical play (ledges, ramps, stairs, jump pads, pits), a hazard such as lava or slime, a few secrets, and dim moody lighting with a few coloured light sources. Build it through `arena_builder.gd`, or a clean split of it, so more levels are easy to add later alongside the existing arenas. Place spawn points, weapon and health pickups and any hazards on purpose.
> 2. **Textures and materials.** Chunky, low-res, nearest-neighbour filtered textures that look like early-era id/Epic tech. Think rusty metal, stone and brick, tech panels, dark wood and crates, and glowing lava, in muted brown, grey and green palettes with saturated accent colours. Procedural generation in code is my preferred way to avoid outside art dependencies, but another approach is fine if you explain it. Add a trim or border on walls and floors so they read clearly.
> 3. **Gameplay feel.** Fast movement with air con

## Player fantasy
A fast, dirty, 1996-style arena shooter. You rocket-jump and grapple through brown-and-green brush architecture, in dim light, against a rival and grunts.

## Pillars and intended feelings
- The world is always readable: floors, walls and trim show clearly.
- Movement is fast and keeps its momentum.
- Weapons are loud, punchy and visible.
- The look is chunky pixel textures and dark rooms with saturated coloured lights.

## Genre
First-person boomer shooter and arena deathmatch, built on the existing Godot 4 project (Arena PewPew / Ion Circuit).

## Camera and view
First-person Camera3D at eye height on the player CharacterBody3D, with the existing roll and dodge tilt, plus new recoil and shake in later milestones.

## Core loop and verbs
Spawn, grab weapons and pickups, fight the rival (and later grunts), frag, die, respawn. The match ends at the existing target frag count.

## Controls
Existing controls are kept: WASD move, Space jump (coyote window and one air jump), double-tap A/D dodge, Q grapple, mouse look, LMB fire, RMB launcher quick-swap, 1/2/3 rifle/launcher/flak, E launcher, Esc pause, +/- HUD detail. Later, only movement tuning values change for air control.

## The first 60 seconds
The title overlay lets the player pick an arena and start. The player spawns on solid ground facing open floor with the HUD visible. Notices teach pads and pickups.

## Challenge, failure and recovery
The rival bot, later grunts, contested pickups, lava and void pits.

## Winning, losing, pause and restart
Win by reaching the target frags; lose when the rival gets there first. Esc or focus loss pauses. The result overlay restarts or changes arena.

## What makes it this game
- Procedural nearest-filter id-tech-style textures with trim
- Coloured-light dim corridors, lava and secrets
- Tracers, glowing rockets, flak shards and screen shake

## Progression and content
None in the first playable. An optional campaign comes only after the user confirms.

## Audio and feedback
Synthesised placeholders through the existing tone/cue path so they are easy to swap.

## Technical assumptions
Godot 4.x GL Compatibility renderer. Agents cannot run Godot, so all verification is source reading plus manual review. Tuning numbers move together into one module in later milestones.

## Out of scope
- Full enemy roster build (needs user confirmation)
- Campaign maps (needs user confirmation)
- Multiplayer
- Imported art or audio

## Build order
1. Quake-style level and textures: A fifth arena, E1M1 DEADHALL, with brick, stone, rust and tech-panel pixel textures, rooms, corridors, stairs, a lava pit, secrets, coloured lights and deliberately placed spawns and pickups.
2. Punchy movement and weapons: Bunny-hop-friendly air control, armour, recoil and screen shake, and new tracer, rocket, flak, decal and casing visuals with matching synthesised sounds, with numbers in one tuning module.
3. Grunt enemy and roster: A hitscan grunt with patrol, notice, chase, attack, pain and die states fights you in DEADHALL, and ENEMIES.md documents the full roster.

## Known risks
- Nothing can be run or screenshotted by agents, so visual fixes are source-reasoned and need human review
- game.gd is very large; edits must not break grapple, mantle, bot navigation or weapon switching
- Compatibility renderer limits on glow, decals and shadows

## Guesses that nobody has approved as requirements
- The new level is a fifth arena choice, not a replacement
- The old four arenas keep their look and gravity unless the source trace shows a defect
- Armour is a new 0-100 pool that absorbs 2/3 of damage
- The grunt is a low-poly box-built rig
- The roster document is ENEMIES.md at the project root

## Questions still open (with what was assumed)
- Should the old arenas keep their own sky and gravity, with only the new level getting the Quake look? Assumed: Yes. The existing four arenas keep their look unless the trace shows they must change, and the Quake level is a fifth choice.
- Should the grunt be a box-built 3D figure or a billboard sprite? Assumed: A chunky box-built 3D figure matching the rival's rig style.
- May the campaign and the rest of the roster wait until you've played the first level? Assumed: Yes, they wait for your confirmation.

<!-- volley-os:design thread=410007cbbf75 sha=0c86155b50e4abd4 -->
