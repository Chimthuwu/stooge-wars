# STOOGE WARS — Full Graphical Deep Audit & Visual Overhaul

## Mission

Conduct a comprehensive graphical audit of the entire game, then implement substantial visual improvements. This is an implementation assignment, not an audit-only report. Improve environments, weapons, characters, sprites, vehicles, lighting, materials, animation and combat effects while preserving gameplay and the game's identity.

Target a gritty, stylised futuristic dystopia with the architectural clarity of classic Unreal Tournament, the atmosphere of Quake and the environmental richness of modern cyberpunk games. Do not blindly imitate their assets or turn every environment into neon-lit concrete.

## 1. Repository discovery and baseline

Repository: https://github.com/Chimthuwu/stooge-wars

Inspect the actual current checkout and `AGENTS.md`. Record HEAD, branch, dirty files and other agents' active worktrees. Do not reset, clean or overwrite another agent's work. Coordinate with ongoing Journey and vehicle-arena development. Use isolated worktrees and focused commits if parallel work is necessary.

Start with these known entry points, verifying current paths and symbols before editing:

| Area | Starting points |
|---|---|
| Arena construction | `arena_builder.gd`, `extra_levels.gd`, `quarry_expanse.gd`, `dustbowl_divide.gd`, `map_catalog.gd` |
| Rendering and mode setup | `game.gd`, `settings.gd` |
| Character construction | `fighter.gd` and its actual mesh, wardrobe and animation dependencies |
| Vehicles | `arena_riding.gd`, `arena_vehicles.gd` and their dependencies |
| Journey | `sky/hell_crypt.gd`, `sky/hell_level.gd`, `sky/hell_world.gd`, `sky/hell_visions.gd`, `sky/hell_psychosis.gd`, `sky/hell_toys.gd` |
| City to Moon | `sky/city_world.gd`, `sky/base.gd` |
| Verification | `tools/arena_shot.gd`, `tools/arena_check.gd`, `tools/ramp_check.gd`, `tools/run_tests.sh`, `export_presets.cfg` |

Discover all weapon mesh builders, first-person viewmodels, third-person held models, pickup renderers, sprite atlases, shaders, material factories, particle systems, imported assets and animation controllers. Trace their callers; do not assume filenames. Check new Lowline, Blackwater Lock and Vice District builders if present, without duplicating unfinished map work.

Capture baseline screenshots at identical camera positions and settings for every available arena, Journey's starting crypt and exterior, City to Moon, every weapon, representative characters and vehicles. Include close-ups, normal gameplay distance and dark/bright conditions. Record resolution, renderer, graphics preset, FPS/frame times, draw calls, memory and loading times where measurable. Headless tests alone cannot establish graphical quality.

Create `docs/graphics-audit.md` with asset/scene, source path, screenshot, observed problem, likely root cause, proposed fix, priority and performance risk. Rank problems by visibility during actual gameplay. Fix root causes before decorative work.

## 2. Visual direction and depth hierarchy

Build depth at three scales:

- Macro: silhouettes, elevation, architectural mass, landmark composition and foreground/midground/background separation.
- Medium: recesses, trim, bevels, structural frames, panel joints, machinery, vents, doors and material transitions.
- Micro: appropriate normal maps, roughness variation, restrained wear, decals and small surface details.

Use restrained, coherent palettes per map. Reserve emissive colour for actual light sources, signage, hazards and gameplay information. Maintain readable shadows and silhouettes. Avoid indiscriminate bloom, fog, chromatic aberration, excessive grime, random greebles and flat unlit surfaces. More polygons alone are not an improvement.

Establish a reference-quality environment corner, weapon and character before propagating the approach. Compare them against baseline in-engine, then extend proven techniques across the game.

## 3. Environment and architecture pass

Audit every arena, not just the newest maps. Preserve collision, traversal, spawn positions, cover, sightlines, navigation and map identity unless a separately approved gameplay fix is required.

