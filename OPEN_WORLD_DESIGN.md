# Stooge Wars — SkyJump3D-aligned implementation plan

**Prepared:** 12 December 2026  
**Purpose:** Implementation handoff for the open-world project.  
**Working repository:** `Chimthuwu/stooge-wars`  
**Working branch:** `city-recovery`  
**Reference project:** `Chimthuwu/SkyJump3D`

---

## 1. Direction: what we are actually building

The open world is intended to be a **Stooge Wars interpretation of SkyJump3D**, not a conventional GTA-style city sandbox and not merely a pretty city with a moon above it.

SkyJump3D's core identity is a first-person vertical platformer-shooter: rooftop starts, movement-led exploration, floating platform routes, rooftops, arenas, biome-specific spaces, bosses, secrets, vehicles and a journey through the sky toward the Moon and beyond. Its movement vocabulary includes sprinting, double-jump/hoverboard, gliding, wall climbing/jumping, ground pound and rail grinding. Its larger gameplay loop includes challenge areas and Guardian bosses, with progression earned by completing the challenges and reaching the destination.

Stooge Wars should preserve that **gameplay identity and progression structure**, while using its own Godot architecture, weapons, movement tuning, art direction and new city-specific features.

The correct direction is therefore:

- Keep **City to Moon** as the main surface world and starting hub.
- Keep Tower City's buildings, traversable roofs, skybridges, paths, highways, train, landmarks and Tree Park. These are valuable additions, not distractions to remove.
- Make those spaces serve a broader SkyJump-style movement and exploration loop.
- Restore challenge and progression through authored arenas/dungeons and carefully placed boss encounters, rather than flooding the ordinary city with random enemies.
- Preserve the Depths/Hell journey and eventually reconnect the upper route to space/planet content.
- Retain Stooge Wars' darker, colour-is-earned art direction. The reference is the gameplay and world structure; it does not require copying SkyJump3D's exact neon presentation.

**Recommended interpretation:** one persistent, explorable City-to-Moon world, with six distinct challenge/dungeon destinations and a main progression route. Do not blindly copy SkyJump3D's repeated “clear one level, load the next taller level” structure unless the owner later decides that repeated level progression is wanted. Translate its sense of earned advancement into the persistent city: explore, reach challenges, defeat Guardians, unlock new routes/rewards, then earn the Moon/space route.

## 2. Repository state and guardrails

The audit was performed against `city-recovery`, not the older `main` snapshot.

- `city-recovery` is **seven commits ahead of `main` and zero behind** at the time of review.
- `main` still points at `2099aec` (“City to Moon open world, four new guns, portal gun as its own weapon”).
- `city-recovery` replaces the compact `sky/city_moon.gd` implementation with `sky/city_world.gd`, which extends `sky/tower_city.gd`.
- The branch adds the Tree Park and associated screenshots/map, restores the Tower City building generator, adds the two highway loops and takeover traffic, adds the train on the Tower City rail corridor, and fixes real ammo-box behaviour.
- Four committed visual references are in `docs/city/`:
  - `00_tree_park_from_roofs.png`
  - `01_tree_park_spiral.png`
  - `02_tree_park_crown_bridge.png`
  - `city_map_top_down.png`
- The branch also contains the updated weapon/UT work and test tools. Do not overwrite those changes with an old `main` implementation.

**Instruction to agents:** check the actual branch, HEAD and working tree before editing. Work from `city-recovery`. Do not merge, rebase, cherry-pick, push to `main`, publish, or deploy unless explicitly asked. A GitHub branch comparison does not reveal the user's local uncommitted changes, so preserve any files already modified in the local workspace.

### Non-negotiable preservation list

1. Keep `sky/city_world.gd` extending/reusing the Tower City generator for this world. Do not revert to the compact `city_moon.gd` city.
2. Keep the current ten-map arena mode and its UT map work separate from open-world progression.
3. Preserve the current weapon set, portal gun, open-world limited-ammo model, and arena unlimited-ammo decision.
4. Preserve the corrected `ammo` pickup / separate `energy` pickup behaviour.
5. Preserve the direct Moon climb, Depths/platform-0 route, Black Gate/Hell progression, highway loops, traffic hijacking, two-station train and Tree Park.
6. Preserve deterministic procedural generation. Do not introduce unseeded randomness into generated world layouts or route placement.
7. Do not globally re-enable ordinary enemy swarms just to make the world resemble SkyJump3D. Put combat in deliberate challenge spaces first.
8. Do not blindly raise path density from `0.16` to the old `0.82`; measure traversal and route readability first.
9. Do not start with a visual rewrite or performance rewrite. First establish reliable tests and a repeatable baseline.

## 3. Reference-game feature map

This is the design translation table the implementation agents should work from. “Missing” means absent from the current open-world experience, not that the feature cannot be found anywhere else in the project.

