# Jurassic Island

Choose **Singleplayer → Arena → Jurassic Island**, enable vehicles and set bots to zero for a quiet start facing the south gate. Use the normal vehicle key to board. The illuminated post just inside the left gate pier raises or lowers the security barrier with the same key. A breaker box beside each powered containment gate cuts its power; use it again to winch the dead shutter up, and once more to restore power. For an open-ended drive, turn off the timer. Arena weapons retain their unlimited supply.

## Field guide

| South and centre | East road | West road | North basin |
| --- | --- | --- | --- |
| [Island survey](island.jpg) | [Rex paddock](rex.jpg) | [Raptor holding pen](compound.jpg) | [Lake valley](valley.jpg) |
| [South gate](gate.jpg) | [Tour vehicle scale](scale.jpg) | [Raptors](raptors.jpg) | [Herd](herd.jpg) |
| [Visitor centre](centre.jpg) | [Road gallery](road.jpg) | [Helipad and falls](falls.jpg) | [After dark](night.jpg) |
| [Rotunda](rotunda.jpg) | [East Dock](dock.jpg) | [Cold store](lab.jpg) | [Rifle encounter](combat.jpg) |

These are in-engine captures from tools/jurassic_shot.gd. The location views use a free camera with the director paused to hold subjects in frame. The overview reduces haze. The night view advances the weather clock. The final view moves the player into a live encounter, resumes simulation and fires the rifle. The newer captures are [the aviary](aviary.jpg), [the fossil mount](fossil.jpg) and [the island in a storm](storm.jpg).

## Layout and maintenance

Coordinates are metres east and south. The ridge in the northwest separates the flight station at (-780, 280) from the mountain aviary at (-750, -280). The visitor hub at (0, 0) feeds the southern arrival road, the west compound at (-320, 0) and the eastern predator range near (420, -65). The estuary crossing leads east to the freight quay at (1180, 200). The return loop reaches the substation and its covered bypass near (500, 528). The northern loop skirts the herd's lake near (-80, -665). The paths and coast are original.

Run `python tools/jurassic_layout.py` with NumPy, Pillow and SciPy to regenerate routes.gd and survey.png together. Keep survey.png lossless. Red and green store centimetres above -50 m and blue stores road distance. The island uses a four-metre grid, shared by a height map collider and 64 terrain meshes. The bridge over the tidal cut has its own solid deck.

Run `godot_console --headless --path . --import` after asset changes. Run `godot_console --headless --fixed-fps 60 --path . --script tools/jurassic_check.gd` for the integration check and `godot_console --windowed --path . --script tools/jurassic_shot.gd` for images in .godot/park. The arena menu uses art/maps/jurassic.jpg.

The host runs the animal controller. The existing relay accepts host-only ia bundles and client ih requests. An explicit park field selects the island handlers and the match ID rejects stale messages. Array order is the animal ID, so changes to the placement table or species order need a compatible build on every peer. The test exercises packet handling locally. Live latency, disconnects and migration still need a room test.

## Asset manifest