- Replace obvious primitive-looking architectural surfaces with layered construction: structural columns, recessed panels, trim bands, door frames, ceiling supports and believable junctions. Use small bevels or bevel-normal techniques to catch light. Keep decorative geometry out of traversal envelopes.
- Fix stretched UVs, inconsistent texel density, obvious tiling, z-fighting, coplanar surfaces, missing faces, seams and intersecting props. Use world-aligned mapping selectively where suitable; avoid breaking imported UVs.
- Build a reusable material library for concrete, painted steel, bare metal, rubber, glass, asphalt, stone and organic surfaces. Use physically plausible albedo, roughness, metallic and normal inputs; concrete must not behave like polished metal. Verify texture colour space and normal orientation in Godot.
- Use large-scale colour variation and localised wear at contact points, water runoff, damaged edges and machinery. Do not apply identical noise to every surface.
- Give each room a focal point, distinct silhouette and believable purpose. Use readable signage and environmental storytelling rather than filling empty spaces with random crates.
- Add depth beyond arena boundaries through skyline silhouettes, distant structures and layered atmosphere. Keep non-playable background geometry cheap and clearly separated from accessible routes.

### Map-specific priorities

| Map / world | Direction |
|---|---|
| Deck16 | Preserve classic layout and industrial identity. Replace green goo with animated molten lava; use emissive crust, flowing channels and controlled local orange lighting. Preserve hazard behaviour. Upgrade dated wall/floor/ceiling materials without flattening contrast. |
| Salvage Yard | Heavy structural frames, machinery, worn metal and coherent salvage dressing; preserve ramp/deck access. |
| Bridgeworks | Strong bridge silhouettes, structural joints, believable railings and clearly readable grapple surfaces. |
| Helix Station | Bring materials toward the atmospheric Journey crypt reference where appropriate, while preserving its own architecture. |
| Psychosis Basin | Distinct rock/concrete/metal transitions, depth around bridges and clear playable edges. |
| Stone Quarry | Layered rock faces, machinery, dust and terrain variation; maintain clear vehicle paths. |
| Dustbowl Divide | Wind-worn surfaces, atmospheric distance and recognisable road landmarks without obscuring targets. |
| Lowline, if present | Lived-in future housing district: patched concrete, warm windows, murals, markets and cold infrastructure lighting. |
| Blackwater Lock, if present | Monumental flood infrastructure: water stains, sluice gates, maintenance lights and readable elevation changes. |
| Vice District, if present | Dark glass, brushed metal, club entrances, signage and selective magenta/cyan lighting. Avoid neon saturation everywhere. |
| Journey | Preserve the excellent initial crypt as the quality benchmark. Extend its atmosphere into new spaces without reintroducing clutter or altering hallucination mechanics. |
| City to Moon | Improve skyline depth, facade variation, street materials and atmospheric transitions while respecting streaming budgets. |

Enumerate any additional maps in the current catalog and audit them too.

## 4. Lighting, shaders and rendering

Inspect the current renderer, WorldEnvironment configuration, arena key lights, material flags and `settings.gd` quality presets. Diagnose washed-out textures by checking albedo, ambient energy, exposure, tonemapping, fog, colour space and material roughness before increasing saturation.

- Give each environment a deliberate key/fill/accent lighting scheme. Establish contrast through lighting direction and local pools of light, not crushed blacks.
- Use emissive surfaces with appropriately placed local lights where real illumination is needed; emission alone does not guarantee nearby surfaces receive light.
- Improve contact shadows, shadow bias and shadow reach. Prevent floating props and characters, acne, peter-panning and excessive shadow aliasing.
- Evaluate SSAO, SSIL, reflection probes, SSR, baked lighting or other supported techniques against the actual Godot renderer and procedural map architecture. Do not enable unsupported features or assume runtime-generated maps can use baked lightmaps without preparation.
- Use reflection and roughness variation to distinguish polished surfaces from worn surfaces. Avoid mirror-like floors everywhere.
- Tune fog for scale and depth without hiding opponents or vehicle hazards. Keep glow restrained and preserve highlights.
- Ensure Low/Medium/High/Ultra presets actually control expensive features. Preserve existing accessibility controls, especially Journey flashes/distortion. No mandatory expensive global effects.