| SkyJump3D pillar | Stooge Wars equivalent | Current state | Recommendation |
|---|---|---|---|
| Start on a tower roof above a huge city | City home roof at y=600 | Present | Keep as the opening hub; make the first visible routes legible. |
| Rooftops, buildings and vertical city traversal | Tower City generator, multistorey halls, roofs, ledges, lifts, skybridges and stepping stones | Present / needs human traversal testing | Keep; improve authored route readability and prove natural access. |
| Weaving/spiral floating platform routes | `sky/paths.gd`, seeded route chains, prize ends | Present but sparse at 16% | Keep sparse routes, but guarantee their reward endpoints and test route continuity. |
| Double-jump and long glide | Ground jump, air jump and glide hold | Present | Preserve and tune against parkour routes. |
| Hoverboard summoned by double-jump | No equivalent board state/model in current `game.gd` | Missing | High-value movement-parity feature. Add as a discrete traversal mode, not a cosmetic-only model. |
| Wall climbing and wall-jump | Grapple and mantle exist; no sustained wall-cling/stamina/wall-jump loop | Partial | Add after movement regression coverage. Keep grapple and mantle intact. |
| Ground pound | No dedicated ground-pound move | Missing | Add as a controlled dive/landing action with a readable impact and carefully scoped world interactions. |
| Rail grinding | Train rail and highway geometry exist, but no player grind system | Missing | Add authored grindable rails to selected routes after a rail spline/attachment contract exists. |
| Trampolines / bounce pads / moving platforms | Base platform, pad, bounce-chain and platform-fate systems | Partial / present in shared systems | Bring these into deliberate City routes and challenge rooms; test with normal movement. |
| Themed arenas and Guardian bosses in the world | Ten selectable arena maps exist separately; open world has no hostiles | Missing from open-world loop | Add authored in-world challenge arenas/dungeons; do not merge Arena Match mode into the city. |
| Biome-specific worlds and gameplay rules | `sky/biomes.gd`, `sky/journey.gd`, world tint/rules, Depths zones | Partial / already integrated | Verify that every intended biome is reachable, readable and mechanically distinct. |
| Enemies and bosses | `sky/critters.gd` and creature code exist; City World returns `hostile() == false` | Disabled in City World | Start with authored boss encounters only. Keep city streets mostly calm unless the owner chooses otherwise. |
| Six dungeons / distinct challenge spaces | No six-dungeon City-to-Moon progression currently | Missing | Build a vertical slice of one dungeon first, then six distinct layouts. |
| Weapons and pickups | Expanded Stooge arsenal, limited open-world ammo, curated and procedural pickups | Present / balancing needed | Keep. Fix route reward guarantees and keep major rewards authored. |
| Vehicles | Drivable cars/trucks and highway traffic takeover | Present | Keep as optional traversal and discovery routes; test with real player inputs. |
| Hover-bike / ride park | No hover-bike or ride-park loop | Missing | Later feature; do not add before core traversal is stable. |
| Train transport | Two stations and a moving carriage | Present | Keep; prove natural boarding and disembarking. |
| Warp gates / checkpoints / fast travel | Portal gun, platform-0 return station and world effects; no complete SkyJump-style destination/checkpoint progression | Partial | Design an explicit world progression/checkpoint model; do not conflate the portal gun with fast-travel gates. |
| Moon destination | Direct climb and Moon surface | Present | Keep as the upper-world milestone. Consider gating the final access through challenges if that fits the intended progression. |
| Alien Void / planets beyond Moon | `sky/space.gd` exists but `CityWorld.uses_space() == false` | Deferred / not active | Reconnect only after the City-to-Moon loop is solid. |
| Deep platform ladder and Hell | Depths, platform 0, station progression, Black Gate and Hell | Present | Keep. Preserve the current -666 gate / Hell-at- -800 design unless the owner changes it. |
| Co-op traversal and shared encounters | Multiplayer is currently described as Arena Match; open-world vehicles are gated off in connected rooms | Missing / partial | Later milestone after single-player movement, world state and enemy authority are stable. |

### SkyJump3D reference rules that matter

The reference repository's active `README.md`, `OVERVIEW.md` and root `TODO.md` were reviewed. The `TODO.md` explicitly says the archive is historical and must not be followed as current instructions. Its reusable world rules include:

- Keep movement, platform behaviours, creature behaviours, biome system, streaming and multiplayer contracts shared; each world owns its layout and route structure.
- Do not clone one macro-layout and merely change the palette. Distinct challenge spaces should have distinct route geometry and vertical rhythm.
- Preserve biomes as gameplay identities, not just coloured scenery.
- Preserve a Moon/space/planet journey and a six-dungeon rule as the intended broader world framework.
- Underground caverns, the Black Gate and Hell should remain distinct progression bands; the Stooge implementation currently uses platform 0, a Black Gate milestone at -666 and Hell from -800.

The old SkyJump archive contains superseded level plans. Agents must use the current root `README.md`, `OVERVIEW.md` and `TODO.md` from SkyJump3D for reference, not archived plans or old handoffs.

## 4. What the current City Recovery implementation already does well

### World composition

`game.gd` loads `sky/city_world.gd` as the only open-world choice. `city_world.gd` extends `tower_city.gd` and applies a bounded city layout:

- Dense core rings 0–3, a thinner transition ring through 6, and distant skyline silhouettes.
- Five landmarks: Giza/pyramid, Eiffel-style tower, Big Ben, Needle and Colosseum.
- Two elevated highway loops at y=548 and y=572, with traffic and a car bay.
- Railway at y=492, with two stations at x=±210 and lifts to roof height.
- Direct climb to the Moon, Depths/platform 0 below, and Hell at the lower end.
- Sparse procedural floating routes (`path_chance() == 0.16`).
- Tree Park at `PARK = Vector2i(3, -1)`, occupying a 2×2-block gap in the transition ring. Its trunk rises from y=380 to y=700, with 169 spiral treads, boughs, leaf landings, roof bridges, a mid-climb health reward and a Railgun at the crown.

The Tree Park is an effective new landmark. The committed screenshots show that it reads from rooftop height, has a climbable spiral and offers a reward at the crown. It needs refinement and better route testing, not replacement.

### Buildings

The inherited Tower City generator is considerably more capable than the compact city version:

- Hall candidates are selected by deterministic district/height/road rules.
- Interior stacks are generated in chunks, with different per-floor room plans, varied furniture themes, lobbies, stair ramps, alternating lifts and roof access.
- Skybridges and stepping stones connect towers at several vertical levels.
- Roofs and interiors already have loot-placement hooks.

Keep this generator as the city foundation. Do not restore an old infinite city unbounded; CityWorld's bounded core and transition ring are deliberate.

### Movement already present in Stooge Wars

The current open-world movement contract includes sprint/energy, ground jump, air jump, glide, grapple swing/release, mantle, air control, slide and slide-kick, jump pads, portals and drivable vehicles. The world sets its own movement values through `base_info` (gravity 30, jump 11.5, air jump 10, glide fall 3, glide duration 8 seconds). This is a sound base for a SkyJump-style movement game.

### Ammo correction

The latest branch fixes the `ammo` pickup handling: ammo tops up held limited-ammo weapons; an unusable box remains in place; unknown types warn and are not collected; open-world energy is now a separate `energy` kind; arena ammo boxes are skipped because arena weapons are unlimited. Keep this semantics. Do not reintroduce finite ammo in Arena Match as part of this work.

## 5. New source-level findings to address

### P0 — prize-route reward can be discarded by loot thinning

`sky/paths.gd::_route()` marks the final platform of every generated route as `prize = true`. `fill_chunk()` then calls `world.add_loot()` for that endpoint and the route's first/middle rewards.

`sky/city_world.gd::add_loot()` applies a generic thinning policy to non-curated loot:

- Weapon rewards must pass both the deterministic 40% district gate and the 45% spot roll.
- Health/ammo survive roughly 50% of candidate spots.
- Other pickups survive roughly 25%.

The CityWorld policy does not know that a path-end weapon is the route's guaranteed prize. Consequently, a generated route can still have its end marked and visually presented as a prize, while the item placed there is omitted. This breaks the reference game's core “the far end is worth the trip” promise.

