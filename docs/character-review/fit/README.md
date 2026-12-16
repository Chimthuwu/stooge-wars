# Adult figure and garment fit

The same five fighter looks were rendered on 97063d0 and with the revised profile. All use the same fitted top and leggings to isolate the contour.

| Before | After |
|---|---|
| ![Front](before/tank_front.png) | ![Front](after/tank_front.png) |
| ![Profile](before/tank_side.png) | ![Profile](after/tank_side.png) |
| ![Three-quarter](before/tank_quarter.png) | ![Three-quarter](after/tank_quarter.png) |

Run tools/roster_shot.gd with an absolute output directory and the additional argument **fit** to capture these angles for the base body, tank and built-in outfits. The base captures show stylised unclothed adults. Keep those diagnostics local.

The same indexed body drives all three sets. Five extra rings refine the lower curve. Garment edges may slide tangentially but retain the forward contour. The chest pivots follow the profile. Gravity is represented by the shape and existing damped motion. There is no cloth simulation.
