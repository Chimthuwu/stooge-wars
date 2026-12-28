> **Historical.** This to-do was written for earlier states of the project (it describes Tower City and Great Tree as two separate worlds, and work states that have since changed). For the current truth see `AGENTS.md`: City to Moon and Journey are one world entered at opposite ends. For the current state read `AGENTS.md`.

# To-do

Audited 8 December 2026 against commits `0aab858` and `e9dd782`, plus the current depth/progression
and biome-readability follow-up. Everything below about biomes, platforms, enemies and pickups is about the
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
  - `wonder.gd` - paint, ghost life, rings, sky events.
- Multiplayer server: `server/worker.js`; publish: `server/publish-web.js`.
- Builds: `Z:\GITHUB\Arena PewPew builds` (`IonCircuit.exe` and `web/`). The desktop shortcut
  runs `IonCircuit.exe`.
- Plans and docs: `PLAN-SKYWORLD.md`, `GAME_DESIGN.md`, `ART_DIRECTION.md`, `README.md`.

## START HERE - owner feedback, 8 December evening

Recorded verbatim in meaning from the owner's playtest. This section overrides older notes below
and any "trippy neon everywhere" wording. Line numbers are from commit `HEAD` at the time of
writing and drift; search for the function names.

**Done and published 8 December:** first pass of items 1, 2, 3 and 10. Not yet playtested.

**Publish routine (owner expects it after every change):** commit and push `main`, then
`bash tools/release.sh "notes"` (it exports, tags and uploads the Windows ZIP). Redeploy `server/`
with `npx wrangler@4 deploy` only if it changed. Test in a window: headless runs hide shader errors.

**Website (stooge-wars.pages.dev, updated 26 December):** the page is `site/`; see
`tools/media/README.md`. After a release: `python tools/media/build.py --only release`, then
`npx wrangler pages deploy site --project-name stooge-wars --branch main`. **Never deploy a web
export or `server/download/` to the `stooge-wars` project: it replaces the website.** The browser
build is retired.

**Browser freezes (flashlight confirmed fixed by owner, 9 December, commit 7b57bfa):** the loading screen now visits every map
(long first load is accepted by the owner). Still stalling in a test: first flashlight use up to
1.9 s (Tower City, Deadhall), first shot in the foundry 0.85 s and Tower City 0.5 s, map switches
0.8-1.6 s (CPU: building the map; spread over frames). The flashlight fix warms variants by
switching it on while looking at each real map (`warm_up.gd:_every_map()`).

**9 December, items 7, 8, 9, 11, 12 and 4 (Codex, which hit its usage limit; finished off by
Claude):** a first version of each is in the code: four marked platform fates including rain and the
jester, gentle creatures turning under glitch, fate hoops, descent tricks and a secret, solid moving
giants, a city railway and varied towers. Codex reported windowed checks of the fates, descent
progression, Hell reset and a two-client exchange; Claude only checked that all seven maps compile
and run. **Not checked by anyone:** browser build, riding the train and giants, combat, balance.
Item 13: first-person weapons and portals done; floating weapon pickups are still the old art.
`[~]` below means first version, needs the owner's playtest.

### 1. [~] Art direction: psychological thriller, colour is earned (first pass in `sky/journey.gd`; awaiting the owner's eye)

Wanted: thriller and sometimes horror, darkness and some gore, a journey. Cartoony only where
context calls for it. Today there is too much neon, saturation and clutter. A new colour means
the player has reached somewhere new; the brightest neon has the most impact, so hold it back.
Never blast the player at the start. Entice them to interact with the world. Performance, draw
distance and environment must all be on point.

Intended journey: drained start (concrete, rust, bark, fog) -> one accent at a time -> one
signature colour per biome -> depths drain to darkness, dread, gore, then fire -> moon and
planets earn the full psychedelia. No strobing scenery.

Worst offender (owner screenshot, Great Tree jungle): giant striped magenta/purple/lime toadstools
and poles on a solid lime floor. Code: `sky/biomes.gd:dress()` (the `acid`, `hot`, `spore`,
`strobe` `Trip.material` calls, the "glowing toadstool" block, `_cap()`, rave beams) and the
biome ground overlay shader at the top of `sky/biomes.gd` (`paint` colours with `EMISSION`).
Tone these down hard: dull natural caps, a faint glow at most, floor mostly bark and moss.

Where:
- Palette sources: `NEON` and `rims` in `sky/base.gd`; `LOOKS` and `FOG` in `sky/air.gd`;
  `sky/biomes.gd` `DATA` (grade, fog, ambient) and its ground shader; `THEMES` in `sky/paths.gd`;
  `ZONES` in `sky/depths.gd`; creature colours in `sky/enemy_kinds.gd`.
- Per-frame blending: `sky/base.gd:_blend_air()` (fog, light, grade, saturation).
- Clutter: `sky/wonder.gd` (`paint`, `dress_chunk`, `_paint_deck`, `_paint_walls`,
  `_play_things`, `_build_weather`, `_sky_event`); `sky/critters.gd:_build_giants()` and motes;
  `sky/trip.gd` (pulsing material).
- Surfaces: `sky/batch.gd:grain()` (weathering on all matte pieces), `sky/far.gd` shader
  (distant stand-ins), `texture_factory.gd`.
- Distance: `sky/paths.gd:_far_view()` (`FAR_ACROSS`, `FAR_UPRIGHT`), `build_far()`/`update_far()`
  in `sky/tower_city.gd` and `sky/great_tree.gd`, cloud sheets `sky/base.gd:_build_sea()` and
  `CLOUD_CODE` in `sky/air.gd`.
- Direction document: `ART_DIRECTION.md` should be rewritten to match this.

**The rule (owner, clarified):** decorations that only add colour or psychedelia are to be
**removed** (the neon toadstools are the example: "get rid of that"). Things with a purpose,
like the hoops, **stay**. For each decoration ask: does it do anything?

### 2. [x] Enemies must not look like decorations (done, uncommitted; needs a fight playtest)

