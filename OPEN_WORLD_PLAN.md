# Open world: the plan for the psychedelic free roam

**Status: first version built 2026-12-30** (`dream/`, map 22; what exists is in `AGENTS.md`). Not built yet:
dinosaurs and hogs shared between players in a room. The hoverboard is dropped (owner, 2026-12-30). Written with the owner. Where it disagrees with
`OPEN_WORLD_DESIGN.md` or `ART_DIRECTION.md` about the new open world, this is the newer intent (the
old "colour is earned" restraint does not bind it). `AGENTS.md` still says what exists.

## The brief

A mind-blowing, explorative, psychedelic platformer: chaotic, fun, imaginative. Chunks of the existing
levels meshed together, trains and roads through trippy tunnels, biomes that change the world and the
people in it, hallucinations. It began as SkyJump3D.

**Decided**

- Built from scratch. The current City to Moon world is only more building blocks.
- Platform 0, the way Hell opens, and the moon are kept as mechanics.
- You wake on a small, strange platform with the world visible all round, above and below. **Which one is
  random, at the start and after every death** (see Waking up).
- Any way up ends at the moon, and the climb is hard.
- **Composed, not tossed together** (2026-12-30): the level pieces stand in seven lotus cities, each a mandala
  in one palette with its own monument. Beautiful and strange, and from the street you hardly know you are high up.
- **Platform 0 is far down in the dark, and looks like the end.** Land on it and two or three more steps
  appear. The way on is never a spiral, never the same shape twice running, and never shows its end.

## The world, top to bottom

| Layer | What it is | Built from |
|---|---|---|
| **The Moon** | The end of every climb. Low gravity, and the thing looking back at you | New; `sky/moon.gd` |
| **Space** | Low gravity islands, each its own biome: arcade asteroids, a rave station, a glitch debris field | Orbital Siege, Helix, `sky/space.gd` |
| **Heaven** | Above the clouds: white, gold, choirs, slow falling. Too calm. Something is off | Fogbound's mist, Bridgeworks trusses as harps, new cloud pieces |
| **The cloud wall** | The hard upper stretch: wind, lightning, moving iron | Yard cranes, Blackwater gantry, Quarry bridge |
| **The neon sky** | Cities hung at angles, linked by rail and road | Redline, Neon Shores, Vice, Midnight, today's city |
| **The wild** | Floating country: jungle, desert, swamp | Jurassic, Dustbowl, Quarry |
| **The low town** | Lived-in and eerie | Lowline, Kickflip, Fogbound |
| **Platform 0** | The last quiet spot | As today |
| **The Depths** | Things go wrong | Vice sewer and subway, Psychosis Basin, Foundry |
| **Purple hell** | The mind going: insects, eyes, cult | Journey's climb |
| **The underworld** | Horror, rot, fire: the real bottom | Bayou Butchery, hog county, the fire Hell |

Deck 16 is left out: it is converted from the owner's UT99 copy and cannot be redistributed.

## Set pieces worth building

- **The waking stones.** Each a small strange slab with its own idea: a bed and a lamp; a bus stop with no
  road; a bath full of stars; a lift with no building; a diner booth, food still hot.
- **The line that goes everywhere.** One railway loops the layers: through a jaw-shaped tunnel, a
  kaleidoscope tube where the biome flips every few seconds, a vertical corkscrew, out past the moon.
- **The stampede.** In jungle, road traffic becomes dinosaurs. Ride the herd, or get flattened.
- **The falls that fall upward,** carrying you to the next layer if you can hold the line.
- **The upside-down district:** a city hung over your head that you can reach and stand on.
- **The sleeper.** A skyline far off that is a giant figure. Get close and its ribs are walkways.
- **The Pearly Turnstiles:** a heaven built like a transit station, where the trains stop.
- **The Last Poopies,** still open for business, at the bottom of the world.

## Waking up

- Many waking stones, spread through the low town, the wild and the lower neon sky. One is picked at
  random at the start and after each death, never the same one twice running and never near where you died.
- None stands at or above the cloud wall, so dying is never a lift towards the moon.
- Die below platform 0 and you wake at a random spot in the layer you died in, so dying is not a free way
  out of Hell either (proposed; not yet confirmed).
- Each spot is checked before use: solid ground, nothing hostile close by, and a way on in sight.
- Online, friends start a match on the same stone; after a death each wakes on their own.
- Falling past the lowest open floor is not a death: that still brings you back in from space.

## Biomes

Landing on a marked platform changes the surroundings, the people, the creatures, the sound and one
movement rule.

