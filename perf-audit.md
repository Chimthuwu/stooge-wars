# Performance audit, 28 December 2026

Measured, not guessed: every number below is tool output from this repo's own
harnesses (`tools/zombie_perf.gd`, `tools/city_perf.gd`, `tools/menu_perf.gd`,
`tools/flashlight_perf.gd`, `tools/surface_perf.gd`, plus one ad-hoc isolation
run). Machine: the owner's PC, Godot 4.7.2.stable, 1280x720 window, vsync off.

## Headline: the merged world is fine; Vice District is the pig

Wave 8 horde, windowed 720p (the number the player actually feels):

| map            | empty fps | horde fps | horde avg | horde p95 | alive | draws empty / horde |
|----------------|-----------|-----------|-----------|-----------|-------|---------------------|
| Bridgeworks    | 130       | 36        | 28.1 ms   | 40.8 ms   | 63    | 1307 / 774          |
| Vice District  | 33        | 19        | 54.1 ms   | 72.4 ms   | 149   | 2372 / 1709         |
| Hogpocalypse   | 106       | 57        | 17.7 ms   | 31.3 ms   | 96    | 1216 / 950          |

The new merged world is the CHEAPEST of the three outbreak maps in a horde and
has the fewest draw calls. Vice District is the worst on every column: 2372
draws just standing in it, 19 fps mid-horde, 149 living actors.

A methodology trap worth writing down: headless numbers told the opposite story
(horde 24 fps on the merged world vs 95 on Bridgeworks). Headless serialises the
render step into the main loop, so scene-heavy maps look 2-6x worse than they
play. Never tune against headless frame times; use headless for pass/fail logic
checks only, windowed for perf.

## Findings, ranked by payoff

1. **Vice District is draw-call bound** (2372 draws empty, 19 fps horde).
   `city_perf.gd` shows ~22,900 scene nodes and 618 chunks; MultiMesh tree
   batching is working elsewhere (422 batches for 22,046 instances) but Vice's
   baked geometry is individual meshes. The fix family: merge its static props
   the way the vault maps do (`join_static`), and cull shop signs/lights past
   ~70 m. Biggest single win available in the whole game.

2. **The zombie dressing node costs half the frame on a big world** (measured:
   merged world, prep-phase horde, headless: 13.9 ms with dressing, 7.1 ms
   after `dressing.cleanup()`, p95 58.8 -> 15.6). Two causes inside it:
   - The spread multiplier is `points / 1100` capped at 4; the merged world's
     1912 sampling points push it to 1.74, so its whole dressing budget (295
     blood decals, 87 litter, 77 signs, 50 lamps) scaled up with map size. Cap
     the multiplier lower, or scale it by walkable area instead of nav points.
   - `_process` flickers every dead tube/flicker lamp/label EVERY frame. The
     label path already avoids mesh rebuilds when the value barely changes, but
     `_flick` outputs quantised 0.05/0.25/1.0 values that jump past the 0.05
     threshold, so dark signs rebuild their label mesh constantly. Make `_flick`
     return a stable value per sign (update each sign at most a few times a
     second, round-robin), and round-robin the lamp loops too.

3. **Per-active-actor cost on the merged world is ~2x Bridgeworks'** (0.36-0.44
   ms/actor vs ~0.18-0.21 on Bridgeworks/Vice, headless horde windows). Not yet
   root-caused - the two suspects are more `try_climb` raycasts (my streets have
   more edges to wedge on) and the longer nav hops of a 58-node graph over 650 m.
   Bounded but unexplained; worth one profile session with the Godot profiler
   attached to a live wave before touching anything.

4. **Wave transitions hitch**: p95 31-41 ms and worst-case spikes of 135-564 ms
   (Bridgeworks hit 564 ms once) at wave boundaries and spawn surges. The
   director spawns one actor per 0.18 s during a surge, so the spike is not the
   spawner itself - it is the mood flip (dressing power-out, notices, audio
   stem swaps, sleeper wake-ups) all landing on one frame. Spread the mood-flip
   side effects across 2-3 frames.

5. **`try_climb` allocates a `SphereShape3D` and a `PhysicsShapeQueryParameters3D`
   every call** (zombie_actor.gd ~line 645). It is call-rate-gated by the dodge
   timer, but with 100+ wedged actors that is avoidable physics-resource churn.
   Cache one shape per radius (or scale one static shape via the query
   transform). Small, safe, free win.

6. **Flashlight toggle costs 7-13 ms** (`flashlight_perf.gd`: flip frames
   6.9-13.4 ms, one 32 ms outlier). F toggling mid-fight hitches. Defer the
   shadow re-render a frame or pre-warm the light on map load.

7. **Menu boot is 9.6 s** (`menu_perf.gd`: to_menu 9.6 s, worst frame in menu
   116 ms). Preload trimming or lazy-loading the mode-specific scripts would
   cut most of it. Cosmetic but the first thing every player feels.

8. **City "looking down" view: 40 fps avg, 23 min** (`city_perf.gd`) - the only
   camera angle below 60. Same draw-call family as finding 1.

## Not measured here (say so when quoting this audit)

- Proper GPU frame time (no GPU profiler attached; draw counts are proxy).
- VRAM per map (the harness's vram line reports 0 headless).
- Networked 2-6 player matches (all numbers are solo; host authority cost not
  measured).
- The hog mode itself, once it lands in the outbreak - re-run `zombie_perf` with
  a stampede wave before and after.

## One thing NOT to do

Do not "optimise" the collision resolution or the shooting cone for speed; both
have a history of silent NaN/never-written-field bugs where a faster path hides
a wrong answer. Measure, change one thing, re-run the same harness, keep the
number.