Hard to tell an enemy from a flashing prop. Give threats one visual language used for nothing
else (silhouette, warning-red eyes or core, menacing motion, sound), health shown when aimed at,
friendly creatures clearly different, less cartoony.

Where: `sky/enemy_kinds.gd` (kinds, colours, ranks); `sky/critters.gd` (`skin()`, `shape()`,
`spawn()`, `_hurt()`, `_boss()`); `sky/enemy_bar.gd`; `sky/creature.gd` (monkeys).

### 3. [x] Weapons and power-ups are not findable in the open world (fixed, uncommitted)

Cause: `_place_pickups()` rebuilt the list three frames in and threw away all streamed loot.

Owner found no weapons and almost no power-ups. Find out why before adding more: chunk loot is a
8% roll on eligible decks, capped at 220, in `sky/base.gd` (search `loot_roll`), handed to
`game.gd:take_sky_loot()`; layers add their own through `pickups()` in `sky/paths.gd`,
`sky/depths.gd`, `sky/space.gd`; climb rests in `sky/climb.gd`; pickup visuals and collection in
`game.gd:_update_pickups()`; kinds in `WEAPON_KINDS`, `WEAPON_AMMO` (`game.gd`).
Wanted: weapons within sight of the start and along routes, a beacon readable from far off.

### 4. [~] Things you can fly through that should be solid

9 December: Great Tree roots, forest trunks, hanging vines, lamps and sap pieces have collision. Distant boughs, tips and seed pods follow the low-altitude thinning rule. A windowed physics check hit all 49 root segments and six forest trunks. Moving giants and creature collisions remain open.

"Tree branches" and "really big animal looking things" can be passed through. Anything that
looks solid should be solid.

Where (all visual only, made with `sky/base.gd:decoration()` or a bare mesh, no body):
- Giants: `sky/critters.gd:_build_giants()` / `_giant()` / `_move_giants()` (eye, impossible
  shapes, jellyfish, whales, serpent). Suggest `AnimatableBody3D` so they can be landed on and
  ridden; keep their paths clear of the climb (`sky/climb.gd:near()`).
- Great tree: horizon trees (`sky/great_tree.gd`, the function with the `trees` table),
  `_build_roots()`, hanging vines and veins (search `decoration(`).
- Check far stand-ins are never what you are touching: `sky/far.gd` cut box set by
  `sky/base.gd:_cut_far()`; `sky/paths.gd:_far_view()`.
- Bosses and large creatures pass through rock: `sky/critters.gd:spawn()` sets
  `collision_mask = 0`.
- Keep leaves, mist and particles pass-through.
- Check portals and grapple rules (`portals.gd:_solid()`) still make sense on moving bodies.

### 5. [~] The default rifle is not fun and there is too little to fight

**First pass 8 December, needs the owner's playtest (feel and sound not judged by ear):** new rifle sound,
harder kick and view punch; creatures bleed, flinch, stall and are knocked back; damage to creatures
1 -> 1.25 (under the laser per second). Fire rate and the 34 damage against players and bots unchanged.
Packs of 3 or 5 hold the middles and ends of two routes in three (`critters.gd:_packs()`), strays in the
open sky cut from 22 to 14, at most 32 alive. Held 60 fps solo on the RX 6600 apart from one 47 reading;
web build and a multiplayer room not tested. Caves, moon and space spawn as before.

Make weapon 1 satisfying (it stays infinite ammo; found guns stay stronger) and add enemies,
in groups along routes and landmarks, with quiet stretches so tension can build.

Where:
- Rifle: `game.gd:_fire()` (interval `0.22`), `_trigger_weapon_recoil()`, `_play_cue("rifle")`
  and the sound table above it, `_spawn_tracer_beam()`, `_impact_effect()`,
  `_build_viewmodels()`. It does 1 damage per hit to creatures (`sky/critters.gd:splash()`).
  Hits need stagger, a burst and some gore: `sky/critters.gd:_die()`.
- Numbers: `MOST` (22 alive), `MOST_ELITE`, `CALM` (90 m) and `_populate()` in `sky/critters.gd`;
  zone tables in `sky/enemy_kinds.gd`. Shared in multiplayer by `sky/shared.gd`: the host
  spawns for every player, so watch message size and frame rate.

### 6. [~] The descent: scarce, earned, and sliding into psychosis (high priority)

Core done 8 December (not published, not playtested by hand): one 7 m platform 0 with a thin pale
thread of light above it; eight batches of 10-20 steps (120 in all), each made when you stand on
the last station; loose cavern ledges gone; no footholds in the open sky under 60 m, thinning from
230 m. "Deeper is worse" is still only the existing zones and hanging gore. Still open: the
psychosis ideas (vanishing platforms, reverse and glitch biomes), whether jump gaps and drops
(15-30 m) feel right, station pickups that show before their batch exists, far silhouettes of
removed low tree pieces, and sharing unlocks in a room. The notes below describe the old code.

Owner's complaint: platform 0 is huge and obvious ("oh, is that it?"), and below it there are
hundreds or thousands of platforms, so landing means nothing and you can just free fall.
SkyJump3D did the opposite.

Wanted:
- The bottom platform is **solitary, small and hard to find**: the last hope before you fall past
  it and loop back to the top. Finding it should be a relief.
- Landing on it **creates a few new platforms underneath (about 10-20, never hundreds)**, seen
  appearing, which makes the player think "I guess I'll keep going".
- Each time you land on the current **last** platform, the next batch unlocks. Work your way
  down; no free-falling through the whole descent. A fast-fall treat may come later.
- A story that grows: "from little things, bigger things grow". Each batch deeper is stranger
  and more frightening.
- The game's heart: psychedelia as a dive into **insanity and psychosis**. Neon kaleidoscopes,
  but also darkness, surreal places, colourless places, hallucinations where the player cannot
  trust their eyes (platforms that are not there, things that change when not looked at), and
  biomes with their own broken rules: everything in reverse, a corrupted-computer glitch world.
