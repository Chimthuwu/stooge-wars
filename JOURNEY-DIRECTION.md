# Journey: what it should be

The owner's own notes on playing the first slice, kept in one place so the next agent has the intent
and not only the inventory. **This file holds intent. `AGENTS.md` holds what is built.** Where they
disagree about facts, `AGENTS.md` wins; where they disagree about what the game should feel like,
this wins.

Written 2026-12-13, after a playthrough of the start and the climb.

**One world (owner, 2026-12-16):** Journey is not a separate map. It is the City-to-Moon world
entered at its bottom — the crypt and Depths around -1000 m — climbing the same vertical route
to platform 0 and the city above. Design the climb as the underside of the city world, not as a
standalone level pack.

## The three complaints that set all of this

1. **The dungeon start is uneven.** Some of it — parts of the dungeon, the enemies — is done well,
   and the owner likes it. Other parts have **too much stuff in them**, and that stuff is
   **underdeveloped**: it reads as half-assed 3D. Cramped, but not in a good way. It has to look
   like a **visual work of art** — the enemies and the way they are sequenced included.
2. **The platforming is too easy and too predictable.** The spiral after the first boss is "just
   jumping in a circle and there's nothing to it". Falls that put you back on the nearest checkpoint
   are "really lame" and make the climb trivial.
3. **Too much satanic imagery, too early.** Hold it back. Keep blood moon / the satanic set pieces on
   standby for later, and go for dark magic and psychosis now.

## The ambiguity, stated plainly

This mode is meant to feel like **a hallucination — a bad trip, someone losing their mind** while
climbing as high as they can. That makes two things true at once, and they are easy to confuse:

- **Wrongness is the point.** Rooms that lie, geometry that breathes, figures that are not there.
  The player should not trust the place.
- **Wrongness is not roughness.** Psychosis is not an excuse for an untextured box in the middle of a
  room, or twenty props crowding a corridor. A viewer reads "wrong on purpose" and "not finished" as
  different things, and the second one breaks the first. Every authorial object must be something
  the eye can name and the mind can be unsettled by, or it should not be there.

So the standing rule for the art:

> **Deliberate or absent.** No placeholder forms in view, no filler props, no clutter standing in
> for detail. Few strong things, composed, beat many weak things filling the frame. If a room needs
> more detail, it needs better detail, not more objects.

This is the same rule `ART_DIRECTION.md` already states as "Few things, with meaning" and as
readability: the threatening and the usable read first, scenery stays darker and duller.

## Tone: what is in, what is on standby

**In — this is the mode's voice:**

- **The watching eye.** The key image of the whole game. Anything new gives it somewhere to watch
  from, and it stays central.
- **Hooded figures and ghosts.** Silent, at the edge of sight, gone when looked at.
- **Insects.** The owner's favourite. More, and creepier behaviour, is always welcome. **Hooded insect
  figures** are explicitly wanted — the two images crossed.
- **Underground and dark tunnels**, and **structures hanging in the sky like the one you wake in** —
  a spawn-platform look that comes back as you climb.
- Hallucination as the art direction: bad trip, sleep paralysis, a mind inventing the world.

**On standby — keep for later, do not add now:**

- **Satanic / ritual set pieces** (the `sky/hell_profane.gd` pieces, altar and the rest). The owner
  wants them saved for later rather than spread through the early game. The crypt face already built
  stays as the quieter, older face — pull it back, don't build on it.
- **Blood moon.** The idea: once the player reaches the city and the moon, the moon is a blood moon,
  and the hell imagery arrives with it. Then the way back down becomes hell. Not before.

The target is **dark magic and psychosis**, not hellfire and not the devil.

## The start (the Undercrypt) — what to fix

The owner likes the framing of the start and likes the enemies. The problems are crowding and
finish, not the concept.

Work to do, in the owner's terms:

- **Audit for clutter.** `sky/hell_crypt.gd` (the vaulted crypt, built as nine masonry meshes) and
  `sky/hell_gore.gd` (one merged mesh per room) fill the rooms. Find every prop that exists only to
  fill space and either make it mean something or take it out.
- **Read the set on entry.** For each room, decide what the eye must catch first — one image, then
  the second, then the way on. The owner's complaint about sequencing ("the way it's sequenced") is
  this: the order the player meets things should be composed, not accumulated.
- **Give fights room.** Cramped is a gameplay problem as well as a visual one: check each room's
  fight against the creatures that spawn there, and the camera in first person.
- **Enemies are the strong part.** Keep the creatures and their entrances at the quality they are
  at; if something in a room is underdeveloped next to them, the creature is the standard, not the
  other way round.

## The climb — platforming

**What is built** (`AGENTS.md` has the full inventory): a 41-platform spiral round the Guardian's
Domain that rises when she dies (`hell_level._ascent`, 2 m per step, a rest every tenth); then 20
landings 146 m apart reached by pads (`PAD_RISE`, `hell_level._stages`), with six level stretches
(`COURSES`) after landings 2, 5, 8, 11, 14 and 17; a fall of 90 m below the last landing you stood on
puts you back on it (`hell_campaign._climb`, "BACK TO THE LAST LEDGE").

**What the owner wants instead:**

- **The spiral stops being a circle.** Platforms that **move**, that are **temporary** (disappear),
  that **form patterns** — something to read and time, not a fixed staircase. A spiral can stay as
  the spine; it cannot be the whole experience.
