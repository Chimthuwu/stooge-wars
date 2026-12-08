# To-do

Audited 8 December 2026 against commit `3d5307e`, plus the uncommitted visual pass in the
working tree. Everything below about biomes, platforms, enemies and pickups is about the
**open worlds** (Tower City and Great Tree), not the arena mode. "Found" means read from the
source; "suspected" means it needs a playtest or a profile to confirm.

## Where things are

- Entry: `Main.tscn` -> `game.gd` (arena match, open world, menus, pickups, HUD wiring).
- Arena shooter: `arena_builder.gd`, `deadhall_level.gd`, `bot.gd`, `hud.gd`, `lava.gd`,
  `portals.gd`, `texture_factory.gd`.
- Open worlds, all in `sky/`:
  - `base.gd` - the shared world: streaming chunks, platform pieces, biome rules, air, falling/looping.
  - `tower_city.gd`, `great_tree.gd` - the two worlds' own layouts.
  - `biomes.gd` - biome regions, platform props, colours.
  - `climb.gd` - the way to the moon; `moon.gd` - the moon itself.
  - `air.gd` - sky/fog shaders; `far.gd` - distance silhouettes; `batch.gd` - draw-call batching.
  - `paths.gd` - pathways; `depths.gd` - underground and hell; `space.gd` - planets past the moon.
  - `critters.gd`, `enemy_kinds.gd`, `creature.gd`, `enemy_bar.gd`, `shared.gd` - enemies,
    per-platform monkeys, boss bar, multiplayer sharing.
  - `wonder.gd` (uncommitted) - paint, ghost life, rings, sky events.
- Multiplayer server: `server/worker.js`; publish: `server/publish-web.js`.
- Builds: `Z:\GITHUB\Arena PewPew builds` (`IonCircuit.exe` and `web/`). The desktop shortcut
  runs `IonCircuit.exe`.
- Plans and docs: `PLAN-SKYWORLD.md`, `GAME_DESIGN.md`, `ART_DIRECTION.md`, `README.md`.

## P0 - protect the unfinished visual pass

- **Found:** 890 uncommitted added lines across 10 files, plus untracked `sky/wonder.gd`
  (~1,650 lines of work in total). The `IonCircuit.exe`/web build is from 1:17 PM and matches
  `3d5307e`, so none of it is in what you play.
- **What it is:** arena wall trim and dressing, DEADHALL dressing, impact chips and smoke,
  gun-model detail, pickup art, the wonder layer (paint, ghost life, rings, sky events),
  a grime texture, and warm-up entries.
- **Risk:** never committed, never built, never played. One bad disk event loses it.
- **Next:** commit it (or copy it into the backup folder), run every map, then play it
  before layering anything else on top.

## This pass (OpenCode, 8 December): what is now in the tree

Status words: **implemented** = code written, **source-reviewed** = scripts validate and
the world boots headlessly, **playtest-needed** = not yet played.

- [x] **Biome-wide look** - `sky/biomes.gd` now gives each biome its own sky gradient,
  clouds, haze, ribbons, fog, ambient light, key-light colour/energy, platform tint and
  screen grade. `sky/base.gd:_blend_air()` lerps all of it on landing; the far silhouettes
  are tinted too. Source-reviewed; playtest-needed.
- [x] **Biome welcome pack** - landing in a biome spawns 2-4 of its own creatures (host-only
  in a room, 7 s cooldown). Source-reviewed.
- [x] **Jungle reads as jungle** - 3.5-8 m trees, bigger fronds, and 2-3 monkeys per jungle
  platform instead of one. Source-reviewed; playtest-needed.
- [x] **Weather per biome** - leaves (jungle), confetti (rave), torn shards (glitch) drift
  round the camera (`sky/wonder.gd`). Source-reviewed.
- [x] **Trampoline platforms** - 7% of wide platforms throw you back up (whole-platform
  radius, no HUD spam). Source-reviewed.
- [x] **Trap arenas** - 4% of wide platforms seal with walls when you land, spawn a wave,
  and open with a pickup when it is cleared. Source-reviewed.
- [x] **Scattered open-world loot** - 3% of platforms (capped at 140 per visit) leave a
  health/ammo/weapon pickup where it can be found.
- [x] **More weak enemies early** - rank 0-1 kinds are weighted above fighters at tiers 0-1,
  and swarms are more common there.
- [x] **Existing creatures morph** - landing in a biome also turns up to two nearby ordinary
  creatures into its species, not just spawning new ones.
- [x] **First visual check** - a windowed run captured the same Tower City view in plain,
  jungle, rave and glitch: the sky, fog, light and platform tint all shift per biome.
- [ ] **Not done yet:** the platform geometry/ground skin is not rebuilt; the backdrop
  changes colour but not shape. These are the remaining pieces of the SkyJump3D feel.
- Checkpoint commit `00f2d46` holds the visual pass and the first biome/platform slice.