- Applies to **both open worlds**; the Great Tree's platform 0 is where it was noticed.

Where (`sky/depths.gd` unless said):
- Platform 0 is a ring of `SEGMENTS` slabs round the home column, built in `setup()` with the
  `seal` piece; platform 1 is six slabs above it. Replace with one small platform at a
  hard-to-spot place (keep a faint hint so it is findable).
- The whole route to -1000 is built at once in `_build_route()` and only hidden until `_open()`.
  It needs building (or revealing) **in batches**, each unlocked by landing on the last one
  (see `_arrive()` and `STATIONS`).
- The clutter below: `fill_chunk()` and `_scenery()` scatter cavern ledges and shapes in every
  chunk; `sky/wonder.gd:_dress_depths()` adds more. Cut ledges to nearly none.
- Surface platforms above 0 also thin out toward the bottom: `sky/base.gd:SURFACE_FROM`, the
  worlds' `fill_chunk()` and `sky/paths.gd` (`LOWEST`, `_route()`, `_far_view()`), so that the
  last platform really is alone.
- Fall and loop rules: `sky/layer.gd:fall_loops()/loop_to()`, `depths.gd:floor_y()`.
- Biome rules (reverse, glitch, hallucination): `sky/biomes.gd`, `ZONES` in `depths.gd`,
  `rules()`/`gravity_scale()` in `sky/layer.gd`.
- Multiplayer: unlock state is local to each player today; decide whether a room shares it
  (`sky/shared.gd`, `mp.gd`).

### 7. [~] Cute animals that turn (pairs with items 2 and 6)

Owner's idea: some enemies are really cute little animals. Land on a different biome or platform,
look back, and **the same animals** are zombified, deranged, highly disturbing versions of
themselves. The mood swings into Doom / Silent Hill / Resident Evil, a full psychological
thriller.

Notes for building it:
- Each animal needs two forms that are recognisably the **same creature**: same silhouette,
  markings and place; then torn skin, exposed bone, wrong joints, red eyes, a twisted version
  of its sound, jerky movement. Not a swap to another species.
- The turn should be a shock: the world changes with it (light drains, fog closes, sound drops),
  and ideally you notice it by looking back rather than watching it happen.
- Cute form still counts as an enemy but must read as harmless; the turned form uses the threat
  language of item 2.
- It can reverse on leaving, or not, as part of the story (open question for the owner).

Where: `sky/critters.gd:_morph()` and its caller (today a biome landing swaps nearby creatures
to **another species**; change to "same creature, turned form"); `shape()` and `skin()` in
`sky/critters.gd` (meshes and materials); kinds in `sky/enemy_kinds.gd`; monkeys in
`sky/creature.gd`; world mood in `sky/base.gd:_blend_air()`; sounds in `game.gd:_play_cue()`;
multiplayer sync of the turned state in `sky/shared.gd`.

### 8. [~] The platform you land on decides your fate (core mechanic, ties items 1, 6, 7)

Owner: enemies are **always** there; the **colour of the biome platform your feet land on**
decides what they and the world become. This should make a falling player stop and choose where
to land. It settles the open question in item 7: the form follows the last platform landed on.

Design consequences:
- A platform's colour is **information**, readable from far above while falling. So strong colour
  belongs to platforms that change the world; decorations, trim and props must never compete
  with it (this is another reason for item 1).
- Same colour always means the same fate in every world, so players learn it.
- Offer a real choice: where one fate is in reach, usually another is too, with different risk
  and reward (a dangerous colour has the better loot).
- Keep colour from being the only cue (colour-blind players): a symbol or shape per fate.

Where: biome of a position is `sky/biomes.gd:at()` (regions of 180x70x180 m, so today the
choice hardly exists: fate needs to be **per platform**, not per region); landing and switching
in `sky/base.gd` (search `biome =` and `_blend_air()`); platform building and tint in
`sky/base.gd:block()/disc()` and `Biomes.dress()`; far stand-ins must carry the fate colour
(`sky/far.gd`, `sky/paths.gd:_far_view()`, `build_far()` in both worlds); creatures follow via
`sky/critters.gd:_morph()`; multiplayer: decide whether fate is per player (likely, each sees
their own world) given creatures are shared by `sky/shared.gd`.

### 9. [~] Example fate: the rain biome (first one to build for item 8)

Owner's idea (offered as "one silly idea", so the tone can be playful as well as horrific):
- Landing on a rain platform: the sky clouds over, it starts raining, the ground is slightly
  slippery.
- Enemies become fish swimming through the air.
- A **jester on a unicycle**, one hand holding an umbrella as a parachute, the other holding a
  gun: drifts down shooting at you, and rides on its wheel when it lands on anything.

Where: new fate beside `sky/biomes.gd` `DATA` and `dress()`; slipping already exists for the
frost paths (`sky/paths.gd`, `slide`/`sliding`); rain like the weather in
`sky/wonder.gd:_build_weather()`; sky and light in `sky/base.gd:_blend_air()` and
`sky/air.gd`; sound in `game.gd:_play_cue()`. Jester: a new kind in `sky/enemy_kinds.gd` with
its mesh in `sky/critters.gd:shape()` and a new `act` (glide down, shoot, then roll; it needs
ground collision, see item 4: `spawn()` sets `collision_mask = 0`). Air fish: `deadfish`
already exists and can be the base.

### 10. [x] No narration text in the open worlds (done: `game.gd:_narrate()` is silent; boss bar has no name)

"The Warden Below", "spat on" and the like: remove the running commentary and let the player
interpret what happens. Applies to boss titles (also the name over the health bar; keep the bar),
"IS DOWN", hit words, creature speech lines, "MONKEY!", "WORLD SHIFT", "THE MOON", "AROUND
AGAIN", platform/station names, sky event names, "THROUGH x2". Keep only what the player needs
to act: portal refusals and pickup confirmation (short). Sound and visuals should carry the
rest (the trap warning already beeps and flashes).