**Fix:** add a reward-priority contract between the route generator and world loot policy. For example, support `add_loot(at, kind, priority)` or a separate `add_curated_loot()`/`add_route_reward()` method. Guarantee the far-end route prize and other intentionally authored rewards; continue thinning ambient loot. Preserve deterministic position seeding and deduplication. Add a test that builds a known route, locates its prize endpoint and asserts that exactly one intended reward exists there after the world has spawned pickups.

### P0 — validation tools can return success after failure

Confirmed in the current branch:

- `tools/pickup_check.gd` increments `fails` and prints `CHECK FAIL`, but finishes with `quit()` and no non-zero exit code. A failing check therefore does not reliably fail an automated run.
- `tools/park_climb.gd` logs a climb failure and then continues to the bridge test. It selects only the first bridge. On a bridge timeout, it still emits a message worded as if the bridge was walked onto the roof. The test also teleports the player directly to the first tread and later directly to the bridge start.
- `tools/highway_drive.gd` teleports the vehicle onto the highway and uses scripted steering/drive calls, rather than testing access from the bay with normal player input. Its “with/against traffic” labels are reversed for the selected lane: it selects `Highways.LANES[1]` (-2.8), whose traffic runs opposite the positive station-index direction, but labels `way > 0` as “with traffic”. It logs a stopped lap but does not fail the process.
- `tools/city_probe.gd` teleports the player to the vehicle, hijack target, train carriage, descent pad and Moon. It is a useful system probe, not evidence of a complete natural player journey.
- `tools/city_shot.gd` deliberately parks the player and uses a free inspection camera. It is a screenshot harness, not a traversal test.
- `tools/city_perf.gd` measures a short fixed start-area run. It does not independently profile the dense core, a multistorey interior, Tree Park, vehicle driving, train movement, falling/streaming or Depths.

**Fix:** every test script needs a failure counter or explicit assertions, a non-zero exit code on failure, unambiguous `PASS`/`FAIL` output and a final summary. Failed stages must abort dependent stages. A timeout must never be reported as success. Keep teleport-based probes as unit/integration tests, but add separate natural-input acceptance tests.

### P1 — City layout documentation is not fully aligned with the generator

- The new README says every tower stands in the core. `city_world.gd::_make_tower()` delegates to `tower_city.gd::_make_tower()`, which still has a deterministic 28% empty-block roll before the CityWorld ring rules. The core is dense, but it is not fully built out.
- README says 60% of core towers are enterable halls. The world sets `hall_share()` to 60 for eligible core candidates, but road/rail/height constraints exclude candidates; the recorded probe reports 17 halls among 38 existing core towers. Update the wording to “up to 60% of eligible candidates” or change the generator only if the denser ratio is actually wanted.
- README still names `sky/city_crowd.gd`, but that file and its UID were removed on `city-recovery`. Remove the stale reference or document the actual current population system. Do not resurrect the old crowd implementation merely to satisfy the README.
- `PLAN-SKYWORLD.md` now has a current recovery status at the top but also retains older historical sections. It explicitly says later sections describe earlier passes, but agents can still misread them. Reorganise it into “current implementation”, “active decisions”, and clearly marked “history/superseded”.
- There is no root `AGENTS.md` or open-world-specific design document on `city-recovery`. The open-world design intent is spread between README, PLAN-SKYWORLD, ART_DIRECTION and SkyJump3D's reference docs. Create one authoritative open-world brief and short agent rules.

### P1 — movement parity is incomplete

Compared with SkyJump3D's movement vocabulary, Stooge Wars currently has sprint, jump/air-jump, glide, grapple, mantle and slide/slide-kick. It does not currently implement the reference's distinct hoverboard mode, sustained wall-climb/wall-jump loop, ground pound or rail grinding.

These are not all equally urgent. The best next traversal work is:

1. Hoverboard/surf mode as a real movement state, with visible board, momentum, turn banking and glide interaction.
2. Wall-climb/wall-jump with stamina and a clear release/jump contract, reusing the current collision/mantle helpers without breaking grapple.
3. Ground pound as a readable dive/landing move that can interact with selected platform fates or combat encounters.
4. Rail grinding on authored rails, highway-side rails and selected Tree Park boughs. Treat this as a new attachment/traversal system, not as a cosmetic train-rail effect.

Do not implement all four in one large `game.gd` rewrite. Each mechanic needs a separate testable slice.

### P1 — open world has no SkyJump-style challenge/progression loop

`city_world.gd::hostile()` returns false and `uses_space()` returns false. As a result, `base.gd` does not instantiate `Critters`, and it does not instantiate `Space`. The world has no hostile encounters, Guardians, dungeons or world-level progression gates. The README accurately documents that there are no hostile encounters, but this is a major difference from the SkyJump3D reference.

There is already useful infrastructure to build on:

- `sky/critters.gd` and the creature/boss resources remain in the project. `Critters.ONLY_BOSSES` is currently true, reflecting the previous decision to remove ordinary swarms.
- The five landmarks and Tree Park provide six obvious macro destinations.
- Tower City halls can already contain multistorey interiors.
- The arena builder and existing weapons can support combat rooms, but Arena Match should remain a separate mode.

**Recommendation:** keep ordinary streets and most rooftops quiet. Build authored challenge spaces at six distinct landmarks/district anchors. Each should combine a traversal challenge, a secret/optional route, a distinctive room/arena and a Guardian/boss encounter. Start with one vertical slice. Once it works, make six challenges with different geometry—not six copies with different colours. Use the existing boss-only direction as the starting point, not a global ambient enemy toggle.

### P1 — Moon is present; space/planet chapter is deliberately disconnected

`city_world.gd::uses_space()` returns false, so `base.gd` does not add `sky/space.gd`. The current README says the outer planets are deferred. SkyJump3D's broader world design includes the Alien Void and planets beyond the Moon, and PLAN-SKYWORLD preserves Moon/space/planet continuity as a longer-term world rule.

Do not enable Space as a quick toggle before the city/challenge loop is tested. Treat it as a later chapter: restore the Alien Void / planet route once the Moon arrival has a clear purpose and the performance budget is known.

### P1 — reported performance needs a better baseline

The current `PLAN-SKYWORLD.md` reports 42 fps average / 28 fps minimum and 789 draw calls at 1280×720 on an RX 6600, compared with 58 fps for the compact city and 18.6 fps for plain Tower City. This is useful reported evidence, but `city_perf.gd` only measures a fixed start-area run; it does not represent the worst-case route, interior, Tree Park, traffic or streaming costs.

Before optimising, create a repeatable 4–5 scene baseline on the same device and build:

1. Start roof / initial city view.
2. Dense core at street/roof height.
3. Inside a tall hall, with the player moving between floors.
4. Tree Park climb and crown/roof bridges.
5. Highway driving or train ride, plus one falling/streaming test.

