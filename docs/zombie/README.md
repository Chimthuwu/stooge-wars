# Zombie Apocalypse

Survival against waves that only grow, on most arenas, alone or in a room. Nobody becomes a zombie:
a death spends one of the group's lives and you respawn.

## Where it lives

| File | What it is |
|---|---|
| `zombie_director.gd` | The mode: opening, waves, prep, spawning, prey, bites, civilians turning, lives, score, the wire |
| `zombie_actor.gd` | One zombie: states, stride-matched animation, attacks on the swing, death |
| `zombie/kinds.gd` | Shambler, runner, brute, crawler, burning, wretch, bloater, armoured: stats, gaits, attacks, the wave mix |
| `zombie/profiles.gd` | The supported maps, their counts, air and words; why the rest are left out |
| `zombie/arena_provider.gd` | Entries, people and dressing for any arena with a walking graph |
| `vice_zombie_provider.gd` | Vice District's own entries and ruin, on top of the shared dressing |
| `zombie/dressing.gd` | The outbreak look: grade, dead lamps and signs, aged materials, wrecks, barricades, fires, litter, blood, writing, smoke, mist. Every change is undone by `cleanup()` |
| `zombie/anatomy.gd`, `zombie/low_hull.gd` | Which part a shot lands on, limbs coming off and staying off, armour, the low hull of a crawler |
| `zombie/occult.gd` | Ritual circles, hands, runs of blood, tallies, drag marks, evacuation posts, ash |
| `zombie/objective.gd` | The wave's errand: power, circle, radio, medical case |
| `zombie/survival_map.gd`, `zombie/outbreak_hud.gd` | The map (key in Controls, M) and the mode's part of the HUD |
| `zombie/score.gd`, `zombie/haunt.gd`, `zombie/voices.gd` | Layered music, what happens when nothing is attacking you, the voices |
| `zombie/soundscape.gd` | Wind, sirens, broadcasts, distant cries, buzzing tubes, fire |
| `tools/bake_zombies.gd`, `tools/zombie_retarget.gd` | Rebuild `zombie_art/` from the Polyy pack and the two CC-BY donors |

## The loop

1. **Opening** (6 s): you start at the map's rally point (the spawn with most ways out and guns
   near it). About 60% of wave 1 stands in a ring 16-40 m out, one on every side that has ground,
   none in view closer than 26 m. Two civilians more than 20 m off have already turned.
2. **Wave**: size `(11 + 6n + 0.7n^2)` x map size x players x difficulty (map size and players: `swarm/population.gd`). They come in knots, in surges
   from two sides at a time, out of sight, on ground the walking graph joins to you; later waves come in
   closer, and from the third some are sent to where you are running. A zombie knows roughly where you
   are, not exactly: it sees ahead of it, hears guns and engines, loses you and searches.
   Some waves have a lean (`Kinds.MOODS`): the horde, a blackout and so on. The last few hunt you.
3. **Errand**: from wave 2, one thing on the map, never required. It is loud and pays in light, supplies or a life.
4. **Prep**: supplies drop and the caches refill.

Guns hold what they hold; ammunition comes from boxes, caches, drops and errands. The group has 4 lives
(+2 per extra player). In a room, a player whose health runs out goes **down** for 30 s; a team mate
beside them for 3.5 s gets them up. Alone, or with nobody standing, it costs a life.

About 26 of a map's people are left in an outbreak (`_thin_crowd`); the others are put away and come back after.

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

## What it costs, and how it is kept down

`tools/zombie_perf.gd` (`ID=`, `WAVE=`, `--screen 1`). RX 6600, 1280x720, wave 8: Vice District 9 -> 39 fps with
111 alive, Neon Shores 5 -> 23 fps with 70 alive (Neon with no zombies at all is about 38).

- A zombie further than 8 m off collides and thinks every 2nd, 4th or 6th tick and coasts between (`coast`).
- Prey is looked for in 16 m cells, and only the three nearest people are looked at.
- A dead or flickering sign is only rewritten when it changes: writing to a `Label3D` rebuilds its mesh.
- Fire and smoke past 60-170 m is not simulated.
- On a machine that falls behind, fewer are alive at once; the wave is the same size.

## Checks for the second overhaul

`tools/zombie_body_check.gd` (parts, limbs, crawlers, armour, senses, climbing, ammunition, fire, errands, map),
`tools/zombie_play.gd` (a computer survivor that measures pressure: `ID=`, `POLICY=move|hold`, `FROM=` wave,
`SECS=`; `--headless --fixed-fps 60`), `tools/zombie_shot.gd` (`ID=`, `ONLY=`, `--screen 1`; pictures).
It walks, never tires and hardly misses, so its low damage figures say little about a person.

`zombie_art/parts/` (`tools/zombie_parts.gd`), `zombie/audio/` (`tools/make_zombie_audio.py`) and `zombie/art/`
(`tools/make_zombie_art.py`) are original, or cut from the credited models above.
