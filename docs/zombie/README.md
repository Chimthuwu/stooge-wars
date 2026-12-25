# Zombie Apocalypse

Survival against waves that only grow, on most arenas, alone or in a room. Nobody becomes a zombie:
a death spends one of the group's lives and you respawn.

## Where it lives

| File | What it is |
|---|---|
| `zombie_director.gd` | The mode: opening, waves, prep, spawning, prey, bites, civilians turning, lives, score, the wire |
| `zombie_actor.gd` | One zombie: states, stride-matched animation, attacks on the swing, death |
| `zombie/kinds.gd` | Shambler, runner, brute, crawler, burning: stats, gaits, attacks, the wave mix |
| `zombie/profiles.gd` | The supported maps, their counts, air and words; why the rest are left out |
| `zombie/arena_provider.gd` | Entries, people and dressing for any arena with a walking graph |
| `vice_zombie_provider.gd` | Vice District's own entries and ruin, on top of the shared dressing |
| `zombie/dressing.gd` | The outbreak look: grade, dead lamps and signs, aged materials, wrecks, barricades, fires, litter, blood, writing, smoke, mist. Every change is undone by `cleanup()` |
| `zombie/soundscape.gd` | Wind, sirens, broadcasts, distant cries, buzzing tubes, fire |
| `tools/bake_zombies.gd`, `tools/zombie_retarget.gd` | Rebuild `zombie_art/` from the Polyy pack and the two CC-BY donors |

## The loop

1. **Opening** (6 s): you start at the map's rally point (the spawn with most ways out and guns
   near it). About 60% of wave 1 stands in a ring 16-40 m out, one on every side that has ground,
   none in view closer than 26 m. Two civilians more than 20 m off have already turned.
2. **Wave**: the rest come in knots of 1-5 from the side that has had fewest, out of sight, on
   ground the walking graph joins to you. Size `(8 + 5n + 0.55n^2)` x map scale x players x
   difficulty. Runners and crawlers join from wave 2, brutes from 3, the burning from 4. When few
   are left they all hunt you.
3. **Prep** (20 s): far stragglers are cleared, a health pack drops by each player and a gun every
   other wave.
4. Ambient and converted zombies never count toward a wave, so they cannot hold one open.

The group has 4 lives (+2 per extra player). The outbreak is lost when they are spent or nobody is
left standing.

## Gaits

A clip's natural speed is measured at bake time (foot contact). In play the rate is
`seen speed / (natural speed x model scale)`, held to a stride of 0.42-3.2 s. Brute, crawler and
burning walk at the top of that range, so their feet slide 10-20% at full pace.

## Maps

Supported: Vice District, Lowline, Neon Shores, Kickflip District, Salvage Yard, Redline City,
Bridgeworks, Reactor Foundry, Helix Station, Psychosis Basin, Deck 16 (local import only), Orbital
Siege, Fogbound, Stone Quarry, Dustbowl Divide and Blackwater Lock.

Not supported: Jurassic Island (its own park-survival rules and dinosaur hunters), Midnight
Interchange (still being built), and City to Moon and Journey (open worlds, not arenas).

## Checks

- `tools/zombie_vice_check.gd`: the whole loop on Vice through the menu.
- `tools/zombie_maps_check.gd`: every supported map opens, is dressed off the walking lines and
  restored afterwards, and the gaits keep step.
- `python tools/local_room_check.py`: two instances on a local relay (`tools/zombie_room_check.gd`).
- `tools/zombie_shot.gd -- <dir> <map id> [gait]`: before and after pictures, and gait strips.
  Always run it with `--screen 1`.

## Assets considered

| Candidate | Licence | Verdict |
|---|---|---|
| Polyy.AI 3D Zombies Pack (16 models) | CC0 | Kept: the best faces and clothes. Its walk clips are slow-motion, which caused the sliding |
| Quaternius "Animated Zombie" | CC-BY 3.0 | Motion only: run, stride |
| bachosoftdesign "Zombie" | CC-BY 3.0 | Motion only: lurches, crawls, deaths, scream, headbutt |
| Quaternius CC0 zombies | CC0 | Different rigs, toy-like look: not used |
| Lowbit PSX zombie, nurse, cop | CC0 | Only idle, walk and attack: not used |
| OpenGameArt "Zombie - Fully Animated" | CC0 | 2D sprites: not used for 3D actors |
| KAG3D itch.io, CGTrader | Paid or unclear | Not used |
| Kenney Car Kit 3.1 | CC0 | Wrecks, cones and debris |

## Second overhaul: audit and state (2026-12-25, in progress)

`tools/zombie_play.gd` is a computer survivor that plays the mode with the real controls (`ID=`, `POLICY=move|hold`,
`SECS=`, `LEVEL=`; run with `--headless --fixed-fps 60`). What it measured before any change, 150 s on six maps:
0-20 damage taken, no deaths, wave 1 never over in under 81 s and unfinished at 150 s on three maps.

Defects found, not yet fixed:
- Zombies stop dead against geometry (speed 0 in CHASE), so the last few of a wave can take a minute or two to arrive.
- Too few and too slow to threaten: rarely more than 5 within 12 m.
- `prey()` senses players by radius; there is no sight, last-seen place or search.
- A player in a vehicle cannot be bitten, and running zombies down costs the vehicle nothing.
- Guns are unlimited and health packs return in 8 s, so nothing has to be managed.
- `gore.gd` stops laying stains for good at 9600 in a match.
- A crawler's hull is an upright capsule, shorter than the body it stands for.

Done: thumper, glaive, arc and lightning chains, sticky mines and lodged saws now find zombies (`game._foes`);
the models have levels of detail.

Made and **not yet used by the game**: `zombie_art/parts/` (heads and limbs cut from every model by
`tools/zombie_parts.gd`, for dismemberment; the rigs have no scale tracks, so a lost limb can be a collapsed bone
plus a stump), `zombie/audio/` (47 sounds and four music loops, `tools/make_zombie_audio.py`) and `zombie/art/`
(decals, `tools/make_zombie_art.py`). All original.