Record average/minimum frame time, draw calls, node count, active physics objects, chunk-build time and visible chunk count. Do not remove detail or flatten geometry until a measured hotspot justifies it.

## 6. Recommended world design

### 6.1 The player's journey

The world should read as one connected climbable place, not a list of disconnected attractions.

**Opening: Home roof**

- Spawn on the current home roof at y=600.
- Put the player within clear view of the city, Tree Park, highway loops and Moon route.
- Teach the current verbs organically: move, jump, air-jump, glide, grapple and pick up the starter guns.
- Keep the initial area calm. Starter items should be easy to read and not compete with a wall of HUD/tutorial copy.

**Early exploration: city rooftops and halls**

- Make the first obvious route a short rooftop chain or a reachable building lobby, not an unexplained leap into empty space.
- Use hall entrances, windows, balconies, stairs and lifts to give the player several ways to gain/lose height.
- Put reliable small rewards at the end of deliberately signposted routes.
- Keep ambient procedural loot scarce; make route-end prizes and landmark rewards reliable.

**Mid-world traversal: Tree Park, highways, train and landmarks**

- Tree Park should be a signature route with a main spiral and optional branch routes. The current 169-tread climb can remain as the long route, but should gain meaningful intermediate landings, visual wayfinding and optional shortcuts. The player should be able to choose between a careful climb, a grapple-assisted route and branch/leaves that reward exploration.
- Make at least one branch-bough visibly reach each valid neighbouring roof. The number of bridges is currently conditional; expose the actual generated count and test every generated bridge rather than assuming four exist.
- Keep the highway loops as optional high-speed routes, not the only way across the map. Add grindable rail sections later only after the rail mechanic is stable.
- Keep the train as a useful long-distance transport route, with natural station access and clear door/platform relationships.
- Give the five landmarks distinct approaches and rewards; avoid making them merely skyline silhouettes with generic pickups.

**Challenge progression: six distinct destinations**

Use the five landmarks plus Tree Park as an initial set of six macro challenge anchors, subject to checking that each structure can support an interesting entrance and interior. If one site is unsuitable, keep it as a traversal landmark and move the dungeon entrance to a nearby dedicated structure.

Suggested identities:

| Anchor | Traversal identity | Challenge identity / reward idea |
|---|---|---|
| Giza / Pyramid | Descending ramps, interior shafts, route choice | A maze-like descent and a Guardian in a buried chamber; reward a heavy weapon or capacity upgrade. |
| Eiffel-style Tower | Long vertical climb, narrow beams and grapple points | Precision traversal with a high-altitude encounter; reward a mobility upgrade or rare weapon. |
| Big Ben | Timed rotating/stepping route, clock-face platforms | Rhythm/timing challenge with a boss room at the top; reward a checkpoint or movement resource. |
| Needle | Thin external ledges, lift/zip/grapple route | A risk-heavy vertical route with a secret side pocket; reward a long-range weapon. |
| Colosseum | Wide approach, multiple entry levels, ring routes | A clear combat arena with a Guardian; reward a weapon/ammo/health cache. |
| Tree Park | 169-step main spiral, boughs, leaves and roof bridges | A movement-focused challenge with an optional branch/crown secret; retain the Railgun crown reward and add intermediate discoveries. |

Each challenge needs a distinct silhouette, route topology and vertical rhythm. Do not simply reuse the same room and swap the palette. This follows the reference project's rule that mechanics can be shared while architecture must not become a clone.

**Unlocks and endgame**

- Each completed challenge records permanent progress for the current world session/save contract.
- Challenge completion should open a visible route, gate, lift, portal or new access tier—not merely award score text.
- After the required challenge set, the Moon route becomes the obvious main destination or its final stage becomes accessible. Keep the current direct climb visible as a landmark, but decide whether the upper route is always traversable or only fully opens after completion.
- Keep the Depths route as a parallel risk/reward branch. Its platform-0 return and Hell mechanics should remain intact.
- Later, connect the Moon to Alien Void/planets through `sky/space.gd` once the city chapter is accepted.

This gives the open world a SkyJump-style reason to explore while preserving freedom to roam.

### 6.2 Biome and colour rules

Keep `sky/journey.gd` as the colour authority. Current `ART_DIRECTION.md` says colour is earned: grounded materials first, then a small number of accents, one signature per biome, drained Depths, and full psychedelia only on the Moon/planets.

- Do not turn the whole city into bright neon just because SkyJump3D uses a neon/retro identity.
- Use biome colours as readable signatures and use them on platform underside/rim, environmental props and selected lighting.
- Every intended biome should be discoverable in the city/depth route and have an actual gameplay modifier or interaction (not just a background colour change).
- Keep pickups and hostile boss telegraphs clearer/brighter than scenery.
- Review Tree Park's hard-coded label/sap colours against the current journey palette. Keep the natural bark/leaf materials, but route strong accent/glow choices through `Journey` where practical.

### 6.3 Loot and reward tiers

Adopt a clear reward hierarchy:

1. **Starter/home:** small, safe set, visible to teach the weapon and pickup loop.
2. **Street/lobby:** modest health/ammo; low risk.
3. **Mid-floor/upper-floor:** limited weapon/ammo opportunities, with the route requiring lifts/stairs or grapple.
4. **Roof/bridge:** a meaningful but not guaranteed ambient pickup; routes should be legible.
5. **Procedural path endpoint:** guaranteed route prize. Never let generic loot thinning delete this.
6. **Landmark/dungeon:** curated fixed reward with explicit weapon identity; avoid random substitution on key rewards.
7. **Tree Park mid-route/crown:** retain health and Railgun reward; add one or two optional branch discoveries, not piles of filler.
8. **Moon/Depths:** sparse, high-value rewards tied to the difficulty and risk.

The current ammo policy is sensible: one box tops up all limited weapons the player owns, while an unusable box remains available. Add a HUD hint when an ammo pickup cannot yet be used or the relevant weapons are full, so the player understands why it remains.

`extras.swap()` currently substitutes many standard weapon pickups into the extra weapon pool deterministically. Keep that behaviour for ambient/procedural loot if desired, but let curated dungeon/landmark rewards opt out so a specific designed reward remains specific.

## 7. Implementation sequence

The sequence below deliberately separates validation, core loop, traversal mechanics and expanded world content. Each work package should be its own reviewable commit/PR.

### Phase 0 — lock the brief and make tests truthful (P0)

**Goal:** establish one source of truth, trustworthy failures and a reliable performance baseline before adding more gameplay.

**Work**