Where: all go through `game.gd:_feedback()`; callers are in `sky/base.gd`, `sky/critters.gd`
(including `_say()` and `LINES`), `sky/creature.gd`, `sky/depths.gd`, `sky/space.gd`,
`sky/wonder.gd`, and `sky/shared.gd` (which relays them to other players). Boss name:
`sky/enemy_bar.gd` (`title`).

### 11. [~] Hoops that change the world, and secrets to discover

**Keep the hoops.** The owner likes them: they are not clutter. If the de-clutter pass removed
or dimmed them too far, restore them.

- Flying through a hoop (or a chain of them) should change the environment: weather, light,
  gravity, which creatures appear, platforms that appear. Each hoop colour a consistent effect.
- Secrets for players who notice: e.g. landing **only on even-numbered platforms** for a stretch
  earns a reward or an Easter egg. More of this kind (odd only, never touching a colour,
  counting up/down in order, reaching -666 without damage, ...). Never announced or explained
  in text (item 10): discovery is the point, with a sound or a change in the world as the clue.

Where: hoops are `sky/wonder.gd:_ring_at()`, `_close_rings()`, `_play_things()`, `_build_home()`
and `update()` (fly-through detection; it currently also prints "THROUGH"). World changes via
`sky/base.gd:_blend_air()` and the layer rules. Platform numbers: `sky/base.gd:number()` and
`number_at()`; landings are detected in `sky/base.gd` (`was_on_floor`), a good place for a small
"what have you landed on" history that secrets can read. Rewards: `game.gd:take_sky_loot()`.
Multiplayer: secrets are per player.

### 12. [~] Tower City: buildings all look the same

Liked: the many buildings, the atmosphere, and the **small bridges connecting them**. Problem:
every tower looks identical, so the city feels generic.

Wanted:
- Towers that differ clearly: shapes, setbacks, tapers, broken or half-built ones, different
  facades, window patterns, materials and wear; districts with their own character.
- **Trains or monorails** running between and through buildings, **subways and tunnels**
  through them (rideable and solid, see item 4).
- **Famous landmarks** as call-outs to real places, for players to recognise and find (e.g.
  Sydney Harbour Bridge and Opera House, Eiffel Tower, Big Ben, a leaning tower). Use shapes
  only, no brand names or logos. Land on them; they make good secrets (item 11).
- More of the bridges.

