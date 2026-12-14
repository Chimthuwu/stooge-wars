# Fighter model review

Godot 4.7.2 rendered these images on the Compatibility renderer with an RX 6600. The before images use the fighter code from `045b033`. Both sets use the same studio lights, orthographic cameras, frame sizes, appearance inputs and pose sequence. The first pair was the pilot for the new construction.

| Before | After |
|---|---|
| ![Original Trooper and Valkyrie](before/proof_front.png) | ![Revised Trooper and Valkyrie](after/proof_front.png) |
| ![Original masculine roster](before/armour_front.png) | ![Revised masculine roster](after/armour_front.png) |
| ![Original feminine roster](before/wardrobe_front.png) | ![Revised feminine roster](after/wardrobe_front.png) |

[Bridgeworks before](before/bridgeworks.png) and [Bridgeworks after](after/bridgeworks.png) use four staged fighters about 8 to 11 metres from the player in a running arena. The HUD and background bots can vary between runs.

## Visual audit

The old side view exposed a sharp break between the torso and the arm cap. In front view the thigh tops met a straight shelf and parts of the shorts and tops disappeared into the torso. The bob obscured the eyes. The old horned diagnostic used a legacy species value which normalized to Human. Bright limb accents also appeared on FAIR skin without a glow marking. Scout had a visible gap at the shoulder, and the original power pack hid most of the back.

## Design choices

We kept the public joint hierarchy so bots, remote players and the creator can use their existing animation code. The five feminine bodies use an indexed mesh with authored cross-sections and a flat 14-bone palette. The shoulder and hip openings have known edges. This gives the wardrobe stable panel boundaries and two joint influences per vertex through a bend. A surface generated from a distance field would need a way to reconstruct those edges. An imported rig would require matching morph targets, new garment bindings and retargeting for the existing pivot animations. The rigid armour pieces still benefit from sharp edges and separate pivots.

The generator offsets panels along surface normals and joins their cut edges. Covered skin is omitted. The cloth uses the same weights as the body. Skirts flare from the hip rings and follow the legs. The head, hands, footwear and carried equipment remain rigid. The creator samples posed mesh bounds when the look changes.

| Body | Visible change |
|---|---|
| Trooper | Tapered chest plate, chevron, visor and layered shoulder. Original carry offsets retained. |
| Heavy | Raised gorget, large shoulder shells and segmented thigh plates. |
| Scout | Narrow armoured yoke with a continuous connection back to the shoulder. |
| Coven Coat | Flared coat with a sloping trimmed hem and bell sleeves. |
| Bones | Articulated spine, sternum and shoulder connections around the exposed ribs. |
| Valkyrie | Fitted armour, edged sleeves and a fluted skirt. |
| Amazon | Broader jaw, short sleeves, panelled bodysuit and shorts. |
| Siren | Tapered jaw, off-shoulder bands and an asymmetric wrap. |
| Venus | Shaped corset panels and a belted high-cut bottom. |
| Bombshell | Halter neckline and short flared skirt on a fuller profile. |

Hair, head, colours, expression and outfit overrides remain selectable. The studio uses selected looks to demonstrate them.

## Matched views

| Set | Front | Side | Rear |
|---|---|---|---|
| Trooper and Valkyrie | [Before](before/proof_front.png) / [After](after/proof_front.png) | [Before](before/proof_side.png) / [After](after/proof_side.png) | [Before](before/proof_rear.png) / [After](after/proof_rear.png) |
| Armour and coat silhouettes | [Before](before/armour_front.png) / [After](after/armour_front.png) | [Before](before/armour_side.png) / [After](after/armour_side.png) | [Before](before/armour_rear.png) / [After](after/armour_rear.png) |
| Built-in garments | [Before](before/wardrobe_front.png) / [After](after/wardrobe_front.png) | [Before](before/wardrobe_side.png) / [After](after/wardrobe_side.png) | [Before](before/wardrobe_rear.png) / [After](after/wardrobe_rear.png) |
| Expressions and jaws | [Before](before/portrait_front.png) / [After](after/portrait_front.png) | [Before](before/portrait_side.png) / [After](after/portrait_side.png) | [Before](before/portrait_rear.png) / [After](after/portrait_rear.png) |
| Hair silhouettes | [Before](before/cuts_front.png) / [After](after/cuts_front.png) | [Before](before/cuts_side.png) / [After](after/cuts_side.png) | [Before](before/cuts_rear.png) / [After](after/cuts_rear.png) |
| Proportions | [Before](before/proportions_front.png) / [After](after/proportions_front.png) | [Before](before/proportions_side.png) / [After](after/proportions_side.png) | [Before](before/proportions_rear.png) / [After](after/proportions_rear.png) |
| Alternate wardrobe | [Before](before/skirts_front.png) / [After](after/skirts_front.png) | [Before](before/skirts_side.png) / [After](after/skirts_side.png) | [Before](before/skirts_rear.png) / [After](after/skirts_rear.png) |
| Posed movement | [Before](before/motion_front.png) / [After](after/motion_front.png) | [Before](before/motion_side.png) / [After](after/motion_side.png) | [Before](before/motion_rear.png) / [After](after/motion_rear.png) |

The proportion row shows minimum, Curvy with narrower shoulders, Ample, maximum and mixed limits. Motion uses 32 ticks at 60 Hz with different horizontal speeds, a jump and a landing. The stills sample specific poses. They cannot rule out clipping at other frames, especially at rigid accessories and skirt hems.

## Cost of the new rig

A local headless sample used the same five feminine bodies with FACE, high ponytail, power pack and default proportions in both revisions. It built each look once, timed 20 cached build/free cycles and ran 1,500 animation calls per fighter outside the scene tree. The ranges below span the five bodies. The first construction of a look can reuse rigid pieces already seen on another body.

| Per fighter | Before | After |
|---|---:|---:|
| Mesh instances | 29-30 | 14 |
| Triangles | 4,842-4,938 | 7,362-7,954 |
| First build of each look | 46-51 ms | 50-63 ms |
| Cached build and free | 0.78-1.09 ms | 0.77-0.86 ms |
| Animation call | 37-39 us | 66-82 us |

This measures script work on one machine. The additional pose updates have a CPU cost. GPU skinning, draw calls, frame time and crowded multiplayer matches require separate measurements.

## Reproduce

Use a real window and pass an absolute output directory. The optional final argument `proof` stops after the three pilot views.

```sh
godot --path . --audio-driver Dummy --resolution 1280x720 --script res://tools/roster_shot.gd -- "$PWD/.godot/roster"
godot --path . --audio-driver Dummy --resolution 1280x720 --script res://tools/beauty_shot.gd -- "$PWD/.godot/beauty"
godot --path . --audio-driver Dummy --resolution 1280x720 --script res://tools/fighter_shot.gd -- "$PWD/.godot/fighters"
```

The review directory contains a `.gdignore` so the engine skips these comparison images during import.