1. Add `AGENTS.md` at the Stooge Wars repository root with branch rules, file ownership cautions, validation commands, the SkyJump3D reference link, archive/document handling and the no-blind-rewrite rule.
2. Add `OPEN_WORLD_DESIGN.md` as the authoritative translation brief. Include the feature map in §3, the approved current-world direction in §1, and the “city stays calm; combat lives in authored challenges first” rule.
3. Reconcile `README.md`, `PLAN-SKYWORLD.md`, `to-do.md`, `ART_DIRECTION.md` and `GAME_DESIGN.md`. Keep `GAME_DESIGN.md` arena-specific if that is its purpose; link to the new open-world design doc rather than mixing the two modes.
4. Repair test harness contracts:
   - `tools/pickup_check.gd`: `quit(1)` when `fails > 0`; test all ammo-cap edge cases and each authored pickup kind.
   - `tools/park_climb.gd`: stop immediately on failed tread/crown/bridge stage; use a failure counter; do not run downstream tests after a failed prerequisite; do not claim bridge success on timeout; test every generated bridge.
   - `tools/highway_drive.gd`: correct direction labels; assert a full lap within a bounded time/distance; non-zero exit on stop, wall-lock or missed lap.
   - `tools/city_probe.gd`: separate its teleport-based system probes from natural-input acceptance tests and emit a clear summary.
5. Create a natural-input route test from the home roof to one hall roof and one Tree Park access point. Teleports may position the player for isolated subsystem probes, but must not be used to prove end-to-end access.
6. Expand `city_perf.gd` or add `city_perf_scenes.gd` for the baseline scenes in §5's performance section.
7. Reconcile layout documentation: either correct “every tower stands” and the hall percentage description or change the generator only after deciding the intended density. Remove the stale `city_crowd.gd` reference.

**Files likely to change:**

- New: `AGENTS.md`, `OPEN_WORLD_DESIGN.md`.
- Existing docs: `README.md`, `PLAN-SKYWORLD.md`, `to-do.md`.
- Tests: `tools/pickup_check.gd`, `tools/park_climb.gd`, `tools/highway_drive.gd`, `tools/city_probe.gd`, `tools/city_perf.gd` (or a new scene-perf script).
- Only touch `sky/city_world.gd` for documentation/diagnostic hooks if needed; avoid gameplay changes in this phase.

**Acceptance**

- Every test exits non-zero on any failed assertion.
- A deliberately forced failure in each test harness is proven to fail the process.
- `park_climb` does not proceed after a failed climb and tests all valid generated bridges.
- Highway lap output correctly distinguishes both traffic directions and fails when the lap does not complete.
- A natural-input route from home to a real destination succeeds without teleporting the player during the route.
- Baseline perf output covers all selected scenes on the same build/device and can be compared to future runs.
- Docs no longer contradict the actual branch.

### Phase 1 — make exploration routes dependable (P0/P1)

**Goal:** make the existing city and platform network reward exploration consistently.

**Work**

1. Implement the guaranteed route-prize contract between `sky/paths.gd` and `sky/city_world.gd`.
2. Add tests for route start/mid/prize placement, world streaming, duplicate suppression and reward identity.
3. Use `city_map_top_down.png` and `city_map.gd` as the structural map baseline. Add a side/elevation map or route graph view showing tower tops, hall entrances, roof bridges, park bridges, railway, highways, Moon climb and Depths gate.
4. Make the six main exploration destinations readable from the start roof using restrained signage/beacons/landmark silhouettes. Do not add bright signage to every building.
5. Add a natural traversal test from home to:
   - one hall entrance and through two interior floors;
   - one roof and its connecting bridge;
   - the Tree Park entrance and its main climb;
   - at least one Tree Park branch-to-roof bridge;
   - the station platform and train carriage;
   - the highway car bay and road surface.
6. Add explicit loot tests for curated rewards vs ambient thinning. Major rewards must remain fixed; ambient drops can remain deterministic/randomized.

**Likely files:** `sky/paths.gd`, `sky/city_world.gd`, `sky/tower_city.gd`, `sky/base.gd`, `game.gd` only if pickup metadata needs extending, and `tools/` tests/map tools.

**Acceptance**

- A prize route's end reward is always present exactly once after streaming.
- Ambient loot remains thinned and deterministic.
- The map/elevation tool reports actual generated routes and bridge counts.
- Natural-input tests reach destinations without teleporting over missing links.
- No regression in the current ammo/weapon tests.

### Phase 2 — deliver one complete SkyJump-style vertical slice (P1)

**Goal:** prove the intended game loop with one memorable challenge before building six.

**Recommended slice:** Tree Park → neighbouring roof → a dedicated entrance → short dungeon/traversal course → one Guardian/boss → a fixed reward → an unlocked route/gate.

**Work**

1. Add an explicit world progression data model (e.g. challenge IDs, states `locked/available/cleared`, reward ID, unlock IDs). Avoid scattering progress booleans across `game.gd` and `city_world.gd`.
2. Keep challenge triggers/world geometry in a dedicated module or small scripts, not in a growing `city_world.gd` function.
3. Build one challenge interior or streamed set-piece with:
   - a distinct entrance and readable return route;
   - a traversal problem that uses current grapple/jump/glide/mantle controls;
   - one optional secret or alternate route;
   - one focused encounter (Guardian/boss) with clear telegraphing and a clear completion condition;
   - one fixed reward that is not passed through generic weapon substitution;
   - an unlock that changes something visible in the main world.
4. Keep ordinary city streets calm. Do not set `hostile() == true` globally until the owner explicitly wants roaming enemies. Reuse the boss-only direction or a dedicated encounter spawner instead.
5. Make challenge completion persistent for the session/save model that the owner approves. Decide whether it is a local save or multiplayer-host state before adding co-op.
6. Keep the Moon route visible as a world landmark. Decide whether its final activation requires the challenge set or whether players can reach it early as a self-imposed traversal challenge.

**Likely files:** new `sky/challenges.gd` or dedicated challenge scripts; `sky/city_world.gd` only for destination/anchor registration; `sky/critters.gd` or a focused boss encounter script; `game.gd` for combat completion signals; new tests under `tools/`.

**Acceptance**

- One complete challenge can be discovered, entered, traversed, completed and exited with normal controls.
- Boss encounter is deliberate and isolated; city ambient population remains at the approved level.
- The reward is guaranteed and the world unlock is observable.
- Restart/re-enter behaviour is defined and tested.
- The challenge does not break the ten Arena Match maps or the existing City/Depths/Moon route.

### Phase 3 — scale to six distinct challenges and a coherent reward arc (P1)

**Goal:** restore the six-dungeon/challenge identity without creating six palette-swapped clones.