| Biome | People become | Creatures | Movement |
|---|---|---|---|
| Jungle | green skin, leaf hair, tails | dinosaurs; traffic turns to stampede | heavy air |
| Psychosis | violet, extra eyes | insects, cultists | the air lies |
| Swine Country | snouts, grime | hogs, zombie hogs | mud drags |
| Heaven | pale gold, halos | watching winged things | slow falls |
| Rave | glowing hair | dancers | low gravity |
| Snow | frost skin, hoods | | ice |
| Glitch | torn, miscoloured | | misfiring jumps |
| Arcade | flat bright blocks | | snappy jumps |
| Hellscape | ash and horns | the Journey bestiary | burnt air |

Later candidates from SkyJump3D: Kaomoji, Beach, Shroom, Flesh Nest, Storm, Haunted. Also Desert.

### People who change with the world

Each keeps a base look and the biome dresses it. Colours change at once; ears, tails, horns and outfits
follow a few people per frame, nearest first, so the change ripples outward. **Your own character
changes too** (proposed; not yet confirmed).

## Enemies

Each lives in its own territory, so the world is not one constant fight.

- **Jurassic:** dinosaurs and stampedes.
- **Journey's real creatures:** cultists (the hooded fighters), imps, crawlers, flayed, abominations,
  spitters, stalkers, hounds, mourners, priests, skitters, harvestmen, mantises, centipedes, death moths
  and the burnt ape. Bosses: **the Mother of Eyes** (the giant insect) and the Archfiend.
- **The underworld:** hogs and zombie hogs beside them.

**Not wanted:** Journey's jump scares and screen tricks (the fits of `sky/hell_visions.gd`, the
apparitions, words and eyes on the screen in `sky/hell_psychosis.gd`, the lies of `sky/hell_tricks.gd`),
and above all **insects crawling over the player's view**: off. A creature that attacks your face is
fine. Cultists as fighters are wanted; the untouchable hooded visions are not.

## Hallucinations

Welcome, and they happen **to the world**, not to the screen.

- The far skyline breathes, then stands up.
- The sky becomes the floor you left.
- The moon blinks. It is the watching eye, and it follows your whole climb.
- A tunnel lets you out somewhere that was behind you.
- Corridors stretch, stairs rearrange where you are not looking, never under your feet.
- You see yourself a step ahead, taking a route you have not found.
- The higher or deeper you go, the stronger it gets.

Fair play: a hallucination never takes your controls, never covers the view, and never removes what you
are standing on without warning. Picture distortion has a strength setting down to zero.

## The moon, falling, and no shortcuts

- The moon hangs over the whole world. Above the **space line** its pull takes you, and you land on the
  part above where you left.
- Every way up must cross the cloud wall. No repeated spiral, no checkpoints; each stretch asks for
  something different.
- Platform 0 is the lowest floor until the descent is opened from it.
- Fall past the lowest floor open to you and you come back in from space. The moon's pull is off until
  you touch ground; grapple, glide, double jump and portals are off until you are back at the low town;
  and you fall through open drop shafts.
- Portal launches and hover vehicles get a ceiling, so neither does the climb for you.

## Movement

In the game: sprint, double jump, glide, grapple, mantle, slide, portals, vehicles, trains. To add from
SkyJump3D: rail grinding, wall climb and wall jump, ground pound (all built). No hoverboard.
Platforms that orbit, swing, breathe, crumble, blink and bounce.

## What has to be built underneath

1. **Chunks.** Whole maps cannot be glued together. Build time today, headless on the owner's PC: about
   1 s or less for the small arenas and Fogbound; 2 to 7 s for Bayou, Jurassic, Quarry, Dustbowl, Neon
   Shores and others; 10 to 13 s for Redline and Midnight; 28 to 32 s for Lowline and Vice. Each chunk
   is cut out, baked ahead into a scene and loaded in the background, with its own local coordinates, no
   sky of its own, sockets (rail, road, roof, drop, grapple) and a cheap far silhouette.
2. **Biomes on any chunk.** Only the city's wall shader transforms today. Chunks need one shared biome
   layer, and the fixed set of eight looks becomes "from, to, amount". **The biggest risk.**
3. **Curved rail.** Trains run only on straight lines now. They must follow any curve and carry riders.

Kept: `sky/base.gd` streaming, the biome trigger, `sky/paths.gd`, `sky/depths.gd`, room sync and seeds.

## Order of work

1. **Proof slice:** three waking stones picked at random, two chunks (Fogbound and Psychosis Basin), one curved rail through
   one tunnel, one biome platform that changes chunks and people, one hallucination. Play and measure it
   before going further.
2. Chunk tool and streaming.
3. Biomes, costumes and creatures.
4. Rail and road network, grinding.
5. Fill the layers, cheapest first.
6. Online, bosses, heaven and space.

Targets: 60 fps at 1280x720 on the RX 6600; no hitch when a chunk loads; the same seed gives every
machine the same world.
