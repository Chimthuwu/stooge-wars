# Sky world: rebuilding SkyJump3D's best ideas in Godot

Status: steps 1 to 4 have a first cut: movement, endless streaming sky, two worlds (tower city and
great tree) with the map tool, three biomes (jungle, rave, glitch) with shoving monkeys, long views of
each world, and a moon in each with its own way up. Not built
yet: underground below platform 1, other planets, dungeons, monkeys shared between players, bots in
the sky.

## What was studied

The newest code, `Z:/GITHUB/_GAMES/SKYJUMP3D` (branch `live`, commit 7720ca9, same as GitHub): its
README, overview, the world rules in `todo.md`, and the world generator, biomes and grapple. Not every
line. The published site is older than this folder and does not have the Wildwood jungle world.

## Why new levels came out the same

The rule they were first built to is still written in the code: every new level must feel like the same
game as level 1, with the same hub network, moon, hell platforms and dungeon framework, changing only
the looks and dungeon themes. Three levels built that way were later cut as clones.

Wildwood replaced the towers with trees and has its own heights, bosses and dungeons, but it is still
laid out by the same shared network function with a different shape passed in.

## The fix: share the parts, never the layout

| Shared by all worlds | Owned by each world |
|---|---|
| Movement, grapple, glide, weapons | Where you start |
| Platform behaviours (moving, crumbling, bouncy) | How platforms are arranged, and its own code for it |
| Creature behaviours | Which layers exist above and below, in what order |
| Biome system, streaming, multiplayer | How you travel between them, and its landmarks |

A world is its own small script that answers one question: "what is in this chunk of space?" There is no
base layout to copy. A tower city can scatter rooftops; a great tree can wind branches around a trunk;
neither inherits from the other.

Guard rails:
- Build two very different worlds early (tower city and great tree), before adding content.
- A map tool draws each world from the side and from above. If two look alike, the new one is not done.
- No rule anywhere says a world must resemble another.

## World rules carried over from your SkyJump notes (31 October)

- Every world contains all the biomes.
- Underground caverns run down to platform -666. Fire and hell appear only below that.
- Psychosis is horror mixed with psychedelia: sickly violet, acid green and magenta, never fire.
- Every world has a moon, space planets and six dungeons. Where they are and how you reach them belongs
  to the world.
- Each world starts you at its own height and place, with its own landmark in view.
- Platforms vary in shape and size. A biome shows on a platform's underside and rim; plain platforms get
  a grey underside and hazard stripes. (Your notes list this as a proposal.)
- Reaching the lowest platform opens 14 to 112 more.
- Up to six players, with the host choosing co-op or free-for-all.

## What we keep

- **Open exploration in every direction.** Down to numbered platform 1 and below into negative numbers,
  underground and hell. Up to clouds, the moon and other planets.
- **Fall forever.** Miss everything and you drop back in from the top of the sky.
- **Biomes that change the whole world** when you land: sky, light, platform skin, props, weather,
  music, creatures and one rule (jungle weakens jumps, ice slides). Neighbouring platforms at a similar
  height share a biome.
- **Creatures that change with the biome.** One monkey: shoves you in the jungle, dances with glow
  sticks at the rave, stutters and teleports in the glitch.
- **Movement:** grapple, double jump, glide, then hoverboard, wall climbing, ground pound, rail grinding
  and vehicles.

Starting movement values: gravity 30, jump 11.5, second jump 10, run 9, glide fall 3 for 8 seconds,
grapple range 110, pull 85, top speed 46.

The six dungeons built for the unused level "The Between" are a ready stock of ideas.

## What we change

- **Streaming world.** Build only the chunks near the player, from a shared seed. This is what makes
  "no limits" affordable. Space is reached by travelling, with the world re-centred so distant physics
  stays accurate.
- **Dungeons as their own scenes.** A huge landmark on the horizon; step through its door and the inside
  loads separately. Rooms are hand-made pieces, then a boss, then a rare gun.
- **Small files.** One job each, in a `sky/` folder. The arena shooter stays as its own menu choice, and
  the 3,600-line `game.gd` does not grow.
- **Performance from day one.** Repeated platforms and props drawn in batches; the web build is measured
  at each step.
- **Multiplayer.** Today each player's game is trusted. Shared creatures need one player to run them.

## Steps (each one ends in something you can play)

1. **Movement playground.** A few platforms. Tune grapple, glide and jumps until flying around is fun.
2. **Endless sky.** Streaming platforms, numbers going down, fall-and-loop.
3. **Two worlds.** Tower city and great tree, plus the map tool. This is the test of the whole approach.
4. **Biomes.** Jungle, rave, glitch, with creatures that push you.
5. **The ends.** Platform 0 opening into underground and hell; clouds to moon.
6. **Co-op.**
7. **First dungeon.** Halloween house, boss, rare gun.
8. Vehicles, planets, more worlds and dungeons.

Steps 1 to 3 come first. If movement is not fun or the two worlds feel alike, we fix that before anything
else.

## Decided on 8 December

- Look: trippy, mixed with the arena shooter's grit, and much darker. Parts of it become a horror game.
- No building or mining.
- Co-op and two teams (neon green, neon purple), plus bots with several difficulty levels, in both the
  arenas and the open world. The arenas have this now.
- All weapons with unlimited ammo for now; pickups are health, unlimited energy and extras. May change.
- Sprint uses an energy bar that refills.

## Still open

- Which extras matter: the home base guide and missions, gore, enemy voices, score?

## Built: depths, planets, pathways, enemies

Layout (metres, +y up): platform n >= 0 is at y = 6n, n < 0 at y = 3n. Code, all in `sky/`:

- `layer.gd`: what the world asks of a layer.
- `depths.gd`: platforms 1 and 0, caverns, -666, hell to -1000. Fire only below -666.
- `space.gd`: Mars, Jupiter, Saturn, The Rot, Osis, past the moon.
- `paths.gd`: scattered routes between y 18 and the build top.
- `enemy_kinds.gd`, `critters.gd`, `enemy_bar.gd`: swarmers, fodder, fighters, elites, bosses.

Checked by script with the game's movement: every step of the city descent (0 to -1000), the first 79 steps of
the tree's, and the city's stepping rocks to all five planets.

Still open:

- No hand play: balance, hazards and boss fights are untuned.
- Not tried: grapple routes, pathway jumps, the tree's planet route, multiplayer, running the web build.
- Depths seal, ruin collapses, creatures and bosses are local to each player.
- Bosses pass through rock. The slide kick does not hit creatures.