**Work**

1. Convert the successful vertical slice into reusable *systems* (challenge state, entrance/exit, reward, boss completion, unlock event), not a fixed room layout.
2. Build six distinct layouts at the five existing landmarks plus Tree Park, or move any unsuitable site to a nearby dedicated structure.
3. Give each challenge a different route topology, vertical rhythm, encounter setup, secret and reward. The table in §6.1 is the suggested starting brief.
4. Use biome identity to change both presentation and mechanics where appropriate (e.g. low gravity, wind, slippery ice, weaker jumps, hazard/heat zones). Keep all gameplay modifiers in a shared rule contract, not per-dungeon duplicates.
5. Tie rewards into the current weapon/pickup/ammo economy. Use explicit curated reward entries for the six major rewards.
6. Add a clear progression gate/portal/lift route after the required challenges; leave unrelated city exploration open.
7. Keep the Depths/Hell branch as a parallel route with its existing station progression; don't replace it with the dungeon system.

**Likely files:** new challenge/dungeon modules, `sky/biomes.gd`, `sky/base.gd` only for shared biome/encounter hooks, `sky/city_world.gd` for anchors and travel, `game.gd` for reward/completion integration, tests and docs.

**Acceptance**

- Six challenge anchors exist and are discoverable from the world map.
- Each challenge's macro-layout is visibly different in a top-down/elevation comparison.
- Every challenge has one intended reward, one optional discovery and a defined completion state.
- No challenge can be cleared by walking past its trigger or by a stale boss reference.
- Rebuild with the same seed produces stable challenge geometry/placement.

### Phase 4 — restore the missing signature movement verbs one at a time (P1/P2)

**Goal:** bring the open-world movement closer to SkyJump3D without destabilising the current fast FPS movement.

Implement in this order:

1. **Hoverboard/surf mode.** Double-jump can enter a board state (or an explicitly bound alternate action if that is more readable). Build a real board mesh/model, attach it to the player/viewmodel, tune momentum and steering, add visual banking/trail, and define how it interacts with glide. Do not change the existing air-jump behaviour until the board state is tested.
2. **Wall climb/wall-jump.** Add a clear latch condition, valid-surface filtering, grip/stamina drain and recovery, upward movement and a wall-jump release. Ensure it does not latch to pickups, thin decorative meshes, moving vehicles or invalid surfaces. Preserve grapple and mantle priority.
3. **Ground pound.** Add an intentional dive state, controllable descent, landing impact and recovery window. Only selected breakable/fate platforms or enemies should respond. Do not make every landing destroy geometry.
4. **Rail grind.** Define rails as authored spline/path data with attach, velocity projection, steering, detach and collision rules. Add one test rail in a safe area, then one highway/Tree Park rail. Keep train track collision and rail grinding separate concepts.

Each mechanic gets its own implementation branch/commit, tests and manual playtest notes.

**Likely files:** primarily `game.gd` movement and input, new focused movement modules where practical, `sky/base.gd`/`sky/city_world.gd` for authored surfaces, HUD only for new state feedback, tests.

**Acceptance for each mechanic**

- Dedicated automated movement test with non-zero failure exit.
- Manual keyboard/mouse test in the normal player camera.
- No regression in ground jump, air jump, coyote time, jump buffering, glide, grapple/release, mantle, slide/kick, portals or vehicle entry/exit.
- A short authored route proves the new mechanic has a real use and is not just a toggle.

### Phase 5 — make biomes and the world journey fully coherent (P2)

**Goal:** ensure the City-to-Moon world delivers the biome/vertical journey that the reference game promises.

**Work**

1. Audit all `Biomes.DATA` entries against accessible positions in City World, Tree Park, landmarks, Moon and Depths.
2. Add a generated biome coverage report/map showing which biomes appear, at what height/distance, and what movement rule each applies.
3. Ensure each intended biome has one signature look, one meaningful gameplay rule or interaction, readable platform underside/rim identity and a restrained amount of scenery.
4. Ensure fire/Hell stays in the intended lower band. Keep the platform-0 / Black Gate / Hell progression consistent with current `HELL_FROM = -800` unless explicitly revised.
5. Review `sky/journey.gd` and hard-coded scenery accent colours, particularly Tree Park signage and glow. Do not undo the colour-earned direction.
6. Review platform shape families: boxes, round discs, beams, pads, ledges, moving/decaying platforms and themed surfaces should form a readable weighted mix. Avoid arbitrary randomness that makes jumps unfair.

**Acceptance**

- Every intended biome can be reached in a normal playthrough or via a documented route.
- Each biome has verified presentation and gameplay behaviour.
- Colour/contrast still follows `ART_DIRECTION.md`.
- Platform shapes and sizes support reliable traversal and are tested for clearance/headroom.

### Phase 6 — Moon, Alien Void, planets and co-op (P2/P3)

**Goal:** complete the larger SkyJump journey after the surface world is strong.

**Work**

1. Once City-to-Moon is stable, assess `sky/space.gd` and re-enable it through `CityWorld.uses_space()` or a deliberate world-specific route. Do not simply flip the boolean and assume the whole chapter is ready.
2. Build/verify the Alien Void route, unusual platform behaviours and planet destinations. Preserve streaming/performance budgets and deterministic generation.
3. Define how the Moon/space chapter relates to the six challenges: optional post-game route, final reward, or second progression tier.
4. Only after single-player traversal and challenges are proven, plan open-world co-op. Define authoritative challenge/boss state, player spawn/return rules, pickup ownership, vehicle/train ownership and deterministic world seed first.
5. Do not claim SkyJump parity for co-op until two or more clients can complete the same traversal/challenge without drift or state disagreement.

**Acceptance**

- Moon-to-space transition is naturally reachable and recoverable.
- Planet content streams without gaps or unacceptable frame hitches.
- Co-op synchronises world progression, boss completion and player traversal; pickups/vehicles have an explicit ownership rule.
- Existing Arena Match multiplayer remains unaffected.

### Phase 7 — performance and presentation polish (continuous, evidence-led)

**Goal:** retain the richer CityWorld without sacrificing playability.

**Work**

- Use the Phase 0 baseline after every substantive world-generation change.
- Profile dense core, interiors, Tree Park and vehicles separately. Identify whether cost is draw calls, physics bodies, chunk generation, shader work or node traversal before changing architecture.
- Reuse existing batch/instancing patterns for static city/route geometry where measured; do not merge surfaces that need separate visibility/collision or per-instance animation.
- Consider LOD for distant skyline/landmark detail and distance budgets for moving traffic.
- Keep the route map and screenshot harness up to date. Add screenshots of actual gameplay routes, not only static views.
- Every visual change should be judged against the current psychological-thriller art direction, with one accent at a time and readable pickups/threats.

