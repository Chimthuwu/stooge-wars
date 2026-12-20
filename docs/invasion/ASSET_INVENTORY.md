# Invasion asset inventory

Every row was loaded and posed in Godot 4.7.2 (Compatibility renderer) by `tools/invasion_asset_audit.gd`, and
rendered by `tools/invasion_animation_check.gd`. Grades: A rigged with idle, walk or run, attack and death;
B rigged with some of those missing; C rigged but nothing moves it; D no rig; E will not load;
R animated by moving rigid parts (not skeletal). A clip only counts if it bends the mesh.

**52 candidates: 26 ready, 23 incomplete, 3 rejected.**
`(repo)` is copied to `art/invasion/creatures`; `(placeholder)` to the git-ignored `art/invasion/placeholders`;
the rest stay in `Z:\GITHUB\_ASSETS\invasion_originals` (see `tools/invasion_manifest.json`).

## Ranked shortlist for the first roster

Only the drone, giant mutant, alien bug and roach really match the dark biomechanical direction. Most complete
CC0 creatures are bright cartoon models: fine as placeholders, not as the final look. The paid PSX Sci-Fi
Creatures pack below is the largest single improvement available.

| Rank | Creature | Role | Grade | Why / what is missing | Evidence |
|---|---|---|---|---|---|
| 1 | PSX Drone `psx_drone` | Grunt drone | A | Best art fit of everything found. All six states read clearly. | [sheet](evidence/psx_drone.jpg), [video](evidence/psx_drone.mp4) |
| 2 | Spider `qspider` | Spider parasite swarm | A | Strong walk, attack and death. No run clip; speed up the walk. | [sheet](evidence/qspider.jpg), [video](evidence/qspider.mp4) |
| 3 | Roach `roach` | Insect swarm | A | Good insect silhouette. Walk doubles as run. Placeholder (share-alike). | [sheet](evidence/roach.jpg) |
| 4 | Alien Bug `alien_bug` | Parasite crawler | B | Dark and organic. Idle, run and two attacks; no death. | [sheet](evidence/alien_bug.jpg) |
| 5 | Giant Mutant `giant_mutant` | Brute / mini-boss | A | Dark and organic. Run but no walk; 79k triangles, so one or two alive at once. | [sheet](evidence/giant_mutant.jpg), [video](evidence/giant_mutant.mp4) |
| 6 | The Suture `suture` | Mutated astronaut elite | A | Every state comes from the CC0 animation library. Placeholder. | [sheet](evidence/suture.jpg) |
| 7 | Robot Enemy Legs Gun `bot_legs` | Security robot | A | Complete and light. Cartoon styling. | [sheet](evidence/bot_legs.jpg), [video](evidence/bot_legs.mp4) |
| 8 | Wasp `qwasp` | Flyer | B | Attack, death and flight; no idle, which a flyer can do without. | [sheet](evidence/qwasp.jpg) |
| 9 | Raptor (re-skin as hunter) `raptor` | Fast hunter | B | Good walk, run and bite. Needs a death and idle. About 0.4 m wide, 2.5 m long as authored. | [sheet](evidence/raptor.jpg), [video](evidence/raptor.mp4) |
| 10 | Mantis Blade (voxel) `pf_mantis` | Insectoid warrior | A | Complete, but voxel style clashes with the rest. Placeholder. | [sheet](evidence/pf_mantis.jpg) |
| 11 | Enemy Large `enemy_large` | Armoured warrior | A | Complete. Bright cartoon look. | [sheet](evidence/enemy_large.jpg) |
| 12 | Astronaut `astronaut` | Infected crew | A | Complete, 24 clips. Reads as a person more than a monster. | [sheet](evidence/astronaut.jpg) |
| 13 | Mushroom King `mushroom_king` | Temporary hive boss | A | Complete but comic; stand-in only. | [sheet](evidence/mushroom_king.jpg) |

Props and hazards: `egg` (static prop), `tentacle` (stationary, idle and attack).
All 52 side by side: [evidence/lineup.jpg](evidence/lineup.jpg). Full set of sheets and videos:
`Z:\GITHUB\_ASSETS\invasion_originals\_evidence`.

## Downloaded and tested (complete)