Where (`sky/tower_city.gd`): per-tower shape in `tower()` / `_make_tower()` (extend here:
a style per tower and per district); built in `fill_chunk()`; bridges in `bridge()`,
`_bridge()`; distant versions in `build_far()`, `_far_row()`, which **must match** the near
shapes; `blocked()` must know about new shapes so pathways do not run through them; tall
specials `GIANTS`/`_build_giants()` and `SPIRES`/`_build_spires()` (landmarks fit here).
Surface texture: `sky/batch.gd:grain()`, facade/windows in `sky/far.gd`. Trains need moving
`AnimatableBody3D` cars (like the climb's movers in `sky/climb.gd`); keep them clear of the
moon climb (`sky/climb.gd:near()`).

### 13. [~] Weapons less cartoony; colour in gradients, not flat blocks

- All five weapons should look like worn, real hardware: no flat orange side blocks, toy-bright
  brass coil or neon sight blob. Many tones of metal, scratches, edge wear, grime, small dim
  indicators. Same for the portal module on the rifle.
- Portals, and colour in general: **gradients with many shades** drifting into each other
  ("50 shades of"), not one flat colour per thing.

Where: weapon models `game.gd:_build_viewmodels()` and its helpers; textures `texture_factory.gd`;
muzzle/effects `game.gd:_impact_effect()`, `_spawn_tracer_beam()`; portal look `portals.gd`
(`COLORS`, `art()`); gradient use elsewhere `sky/journey.gd`.

### Still unverified from earlier work

- See-through surfaces: one cause fixed in `sky/far.gd`; not confirmed as the owner's bug.
- Laser (key 5), bigger portals, trampolines, trap warnings: not played in multiplayer.
- Open worlds' frame rate while grappling (see the performance audit below).

## P0 - verify the current open-world pass

- Windows and Web release builds were rebuilt from `0aab858`; source and audit notes are pushed
  through `e9dd782`. The browser build is now deployed.
- [x] **Working build link:** (done 8 Dec evening: https://stooge-wars.pages.dev; fixed a load error and the misplaced Black Gate from the new -600 station)
  Original task: export and verify a current working build, publish the Web build with
  Wrangler Pages, and provide the user a link to the live build (plus a downloadable build link if
  available). The existing `Arena PewPew builds/web` export predates the current uncommitted edits.
- **Next:** validate and playtest the platform-0 gate, depth milestones, Hell-lava return, stronger
  biome shifts, guaranteed portal pickup, denser loot and 140 m grapple in both open worlds.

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
- [x] **Scattered open-world loot** - 8% of eligible platforms (capped at 220 per visit) leave a
  health/ammo/weapon pickup where it can be found.
- [x] **Portal module pickup** - guaranteed on each open-world starting platform.
- [x] **More weak enemies early** - rank 0-1 kinds are weighted above fighters at tiers 0-1,
  and swarms are more common there.
- [x] **Existing creatures morph** - landing in a biome also turns up to two nearby ordinary
  creatures into its species, not just spawning new ones.
- [x] **First visual check** - a windowed run captured the same Tower City view in plain,
  jungle, rave and glitch: the sky, fog, light and platform tint all shift per biome.
- [x] **Biome ground geometry and skin** - one batched,
  shader-shaped ground overlay across active decks. Collision remains on original platform bodies.
  GDScript validates; rendered shader and playtest still needed.
- [x] **Biome backdrop shape** - the far shader tapers jungle
  silhouettes and offsets rave/glitch skyline bands. GDScript validates; rendered shader and visual
  review still needed.
- [ ] **Not yet verified:** whether the new surface silhouettes read clearly, avoid z-fighting,
  and look good in both Tower City and Great Tree. Ordinary playtesting remains required.
- The current pass increases palette contrast, accelerates the whole-environment transition and
  marks biome landings with a world-shift cue. Confirm this is unmistakable during ordinary play.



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

### Current state and remaining acceptance

- Landing blends sky gradient, clouds, haze, ribbons, fog, ambient/key light, platform tint,
  screen grade and weather. Jungle dressing, biome welcome packs, nearby creature morphing and
  enemy roster changes are implemented in source.
- The current follow-up adds a render-only biome ground shape on streamed decks and changes the far
  silhouettes by biome. It deliberately keeps platform collision fixed.
- **Still to verify:** all four looks in both worlds, transitions while crossing regions, behavior
  on the moon and after returning from it, no visible gaps/z-fighting, and acceptable chunk cost.
- [ ] **Opaque environment geometry (one cause fixed, needs the user's eye):** the far layer
  (`sky/far.gd`) cut shapes per pixel after the biome had bent them, and drew one side only, so
  stretched jungle/rave/glitch towers poked through real platforms and cut ones showed as
  see-through shells. The cut now follows the unbent shape and both sides draw. The original
  user screenshots were not available, so this is not confirmed to be what was seen. The cloud
  sheets are still translucent on purpose, and fog still pales distant trunks. Windowed shots
  taken in both worlds (no Glitch deck was found near home in Great Tree).
- Acceptance: land in each biome in both Tower City and Great Tree. The sky, ground skin, distant
  silhouette, weather and creatures should make the change obvious within two seconds; check that
  platform collision remains solid and traversal stays readable.

## P1 - platform 0 and depth progression

- The negative descent is sealed until the player lands on the platform-0 ring. Route sections and
  streamed underground chunks stay hidden and non-solid before then; falling below zero without
  opening the seal loops the player back to the upper world.
- Stations mark -50, -100, -200, -400, -600, -666, -800 and -1000. The Psychosis Hollow starts at
  -400, the Black Gate is -666, and Hell starts at -800. Touching Hell lava is lethal and returns
  the player to the world spawn, regardless of reached stations.
- **Still to verify:** land on platform 0 in both worlds, confirm the route appears and its
  collisions activate, test the milestones and -666 atmosphere, then fall into lava after reaching
  a Hell station and confirm the reset goes to the upper world.

## P1 - platform variety

### Trampolines

- **Found:** `sky/base.gd:pad()`/`plate()` exists and throws you 15 m, aimed for local gravity.
  Placement odds were increased: Great Tree boughs 12% and every fifth tip; Tower City ledges
  24% and roofs 25%, plus spire playgrounds and a pathway totem.
- The previous round deliberately toned pads down so the climb to the moon stays a climb.
  Keep that rule: trampolines belong in the open sky, not as a shortcut up the climb.
- [x] **Real trampoline:** every open-sky bounce plate is now a trampoline (coil springs, mat,
  squash, boing). Hits in a row go higher (up to about 12% more speed), and half of the whole-platform
  ones lead to two small ones stepping away. The climb, depths and space keep flat plates, as does
  anything within 28 m across / 32 m up or down of the climb. Measured about 20 m at full chain.
  **Playtest-needed:** feel, sound by ear, how often they appear.

### Arena-opening platforms

- **Found:** `sky/base.gd` now seals selected wide platforms, spawns a three-creature wave, then
  opens and gives a pickup. Generation excludes the home spawn and moon climb; airborne flyovers
  do not arm a trap.
- **Reference:** SkyJump3D's arenas and guardians (`buildArena`, `spawnGate`, `unlockArena`).
- [x] **Fair traps:** red edge strips and posts mark them; landing starts a 1.8 s flashing,
  beeping warning and stepping off calls it off. Wave is 2 + region tier + other players (max 8).
  Walls open if you are no longer inside, or after 45 s (no prize). In a room, a player who does
  not run the creatures gets the pack but no walls. **Playtest-needed:** multiplayer, balance,
  and whether the walls feel right on the very large Great Tree decks.

## P1 - enemies: more weak ones

- Ranks in `enemy_kinds.gd`: 0 swarmer, 1 fodder, 2 fighter, 3 elite, 4 boss.
- Early tiers now weight rank 0-1 enemies more heavily and raise swarm frequency; the alive cap
  remains 22. Biome landings add a capped welcome pack, and nearby ordinary creatures can morph.
- **Still open:** playtest the calm ring, rank progression, swarm readability and encounter load
  in both worlds. Tune after playing the current source.

## P1 - pickups in the open world

- Home, moon/climb stations, depths and planets have placed pickups. `sky/base.gd` now scatters
  deterministic health/ammo/weapon pickups through streamed sky platforms, capped at 220 unique
  positions per world visit; `sky/paths.gd` spreads up to 14 pathway rewards across a wider area.
- The portal module is guaranteed on the starting platform; the platform loot roll increased from
  3% to 8%.
- **Still open:** playtest visibility and item distribution at distance, confirm chunk revisits do
  not duplicate pickups, and tune the cap and respawn behavior.

## P1 - weapons

- [x] **Assault rifle:** added as the LASER (weapon 5, key 5 / wheel): a held cyan beam, 25 damage
  every 0.15 s (about 167 a second), 55 m range; 70 rounds a pickup (max 210, about 10 s each 70)
  in open worlds, unlimited in arenas. Pickups, drops, creatures, monkeys and the multiplayer beam
  are in; bots that pick it up fire fast light bolts, not a beam.
  **Checked:** one scripted windowed run (arena and Tower City). **Playtest-needed:** feel, balance,
  sound by ear, Great Tree, bosses, and a real two-player room (the remote beam was only simulated).

## P1 - performance audit

- **Windowed audit (8 Dec 2026):** source project, Windows desktop, 1280x720, 60 fps cap; each
  sample covered 600 frames. Great Tree idle held 60 fps (18.4 ms mean / 21.1 ms p95 process,
  171 draw calls). Forward+jump+grapple traversal averaged 55.1 fps (50 min), 24.4 ms mean /
  28.0 ms p95 process, 1,204 mean / 1,516 p95 draw calls, and up to 11,036 nodes. The following
  fall window averaged 55.0 fps (48 min), 22.5 ms mean / 29.1 ms p95 process, and 1,407 mean /
  1,727 p95 draw calls; the pause-menu coordinates went from roughly Y=1,468 m to Y=-74 m.
- Tower City idle averaged 51.6 fps (49 min), 21.8 ms mean / 24.5 ms p95 process, 1,613 draw
  calls, and 12,624 nodes. Traversal averaged 43.9 fps (33 min), 28.5 ms mean / 41.3 ms p95
  process, 1,860 mean / 1,929 p95 draw calls, and up to 15,212 nodes. The fall window averaged
  57.2 fps (53 min), 26.0 ms mean / 41.5 ms p95 process, with draw calls varying from 67 to
  1,238 as the streamed view changed. Physics process time stayed below 2.4 ms p95 in both worlds.
- Runtime diagnostics reported no errors. This is a single local windowed run, not a browser or
  exported-build benchmark and not a before/after comparison. Tower City traversal is the clearest
  current bottleneck; profile chunk-build and visible-world changes during fast grappling next.
- **Draw lead:** open-world camera far is now 10,000 m; while falling quickly, chunk streaming
  keeps ten 14 m chunks below the player and raises its build budget from 8 to 16 chunks per
  frame. Surface markings now draw to 1,200 m and platform numbers to 600 m. The edited GDScripts
  validate; this is unprofiled, so confirm visibility and measure the added chunk load before
  tuning these limits further.
- Costs found, ranked by expected size:
  1. Chunk building on the main thread (`base.gd`: 8 chunks a frame, 343 kept). Every move of
     the chunk centre queues 343 chunks: hitches while flying fast. Consider a worker thread,
     or building only what the view needs.
  2. Per-platform `Creature` CharacterBody3D nodes, each with its own `_process`. Ordinary
     eligible decks have a 34% spawn roll; jungle decks try 2-3 monkeys at 55% each. Profile
     active chunks before considering a hard cap or a shared logic node.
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
- Checkpoint `00f2d46` joins old loose trim into fewer draws, but the cost has not been measured.

## P2 - general audit and cleanup

- **Docs:** `README.md` and `PLAN-SKYWORLD.md` describe the current open-world and multiplayer
  state in commit `0aab858`. `GAME_DESIGN.md` remains arena-focused; an open-world
  design guide could be useful, but is not required for the current biome work.
- **Code:**
  - `base.gd:dropping` is set but never read.
  - `biomes.gd` `DATA.name`/`DATA.rule` are no longer read.
  - `Biomes.at()` region size (180x70x180) means biome changes are rare and large; consider it
    when tuning how often the world transforms.
- **Build/publish:** Windows Desktop and Web release exports were rebuilt from `0aab858` on
  8 Dec 2026. The Windows artifact is `Arena PewPew builds/IonCircuit.exe`; the Web artifact is
  `Arena PewPew builds/web/`. The source commit is pushed; the Web build was not deployed.
- **Backups:** `Arena PewPew.backup-20261208` is a manual snapshot with before-look files, not
  a git branch. Prefer commits or tags for these checkpoints.
- **Multiplayer:** creatures and bosses are shared now, but damage is still decided by each
  player's client. Fine for friends, not strangers (already noted in the README).
- **Music:** `music/` is not in the repo, so a fresh clone builds silent (already noted).

## UT arena recreations (Facing Worlds, Deck 16, Phobos)

Full write-up in `UT_MAPS.md`. Arenas 7, 8 and 9, built in `ut_levels.gd`.

- [x] Recreate Facing Worlds: two towers, mid bridge, low causeway, 20 m balcony + gallery, top
      decks, 12 weapon spots, 2 pads, void death. Bots reach every level.
- [x] Recreate Deck 16: sump hall, catwalk ring at 6.5, central bridge, gantry at 13.6, control
      pod and server room, sump hazard.
- [x] Recreate Phobos: reactor well, 8 m catwalk ring, cupola/pod modules with undercrofts, cryo
      and machine bays, spire to the roof oculus, well hazard.
- [x] Integration: `game.gd` dispatch + spawn branches, `menu.gd` entries, `SKY` 7->10,
      `LAST_ARENA` 8->11, `lava.gd` hazards. Multiplayer needs no change (server stores the index).
- [x] Harnesses: `tools/ut_check.gd` (geometry + nav validator, incl. nav-graph BFS),
      `tools/ut_play.gd` (4-bot match), `tools/ut_shot.gd` (screenshots).
- [x] Fixes found by testing: sealed Phobos side rooms, corner wedges cutting the catwalk,
      balcony/gallery rail blocking the seam, missing ramp nodes on Deck and Facing Worlds,
      well depth cue, bot.gd 5-entry weapon tables overflow (game has 10 kinds).
- [ ] Facing Worlds: a bot sometimes parks on the balcony for ~30 s (route mode direct, graph
      connected, nothing blocking). Investigate if it shows up in real matches.
- [ ] Not built: Liandri, Curse, Tempest. Drop-in: add a `build_*` to `ut_levels.gd`, a menu
      entry, bump `SKY` and `LAST_ARENA`.

## Arena ramp standards and the recovery PR (15 December)

- [x] **Ramp standard landed on a branch:** `ArenaBuilder.RAMP_MAX_DEGREES` 25, comfort 18,
      `ramp_degrees()`, `APRON` 0.8 burying a ramp's foot under the floor, `RAMP_MIN_WIDTH` 4.0,
      and the `add_stairs` tilt taken from the direction of travel. Recovered from the uncommitted
      `city-recovery` work onto `fix/arena-recovery` (commit `a4f1632`, PR #6, **not merged**).
- [x] **`tools/ramp_check.gd`:** walks every registered ramp and stair flight in all five arenas
      (32) with the real controller, up and back down, no jumping.
- [x] **`tools/arena_play.gd`** now stands the bot on the map's first spawn, not a random corner.
- [x] **`psychosis_basin.gd`** Basin rework (`cdab1dd`).
- [x] **`AGENTS.md`** documents the ramp standard and the `tools/ramp_check.gd` row.

### Open: SALVAGE YARD's ramp chain (the other agent's `extra_levels.gd`)

`extra_levels.gd` is the other agent's file and is deliberately **not** in PR #6. On `origin/main`
it carries the 26.6-degree Helix stairs and the 26.6/28.2-degree Yard `FloatRamp`s, which the new
`ramp_check` reports for the first time. The other agent's uncommitted copy already fixes them
(Helix `ring_y` 5.0 -> 6.0 makes the stairs 21.8 degrees; the Yard flights are re-laid out to
18.1/15.5/14.7/20.2/24.4 degrees with 6 m-wide ramps and landings moved clear of the deck
underside). Measured on that copy **with** PR #6's `arena_builder.gd`:
`ramp_check` **117/0** and `arena_play` **20/0** - every flight walks and every map passes.

- [ ] **Merge order matters:** PR #6 (the standard and the measuring tool) first, then the
      `extra_levels.gd` fix that clears what it reports. Do not merge `extra_levels.gd` first.

### Measured, for the record

| Tree | `ramp_check` | `arena_play` |
|---|---|---|
| `origin/main` (no `ramp_check` yet) | n/a | 18 passed / 2 failed (Basin) |
| PR #6 alone | 65 / 9 | 19 / 1 (Yard deck climb) |
| PR #6 + the other agent's `extra_levels.gd` | **117 / 0** | **20 / 0** |

## Recently done (so it is not redone)

Lifts removed and a real climb to the moon; weapon pickups and the sniper; the new UI and
small platform number; the portal module; more creatures; underground and hell to -1000;
Mars to Osis; the enemy ladder and 8 bosses; a frame-rate pass; shared creatures and bosses
in multiplayer; checkpointed arena/world visuals; and the uncommitted biome ground/backdrop follow-up.

## Owner feedback pass, 28 December (the Gemini export: Zombie-Hogpocalypse-Redesign)

From the owner's playtest, recorded in `C:\Users\Serge\Desktop\Zombie-Hogpocalypse-Redesign-Google-Gemini.md`
with three evidence screenshots. What was done this pass, all checked headless (surface_check 163,
invasion_check 22, gore_check 13, hog_check 30, menu_check 142, stampede_check 17, pickup_check 40,
first_play_check 20 - all passing):

- **Invasion gore.** `_gore()` in `invasion_alien.gd` only let hogs bleed - the hog_ prefix gate is
  gone, so every alien bleeds, spurts, drips and leaves a pool now (the owner's ask overrides the
  old "aliens do not bleed" idea).
- **The green crap (invasion).** The Invasion's surface variant painted glowing green veins over
  every material (`alien` uniform in surface.gdshader) plus glossy green ALIEN residue decals. The
  owner hated it ("what the fuck is that"). Removed entirely: the shader uniform and vein block, the
  alien wiring in `surface.gd`, the invasion decal layer in `decals.gd`, and the alien assertions in
  `tools/surface_check.gd`. The zombie decay variant is untouched.
- **Grapple hard-locked in invasion.** `_grapple_switched()` excluded invasion, which forced grapple
  permanently on with no toggle. Now a solo invasion follows the switch, and the invasion page has
  GRAPPLE and DIFFICULTY rows (`game.settings.invasion_difficulty`, saved; `_start_invasion` applies
  it). Rooms and zombie mode keep the map's own, as before.
- **Roof ledge-spill.** An enemy wedged above its prey (rooftop rail between) hops twice, then
  vaults over the edge towards the player and takes the fall: new `_fall_hurt()` in
  `invasion_alien.gd`, scaled down for heavy/tall kinds (brutes shrug, spiders splat).
- **No more conga line.** Each alien now has its own `flank` side-bias (bearing off the direct line,
  easing back within ~14 m of striking range) and a per-alien pace jitter (0.9-1.1x), so packs fan
  out instead of queueing single-file behind one another.
- **Pickup tags shrunk forever after a Bayou hunt.** `set_hunt(false)` restored the shifted labels,
  but `_update_pickups` bobbled them straight back from an origin captured mid-hunt. Labels are no
  longer spun or bobbed (they are read, not admired), so the restore sticks. Found by the new
  stampede_check's "pickup size, position and colour restored" failing.

**Not a bug (checked, leave alone):** "the lights come on when the wave starts" is Fogbound's own
ferry-terminal lamp cycle - lamps flip warm every 30 s (`vault/fogbound_live.gd`, `int(t/30.0)%2`),
and shadow fog blooms the halos so the flip is loud. It coincides with wave timing by chance. The
owner thought it was "kind of cool"; no change made.

**Next: the big merge (multi-session, the owner's explicit direction).** One world named
**Zombie Hogpocalypse** replacing the separate Hogpocalypse (Bayou) and Zombie Apocalypse modes:
- Fogbound as the small suburban base town inside a larger world.
- A "mainish city" zone between Fogbound and the swamplands.
- Bayou Butchery relocated far out in the swamplands as the deep-end destination.
- Zombie variety from the owner's notes: mostly docile shamblers at several speeds, but occasionally
  one fast "kid" zombie inside a group, or a huge buff mini-boss about twice player height (the
  invasion's sprinter/brute roster and HogFolk variants are the material to build from).
- Enemies must stay unpredictable in the merged mode: keep the flanking/pacing spread, extend it to
  the zombie director.

## Merge kickoff, 28 December (later the same day): the world exists, the modes are one entry

- **The merged world is built: `vault/hogpocalypse.gd` (RUNTIME, map 19 "ZOMBIE HOGPOCALYPSE").**
  Fogbound is the base town (its own builder runs whole, lamp life and all); south of town the highway
  runs out past a gas stop and a creek culvert into a three-avenue downtown; past the city a levee
  causeway crosses open swamp water; at the far end sits Bayou Butchery - barn, pens, fryer shack with
  its LAST POOPIES STANDING sign, the pits behind. One connected nav graph over all of it (58 nodes).
  `hogpocalypse_live.gd` keeps the town's ferry/lamps and adds failing city signs, fires and causeway
  mist. Dressing stats on the world: 21 wrecks, 10 barricades, 17 fires, 295 blood decals.
- **Menu: one mode.** The swarms page's ZOMBIE APOCALYPSE and HOGPOCALYPSE NOW! are gone; one entry
  ZOMBIE HOGPOCALYPSE remains (solo opens the outbreak page on the world; online opens the zombie room
  list as before). The zombie page's map row still offers the other outbreak maps; the world is the
  default. MapCatalog VERSION 16 to 17, legacy v16 migrate added, arena 19 inserted, open worlds moved.
- **The owner's rare zombies are in: `kid` and `giant`.** In every outbreak wave a shambler has a 3%
  chance to actually be a kid (small, 5.2-6.0 m/s, 35 hp - it breaks from a group and runs at you);
  from wave 3 something enormous can stalk in instead, capped per wave (1, later 2). The giant is near
  twice your height (brute model at ~1.9x), 800 hp, 60-damage shove, barely staggers, cannot be
  flattened by vehicles, deep voice. Kind table notes: `height` is the model's own height (the hull is
  height x scale - the giant taught us that the hard way: a 7.4 m capsule does not walk).
- **Checks:** zombie_maps_check 166/166 (the world: outbreak starts, 37 entries, spawn ring on 4
  sides, every zombie on reachable ground, fully dressed), menu_check 143/143, vault_check green.
- **Next session - hogs in the outbreak (the mode's namesake):** the world and the entry exist; what
  is missing is the herd. HogFolk (swarm/hog_folk.gd) plugs into the invasion director's actor
  pipeline (`roster.wave(n,count)`, InvasionAlien actors, its own death/loot paths) and does NOT yet
  plug into zombie_director's zombie_actor pipeline. Plan: host the hog wave inside the zombie
  outbreak - every third wave or a "the herd is coming" call brings HogFolk stampedes across the
  world (town streets, the causeway), keep hog charges from the existing uncommitted stampede work.
  Also worth doing then: the butchery barn's interior hooks (a chest/freezer errand), and the zombie
  variant pacing (kid/giant) respected by the flanking spread added to invasion_alien.gd.

## Performance audit, 28 December (perf-audit.md)

- Full audit written to perf-audit.md - measured, not guessed: windowed 720p
  horde numbers on the three outbreak maps, plus city/menu/flashlight/surface
  harness runs and an ad-hoc dressing isolation.
- Headlines: the merged world is the cheapest outbreak map in a horde (57 fps,
  950 draws); Vice District is the pig (19 fps, 2372 draws empty, draw-bound).
- Ranked fixes: (1) merge/cull Vice's statics, (2) cap the dressing spread
  multiplier + round-robin its per-frame lamp/label flicker (dressing was half
  the frame on the big world, measured), (3) root-cause the ~2x per-actor cost
  on the merged world with a real profiler session, (4) spread wave-transition
  mood-flip side effects over 2-3 frames, (5) cache try_climb's sphere shape,
  (6) de-hitch the flashlight toggle, (7) trim the 9.6 s menu boot.
- Methodology lesson recorded: headless frame times serialise rendering and
  read 2-6x worse than windowed play - headless is for pass/fail checks only.

## Perf fixes landed, 28 December (findings 2 and 5 from the audit)

- dressing._process was measured at 0.281 ms/call headless bench; its three
  per-frame loops (map lamps, labels, flicker lamps) now round-robin a few
  steps per frame like the burner loop already did, and label brightness is
  quantised to a tenth so the mesh-rebuild dedupe actually bites. Bench after:
  0.062 ms/call - a 4.5x cut on the node the audit found at half the frame.
- The dressing spread multiplier is capped at 2.0 (was 4.0) so future giant
  worlds cannot dress themselves into a slideshow.
- try_climb's SphereShape3D is now shared per radius (static cache) instead of
  minted per wedged actor per probe.
- Checks: zombie_maps_check 166/166, vault_check failed=0.
- Measurement honesty: windowed single-run horde frames swing 34-57 fps on
  identical setups (event spikes land in the window); the clean evidence is the
  same-script A/B bench and the steady "no dressing" floor at 7.0-7.4 ms.
- Next: finding 1, Vice District's statics merge (draw-call bound, 2372 draws
  empty, 19 fps horde).

## Perf round two, 28 December: one fix landed, one fix measured dead

- LANDED: the fryer-shack loot bug arena_check caught - the health pickup at
  (-56, 0.8, -460) and the spot at (-57, 0.8, -462) were placed INSIDE the
  solid fryer shack block from the merge session. Moved outside its south door;
  arena_check 396/396 (the previously failing check now passes).
- MEASURED DEAD (do not re-try blind): extending join_static. Two attempts, both
  made Vice dramatically worse:
  - Batching meshes by their own surface material (no override): Vice horde
    draws 1,709 -> 10,539. Kit pieces carry unique per-piece materials, so this
    made one full-map batch per piece - and a full-map AABB is never frustum
    culled, where the individual pieces were.
  - Carrying vertex colour in the join (to move Undercity before it): same
    explosion, 10,539 draws - same mechanism, the kit's per-piece materials and
    prop records.
  Both reverted; baseline re-verified (horde 20 fps, 1,370 draws, tunnel shot
  pixel-identical). LESSON: joining more geometry only wins when materials are
  shared; the win must beat the loss of per-piece frustum culling. Any future
  Vice draw work should target the Label3D signage population (2,472 of them)
  or reduce unique kit materials - not the join.
- Note: single windowed runs swing hugely (the same setup measured 34-57 fps on
  the merged world); always A/B with the same harness and treat single windows
  as noise until repeated.