## P1 - biomes transform the whole world (the next course of action)

### What SkyJump3D does (the reference)

From `Z:\GITHUB\_GAMES\SKYJUMP3D\index.html`:

- `ZONES` (~line 12453): each biome owns its sky gradient (top/mid/bottom), fog colour,
  hemisphere light colour and strength, sun colour and strength, cloud tint, platform plate
  colour, weather, optional lightning, and a sky factor.
- `setZone` (~12736), called when you land: swaps every environment target, the weather, and
  the CSS world classes; `trunkify` turns every building into a giant tree trunk in the Jungle;
  `spawnEvolutionPack` makes the local wildlife mutate into the new biome's species at once.
- `updateEnv` (~12793): lerps sky, fog, lights and clouds every frame. Special skies:
  Psychedelic cycles the whole rainbow, Rave swings hue and flashes on the kick, Jungle
  breathes green. Weather particles wrap around the camera.
- `dressSite` (~15512): every platform is dressed for its biome. Jungle gets trees, hanging
  vines, bushes, glowing flowers, and a troop of 2-5 monkeys.
- `buildBackdrop` (~15900) builds giant per-biome scenery; `zoneGround` (~15954) skins the
  ground; a CSS filter grades the screen.
- `BIOME_ENEMIES` (~12466) plus `spawnEvolutionPack`/`evolveTick` (~2242) keep the biome's
  species arriving.

### What the Godot version does now

- `sky/biomes.gd`: each biome only has `jump`, `gravity`, `fog`, `ambient` (`name` and `rule`
  are no longer read anywhere - the announcements were removed).
- `sky/base.gd:enter()`, on landing: applies movement multipliers and `_apply_rules()`.
- `_blend_air()`: lerps only fog colour, ambient colour/energy, fog density, sky cover, and
  two "trip" colours. The sky gradient, sun, clouds, weather and backdrop do not change.
- `_settle()`: dresses a platform once, when its chunk is first built, from that platform's own
  region. It adds at most **one** monkey (34% of eligible platforms) and small props.

### Findings - why it feels like nothing happens

1. Landing changes a light tint and a jump/gravity multiplier. Nothing structural changes.
2. Platform skins and props are baked at chunk build; landing somewhere else re-skins nothing.
3. One monkey per platform. SkyJump3D puts a troop on every jungle site.
4. Creature species come from where a creature **spawns**; nothing morphs when the active
   biome changes.
5. The far backdrop is biome-blind.
6. Jungle props are small clutter (fronds 0.8-2.4 m, one toadstool, two vines), not trees.
7. There is no weather, no screen grade and no ground skin.
8. The jungle palette in `Biomes.DATA` is dark purple fog plus a purple ambient; the green
   comes mostly from the sky's trip colours. That is why it reads dull rather than vivid.

### Proposed build (small steps, each playable)

1. `sky/biome_look.gd`: a per-biome table (sky top/mid/bottom, fog, sun, cloud, ambient,
   weather, platform tint, screen grade, enemy roster). Start with plain, jungle, rave, glitch.
2. Drive the platform tint from one global shader parameter per biome instead of touching
   thousands of nodes. A landing then costs a parameter change, not a rebuild.
3. In `enter()`: start a transition that (a) lerps sky and environment, (b) retints the far
   silhouettes, (c) swaps the critter roster and spawns one capped biome pack, (d) applies the
   screen grade, (e) starts weather.
4. Creature morph: existing creatures flee/despawn or swap kind and mesh. Reuse the entries
   in `critters.gd`; do not duplicate the AI.
5. Monkey troops: 2-5 per jungle deck, capped per chunk, none near home.
6. Big dressing: 4-9 m trees, hanging vines, flowers and bushes, plus a per-biome backdrop.
7. Spawn from the **active** biome: `enemy_kinds.ZONES` already has per-biome rosters.
8. Acceptance: land on each biome platform and count what changed - sky, fog, lights,
   platforms, creatures, backdrop, grade, weather. It should be obvious within 2 seconds,
   with no announcement text.

## P1 - platform variety

### Trampolines

- **Found:** `sky/base.gd:pad()`/`plate()` exists and throws you 15 m, aimed for the local
  gravity. Placements are rare: Great Tree boughs (6%) and every 11th tip; Tower City 18% of
  ledges, 20% of roofs, the spire playgrounds, and one pathway totem.
- The previous round deliberately toned pads down so the climb to the moon stays a climb.
  Keep that rule: trampolines belong in the open sky, not as a shortcut up the climb.
- **Next:** a real trampoline platform type (spring coils, squash animation, sound), placed
  often on roofs, tree tips and pathways, with fun bounce chains.

### Arena-opening platforms

- **Found:** none. Nothing in `sky/` opens into an arena or spawns a surprise wave.
- **Reference:** SkyJump3D's arenas and guardians (`buildArena`, `spawnGate`, `unlockArena`).
- **Next:** a large platform that seals you in (walls rise), spawns a wave scaled to the
  player, then opens and rewards you. One or two per world region, optional, never on the
  main climb.