**Acceptance**

- No scene in the fixed performance suite regresses beyond an agreed tolerance without approval.
- Any optimisation has before/after measurements from the same device/build and a screenshot comparison.
- Gameplay-critical collision and traversal geometry remain unchanged unless separately tested.

## 8. Test and evidence contract

Every implementation task must produce evidence in the final agent report. “It builds” is not enough.

### Required automated checks

- Godot project import/parse and headless startup.
- Existing weapon, portal and pickup tests.
- Every new test returns a non-zero exit code on failure.
- Deterministic generation: same seed gives the same tower/route/challenge counts and stable position/hash data.
- Collision/support checks for every authored platform, bridge, stair, lift landing, rail and reward pad.
- Progression state checks: locked → available → cleared; reward once; unlock once; no stale completion.
- Regression build of all ten Arena Match maps after shared `game.gd` or weapon changes.

### Required natural-input acceptance tests

At minimum, the player must be able to:

1. Leave the home roof and reach a normal hall entrance without teleporting.
2. Enter a hall, move through multiple floors via stairs/lifts and reach the roof.
3. Traverse a skybridge/step route to another roof.
4. Reach the Tree Park from the city, climb a meaningful section with actual inputs, reach the crown and walk at least one real bridge onto a neighbouring roof.
5. Board the train from a station platform while stopped, ride it, and disembark naturally.
6. Enter the car bay, take a parked vehicle, exit safely and drive a real section of highway; hijack a traffic vehicle using normal proximity/input.
7. Reach a challenge entrance, complete the traversal and boss encounter and collect the reward.
8. Reach the Moon by the intended route; travel to platform 0 and return via the existing Depths logic.

A teleport may be used to isolate a subsystem (for example, place a car on a known section of the road for a collision test). It must not be used as evidence that the player can discover/access the feature from the normal world.

### Manual review evidence

- One gameplay recording or screenshot sequence for each accepted natural route.
- One map/elevation image for the city and the six challenge anchors.
- One side-by-side visual comparison for any major Tree Park, biome, building or dungeon art pass.
- A perf table with device, resolution, build SHA, average/min FPS/frame-time, draw calls and active physics objects.
- Explicit list of tests not run, including any limitation on the agent's machine.

## 9. AI-agent operating model

Use agents as separate specialists with clear interfaces. Do not let three agents edit the same Godot files at once.

| Role | What it does | What it must not do |
|---|---|---|
| Analyst | Reads source, traces runtime, maps SkyJump mechanics to Stooge systems and identifies dependencies | No edits, no broad redesign assumptions |
| Planner | Converts approved findings into a small task with exact files, acceptance tests and risks | No edits; no “rewrite the world” plan |
| Implementer | Owns one bounded task and its tests | No unrelated cleanup or cross-phase features |
| Independent reviewer | Reads the diff against the brief and tests, checks edge cases and regression risk | Does not merely repeat the implementer's summary |
| QA/playtest agent | Runs scripted and natural-input scenarios, captures logs/screenshots/perf evidence | Does not call a teleport probe a full playthrough |

**Parallel work:** parallelise read-only research and independent test design. For implementation, use isolated worktrees/branches. Avoid concurrent edits to `game.gd`, `sky/base.gd`, `sky/tower_city.gd`, `sky/city_world.gd`, `sky/paths.gd` or shared pickup/weapon logic. These files form connected runtime contracts.

**Commit discipline:** one independently reviewable work package per commit. The implementer reports the exact files changed, tests run, output, known limitations and the next dependency. The reviewer checks the resulting diff, not just the prose report.

## 10. Copy-ready agent prompts

### Prompt A — read-only SkyJump parity and architecture review

> Work from `city-recovery`. Do not edit, commit, push, publish or deploy.
>
> The Stooge Wars open world is intended as a Godot interpretation of `https://github.com/Chimthuwu/SkyJump3D`, not a conventional GTA city. Read the current SkyJump3D root README, OVERVIEW and TODO, and the current Stooge Wars README, PLAN-SKYWORLD, ART_DIRECTION and relevant source.
>
> Trace the current CityWorld runtime from `game.gd` → `sky/base.gd` → `sky/city_world.gd` / `sky/tower_city.gd` / `sky/paths.gd` / `sky/depths.gd` / `sky/climb.gd` / `sky/wonder.gd` / `sky/critters.gd` / `sky/space.gd`.
>
> Produce a parity table with: SkyJump feature, current Stooge implementation, exact file/function, status (present/partial/missing/disabled), player consequence, dependency and a test needed. Separate intentional scope decisions from confirmed defects. Pay particular attention to traversal verbs, platform routes, six challenge/dungeon structure, boss encounters, biomes, Moon/space, Depths, pickups, vehicles/train and co-op.
>
> Do not follow archived SkyJump documents. Do not infer that all old SkyJump levels should be restored. Do not recommend enabling random enemy swarms globally. Preserve the current City Recovery branch and the current Stooge art direction. Finish with a dependency-ordered list of the five best implementation tasks. No code changes.

### Prompt B — repair test reliability only

> Work from `city-recovery`. This is a test-infrastructure task, not a gameplay task. Do not change game design, weapon balance, world geometry or art.
>
> Repair `tools/pickup_check.gd`, `tools/park_climb.gd`, `tools/highway_drive.gd` and `tools/city_probe.gd` so every failure is machine-detectable and the output cannot claim success after a timeout.
>
> Requirements:
> - Every check contributes to a final failure count; exit non-zero when any check fails.
> - A failed prerequisite aborts dependent test stages.
> - `park_climb` must not continue to bridge tests after a failed tread/crown stage; its bridge test must fail on timeout and must not teleport from the crown to the bridge start while claiming natural end-to-end traversal.
> - Test every generated Tree Park bridge, not only the first.
> - Correct the highway traffic-direction labels for the selected lane; a completed lap is an assertion, not just a log line.
> - Keep teleport probes for isolated tests, but label them as such. Add a separate normal-input route acceptance test where the player is not teleported over the route being tested.
> - Do not alter runtime code except for a small diagnostic hook proven necessary for the tests.
>
> Run the checks, show the actual output and demonstrate that a deliberately forced failure returns a non-zero process exit code. Commit only the test-infrastructure change.

### Prompt C — fix guaranteed exploration rewards