| Creature | Source | Licence | Rigged | Bones | Animations | Godot Tested | Grade | Recommended Role |
|---|---|---|---|---|---|---|---|---|
| PSX Drone `psx_drone` (repo) | [heyheythere](https://heyheythere.itch.io/psx-aliens) | CC BY 4.0 | yes | 18 | 6 (idle, walk, run, attack, death, hit) | yes | A | biomechanical drone |
| Roach `roach` (placeholder) | [Danimal (original model: Atmostatic)](https://opengameart.org/content/roach-game-ready-and-animated) | CC BY-SA 3.0 | yes | 54 | 10 (idle, walk, run, attack, death) | yes | A | insect swarm |
| Forest Monster `forest_monster` | [Cestmir Dammer (CDmir)](https://opengameart.org/content/forest-monster) | CC0 | yes | 76 | 6 (idle, walk, attack, death) | yes | A | brute / boss |
| Giant Mutant `giant_mutant` (repo) | [Eldritch Grim](https://opengameart.org/content/giant-mutant) | CC0 | yes | 22 | 6 (idle, run, attack, death) | yes | A | brute / boss |
| Alien (green, big) `grey_a` | [Quaternius](https://poly.pizza/m/HYUUkdugoP) | CC0 1.0 | yes | 45 | 14 (idle, walk, run, attack, death) | yes | A | alien warrior |
| Alien (Ultimate Monsters) `grey_b` | [Quaternius](https://poly.pizza/m/RRliSQBP7r) | CC0 1.0 | yes | 43 | 14 (idle, walk, run, attack, death, hit) | yes | A | classic alien |
| Enemy Large `enemy_large` (repo) | [Quaternius](https://poly.pizza/m/UgBmRVnQ9h) | CC0 1.0 | yes | 43 | 14 (idle, walk, run, attack, death, hit) | yes | A | armoured warrior |
| Spider `qspider` (repo) | [Quaternius](https://poly.pizza/m/yRYJiAJyiM) | CC0 1.0 | yes | 39 | 5 (idle, walk, attack, death) | yes | A | spider parasite |
| Squidle `squidle` | [Quaternius](https://poly.pizza/m/54QyRcsogk) | CC0 1.0 | yes | 43 | 8 (idle, run, attack, death, hit) | yes | A | tentacled flyer |
| Hywirl `hywirl` | [Quaternius](https://poly.pizza/m/zjr7CmWGER) | CC0 1.0 | yes | 38 | 8 (idle, run, attack, death, hit) | yes | A | flyer |
| Ghost `um_ghost` | [Quaternius](https://poly.pizza/m/Iip30bDHmu) | CC0 1.0 | yes | 38 | 8 (idle, run, attack, death, hit) | yes | A | cloaker |
| Armabee Evolved `armabee_evo` | [Quaternius](https://poly.pizza/m/GcttdvsqsQ) | CC0 1.0 | yes | 13 | 8 (idle, run, attack, death, hit) | yes | A | armoured flyer |
| Dragon Evolved `dragon_evo` | [Quaternius](https://poly.pizza/m/LlwD0QNUPj) | CC0 1.0 | yes | 46 | 8 (idle, run, attack, death, hit) | yes | A | flying boss |
| Mushroom King `mushroom_king` | [Quaternius](https://poly.pizza/m/grnFTziU8u) | CC0 1.0 | yes | 43 | 14 (idle, walk, run, attack, death, hit) | yes | A | hive boss stand-in |
| Blue Demon `blue_demon` | [Quaternius](https://poly.pizza/m/S7jYW6Amye) | CC0 1.0 | yes | 43 | 15 (idle, walk, run, attack, death, hit) | yes | A | brute |
| Monkroose `monkroose` | [Quaternius](https://poly.pizza/m/j4rVPvxyLg) | CC0 1.0 | yes | 43 | 14 (idle, walk, run, attack, death, hit) | yes | A | leaper |
| Robot Enemy `bot_small` | [Quaternius](https://poly.pizza/m/1gNo5ezvmr) | CC0 1.0 | yes | 15 | 7 (idle, walk, run, attack, death) | yes | A | security robot |
| Robot Enemy Legs Gun `bot_legs` (repo) | [Quaternius](https://poly.pizza/m/lFZfDh2hzP) | CC0 1.0 | yes | 15 | 7 (idle, walk, run, attack, death) | yes | A | security robot |
| Robot Enemy Large `bot_large` (repo) | [Quaternius](https://poly.pizza/m/mPDR0L5uKx) | CC0 1.0 | yes | 15 | 8 (idle, walk, run, attack, death) | yes | A | heavy robot |
| Robot Flying Gun `bot_flyer` | [Quaternius](https://poly.pizza/m/UDTM6X1y9a) | CC0 1.0 | yes | 12 | 6 (idle, walk, run, attack, death) | yes | A | drone robot |
| Mech `mech` | [Quaternius](https://poly.pizza/m/D5wW2jDO42) | CC0 1.0 | yes | 13 | 17 (idle, walk, run, attack, death, hit) | yes | A | heavy robot |
| Hazmat `hazmat` (repo) | [Quaternius](https://poly.pizza/m/z3TSQYx1Kn) | CC0 1.0 | yes | 43 | 17 (idle, walk, run, attack, death, hit) | yes | A | infected scientist |
| Astronaut `astronaut` (repo) | [Quaternius](https://poly.pizza/m/3hC2i0CTuO) | CC0 1.0 | yes | 62 | 24 (idle, walk, run, attack, death, hit) | yes | A | mutated astronaut |
| The Suture `suture` (placeholder) | godver3 (https://itch.io (godver3, Derelict Horrors: The Suture, free)) | Derelict Crew licence (no redistribution); animations CC0 | yes | 65 | 8 (idle, walk, run, attack, death, hit) | yes | A | mutated astronaut boss |
| Mantis Blade (voxel) `pf_mantis` (placeholder) | PixelForge 3D (https://itch.io (PixelForge 3D, Sci-Fi Characters free demo)) | Commercial licence (no raw redistribution) | yes | 11 | 12 (idle, walk, run, attack, death, hit) | yes | A | insectoid warrior |
| Chitin Defender (voxel) `pf_chitin` (placeholder) | PixelForge 3D (https://itch.io (PixelForge 3D, Sci-Fi Characters free demo)) | Commercial licence (no raw redistribution) | yes | 11 | 12 (idle, walk, run, attack, death, hit) | yes | A | armoured alien |

## Downloaded but incomplete

| Creature | Source | Licence | Rigged | Bones | Animations | Godot Tested | Grade | Recommended Role |
|---|---|---|---|---|---|---|---|---|
| Alien Bug `alien_bug` (repo) | [CDmir](https://opengameart.org/content/alien-bug-animated) | CC0 | yes | 30 | 4 (idle, run, attack) | yes | B | spider parasite |
| Grub `grub` | [br-n518](https://opengameart.org/content/low-poly-mutant-creature) | CC0 | yes | 9 | 3 (walk, run, attack) | yes | B | crawling larva |
| Raptor (re-skin as hunter) `raptor` (repo) | [pistachio](https://opengameart.org/content/low-spec-velociraptor) | CC BY 4.0 | yes | 41 | 6 (walk, run, attack) | yes | B | quadruped/biped hunter |
| Boar (charger stand-in) `boar` | [Teh_Bucket](https://opengameart.org/content/boar) | CC0 | yes | 32 | 3 (walk, attack) | yes | B | quadruped charger |
| Wolf Mutant `wolf_mutant` | [Prjsj8guge (animations are Mixamo)](https://opengameart.org/content/wolf-mutant-3d) | listed CC0; Mixamo terms forbid raw redistribution | yes | 49 | 4 (walk, attack) | yes | B | mutant hunter |
| Alien (blob) `blob_alien` | [Quaternius](https://poly.pizza/m/sUTLXji0aL) | CC0 1.0 | yes | 4 | 9 (idle, walk, attack, hit) | yes | B | comic alien |
| Enemy Flying `enemy_flying` | [Quaternius](https://poly.pizza/m/kzpT6fNmM5) | CC0 1.0 | yes | 4 | 8 (idle, attack, death, hit) | yes | B | flyer |
| Wasp `qwasp` (repo) | [Quaternius](https://poly.pizza/m/3aQgc75sUR) | CC0 1.0 | yes | 29 | 3 (run, attack, death) | yes | B | flyer |
| Tentacle `tentacle` (repo) | [Quaternius](https://poly.pizza/m/BR1vpIvvvv) | CC0 1.0 | yes | 21 | 4 (idle, attack) | yes | B | hive hazard |
| Eye Drone `eye_drone` | [Quaternius](https://opengameart.org/content/sci-fi-essentials-kit) | CC0 | yes | 8 | 6 (idle, attack, hit) | yes | B | flying security drone |
| Quad Shell `quad_shell` | [Quaternius](https://opengameart.org/content/sci-fi-essentials-kit) | CC0 | yes | 28 | 8 (idle, walk, run, attack, hit) | yes | B | quadruped robot |
| Trilobite `trilobite` | [Quaternius](https://opengameart.org/content/sci-fi-essentials-kit) | CC0 | yes | 20 | 9 (idle, walk, run, attack, hit) | yes | B | crawler robot |
| Zombie Runner `zombie_runner` | [Polyy.AI](https://polyy.ai) | CC0 | yes | 52 | 5 (idle, walk, attack) | yes | B | infected human |
| Zombie Brute `zombie_brute` | [Polyy.AI](https://polyy.ai) | CC0 | yes | 52 | 5 (idle, walk, attack) | yes | B | infected human |
| Zombie Bloater `zombie_bloater` | [Polyy.AI](https://polyy.ai) | CC0 | yes | 52 | 5 (idle, walk, attack) | yes | B | infected human |
| PSX Zombie `lbl_zombie` | Lowbit Lab (https://itch.io (Lowbit Lab, PSX Horror NPCs and Monsters, free sample)) | CC0 | yes | 20 | 3 (idle, walk, attack) | yes | B | infected human |
| PSX Undead Dog `lbl_dog` | Lowbit Lab (https://itch.io (Lowbit Lab, PSX Horror NPCs and Monsters, free sample)) | CC0 | yes | 23 | 3 (idle, walk, attack) | yes | B | quadruped swarm |
| Polyy Alien Soldier `alien_soldier` | [Polyy.AI](https://polyy.ai) | CC0 | yes | 52 | 25 (idle, walk, attack) | yes | B | alien infantry (retargeted) |
| Polyy Alien Enforcer `alien_enforcer` | [Polyy.AI](https://polyy.ai) | CC0 | yes | 52 | 25 (idle, walk, attack) | yes | B | alien infantry (retargeted) |
| Polyy Alien Astronaut `alien_astronaut` | [Polyy.AI](https://polyy.ai) | CC0 | yes | 52 | 25 (idle, walk, attack) | yes | B | alien infantry (retargeted) |
| Void Kraken (voxel) `pf_kraken` | PixelForge 3D (https://itch.io (PixelForge 3D, Sci-Fi Characters free demo)) | Commercial licence (no raw redistribution) | rigid parts | 0 | 8 (idle, walk, run, attack, death, hit) | yes | R | giant boss |
| Octaminator `octaminator` | [Teh_Bucket](https://opengameart.org/content/octaminator) | CC0 | yes | 49 | 1 (walk) | yes | B | tentacled horror |
| Alien Bug Egg `egg` (repo) | [John Maksym](https://opengameart.org/content/alien-bug-egg) | CC BY 3.0 | no | 0 | 0 (none mapped) | yes | D | egg prop |

| Creature | What is missing |
|---|---|
| `alien_bug` | Idle, run, two attacks. No walk or death. |
| `grub` | 92 triangles, flat colour; a placeholder-quality swarm unit. |
| `raptor` | No idle or death clip. Walk and run are subtle. Long root offset to strip. |
| `boar` | Faces -Z (manifest turns it). Walk and attack only. |
| `wolf_mutant` | Blocky; walk and attack borrowed from its separate Mixamo files; walk has root motion. |
| `blob_alien` | 4 bones; barely articulates, and its death clip only tips the whole body. |
| `enemy_flying` | 4 bones; its flight clip only bobs the whole body, so it does not count as locomotion. |
| `qwasp` | Flyer: no idle. 6 unweighted vertices. |
| `tentacle` | Stationary hazard: idle and attack only. |
| `eye_drone` | Subtle motion, no death clip. |
| `quad_shell` | No death clip. |
| `trilobite` | No death clip. |
| `zombie_runner` | no run, death |
| `zombie_brute` | no run, death |
| `zombie_bloater` | no run, death |
| `lbl_zombie` | no run, death |
| `lbl_dog` | no run, death |
| `alien_soldier` | Idle, walk and attack borrowed from the Polyy zombie rig; no death or run. |
| `alien_enforcer` | Idle, walk and attack borrowed from the Polyy zombie rig; no death or run. |
| `alien_astronaut` | Idle, walk and attack borrowed from the Polyy zombie rig; no death or run. |
| `pf_kraken` | No skeleton: animated rigid parts. |
| `octaminator` | One weak walk clip and no textures after conversion. |
| `egg` | Prop. Converted without textures. |

## Rejected

| Creature | Source | Licence | Rigged | Bones | Animations | Godot Tested | Grade | Recommended Role |
|---|---|---|---|---|---|---|---|---|
| Codersan Alien Monster `codersan` | codersan (https://itch.io (codersan, Alien Monster)) | no licence file in the download | yes | 68 | 2 (none mapped) | yes | C | horror humanoid |
| Low-spec Reticulan `grey_retro` | [surt](https://opengameart.org/content/low-spec-reticulans) | CC0 | no | 0 | 0 (none mapped) | yes | D | classic grey |
| Exploding Spider-Demon `spider_demon` | [Lucian Pavel](https://opengameart.org/content/exploding-spider-demon) | CC0 | no | 0 | 0 (none mapped) | yes | D | static parasite |

| Creature | Why |
|---|---|
| `codersan` | clips do not move it; no licence; missing texture |
| `grey_retro` | static, unrigged, loads untextured and in separate parts |
| `spider_demon` | static, unrigged, untextured |

## Audited but not shortlisted

The first sweep covered 146 model files. The ones not in the table above:

| Source | Files audited | Result | Why not taken further |
|---|---|---|---|
| Quaternius Ultimate Monsters (Poly Pizza mirror) | 45 | 43 A, 2 C | A representative set of the alien-like ones is in the manifest; the rest are farm and fantasy creatures. |
| Poly Pizza singles | 31 | 25 A, 5 B, 1 C | Humans, duplicates and off-theme models. |
| Polyy.AI 3D Aliens | 16 | 16 B | Social, idle and float clips only. Three are in the manifest with borrowed zombie clips. |
| Polyy.AI 3D Zombies | 16 | 16 B | Idle, shamble, drag, attack, reach. No run or death. |
| PixelForge 3D demo | 14 | 12 A, 2 R | Voxel style; mostly player characters. |
| Lowbit Lab sampler | 6 | 6 B | Idle, walk, attack only. |
| Quaternius UAL 1 and 2 | 2 | A, B | Animation libraries, not creatures. 43 clips each, 65-bone humanoid rig. |

OpenGameArt also has the CC0 [50+ Monsters Pack 3D](https://opengameart.org/content/50-monsters-pack-3d)
(downloaded, not audited: a candidate for more creatures).

## Requiring manual acquisition, and paid options

See [MANUAL_DOWNLOADS.md](MANUAL_DOWNLOADS.md). Nothing was bought.

## Environment, effects and audio (scouted, not downloaded unless noted)

| Kind | Asset | Licence | Note |
|---|---|---|---|
| Environment | [Quaternius Modular Sci-Fi MegaKit](https://quaternius.com/packs/modularscifimegakit.html) | CC0 | Over 270 modular pieces; the free Standard tier is a subset. |
| Environment | [Quaternius Sci-Fi Essentials Kit](https://quaternius.com/packs/scifiessentialskit.html) | CC0 | Downloaded. Props and three enemies. |
| Environment | [Kenney Space Station Kit](https://kenney.nl/assets/space-station-kit) | CC0 | Over 80 models, glTF included. Check previews for corridor pieces. |
| Environment | [Kenney Modular Space Kit](https://kenney.nl/assets/modular-space-kit) | check on page | Modular rooms. |
| UFO, teleporter, airlock | [BlockImagine Sci-Fi Outpost](https://1camou.itch.io/sci-fi-outpost-blockimagine) | CC0 | 31 blocky models including a saucer with a ramp and 7 rigged creatures. |
| Props | [Soresa free stylized sci-fi](https://soresa-assets.itch.io/free-stylized-sci-fi) | check on page | 16 models with LODs and colliders, corridor pieces. |
| Eggs | [Alien bug egg](https://opengameart.org/content/alien-bug-egg) | CC BY 3.0 | Downloaded and converted (`egg`). |
| Effects | [Kenney Particle Pack](https://kenney.nl/assets/particle-pack) | CC0 | Sparks, smoke, electricity sprites: teleport, shields, beams. |
| Effects | [Kenney Splat Pack](https://kenney.nl/assets/splat-pack) | CC0 | Splats to tint as alien blood or acid. |
| Effects | [Kenney Smoke Particles](https://kenney.nl/assets/smoke-particles) | CC0 | Spores and bursts. |
| Audio | [80 CC0 creature SFX](https://opengameart.org/content/80-cc0-creature-sfx) and [#2](https://opengameart.org/content/80-cc0-creture-sfx-2) | CC0 | Alien, bug, roar, attack and death voices. |
| Audio | [Alien animal sounds](https://opengameart.org/content/alien-animal-sounds), [alien sound](https://opengameart.org/content/alien-sound) | CC0 | Small sets. |
| Audio | [Kenney Sci-fi Sounds](https://www.kenney.nl/assets/sci-fi-sounds) | CC0 | Engines, lasers, explosions. |
| Audio | [Sci-Fi Sound Effects Library](https://opengameart.org/content/sci-fi-sound-effects-library) | CC BY 3.0 | Alarm loops and ambiences. |
| Audio | [Frequency static](https://opengameart.org/content/frequency-static-sound-effects) | CC0 | Distorted radio. |
| Audio | [Sci-fi World Swarm](https://epicstockmedia.itch.io/sci-fi-world-swarm) | paid | Hive and hatchery ambience. |

The game already has gore (`riding.gore`), portal effects and synthesized creature audio (`sky/hell_audio.gd`);
reuse those before adding files. No vent-crawling sound was found.