## P1 - enemies: more weak ones

- Ranks in `enemy_kinds.gd`: 0 swarmer, 1 fodder, 2 fighter, 3 elite, 4 boss.
- `critters.gd`: 22 alive at most; within 90 m of home only GENTLE non-hostile creatures;
  tiers by distance (0-3); elite chance 0-18%; swarms only when the roll is above 0.88;
  otherwise the usual pool, which mixes ranks 1-2 at equal weight.
- **Finding:** there is no weak *hostile* ladder near the start, and weak kinds are not
  weighted above fighters.
- **Next:** weight by rank in the early tiers (more rank 0/1, fewer rank 2), allow a few small
  hostile ones inside the calm ring, add weak biome-specific kinds, and scale with distance.
  Watch the 22-creature budget.

## P1 - pickups in the open world

- **Found:** pickups do exist:
  - `sky/base.gd:setup()`: 4 at home, 4 on the moon, health/weapons on the climb's rest points.
  - `paths.gd:pickups()`: up to 14 at pathway ends, but only in a 5x3x5 block of cells around
    home (`CELL` is 88x40x88, so roughly +/-176 m).
  - `depths.gd`/`space.gd`: on stations and planets.
  - `game.gd:_with_weapons()`: adds 5 guns for 2 fighters, but `_spare_spots` places them next
    to existing pickups, so they inherit the clustering.
- **Finding:** the problem is distribution, not absence. Everything is at home, the moon, the
  climb and a few stations; nothing is scattered through the open sky, so a weapon is easy to miss.
- **Next:** deterministic pickups per chunk/region with a budget (health, ammo, weapon),
  more along pathways, a visible weapon at every path totem, and keep the 7 s respawn.

## P1 - performance audit

- **Measurement:** there is no perf harness in the repo. The only record is the chat log:
  browser Great Tree 56/67/64 fps after the last pass, desktop 110+. Re-measure before and
  after anything.
- Costs found, ranked by expected size:
  1. Chunk building on the main thread (`base.gd`: 8 chunks a frame, 343 kept). Every move of
     the chunk centre queues 343 chunks: hitches while flying fast. Consider a worker thread,
     or building only what the view needs.
  2. Hundreds of per-platform `Creature` nodes (34% of every deck), each a CharacterBody3D
     with its own `_process`, capped only by a distance early-out. Consider one logic node
     plus a MultiMesh, or a hard cap.
  3. `critters.gd`: up to 22 live creatures with per-frame behaviour, spawning every 0.5 s.
     Profile before changing.
  4. Thousands of StaticBody3D platforms with individual collision shapes. If physics shows
     up in the profile, merge static collision per chunk.
  5. The sky shader: heavy procedural noise, rings and events on one fullscreen draw.
     Measure GPU time.
  6. Small per-frame work: array filters in `wonder.update`, shader parameter sets in
     `_blend_air`, and the layer updates. Dirty-check them.
- **Good already:** MultiMesh batching (`batch.gd`, `wonder.gd`, `far.gd`), shadows off in the
  sky, shared meshes/shapes/materials, and shader warm-up behind the loading screen.
- The uncommitted visual pass also joins old loose trim into fewer draws, but it is unmeasured.

## P2 - general audit and cleanup

- **Docs out of date:**
  - `README.md` still says "Step on a glowing plate and you are carried along its line"
    (the lifts were removed), and "Creatures are not shared between players" (the last
    commit made them shared).
  - `PLAN-SKYWORLD.md` says underground, planets and shared monkeys are not built; they are.
  - `GAME_DESIGN.md` still describes the arena shooter only. The open world has no design doc.
- **Code:**
  - `base.gd:dropping` is set but never read.
  - `biomes.gd` `DATA.name`/`DATA.rule` are no longer read.
  - `Biomes.at()` region size (180x70x180) means biome changes are rare and large; consider it
    when tuning how often the world transforms.
- **Build/publish:** exe and web match `3d5307e` (1:17 PM), not the visual pass. Rebuild after
  committing.
- **Backups:** `Arena PewPew.backup-20261208` is a manual snapshot with before-look files, not
  a git branch. Prefer commits or tags for these checkpoints.
- **Multiplayer:** creatures and bosses are shared now, but damage is still decided by each
  player's client. Fine for friends, not strangers (already noted in the README).
- **Music:** `music/` is not in the repo, so a fresh clone builds silent (already noted).

## Recently done (so it is not redone)

Lifts removed and a real climb to the moon; weapon pickups and the sniper; the new UI and
small platform number; the portal module; more creatures; underground and hell to -1000;
Mars to Osis; the enemy ladder and 8 bosses; a frame-rate pass; shared creatures and bosses
in multiplayer; and the uncommitted visual detail pass.
