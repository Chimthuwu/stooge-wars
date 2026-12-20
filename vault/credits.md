# Vault credits

The four arena layouts, brush trial, signs, silhouettes, synthesized motifs, `stooge_asphalt.png` and `stooge_motel_door.png` were made for Stooge Wars. Godot generates the sound loops at runtime. Preview images are in-engine captures. The two new street textures are deterministic original pixel work; no third-party texture pixels are used by them.

Shared project assets include the industrial materials exposed by `arena_builder.gd`, the eye shader in `sky/eyes.gd`, weapons, vehicles and HUD. Keep the project asset attributions when redistributing. The local MP3 collection is separate from the Vault motifs.

## Third-party assets used by Vault street dressing

| Asset | Author and source | Licence / terms | Modifications |
|---|---|---|---|
| `Car_1_R`, `Van_1`, `Pick_Up_1` FBX models and their `128x128_Color` textures | Jillk — [PSX Vehicles](https://jillk.itch.io/psx-vehicles), downloaded as `PSX_Vehicle_Pack.zip` | The author states: "Feel free to use these models, no need to credit me." The source page discloses AI assistance in processing the textures. | Meshes are instanced at authored scales/rotations, given simple box collision and joined into the baked map GLB. Materials are reassigned from the supplied atlases. |
| Concrete barricade/floor, corrugated shed, shed plate and pallet textures | chilly_durango — [3D Retro Shacks Shanties Sheds & Gantries](https://chilly-durango.itch.io/3dretroshacks), version 0001 | [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/). Attribution is not required; the source page says texture sources are CC0 or original. | Tinted and world-scale UV mapped before joining into the baked map GLB. |
| `building.jpg`, `building_02.jpg`, `building_04.jpg`, `ConcreteBare.png`, `BrickSmallPainted.jpg`, `brick_modern_04.jpg` | Local placeholder copy from `Z:\GITHUB\_ASSETS\models\buildings\Buildings\Textures`, originally catalogued as `Buildings.rar` | **Provenance still to be confirmed before a public release.** The owner explicitly authorized these as placeholders while the levels are being built. | Tinted facade strips on the original shop rows in Kickflip District and Neon Shores. |

Only the assets listed here are required by the shipped Vault scenes. Unrelated reference files in a local `vault/sources/` directory are not part of the Vault package.

TrenchBroom and FuncGodot were used in an isolated authoring trial. Neither tool nor its plugin code is bundled with the game.
