# Vehicle handling profiles

Every handling number lives in `SPECS` in `arena_vehicles.gd`, one entry per hull. Both hulls run
the same controller; only the numbers differ.

## The two current profiles

| Key | What it does | car | bike |
|---|---|---|---|
| `accel`, `top`, `boost_top`, `reverse` | acceleration and speeds (m/s) | 23, 44, 80, 12 | 28, 50, 90, 8 |
| `brake`, `handbrake`, `coast`, `drag` | slowing (`handbrake` is what the rear drags off mid-slide) | 30, 3.5, 3.0, 0.012 | 32, 4.0, 3.0, 0.01 |
| `turn`, `turn_full`, `top_loss` | turn rate, speed it is reached at, share lost by top speed | 1.9, 9, 0.25 | 3.0, 6, 0.48 |
| `steer_response` | how quickly the hull takes up the stick | 10 | 8 |
| `grip`, `drift_grip` | sideways grip on the ground, normal and handbrake | 7.5, 0.34 | 12, 0.52 |
| `air_grip`, `air_drift` | sideways grip in flight, and while a slide eases out | 2.6, 0.18 | 3.8, 0.27 |
| `drift_assist` | extra steering while sliding, more on countersteer | 0.72 | 0.55 |
| `recovery`, `air_recovery` | how quickly a slide ends (per second) | 1.65, 1.25 | 2.6, 1.95 |
| `slip_max` | widest air-drift angle at full stick (radians) | 0.95 | 0.80 |
| `slip_yaw` | fastest the nose swings to that angle (rad/s) | 2.4 | 2.8 |
| `slip_curve` | how fast the flight path bends after the nose (rad/s) | 1.15 | 1.5 |
| `slip_scrub` | speed bled per second at full angle | 0.10 | 0.12 |
| `landing_slide` | sideways speed at touchdown that lands fully loose (m/s) | 12 | 9 |
| `k`, `c`, `ride` | suspension spring, damper, ride height | 36, 6.6, 0.7 | 49, 8.4, 0.55 |
| `align` | how quickly the hull follows the ground | 8 | 10 |
| `roll_follow` | share of a sideways ground tilt the hull takes | 0.8 | 0.2 |
| `flight_level` | how fast it rights itself in flight | 3.2 | 4.5 |
| `lift_accel`, `air_bank`, `lean` | climb response and visual banking | 21, 0.22, 0.07 | 30, 0.68, 0.8 |
| `crash_glance`, `crash_head`, `bump_toss` | impact speed into a wall or hull that throws it over | 34, 55, 33 | 38, 58, 37 |
| `drift_angle`, `power_angle` | nose angle held at full lock: on the handbrake, and on throttle alone (radians) | 1.2, 0.8 | 1.0, 0.65 |
| `power_loose` | how loose the rear stays on throttle alone | 0.7 | 0.6 |
| `drift_hold`, `drift_rate`, `yaw_response` | how hard, how fast and how promptly the nose goes to that angle | 5, 2.7, 10 | 5.5, 3.0, 11 |
| `drift_pull` | sideways m/s² the sliding tyres bend the path with | 30 | 33 |
| `drift_scrub` | m/s² lost to the tyres fully sideways | 9 | 8 |
| `loose_in` | how quickly the rear lets go on the handbrake | 6 | 7 |
| `spin_after`, `spin_rate` | full lock with no throttle this long swings it right round, this fast | 0.35, 3.2 | 0.35, 3.4 |
| `health`, `mass` | damage taken and collision weight | 450, 1.0 | 200, 0.45 |

The controller's centre of mass is not simulated: the hull is a kinematic body steered by these
numbers, so "weight transfer" is `roll_follow`, `lean` and the grip pair.

## The handbrake on the ground

Space is a rear-axle control, not a brake. With some speed forward it starts a **slide**
(`sliding`), in which the nose is flown by its angle to the path and the path bends after the nose
(`_drift_turn`, `_drift_traction`). Air drift is separate and unchanged.

| Driver does | Result |
|---|---|
| Flick Space with lock, then throttle and straighten | about a right angle |
| Hold Space and full lock, no throttle | swings to face backwards (a 180), still travelling |
| Space, lock and throttle from a standstill | donut on the spot |
| Let Space go, keep throttle and lock | powered drift, held as long as both are |
| Opposite lock during it | flicks to the other side (S bends) |
| Centre the wheel, or lift off | the rear comes back over about half a second |

A drift held for more than 0.6 s charges, and straightening out spends it as a short push and some
boost. Nothing turns the velocity or the hull in one tick.

Smoke, skid marks and the squeal follow `slip_amount` (sideways speed and angle together), so an
ordinary fast corner stays clean. Maps with `"loose_ground": true` in their arena info (Dustbowl
Divide, the Quarry) have less sideways bite, dust instead of smoke and brown ruts.

## Adding a vehicle later

1. Add a `SPECS` entry with every key above, plus `name`, `probes`, `box`, `box_at`, `seats`,
   `eye`, `chase`, `half` and `pad`.
2. Build its mesh (`Looks.mesh_of`) and give it a chase camera in `CHASE` (`arena_riding.gd`).
3. Check the places that still branch on car or bike for looks and seating (`kind == CAR`,
   `kind == BIKE`, `kind == "bike"`): lamps, smoke, flames, skid width, rider pose, and whether the
   rider can be shot. A new hull gets the car's answer at some of these and the bike's at others.
4. Add it to `tools/handling_check.gd`.

## Starting points (untested suggestions, to be tuned by driving)

| Class | Change from | Direction |
|---|---|---|
| Sports car | car | `top` and `grip` up, `steer_response` 12, `drift_grip` 0.45, `slip_max` 0.8 |
| Muscle car | car | `accel` up, `turn` 1.7, `drift_grip` 0.25, `drift_assist` 0.6, `recovery` 1.2, `slip_max` 1.1 |
| Motorcycle (second kind) | bike | vary `turn`, `top_loss` and `lean`; keep `roll_follow` low |
| Rally car | car | `ride` 0.85, `k` 30, `c` 7.5, `drift_grip` 0.5, `landing_slide` 16, `roll_follow` 0.6 |
| Combat vehicle / truck | car | `mass` 2.0, `health` 800, `accel` 16, `turn` 1.4, `drift_assist` 0.4, `crash_glance` 45, `bump_toss` 50 |

`mass` already decides who is shoved in a collision. Weapons are not part of a handling profile.