## 5. Weapons — complete visual overhaul

Inventory every weapon from the actual registry and render each in first person, third person and pickup form. Include alternate-fire presentation where applicable.

- Preserve weapon identity but replace primitive stacks of boxes/cylinders with coherent silhouettes and layered construction. Add shaped receivers, barrel assemblies, grips, housings, vents, fasteners, energy chambers and moving components where appropriate to the fictional design.
- Establish distinct material families: coated metal, exposed machined metal, polymer grips, heat-worn parts and controlled emissive energy elements.
- Improve first-person framing, hand placement, proportions and perspective. Weapons must not cover excessive screen space, clip into the camera or obscure aiming.
- Keep first-person, third-person and pickup variants visually consistent. Use simpler geometry at distance while retaining recognisable silhouettes.
- Align muzzle effects with actual muzzle transforms; preserve projectile origins and gameplay timing. Check recoil, idle sway, equip, reload where present, firing and alternate-fire animation. Add visual motion only where it does not change mechanics.
- Improve pickup presentation and rotation/lighting if appropriate. Maintain clear distinction between weapons at gameplay distance.
- Give energy weapons, explosive weapons and conventional weapons distinct visual feedback rather than identical flashes and particles recoloured.

Do not change damage, rate of fire, spread, ammo, projectile behaviour, hitboxes or weapon balance as part of the art pass.

## 6. Characters, sprites and animation

Treat 'sprites' as the complete player/enemy presentation pipeline: actual 2D sprites or billboards where used, plus the existing 3D fighters and their customisation system. Discover which representations exist before modifying them.

- Audit body silhouettes, topology, normals, shading, joint transitions, hands, faces, hair, clothing and accessories. Correct visible seams, detached limbs, clipping and unnatural intersections.
- Improve depth through coherent anatomy, material separation, fabric folds, layered clothing, armour thickness and controlled highlights. Preserve the existing character creator's options, species, wardrobe, saved appearances and body controls.
- Test minimum/maximum customisation values and representative combinations, including hair, clothing and body shapes. Do not fix one default character by breaking the others.
- Improve eyes, hair and skin shading without waxy skin, plastic hair or excessive gloss. Preserve the game's stylised aesthetic.
- Audit animation transitions for idle, sprint, jump, land, strafe, crouch, slide, grapple, aiming, firing, vehicle entry/exit and death where implemented. Improve visual weight and continuity without changing movement physics.
- Check foot contact, hand-to-weapon alignment, vehicle seat poses and third-person weapon attachment.
- For actual sprite sheets, fix inconsistent scale, pivots, silhouettes, frame alignment, alpha fringes, texture filtering and animation timing. Use directional lighting or normal-map support only if appropriate to the existing sprite style. Do not upscale pixel art with blurry filtering.
- Improve hooded cult figures and other existing Journey enemies without reviving retired jump scares or changing encounter logic.
- Verify team colours and opponent visibility under every map's lighting.

## 7. Vehicles and combat effects

Improve hover cars and bikes with coherent bodywork, recessed mechanical detail, readable headlights, engine/thruster treatment, material variation and contact/hover cues. Preserve dimensions, collision, seats, camera, steering and network behaviour. Test visual changes in motion, not just stationary screenshots.

Audit muzzle flashes, tracers, projectiles, impact sparks, smoke, explosions, energy effects, damage feedback, trails and existing environmental particles. Use layered effects with distinct timing and silhouettes. Add surface-appropriate impact effects where supported. Keep particles pooled or bounded, respect quality settings and prevent excessive flashes or screen obstruction. Do not alter damage or collision through cosmetic effects.

## 8. Parallel work ownership

Assign separate workstreams with explicit file ownership:

1. Environment and rendering: material library, lighting, map dressing and environment screenshots.
2. Weapons and combat presentation: weapon models, attachments, viewmodels, pickups and weapon effects.
3. Characters and vehicles: fighter meshes, sprites, animation, wardrobe and vehicle visuals.

One integration owner handles shared `game.gd`, `settings.gd`, common shaders/material APIs and final export. Agree interfaces before editing shared files. If working alone, execute these workstreams sequentially. Do not have multiple agents independently rewrite the same material system or shared scene builders.

## 9. Performance and asset discipline

Use the existing batching/instancing approach where appropriate. Do not batch moving, animated or gameplay-controlled meshes into static geometry. Reuse meshes/materials, cache generated textures, use mipmaps, sensible texture compression, LOD and distance culling. Keep collision meshes simple and separate from cosmetic detail. Avoid per-frame allocations and unbounded particle emitters.

Prefer original procedural art or properly licensed assets. Document asset source, licence and attribution. Avoid large downloads or duplicated textures without checking disk space.

Proposed performance target: at identical settings, resolution and representative workload, keep median frame time within 10% of baseline and investigate any p95 frame-time regression above 15%. Aim for stable 60 FPS at 1080p on the target hardware where the baseline supports it. These are targets, not measured results. If quality gains require a larger cost, expose them through a higher preset and report the tradeoff. Measure on the same machine and do not invent benchmark numbers.

## 10. Implementation sequence and acceptance gates

1. Inventory and baseline: capture actual gameplay screenshots, identify visual defects and their code paths.
2. Reference pass: one environment corner, one weapon, one character. Establish the material/lighting conventions and compare before/after.
3. Broad implementation: apply proven techniques to all maps, weapons and characters; finish vehicles and effects. Maintain an audit checklist so nothing is silently skipped.
4. Integration: resolve shared-file changes, test settings, save compatibility, multiplayer presentation and all game modes.
5. Visual QA: capture matching before/after screenshots; inspect gameplay video or live play for clipping, flicker, animation and effects.
6. Delivery: run relevant regressions, export and verify the actual Windows build.

Acceptance requires visibly improved depth at normal gameplay distance, not just close-up screenshots. Every available map and weapon must be accounted for. No missing textures, new shader errors, broken customisation, obstructed routes, altered hitboxes, invisible enemies or unintentional gameplay changes.

## 11. Verification and playable delivery

Inspect `tools/run_tests.sh` and run the current relevant arena, ramp, menu, beauty, bot, weapon, character, vehicle, Journey and multiplayer checks. Discover exact test names from the current tree. Add targeted checks for new material/shader contracts, mesh validity, attachment transforms and quality preset behaviour where feasible. Do not weaken existing assertions to pass.

Use actual visual playtests: every arena, vehicles on/off, every weapon firing and alternate fire where available, representative character configurations, Journey and City to Moon. Verify host/client consistency. Compare screenshots with matching camera, resolution and exposure. Record any tests that cannot be performed and why.

Integrate only completed work; preserve other agents' unfinished changes. Follow the repository's current integration policy. Do not merge conflicting WIP blindly.

Check disk space before export. Preserve the previous playable executable. Export using the existing Windows Desktop preset to `Z:\GITHUB\Arena PewPew builds\IonCircuit.exe` (verify current launcher contract). Maintain `C:\Users\Serge\Desktop\Stooge Wars.lnk` and its icon. Launch through the shortcut itself and verify the actual game window and representative gameplay. Do not claim the export or playtest succeeded if it was not performed.

## 12. Final report

Deliver `docs/graphics-audit.md`, before/after screenshots, benchmark results, files changed, commit SHAs, test results, known limitations, asset licences and build/shortcut verification. Identify every remaining visual defect or performance tradeoff. Report what was actually implemented rather than what was planned.

**The objective is genuine visual depth: environments that feel constructed rather than assembled from primitives, weapons that feel like designed objects, and characters that feel cohesive and grounded in the world. Do not stop at a report, a texture swap or a global post-processing filter.**