**Dinosaur models by [vinish.dev](https://vinish.dev/free-3d-models/dinosaurs), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).** The GLBs and their extracted textures come from the individual downloads below. The source rigs used articulated meshes. `python tools/jurassic_rig.py` (requests) converts these into single skinned meshes with a rigid weight per vertex, preserving the original joints, materials and keyframes. We added Attack, Graze and Death rotations on land and Death in flight. These are simple authored clips. The cycad is unchanged. In-game credit is on the cafe wall.

| Source | Role | Original clips |
| --- | --- | --- |
| [Tyrannosaurus rex](https://models.vinish.dev/dinosaurs/tyrannosaurus-rex.glb) | Heavy hunter | Idle, Walk, Run, Roar |
| [Velociraptor](https://models.vinish.dev/dinosaurs/velociraptor.glb) | Flanking hunter | Idle, Walk, Run, Roar |
| [Brachiosaurus](https://models.vinish.dev/dinosaurs/brachiosaurus.glb) | Grazer | Idle, Walk, Run, Roar |
| [Triceratops](https://models.vinish.dev/dinosaurs/triceratops.glb) | Frontal defence | Idle, Walk, Run, Roar |
| [Parasaurolophus](https://models.vinish.dev/dinosaurs/parasaurolophus.glb) | Grazer and prey | Idle, Walk, Run, Roar |
| [Stegosaurus](https://models.vinish.dev/dinosaurs/stegosaurus.glb) | Tail defence | Idle, Walk, Run, Roar |
| [Ankylosaurus](https://models.vinish.dev/dinosaurs/ankylosaurus.glb) | Tail defence | Idle, Walk, Run, Roar |
| [Pteranodon](https://models.vinish.dev/dinosaurs/pteranodon.glb) | Circling flyer | Bank, Flap, Glide |
| [Cycad](https://models.vinish.dev/dinosaurs/cycad.glb) | Understorey | Static vegetation |

[Poly Haven CC0](https://polyhaven.com/license) diffuse textures, 1K JPG, with runtime tinting and material mapping

- Rob Tuytel — [sandstone](https://polyhaven.com/a/sandstone_blocks_05), [reeds](https://polyhaven.com/a/reed_roof_04), [steel](https://polyhaven.com/a/blue_metal_plate)
- Dimitrios Savva and Rico Cilliers — [wood](https://polyhaven.com/a/weathered_brown_planks), [rock](https://polyhaven.com/a/rock_pitted_mossy)
- Charlotte Baglioni — [grass](https://polyhaven.com/a/leafy_grass)
- Rob Tuytel and Rico Cilliers — [forest floor](https://polyhaven.com/a/forest_ground_04)

The travel poster was generated for this map with OpenAI image generation. The visitor centre's suspended T-rex mount is procedural in-engine geometry (no licensed skeleton was available locally). The wildlife and local ambient sounds are original synthesized signals. No film recordings or franchise game assets are included.

## Design references

The [original brochure](https://propstoreauction.com/lot-details/index/catalog/475/lot/161986/235-Park-Visitor-Brochure-JURASSIC-PARK-1993), [location notes](https://jurassicwiki.com/wiki/Isla_Nublar_%28Film_Universe%29), [Costa Rican waterfalls](https://www.visitcostarica.com/things-to-do/waterfalls) and [Operation Genesis](https://www.mobygames.com/game/8748/jurassic-park-operation-genesis/) informed the arrival route, water, and separation of operations, public areas and wildlife.

## Owner screenshots and planned expansion

Owner captures from build 311: the [visitor centre at night](owner/visitor-centre-night.jpg) and the [rotunda interior with the fossil mount](owner/rotunda-interior.jpg) in survival. The owner's direction for a later pass: **much more** — more dinosaur enclosures, more buildings and more dinosaurs across the island. The dinosaurs came first (47 animals then, up from 25: bigger lake and valley herds, a third rex in the east, a wild raptor pack by the falls, more pteranodons). The island now carries 118 animals across every region, with sixteen rexes holding separate territories, raptor packs along the roads and in the wild, and the herbivore reserves open range. More captures follow.

## The score

The island has the original 1993 Jurassic Park soundtrack to itself (`music/jurassic/jp01-16.mp3`, the author's other songs keep playing everywhere else). `jurassic/ost.gd` picks the cue the way the film does: **Jurassic Park Gate** under the south entrance, **Journey To The Island** at the helipad and falls, **Theme From Jurassic Park** in the visitor centre by day and **A Tree For My Bed** there after dark, **Hatching Baby Raptor** at the raptor compound (the raptors themselves take over at night), **Incident At Isla Nublar** in rex country and **Eye To Eye** when a rex closes in after dark, **Dennis Steals The Embryo** at the east dock, **High-Wire Stunts** in the mountain aviary, **My Friend, The Brachiosaurus** at the herd lake by day and **Welcome To Jurassic Park** at night. The open tour roads get **Opening Titles** by day and **Remembering Petticoat Lane** after dark. Heavy rain takes **T-Rex Rescue & Finale** over the whole island, the survival hunt runs on **The Raptor Attack**, and the end credits play once the match is decided. A cue must hold for five seconds before it takes over, and each handover fades. `tools/jurassic_ost_check.gd` walks the whole table.

## Limits

This is a stylized arena and an homage, not a replica. The visitor centre has a rotunda, a gallery, twin stairs and a complete suspended T-rex mount; the wings hold a lab, a control desk, the cafe and the kitchen. The three herbivore reserves are open range with no perimeter, while the predator pens, quarantine and aviary keep powered shutters: a breaker box at each gate cuts the power and then winches the dead shutter open. It is not a full power grid, and there is no extensive natural cave network, hidden research campaign or custom drivable jeep chassis. Flight follows circles. Ground animals steer locally and can get caught at obstacles. Herd movement, drinking, foot contact, tail strikes and anatomical hit regions are approximate. Weather uses a repeating fifteen-minute day clock, so nightfall and each rain window last minutes. The sky panorama is static and rain shelter is limited. The wildlife controller has no dependency on Invasion wave logic.
