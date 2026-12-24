# Arsenal

22 weapons. Guns are unlimited in every arena and in the city.

## Code

| What | Where |
|---|---|
| Gun models (held, third person, pickups) | `gun_kit.gd` |
| Pulse Rifle (slot 4) and Hellion Beam Cannon (slot 21) | `energy.gd` |
| Everything that flies or sprays: flame, tracers, pellets, discs, rocket, grenades, nails | `shot_art.gd` |
| Shrink and crush | `shrinking.gd` |
| Burning and spreading fire | `burning.gd` |

A new projectile belongs in `shot_art.gd`, built from the same parts as the gun that fires it.

## Rules

- **Beam Cannon:** 12 damage every 0.1 s, 48 m, heat instead of ammo (3.6 s to overheat).
- **Shrink:** 8 s at 40% size, 1.5x damage taken. A normal-sized enemy who walks, runs or lands on you crushes you.
- **Fire:** the flamethrower sets fighters, civilians and creatures alight for 3.5 s, 5 damage every 0.5 s.
  Touching a burning body passes it on for the time the carrier has left, so two bodies cannot keep each
  other alight. Walls block it; team mates do not catch light. The machine that lit a fire does the damage,
  other machines only draw it. Burns draw no blood.

## Online

`MapCatalog.VERSION` is 13, so rooms refuse older builds. Shrink, squash and burn travel in `fx` messages.

## Pickup spread

`game._spread_guns` adds guns to large maps (at least 55 m apart, at most 56 extra, one or two Beam Cannons).

`game._spread_supplies` does the same for health and power (2026-12-25 sweep, measured with `tools/pickup_audit.gd`). Health fills until no walkable point is farther than 70 m from a pack (cap 26 extra). Maps spanning 160 m or more get a Mayhem pack, 220 m a Fury, 420 m a second Mayhem, each far from the spawns, indoors or high. A dead-end path with nothing within 25 m gets a health pack (at most five). Before the sweep Blackwater Lock had two health packs and 175 m to the nearest, Fogbound one, Vice 252 m, Redline 414 m; now the worst is 70 to 110 m on every map (Jurassic's 2 km island still reaches 155 m). Both rules read only the map, so every machine agrees. `tools/pickup_audit.gd` also lists pickups no bot can walk to (high perches the pads and grapple serve) and bare dead ends.
Before and after, as guns placed / different kinds / share of the walkable area with a gun nearby:

| Map | Before | After |
|---|---|---|
| Bridgeworks | 14 / 11 / 100% | 15 / 12 / 100% |
| Reactor Foundry | 13 / 10 | 14 / 11 |
| Helix | 14 / 9 | 15 / 10 |
| Salvage Yard | 14 / 12 | 15 / 13 |
| Psychosis Basin | 13 / 10 | 14 / 11 |
| Deck16 | 13 / 10 | 14 / 11 |
| Quarry | 14 / 10 / 80% | 29 / 16 / 100% |
| Dustbowl | 14 / 8 / 64% | 32 / 16 / 93% |
| Lowline | 13 / 11 / 62% | 17 / 14 / 77% |
| Blackwater | 13 / 9 / 48% | 24 / 14 / 85% |
| Vice District | 32 / 13 / 95% | 42 / 14 / 96% |
| Orbital | 13 / 10 | 15 / 12 |
| Kickflip District | 13 / 7 / 71% | 23 / 14 / 97% |
| Neon Shores | 14 / 7 / 56% | 35 / 15 / 90% |
| Fogbound | 13 / 12 / 95% | 16 / 13 / 100% |
| Jurassic | 13 / 10 / 5% | 45 / 16 / 14% |

Jurassic is a 2 km island and stays sparse by design of its size. `tools/arsenal_audit.gd` prints these.

## Assets

All weapon and projectile art is generated in code. The gun packs in the local asset library are modern
military models or 2D sprites and did not fit.

## Checks and pictures

`tools/energy_check.gd` (beam, shrink, crush, fire), `tools/five_guns_check.gd`, `tools/weapons_overhaul_check.gd`.
Pictures (windowed, `--screen 1`): `arsenal_shot.gd`, `shot_art_shot.gd`, `fire_shot.gd`.