> Work from `city-recovery`. Implement only the route-prize reliability change.
>
> Trace `sky/paths.gd::_route`, `fill_chunk`, `pickups` and `sky/city_world.gd::add_loot`. The route generator marks its far endpoint as `prize`, but CityWorld's generic loot thinning can discard the endpoint reward when the route is streamed.
>
> Add an explicit reward-priority contract so route-end prizes and authored challenge/landmark rewards are guaranteed, while ambient health/ammo/power-up/weapon drops remain deterministically thinned. Keep position deduplication, the 700-item safety cap and deterministic generation. Keep `extras.swap()` for ambient loot if desired, but provide a way for curated rewards to retain their authored weapon identity.
>
> Add tests that prove: the prize endpoint has exactly one reward; its reward survives streaming; ambient drops are still thinned deterministically; repeated chunk visits do not duplicate loot; curated rewards are not substituted. Do not change the overall loot density or ammo semantics in this task. Report exact code path and test output. Commit this task separately.

### Prompt D — implement one SkyJump-style vertical-slice challenge

> Work from `city-recovery` and the approved `OPEN_WORLD_DESIGN.md` brief. Implement one vertical slice only; do not build all six challenges yet.
>
> Recommended location: Tree Park and an adjacent roof, unless the source audit finds a safer existing anchor. The slice must be discoverable from the normal city route and must not require the player to be teleported into it.
>
> Build: a readable entrance → movement/traversal challenge → short distinct interior/set-piece → one controlled Guardian/boss encounter → guaranteed fixed reward → visible world unlock/return route. Keep ordinary streets calm; do not globally enable random hostiles. Do not merge this with Arena Match.
>
> Use a small progression state model with clear IDs/states rather than scattered booleans. Keep the reward explicit and bypass ambient weapon substitution. Preserve CityWorld, Tower City, Tree Park, vehicle/train and Depths/Moon functionality.
>
> First provide a plan with exact files and acceptance tests; wait for review before implementation. After approval, implement the slice in its own commit. Include a natural-input test, a boss completion test, a reward test, screenshots and a list of limitations.

### Prompt E — independent adversarial review

> Review the implementation diff against the approved task and SkyJump3D-aligned open-world brief. Do not edit files.
>
> Inspect the actual code, not the implementer's summary. Look for: route access requiring teleports; invisible collision gaps; lift/stair/bridge endpoint mismatches; a reward being thinned or duplicated; state not resetting on death/re-entry; boss completion being bypassable; global enemy activation; deterministic-seed drift; pickup/ammo regressions; HUD/state feedback gaps; performance regressions; stale docs; tests that print failures but exit zero; timeouts reported as passes.
>
> Run or inspect every relevant test. Return blockers first, each with exact file/function and a reproduction/acceptance test. Distinguish confirmed issues from possible issues. Do not suggest unrelated visual or architectural rewrites.

## 11. First recommended agent sequence

Do not start all phases at once. The most efficient first sequence is:

1. **Analyst:** Prompt A, read-only, to validate the feature mapping and current branch state.
2. **Implementer:** Prompt B, repair test exit codes and false success first.
3. **Reviewer:** independently review Prompt B's diff and deliberately force one failure in each tool.
4. **Implementer:** Prompt C, guarantee path endpoint rewards with regression tests.
5. **Reviewer/QA:** prove the reward survives streaming and ambient loot remains sparse.
6. **Planner:** produce the exact one-slice challenge file plan from Prompt D, with no edits.
7. **Owner review:** approve the vertical-slice concept and its reward/unlock before six challenges are built.
8. **Implementer + reviewer:** build and validate the one slice. Only after that should the six-site challenge plan be rolled out.

Movement parity additions (hoverboard, wall climb, ground pound, rail grind) should be scheduled as individual tasks after the movement baseline exists. Do not combine those changes with the first challenge implementation.

## 12. Definition of done for the overall open-world pass

The open-world work should not be called “SkyJump3D-inspired and playable” until all of the following are true:

- A player can discover and traverse the city naturally without teleporting through missing route connections.
- Tower City halls, roofs and bridges are genuinely usable with normal controls.
- Tree Park is a worthwhile route with a clear entrance, climb, optional branches and verified roof connections.
- Highway vehicles and the train are accessible and controllable by normal player input.
- Procedural route ends reliably reward the player; major curated rewards remain fixed.
- A complete challenge/dungeon/Guardian loop exists and advances visible world progression.
- Biomes change both the world presentation and gameplay in a readable way.
- The Moon and Depths remain reachable and stable; the later space/planet chapter has a clear plan.
- The missing signature movement verbs are either implemented and verified or explicitly marked as an intentional deviation.
- Automated checks fail loudly and return non-zero on defects.
- Performance has a repeatable multi-scene baseline and no unexplained severe regression.
- README/design docs describe the current world, not the deleted compact city, removed crowd file or superseded plans.

---

## 13. Source references used for this plan

### Stooge Wars — `city-recovery`

- [README.md](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/README.md)
- [PLAN-SKYWORLD.md](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/PLAN-SKYWORLD.md)
- [ART_DIRECTION.md](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/ART_DIRECTION.md)
- [game.gd](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/game.gd)
- [sky/base.gd](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/sky/base.gd)
- [sky/city_world.gd](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/sky/city_world.gd)
- [sky/tower_city.gd](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/sky/tower_city.gd)
- [sky/paths.gd](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/sky/paths.gd)
- [sky/depths.gd](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/sky/depths.gd)
- [sky/critters.gd](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/sky/critters.gd)
- [sky/wonder.gd](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/sky/wonder.gd)
- [sky/biomes.gd](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/sky/biomes.gd)
- [Tree Park climb test](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/tools/park_climb.gd)
- [Highway lap test](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/tools/highway_drive.gd)
- [Pickup check](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/tools/pickup_check.gd)
- [City probe](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/tools/city_probe.gd)
- [City screenshots harness](https://github.com/Chimthuwu/stooge-wars/blob/city-recovery/tools/city_shot.gd)

### SkyJump3D reference

- [README.md](https://github.com/Chimthuwu/SkyJump3D/blob/main/README.md)
- [OVERVIEW.md](https://github.com/Chimthuwu/SkyJump3D/blob/main/OVERVIEW.md)
- [TODO.md](https://github.com/Chimthuwu/SkyJump3D/blob/main/TODO.md) — active reference notes; archived docs are historical.
- [index.html](https://github.com/Chimthuwu/SkyJump3D/blob/main/index.html) — current gameplay implementation.

**Audit limitation:** this was a source-and-image review using the GitHub repository contents. I did not run Godot, execute the test scripts, inspect your local working tree or perform a human playthrough. Performance numbers in PLAN-SKYWORLD are recorded project results, not measurements rerun during this audit. Treat all test claims accordingly until the Phase 0 test-contract work is complete.
