# Journey level plan

The Mother of Eyes opens a spiral around the Guardian’s Domain. From its summit the climb crosses twenty major decks on its way to platform zero. The pad on a course landing lies at the far end. The original chain of launches still provides the fastest ascent between decks.

## The spiral

The opening four stones hold still. Later stones sink or trace a figure eight across the direction of travel. A gate trembles during the last 1.4 seconds of its cycle before dropping. Its collision returns when the gate is home and clear of characters. Wide rest stones mark three forks. From the tenth, twentieth and thirtieth stones, three smaller ribs cut inside the ring. Their rises of 2.65 m require the air jump. Each rejoins the outside three steps beyond the fork, straight out from the last rib.

## The six crossings

| Landing | Route from the arrival deck |
| --- | --- |
| 2, Hanging Threads | A sequence of suspended spans narrows to a 2.6 m beam after the broad fighting deck. |
| 5, Hanging Threads | Walk through successive vaulted masonry bays with openings between them. |
| 8, Sleepless Choir | Take the lifted outer stones or drop onto the wider side gallery. The gallery descends 5 m, turns away from the main fight and steps back up to the launch deck. |
| 11, Sleepless Choir | Four sideways shuttles carry colliding stone decks between fixed platforms on a staggered crossing. Their phases differ. The centre deck gives room to stop and watch. |
| 14, Pale Reach | More widely spaced, narrower upper stones form the exposed crossing. The lower gallery offers energy and a longer return to the same exit. |
| 17, Pale Reach | Collect the hook and portal gun on the main deck. Three gaps have elevated eye-marked anchors beyond their far lips. The last pad sits to one side of the dismount. |

The original encounters occupy the main decks and course rests. Landings 3, 6, 10, 13, 16 and 19 have raised side balconies with stone cover and a health pickup.

## Falling

Each major deck reveals two physical galleries below it. The upper gallery lies 45 m down, the lower one 99 m down. On course landings they extend along the crossing. Cross galleries reach under individual spans, with openings at the approach from the previous launch pad. A player who misses one gallery can steer for the next or keep falling to earlier parts of the world.

The low lift sits outside the upper gallery’s footprint. Walk to it, rise past the upper lip, then steer back onto the stone. Repeat from the upper lift to the main deck. The lifts become active with their corresponding stage. Reaching an earlier deck updates the current landing and local region. Highest progress records which decks have already opened. Crossing the bottom lake invokes the remaining failure boundary.

## Verification entry points

- `tools/hell_play.gd` starts at the Undercrypt and attempts the complete campaign.
- `tools/journey_branches.gd` places the player at each fork or course entrance, then uses movement input through the exit. Its cases cover five unhooked courses, both lower galleries and the three inner spiral routes.
- `tools/journey_recovery.gd` starts on landing 2 and drives off the edge, down to both galleries and back to the landing. It checks for discontinuities on every physics tick. A rendered run also reports frame time along the descent and return.
- `tools/hell_check.gd` tests the bottom lake separately. `tools/journey_shot.gd` accepts the filter `route_` for the six crossings and the gallery.
