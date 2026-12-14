# Working on Stooge Wars: current state and rules

This is the source of truth for the current state. Where an older document disagrees, this one wins:

- `PLAN-SKYWORLD.md` and `to-do.md` are largely history.
- `OPEN_WORLD_DESIGN.md` is the owner's direction for the open world.
- `BIOME_TRANSFORMATIONS.md` is the authority on what a biome platform does to the city (Jungle, Psychosis, Hellscape, Rave, Glitch, Rain and the rest): the whole environment, near and far, and the restoration on leaving.
- `JOURNEY-DIRECTION.md` is the owner's intent for Journey's art, tone and platforming (clutter, moving/varied ways up, falling without a checkpoint teleport, the biome ladder). It says what the mode should feel like; this file says what is built.

## Where the work is

- **Branches:** `main` and `city-recovery` are at the same commit. The old hand-built city (`sky/city_moon.gd`) is gone from both.
  - Check `git status` before editing. Never reset, clean, stash or overwrite someone's uncommitted changes.
  - Don't merge, rebase, push to `main`, publish or deploy unless the owner asks.
- **Engine:** Godot 4.7, GDScript, Compatibility renderer. Entry point: `Main.tscn` → `game.gd`.

## The front end (menu)

- **Main menu** (`menu.gd`): SINGLEPLAYER (Journey = Crawling Out of Hell alone; Arena = bots only), MULTIPLAYER (Arena; Co-op; Free Roam), OPTIONS (Sound, Graphics, Controls), EXIT (asks first). The old standalone Open World entry is gone; the city is the Free Roam world.
- **Journey's outdoor air is as deep as its crypt** (`hell_world._blend_air`): a dark violet night, not a black one — ambient 1.3 in `(0.30, 0.30, 0.45)` with heavy dark haze, so the stone's grain, the lamps, the lit edges and the eyes carry the picture. The owner rejected the old open air as washed lavender. The room and the night fade into each other over about a second, key light included; snapping them at a doorway read as a punch of brightness.
- **Journey is deliberately untitled in the game.** The menu and loading page say JOURNEY, with no "Crawling Out of Hell" anywhere a player can see (owner's call: more mysterious). The name survives in code comments and docs only.
- **Starting Journey from the menu:** the city behind the menu is replaced by the new world, and the old one used to get one more frame, saw the player far below it and threw them in from the sky over the fire (a minute-long fall). `_build_arena` now disables the old root before freeing it; `_restore_player_spawn` also resets the sky world's fall height. `menu_check` presses the real button with the city built behind it and fails without the fix.
- **Character** (`fighter.gd`, geometry in `sky/beauty.gd`): the body of bots, other players and the menu preview, saved in `settings.gd` ("look"). Looks never change the hit capsule. Team games override the glow with the team colour; a bot's look comes from its index, so every machine agrees. `tools/fighter_shot.gd` and `tools/beauty_shot.gd` take pictures of them. The first-person view shows no hands or body.
  - **The schema is append-only.** The first seven slots are the original `[body, head, back, suit, trim, glow, figure]`. Slots 7-36 add `species, hair, hair_colour, hair_second, eye_colour, eye_shape, expression, makeup, lip, top, bottom, footwear, legwear, headwear, neckwear, skin, markings, bust, waist, hips, glutes, thighs, height, shoulders, muscle, bounce, ears, tail, horns, whiskers`. Every slot is a small integer into a list in `fighter.gd`; `counts()` is the list of list sizes. A six- or seven-value save, and a client that predates the extras, loads unchanged with the defaults. `clean()` pads and validates anything shorter or out of range.
  - Ten bodies: TROOPER, HEAVY, SCOUT, COVEN COAT, BONES, then the five feminine ones VALKYRIE, AMAZON, SIREN, VENUS and BOMBSHELL. `profile(body, figure)` and `proportions(look)` give the shape (wide, thick, hip, waist, bust, glute, thigh, shoulder, muscle, height); the feminine torso, bust, hips, glutes and limbs are drawn in `sky/beauty.gd` from it, not copied.
  - **Gender first.** The creator opens with FEMALE/MALE. Gender is derived from the body (`is_feminine`, bodies 5-9 are feminine), and switching keeps every cosmetic (`with_gender`).
  - **Ten figures**, the first five the old ones: NATURAL, SLIM, ATHLETIC, CURVY, AMPLE, HOURGLASS, VOLUPTUOUS, DANCER, ABEGAO, BOMBSHELL. Independent TINY..MAX sliders then shape bust, waist, hips, glutes, thighs, height, shoulders and muscle, so the extremes are visibly different (tested on mesh bounds).
  - **Species:** HUMAN, CATGIRL (ears, tail, whiskers, slit pupils), ALIEN (skin colours, horns/antennae, lit veins). Ears, tails and horns can be added to any species.
  - **Hair and face:** 13 styles on a separate hair pivot, hair and highlight colours; eye colour/shape, expression (UwU, wink, smug, heart eyes, cat, grin, seduce and more are real geometry), makeup, lip colour, freckles. Head 13 is the bare FACE; choosing a hairstyle on a hair head moves it there.
  - **Wardrobe:** separate top, bottom, footwear, legwear, head and neck slots, plus wardrobe presets (GLAMOUR, CYBERPUNK, FANTASY, CASUAL, FELINE, LINGERIE, NAKED). BARE top/bottom is the naked option. The feminine body is skin; clothes are separate vertex-coloured geometry.
  - **Secondary motion:** bust, glutes, hair and tail are their own pivots under `Fighter.secondary`, driven by a capped, damped spring from running, jumping, landing and turning. It is simulated locally, scales with the BOUNCE slot (0 is still), settles in about a second, and runs cheaper for distant peers (`detail`). Networking sends the look only, never the motion.
  - **The preview is a showroom:** drag to turn, wheel or buttons to zoom, FRONT/SIDE/REAR, three lighting moods, and a fighter that breathes so the motion can be judged. The arena and multiplayer pages use the same builder and the same selected look.
  - The "s" message sends the old six as `lk`, the figure as `lf` and the extras from slot 7 on as `lx`; `Fighter.from_wire(lk, lf, lx)` reads all three, so an older client still shows the right body and a newer one fills defaults from an older sender.
  - Heads 0-13 (the last five PLAITS, SHORN, MASQUE, VEIL, FACE), backs 0-9, 16 cloth colours, 16 skin tones, 16 hair colours, 12 eye colours, 10 lip colours and 10 glows. New options are only ever appended.
- **Tests:** `tools/menu_check.gd` (the menu and creator wiring), `tools/beauty_check.gd` (schema, migration, wire, gender, species, every body/figure/hair/outfit piece, proportion ranges, nudity, secondary-motion stability, masculine compatibility), both strict and in `run_tests.sh`; `tools/menu_shot.gd`, `tools/fighter_shot.gd` and `tools/beauty_shot.gd` (windowed screenshots).
- **Your fighter on the way in:** the Arena setup page, both multiplayer pages and a joined room show the player's own fighter on the right (`_fighter_panel` in `menu.gd`), off one shared preview builder with the character page, with YOUR FIGHTER, the current body and head, CUSTOMIZE CHARACTER, SURPRISE ME and a line of prompt. `CUSTOMIZE CHARACTER` remembers the page (`creator_from`) and DONE goes back to it, keeping the typed room name, password, map and mode. The main menu's CHARACTER is a second way in. The left column narrows with the window (`_left_width`) so the two never overlap.
- **Co-op is not built.** It is shown, disabled and labelled. Journey has no networking, no shared campaign state and no respawn-on-teammates rule behind it. Don't make the button live until the campaign has them.
- **Multiplayer pages** reuse the existing room/lobby (`mp.gd`): `mp_kind` "arena" or "roam" filters the room list and the map a new room plays. `menu.maps_of()` never offers map 11 (Journey). Free Roam has team or free-for-all and the host's start button; it has **no spawn configuration**.
- **Settings** (`settings.gd`, `user://settings.cfg`): audio buses Master/Music/SFX/Ambient (made by `Settings.ensure_buses`; game effects play on SFX, Hell weather on Ambient), display mode, resolution, v-sync, frame limit, quality preset plus shadows, effects, lighting, textures, MSAA, render scale (all applied in `apply_graphics`), controller sensitivity, deadzone, vibration and joypad bindings in the same InputMap as the keys. The right stick has its own `look_*` actions, read by `game._look_with_stick`. A key conflict asks (swap / unbind / cancel). One settings system, shared by the pause menu.
- **Background:** `menu_flyover.gd` is the real City to Moon from the air in heavy rain. The game builds the city behind the main menu (`menu_city`, off in headless tests), a camera drifts round a closed loop over the core, the player is parked under it so the world streams, and rain, a storm grade and lightning sit on top. The arena setup pages show the chosen arena (it is built when you pick it), not the flyover. The city's own materials are not made wet: no puddles or reflections.
- Tests: `tools/menu_check.gd` (strict, in `run_tests.sh`; saves and restores the settings file); `tools/menu_shot.gd` (windowed screenshots).

## The eye (owner's direction, the whole game)

The watching eye is the game's key image. Outside Journey, `watchers.gd` puts eyes on walls near wherever you are (which wall is fixed per cell and map; no collision) and a large one in the sky, in every arena and the city. The main menu has a large eye that follows the pointer. Give new maps and screens somewhere for it to watch from.

Journey's eyes (`sky/eyes.gd`) set every colour and shape uniform on the material rather than trusting the shader's defaults: a *mounted* eye has its shader swapped in after the material is made, and anything left to a default came back white there, which put a blank white plate over the hooded figures' faces. `journey_check` fails if any of them is left unset again.

## The two modes

### Arena Match

- Ten maps: `arena_builder.gd`, `deadhall_level.gd`, `extra_levels.gd` and `ut_levels.gd`.
- Guns are unlimited. Arenas put out no ammo boxes.
- Keep arena work separate from the open world.
- **The three UT-inspired arenas are original maps.** Don't rebuild them as copies of the Unreal Tournament levels: no copying their floor plans or item tables.

### Open worlds: City to Moon and Crawling Out of Hell (first slice)

**Journey, internally "Crawling Out of Hell"** (`sky/hell_world.gd`, `sky/hell_level.gd`, `sky/hell_campaign.gd`, map index 11): a separate, single-player mode that starts on the -1000 platform with no grapple until landing 17 of the climb.

**Direction (owner, 2026-12-13), which wins over any older Hell wording:**
- Journey is **dark horror psychosis**: hallucinations, witchcraft and ritual imagery, insects. **No hellfire, red or satanic imagery.** No real religious symbols.
- **The watching eye is the key image.** Keep it central in anything new.
- It should be **quite horrific, above all in the early parts**. The player should hallucinate, and the map should change and play tricks on them.
- The insects are what the owner likes best: more of them and creepier behaviour are welcome.
- **Later, not built:** the player goes on up to the moon; once the moon is unlocked, the way back down becomes hell. Don't bring hell imagery into the current chapter. The owner also wants the **cloaked cultists as an enemy** later (intent and constraints in `JOURNEY-DIRECTION.md`); the hooded figures in the visions and tricks stay untouchable, so a fight is a new creature with that silhouette, never the vision with damage turned on.

- **Built, with collision:** the Meat Tunnel (walls, roof, nook), the Ossuary (two upper ledges by hops), the Chainworks (chain to an elite's island, then a chain to the domain), the Drowned Chamber island (a broken stone gate at its far edge: two pillars and a lintel, a wall and a ceiling for the insects), the Guardian's Domain (the Mother of Eyes), a 41-platform spiral that rises when she dies, then **20 landings, 146 m apart, to platform 0**. The spiral's steps are not a staircase: `sky/hell_ascent.gd` sinks some (never above their own top, so the next is always reachable), drifts some in and out, and lets one in every eight go for 30% of a 6.4 s cycle, on a fixed clock and index — the same wave for everyone. Rests and the first four steps stay still. `tools/hell_play.gd` stands still on a step that is gone and waits for the whole spiral before counting collision. Each landing rises when you stand on the one below; a pad throws you to the next. The last landing is a 30 m stone dais over platform 0's own deck.
- **Climb places** (`sky/hell_climb_places.gd`; `HellLevel._stages()` builds one per course landing and adds each landing's undercroft and shaft walkway): the six crossings after landings 2, 5, 8, 11, 14 and 17 are built environments, not bare decks — The Chain Cloister (arcades, high iron threads, a colossal hooded vigil), The Flooded Scriptorium (vaulted bays, book shelves, water), The Brood Vault (a split exoskeleton straddling the routes, silk sacs), The Inverted Choir (staircases on the ceiling), The Vertebral Bridge (sockets, ribs, marrow), The Last Orbit (fractured orbital sockets, the one place whose stone is drawn broken). Each is one masonry mesh plus one static trimesh body per place, with its own eye; the landings below get their own undercroft (arcade, brood ribs or spine, by region) and a shaft walkway up from the previous deck. `JOURNEY-LEVEL-PLAN.md` has the layouts.
- **The hook and the portal gun** lie on landing 17 (`HOOK_STAGE`). The stretch after it is three gaps too wide to jump, each with a stone beyond to hook.
- **Weapons and upgrades:** guns are placed along the whole route (`CLIMB_GUNS` and the lower rooms). The "sigil" pickup (labelled SHARPEN) adds 25% to your damage, once each (`game.weapon_power`, reset when a map is built).
- **Enemies:** `hostile()` is true here only when not in a room; `Critters.authored` allows any kind on request; ambient spawning stays off. Encounters open by position and count as done through `Critters.died`. The Chainworks elite is a centipede with moths and skitters.
- **Grapple:** locked from the start. It is unlocked by the "hook" pickup on landing 17 (`game._collect`), and again (in case it was missed) by `campaign._arrive()` on platform 0.
- **Mode rules** (all `hell_mode` in `sky/depths.gd`): the bottom lake returns you to your last grounded checkpoint. Ordinary falls continue onto physical galleries 45 and 99 m below the deck; the Depths' biome rules (gravity, ice, glitch) are off, but its **reversed-controls zone (platforms -400..-600, landings 8 to 11) stays on** as a deliberate hazard; random Depths scenery is cleared from the start area and from a 125 m lane along the climb; the city's sky giants are disabled; the moon is hung at 1480 m (the base left it at the origin, a 140 m collider under platform 0).
- **Two faces, and the world turns as you climb** (owner, 2026-12-13: two reworks of Journey were combined, not one chosen):
  - The crypt and the lower rooms are the older, ritual face: blood, red light, ritual imagery (`sky/hell_crypt.gd`, `sky/hell_profane.gd`).
  - Outside and up the climb it is the cold psychosis face, and each region (`hell_level.REGIONS`) has its own air on landing (`hell_world.REGION_AIR`).
  - The boss is the Mother of Eyes (`sky/hell_bugs.gd`). Landing rosters are mostly insects. Creature meshes are in `sky/hell_beasts.gd` and `sky/hell_bugs.gd`.
  - The owner's newer intent (`JOURNEY-DIRECTION.md`) holds the satanic set pieces back: the crypt face is built and stays as the quieter older face, but is not to be added to, and the start is due a decluttering pass.
  - Two eye modules: `sky/hell_eyes.gd` (clusters, the Great Eye) and `sky/eyes.gd` (lidded eyes, circles, black water).
  - Gore: `sky/hell_gore.gd` (pools, drag trails, wall bleeds, bone heaps, impaled stakes, hanging cages, growths, altar), placed in `HellLevel._gore()`, one mesh per room.
  - Horizon: `sky/hell_castles.gd` ring of ruined castles 480-1020 m out. The mode hides the Depths' pillar ring so the fire reaches them.
- **Journey starts in the Undercrypt, standing, with no fall** (owner's call: no descent sequence; fades in from black over about 4 s, `hell_world._wake`). The vaulted crypt is `sky/hell_crypt.gd`, split into nine masonry meshes because the Compatibility renderer lights a mesh with about 8 lamps. Doors not yet in use are bricked or barred until the Ossuary gate opens. The gore and the satanic set pieces are `sky/hell_profane.gd`. It was decluttered (owner: too much stuff, underdeveloped): the crypt keeps one pair of crucified, one idol and four hanged (two pools) where it had four, a sacrifice, its own seal and eight; three of nine bone shelves; the tunnel three growths a side, two bleeds, three hanged and one crucified; the domain three stakes of six.
- **The player is losing their mind** (`sky/hell_visions.gd`): fits (something behind you, a ring of figures, writing, a blackout full of eyes, a rush, an ape, a cymbal monkey, a troop of them, the stick monkey) come at random and more often the further you get. **A fit's figures and toys can be shot** — each carries a `CharacterBody3D` on the creature layer (8) and nothing else, so a bullet stops on it, the world's `splash` reaches `visions.shaken()` and the figure ends with a sound; the player walks straight through them and none of them can hurt or move you, and a fit never resists being shot at. The confusing ones stay off while a live creature is within 45 m. The Hell distortion setting scales the screen distortion and the breathing stone, and 0 turns those off; the figures and the sounds still come. The toys are `sky/hell_toys.gd`: original designs, not copies of any game's monkey.
- **Eyes** (`sky/hell_eyes.gd`): clusters in the walls and on every landing that follow the camera and blink, and the Great Eye in its broken rings over the climb, which moves only while you are not looking at it. An additive haze hangs behind its cage, so it reads from the far end of the climb.
- **Detail pass (2026-12-14):** every landing has a rim of broken posts and a sagging chain, plus one hanging piece per region: a thread with a knot of eyes on the end below the Hanging Threads, an iron cage below the Sleepless Choir, ribs rising over the Pale Reach. The climb's cut stone carries damp mould, salt bloom and unlike courses, the creature shader has pore-scale grain and a wet glint on wounds, and the psychosis overlay adds grain, an occasional sideways slip and a violet vignette that closes in. None of it is solid; check it with `journey_shot` and `hell_shot`. The Guardian's Domain keeps its floor clear: no beetle swarms are placed on it, and the watching is set into the inward faces of its four corner piers.
- **Hell monkeys on the climb** (`sky/creature.gd` kind `HELL`, look in `sky/hell_ape.gd`, numbers in `hell_level.troop_for`, spawned by `hell_campaign._troops`): 2 on landings 1-6, 3 on 7-13, 4 on 14-19, with alphas from landing 4 and two from 18. They are spawned when you stand on the landing (after a breath of 1.1 s), put away beyond 120 m, and the dead stay dead. They chase, spread out, wind up where you can see it, and charge, two at most at a time; a step aside beats the charge. A hit throws you at the nearest edge (18 m/s; an alpha 23). A shove can send you down to the galleries. Shots are measured from the body (`struck`), not from the feet as for the jungle kind, which is unchanged.
  - **Insects** (`sky/hell_bugs.gd`, minds in `sky/hell_ai.gd`): skitter (freezes and shivers when looked at, flanks, leaps at your face), harvestman (hangs on a thread, drops when you look away), mantis (motionless while watched, rushes when not), centipede (circles, rears, lunges; its plates follow its path and each can be hit), deathmoth (jerks about, dives when your back is turned), and the Mother of Eyes (the boss). The six-legged crawler and the older non-insect creatures (`sky/hell_beasts.gd`) remain, recoloured. Hound, mourner and priest still reuse crawl, lurk and gob.
  - **Walls are a floor to the skitter and the centipede** (`entry.grip` in `hell_ai.gd`). A wall between one of them and you is climbed over rather than stood against, and while it holds the surface it crawls across it after you (the wall is its "up", so the model runs with its back to you). It lets go at the lip, when it is level with you, or 6 m up; when you are on the far side of the wall it climbs up it instead. Encounters can ask for one on a wall: a third element `"wall"` in a def (`hell_level._encounter`, carried by `hell_campaign`, `Critters.request`/`spawn`), which puts it against the nearest steep face at spawn. The Chainworks and the Drowned Chamber both use it, and each has a harvestman set to drop from above (the drowned one hangs under its gate's lintel). The mantis, harvestman and moth never climb.
  - **How they are made:** chitin is wet (vertex alpha 0.72, so the flesh shader's gloss and glint catch it), every insect is furred with fine bristles, the eyes are glassy, and the mantis has a ring of needle teeth under its head that opens as the scythes come down. `tools/beast_shot.gd` shoots all five.
  - **Hallucinations** (`sky/hell_psychosis.gd`): authored apparitions, a thin figure at the edge of sight that vanishes when looked at, eyes opening at the sides of the screen, faint sentences, beetles on floors that scatter, insects crawling over the glass when something reaches your face, and colour drain / breathing edges. The Graphics "hell distortion" setting at 0 turns the screen effects off (the 3D things stay).
  - **Tricks** (`sky/hell_tricks.gd`): the place lies. Hooded figures round you as you wake, gone when you look away; false walls behind and ahead; passage walls that slide together; a floor that opens onto black water and eyes; a moment of dark that leaves you facing the other way; a pickup that is not there; a figure that comes nearer each time you look away; wrapped sleepers that turn to face you; smaller lies on the climb. **None of them adds, moves or removes collision**, and new ones must keep to that.
  - **Weather and sound:** pale motes, grey rain, violet and blue lightning, synthesized whispers, skittering and heartbeat (`sky/hell_audio.gd`). Creature voices are not hooked to attacks.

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
  - Near: every tower chunk carries a round bark trunk, ribs, vines down the facades, boughs with offshoots, buttress roots under the lowest chunk and a layered canopy over the roof (`_forest_tower` in `sky/tower_city.gd`). Hall rooms and the railway slot are left open (no trunk there). Parts have no collision.
  - Foliage is **leaf cards**: crossed quads cut out with a generated leaf-cluster texture (`Batch.CARD_CODE`, `tree_card_material`), placed in clumps around the crowns, with a smaller card crossed inside each clump for a dark core. The trunks are tapered limbs. A chunk's whole tree uses **two materials** (bark, and one of four greens of leaf card chosen per chunk), so it merges into two batches; a second green or a ball would be a draw call of its own in every chunk. The `tree_grow` group hides them unless Jungle is on.
  - Life: `sky/city_life.gd` adds flocks over the skyline, birds perched on roofs with nests, and a troop of monkeys hopping between roofs. Nothing at all is drawn or moved outside the jungle, and none of it collides.
  - Roads: `sky/highways.gd` swaps its instanced traffic for herd animals (oxen, boars, deer) while the jungle is on. Drivable cars, the bay, hijacking and the train are untouched.
  - Psychosis and Hellscape have their own parts the same way (`_biome_gear` in `sky/tower_city.gd`, `Batch.GEAR_CODE`): leaning slabs, hung doorways, floating fragments and eyes; spikes, fire in the cracks and chains. They scale up on `look_mix2.y` and `look_mix2.w` and are built into every eligible tower in every look.
  - **A dark city owns a whole tower**, not a chunk of it (`mood`), and bends its body: from a little under half its height the sleeve of its own stone (`_bend_skin`) steps sideways as it rises, with a leaning crown over the roof, so the silhouette bends instead of standing true. The sleeve skips the face a hall's way in is on. **Hall interiors are marked too** (`_room_marks`): eyes, a hung doorway, a slab out of the ceiling and hanging pieces (Psychosis); spurs out of the floor and ceiling, fire in wall cracks and a chain (Hellscape). None of it collides.
  - Six special platforms (`SPECIAL_SITES` in `sky/city_world.gd`: two Psychosis, two Hellscape, two Jungle) stand on plain roofs between 150 m and 520 m, each with a rim, a ring, a 124 m beam and a label in its biome's colour. They are never rolled by `Biomes.at()`. The contract is `BIOME_TRANSFORMATIONS.md`; the tests are `tools/jungle_city_check.gd` and `tools/city_biome_check.gd`.
  - Far: `sky/far.gd` shapes the far layer's towers into the same trunks and crowns (a subdivided `tower_box` mesh and a jungle vertex profile), and the outer skyline ring uses the same layer.
  - Rewards: the Railgun and a health pack are `fixed` pickups on the two tallest roofs of the old park blocks (3..4, -1..0).
  - Fixed rewards (`add_loot(..., fixed=true)`) bypass ambient thinning, the 700-place cap and `extras.swap()`. Paths' route-end prizes use it.
- Looking down: the haze comes off the view (`_look_down` in `sky/base.gd`), further off the higher you are, and the real city is kept below you in rows that follow your height (`_down_lookahead`, up to 616 m), so a roof or the climb has the ground under it instead of a hole. Under the surface the Depths keep their sections and steps about 1080 m below instead of 320 m and open their far plane from 700 m to 1800 m (`down_look` in `sky/depths.gd`).
- The shaft under the decks (`_build_shaft` in `sky/depths.gd`): far-layer rock, ledges, a spiral of lit decks and a broken floor from just under platform 0 down to about -1180 m, in two batches with no collision and no part in the route, so looking down from a platform 0 finds a shaft with something in it. Hidden in Journey.
- Look: every wall is the city shader (`sky/batch.gd`, `CITY_CODE`) with world-triplanar weathering, coarse soiling, a darkened foot and near-field grain relief; the three concrete pours are far apart in tone. `Journey.saturation` runs from 0.86 at the drained start to 1.12 out or up; below that the whole picture went pale lavender.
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
| `tools/menu_check.gd` | logic | The front end: the main menu's grouping and entries, Co-op shown but disabled, Journey and the two multiplayer entries routed, rooms filtered, the character creator opened from every way in and DONE returning, the fighter panel, graphics and audio settings, key/controller rebinding and conflicts, the exit confirmation, the pause menu. Saves and restores the settings file. |
| `tools/beauty_check.gd` | logic + geometry | The feminine creator: the append-only look schema, six/seven-value migration, every slot validated, the wire's `lk`/`lf`/`lx`, gender switching, every body/head/back/hair/top/bottom/footwear/legwear/headwear/neckwear/ear/tail/horn/expression/makeup piece building geometry, TINY..MAX bust/hip/glute changing the mesh bounds, height, catgirl ears and tail, alien glow, BARE nudity, the secondary-motion spring staying bounded from 30 to 240 fps and settling, BOUNCE 0 holding the bust still, and the masculine bodies unchanged. Headless: says nothing about how any of it looks (see `beauty_shot`). |
| `tools/city_walk.gd` | natural input | Picked skybridges (core and transition ring), walked end to end in both directions with the real controller, in plain and with the jungle forest on. Then a hall: from the balcony, walk in through the doorway. The player starts on the bridge's near end or the balcony, **not on the home roof**. Timeouts are game time. |
| `tools/city_biome_check.gd` | system | The six special platforms sit on plain roofs inside the bounds, deterministically; the dark cities bend whole towers (the top of a tall tower hangs more than a width off its own middle while its lower floors stay true) and mark every room inside a hall's walls; Psychosis and Hellscape take over the near city and the far skyline on the same numbers; Jungle brings its life and herds; an ordinary roof restores the plain city and clears them. Headless: says nothing about how it looks. |
| `tools/jungle_city_check.gd` | system + physics | Landing on a real Jungle-tagged platform enters Jungle and the blend rises, landing on a plain one takes it back (two round trips). Towers in the core, a hall, the transition ring and the lowest/middle/roof chunks have trunks, roots and canopies, merged into two batches (bark and one leaf card); the same chunk builds identically twice and in reverse order; chunks streamed in while Jungle is on are drawn at once and stay hidden after leaving; three round trips leave no extra nodes; trees add no collision; the Tree Park is gone and its rewards are on roofs. Headless: says nothing about how it looks. |
| `tools/city_probe.gd` | system probe (teleports) | World composition, ring bounds, moon climb, landmarks, highway traffic. Bay car drive, hijack, train ride between stations, descent pad, moon. It does **not** prove a player can reach these things. |
| `tools/highway_drive.gd` | probe (drives the car directly) | A full lap of each loop with and against the traffic, within 150 s. |
| `tools/pickup_check.gd` | logic | Every pickup kind's effect. Ammo refill amount and cap for every limited gun. Unknown kinds. No ammo boxes in arenas. |
| `tools/bot_check.gd` | logic + physics | Bots pick up guns (and skip ones they own), go and get one when holding only the rifle, swap by range (sniper far, shotgun near, launcher between), every gun they can hold fires, and a bot with a target well above hooks something overhead, is pulled up and lets go. Headless: says nothing about how they play. |
| `tools/depths_collision_check.gd` | physics | The Depths' big scenery is solid: mushroom stalk and cap, Sump drain pipes, the Ossuary skull, black shards, Hell spires (one StaticBody3D per chunk, shapes sized from the drawn pieces). A body falls onto a cap and a pipe and stays at the drawn top, is stopped by a stalk and a pipe, falls through while the Depths are locked, is held once they open, loses it all when the chunk is freed, the same key builds the same shapes, and lights and ribs are not solid. Headless: says nothing about how it looks. |
| `tools/hell_check.gd` | physics + logic | Crawling Out of Hell: selectable, builds, starting a match puts the player on the -1000 platform and they stand there, the descent is open, the grapple is locked and nothing public unlocks it, the fire returns you to the start, City to Moon and the arenas keep the grapple. |
| `tools/journey_check.gd` | natural input + logic | The start: on your feet, never falling; the sealed doors are solid; five routes through the crypt walked with the real controller; every kind of fit starts, ends and cleans up; no picture distortion with the setting at 0. |
| `tools/hell_monkey_check.gd` | physics + logic | The hell monkeys: numbers per landing, spawned only when you are there, chase, spacing, wind-up, dodge, shove off the edge, loss of height, the dead stay dead, rifle kill, the jungle monkey unchanged. The player is put on the landings. |
| `tools/journey_branches.gd` | natural input | Every climb fork walked on foot from its split to its exit: the six course crossings, both lower galleries and the three inner spiral ribs. The player is put at the fork; from there the real controller does the walking. |
| `tools/journey_recovery.gd` | natural input | A fall from landing 2 lands on the physical gallery 45 m down, continues to the 99 m one, rides both lifts back and returns to the landing, with no jump in position on any tick. Windowed, it also prints the frame times along the descent and the return. |
| `tools/journey_spiral.gd` | physics + natural input | The spiral's moving stone: a ray finds a gate solid before it drops, passes through it while it is gone and hits the restored slab after; a drifting step's collision follows the drawn stone; then all forty outer stones are climbed with the controller. |
| `tools/bug_check.gd` | physics | The insects' walls: a skitter asked for on the Meat Tunnel wall is set on the brick and holds it, crawls along it after you without falling, and comes down it when you are below; a centipede takes the wall between you and it; the mantis never does; no wall within reach means no grip and it falls as usual; the Drowned Chamber's gate holds one too. The player is put where the test wants it. Headless: nothing about how any of it looks. |
| `tools/hell_play.gd` | natural input | Crawling Out of Hell played start to finish with the real controller, never teleported: tunnel, Ossuary (hops to the ledge), Chainworks elite, the Archfiend; the ascent rises (41 platforms with collision) and is climbed; then each of 20 landings: fight its encounter, walk onto the pad, brake and steer in the air (turning round in the reversed zone), land on the next; the six level stretches are walked, the hook is picked up on landing 17 and rides the three gaps, the grapple is locked until then, and damage upgrades are collected. About 11.5 min wall time on its own (`run_tests.sh` allows 15 per script). Health is topped up every frame (damage counted) and shots use `_fire_selected()`; `SKIP=1`/`SKIPK=n` are debug shortcuts that teleport and are never used by the suite. Headless: nothing about looks or feel. |
| `tools/weapon_check.gd` | logic | Every gun damages a bot; every arena puts out guns. |
| `tools/portal_gun_check.gd` | logic | Portal gun pickup, left and right placement, replacement, reset. |
| `tools/fred_check.gd` | logic | Fred's launcher is offered somewhere, fires, and the grenade bounces past 90 times and goes off before 300 s. |
| `tools/ut_check.gd` | static | UT-inspired arena geometry: support, headroom, nav graph. It only sees box collision shapes, and a connected nav graph doesn't prove every edge is walkable. |
| `tools/ut_play.gd` | bots in arenas | Bots spawn, each moves at least 5 m and is never still for 20 s; the teleport pad reaches its target. The pad probe teleports the player. Pass `-- high` for a diagnostic run with no movement gates. |

**Diagnostics (no pass/fail):** `journey_shot` (crypt, climb, fits, eyes, toys) and `beast_shot` (every Hell creature), both windowed, `hell_shot` (eight views of Hell in a real window; views 6-8 set the campaign state directly), `beauty_shot` (the feminine bodies, figures, species, outfits, faces and the creator pages, in a neutral studio), `city_perf` (start-area FPS only), `city_shot`, `gun_shot`, `ut_shot`, `map`, `city_map`, `train_probe` (teleports into a carriage).

Run one: `godot --headless --path . --script res://tools/<name>.gd`. A test that builds an arena sets `arena_choice` itself: the settings file remembers the last mode played.

**Car tests run in `_physics_process`.** Called from `_process`, `move_and_slide()` uses the frame time instead of the physics step, so distances depend on machine load. Never drive vehicles from `_process` in a test.

### Not yet tested by natural input

- Walking from the home roof to a hall or a skybridge (`city_walk` starts on the bridge or balcony).
- Going through a hall's floors.
- Boarding the train through its doors.
- Entering the car bay on foot.
- Reaching the descent pad.
- The moon climb.

Jungle city cost (RX 6600, 1280x720, `tools/city_perf.gd`, this build): start roof 74 fps plain / 84 jungle (draw calls 592 / 572); dense core 108 / 115, psychosis 98, hellscape 106 (draws 487 / 415 / 515 / 515); hall interior 71 / 83; looking down 41 / 41 at 1088 / 1607 draws. The look-down view is the one where every chunk's trees are on screen: 658 tree batches at two per chunk, where a chunk used to carry up to six (2291 draws in the run recorded in `f367688`). Trees are one bark and one leaf-card material per chunk; see `BIOME_TRANSFORMATIONS.md` for the table. Frame rates move a few fps between runs, and a different chunk count moves the plain column with it, so compare the columns of one run. The plain city's triangles are unchanged (the tree-shaped far mesh is only used while Jungle is on). The web build has not been measured.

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