- **Many ways up, not one path.** Mirrors or variants of each other — "many different possibilities,
  each constantly evolving". Two routes that both work beat one route that is longer.
- **Falling is not a teleport.** No respawn onto the nearest checkpoint. Keep falling until you land
  on something, then climb again from there. That is the single most important change to the feel:
  a fall should cost height and time, not reset a scene.
  - This needs **something to land on all the way down** — the climb is 20 × 146 m, so a fall from
    near the top is a long descent. Design the lower halves as real, landable space.
  - It also means the 90 m fire rule and the "BACK TO THE LAST LEDGE" message have to go or change
    once that exists. Do not simply delete the safety net before the catch exists.
  - **Why this is not a one-line change** (checked in the code, 2026-12-13): each landing is raised
    only once you stand on the one below (`hell_campaign._raise_stage`), so the 146 m under a landing
    is empty air down to the fire at the bottom of the world, about 2.9 km. Deleting the 90 m
    teleport today would turn every fall into a two-and-a-half minute drop into the fire, which
    returns you to the same checkpoint anyway (`depths.hell_start`). The catch geometry has to be
    built first: decks under all 20 landings and the six stretch decks, each with its own way back up,
    and `tools/hell_play.gd` taught to climb out of one. Then the teleport can go.
- **Horizontal mixed with vertical, more horizontal than now.** The trampoline pads are liked for
  the vertical, and the level stretches are liked for the horizontal. Interleave them much more:
  bounce up, travel sideways, bounce again, at different scales and angles.
- **Different challenges keep it alive**: timing, carrying something, being chased while you make
  the jump, a gap that closes, a route that changes while you are on it.

## Biomes up the climb (not built)

The owner's idea, and it uses the machinery that already exists:

- **Landing on a platform of a certain biome transforms the world.** Do it through the existing
  biome flow (`enter()`, `_blend_air()`, `Batch.set_look()`, per-region air in `hell_world`), never a
  second trigger. The climb already has regions (`hell_level.REGIONS`, `hell_world.REGION_AIR`) as the
  seam for this.
- The ladder, low to high: a **glitch / broken-television** biome, a **pure psychosis** biome, an
  **ASCII** biome where the environment itself turns to text — then, higher still, **merge those with
  the hell biome** to introduce it. The merge is how hell is meant to arrive: earned, not announced.

## Enemies later: the cloaked cultists (owner, 2026-12-14)

The hooded figures — the ones standing round you when you wake (`hell_tricks.setup`), the follower
that comes nearer every time you look away, the figures the climb puts out, the ring of a fit, and the
colossal vigil in the Chain Cloister — are the best of the cast to the owner and should become an
enemy **later on**. As built they are visions (`sky/hell_tricks.gd`, `_hooded()`), so they cannot be
shot and cannot hurt anybody, and that must stay true for the visions: a figure that is a lie must
never be a fight. The enemy is a separate creature built on the same silhouette, not the same object
with damage switched on.

What it should be:

- **Slow, patient, and wrong.** They walk rather than run, they do not flinch, and a shot that lands
  should barely stop them. They close from a distance and are dangerous close up, where the insects
  are fast and nervous at range; that contrast is the point.
- **They gather.** One is a warning; three coming along the same corridor is the danger. Put them on
the landings and in the rooms where there is room to see them coming.
- **Faces.** The hood and the mounted eye (`sky/eyes.gd`, `mounted()`) stay exactly as they are. A cultist
  that loses its hood is not a cultist.
- **Fight them with the framework that exists:** a kind in `sky/creature.gd` / `sky/enemy_kinds.gd`,
  authored on request through `Critters.authored` in the way the climb's insects and apes already are,
  with the dead staying dead and the counts coming from the landing as the monkeys' do. No new
  spawning machinery.
- **Nothing from another game.** The hood, robe and eye are the game's own (see `ART_DIRECTION.md`).

## What "done" looks like here

- Walking into a room or onto a landing, the picture reads as composed: one clear image, the danger
  readable, the way on visible, and nothing in view that looks like it was left half-built.
- The climb is not solvable by holding forward and timing one repeated jump.
- A fall costs height and time; the player comes back from where they landed, not from a menu.
- The hallucination is carried by intent — the eye, the hooded figures, the insects, the tricks —
  not by visual noise.
- What is there can be fought and what is not there can be shot at: a fit's figures and toys carry a
  body a bullet stops on, and a hit ends them. They still never hurt you, never block you and never move
  you. A hallucination that ignores the gun reads as scenery, not as a threat.
- Hell and the satanic set pieces have not arrived yet.

## Rules for whoever picks this up

- World generation stays deterministic: seed from position or IDs. Moving and temporary platforms
  must be safe for this — base their motion on time or a seeded phase, not on `randf()` at build.
- Tricks (`sky/hell_tricks.gd`) never add, move or remove collision. Moving platforms are level
  geometry, not tricks; keep them in the level and keep tests able to find them.
- The eye stays central. New maps and screens get somewhere for it to watch from.
- Headless tests prove collision and flow; **they say nothing about how it looks.** Use
  `tools/journey_shot.gd` and `tools/beast_shot.gd` and actually look at the pictures.
- When the built state changes, update `AGENTS.md`. When the intent changes, update this file.
- Nothing here authorises deleting the existing start or climb wholesale. The owner likes the start's
  framing and the enemies; this is a quality pass and a rework of the platforming, not a reset.
