# Creating an arena

## Offline, data-only packages

Copy [relay.json](relay.json) to a writable folder. This is the complete package. Use a local JSON file up to 65,536 bytes. Change the id, author and revision. Both names must be identifiers up to 48 characters. Revision is an integer from 1 through 99999. Schema is 1.

The floor extends 32 m from the origin in X and Z. All numeric coordinates must be finite and within plus or minus 30. Keep the following eight fields only.

| Field | Format |
|---|---|
| schema, id, author, revision | As above |
| blocks | 0 to 64 rows of [minX,maxX,minZ,maxZ,height]. Each dimension at least 0.25 m, height up to 12 m. |
| spawns | 2 to 16 distinct [x,z] rows |
| weapons | 13 to 32 distinct [x,z] rows. With 14 or more, the last is reserved for the portal gun. |
| route | 3 to 96 distinct [x,z] rows in walking order, linked in a closed loop |

Keep points clear of blocks by at least a metre. Check every segment on foot. Validation cannot guarantee sightlines or navigability. There are no script, file, mesh, URL or pack fields. The loader constructs geometry from numbers only. Never install an unknown PCK, addon or project to play a map.

```powershell
godot --headless --path . --script res://tools/validate_vault.gd -- "C:\Maps\relay.json"
godot --windowed --path . --script res://tools/package_preview.gd -- "C:\Maps\relay.json" "C:\Maps\relay.png"
& "Z:\GITHUB\Arena PewPew builds\IonCircuit.exe" -- --custom-map "C:\Maps\relay.json"
```

An accepted file launches an offline match. Return to the main menu to unload it. Rejected files leave the menu available. No map is added to the room catalog. For a future private-room protocol, exchange schema, map id, revision, byte count and SHA-256 of the exact locally validated bytes. Require independent validation and an exact match from every participant before starting. Reject disagreements and never fetch files or load packs from the host. This protocol is a design only.

## Trusted project authoring

Open [template.tscn](template.tscn) in Godot 4.7.2. Duplicate before editing because the bake regenerates it. The root is a Node3D with local coordinates in metres, Y up. Static bodies supply collision. Direct Marker3D children carry string metadata role and id, unique together. Use spawn at feet, weapon at pickup height, node for walking and road for driving. Use bay with kind car or bike and yaw for heading. Pickup kinds are health, sniper, rail, launcher and shotgun. Root routes metadata contains edges and vedges as pairs of node IDs, ramps with Vector3 entry and landing, and extra gameplay settings including portal_spot and jump_pads. Use two or more spawns, at least 13 weapon markers, connected graphs and a bay for vehicle maps.

For a built-in arena, register a stable catalog id, build the site in its layout script and put the grade, eye mount, audio and moving parts in the matching _live.gd file. The baker writes native collision and markers plus a joined GLB. Keep generated textures and import settings together. Add a camera view to tools/arena_shot.gd and regenerate the preview offline. Example for Orbital Siege follows.

```powershell
godot --headless --path . --script res://tools/bake_vault.gd -- orbital_siege
godot --headless --path . --import
godot --headless --path . --script res://tools/validate_vault.gd
$env:ONLY="11"
godot --windowed --path . --script res://tools/arena_shot.gd -- previews
Remove-Item Env:ONLY
godot --headless --path . --import
```

## Brush-room trial

Open [relay.map](../docs/brush-trial/relay.map) in TrenchBroom using Quake standard format. In a separate Godot project with FuncGodot enabled, copy relay.map and rename build.gd.txt to build.gd at that project root. Run `godot --headless --path . --script res://build.gd`. The local TrenchBroom 2026.2 and FuncGodot 2025.12 trial on Godot 4.7.2 produced one mesh, six collision shapes and 144 UV entries. Rays hit the floor at Y 0, ceiling at 5, sides at X +/-6 and ends at Z +/-8. The trial uses a placeholder block material. This experiment does not import arbitrary brush files at runtime.
