extends RefCounted
# What each arena's surfaces are made of (surface/surface.gd). A map's builders give a box a colour, a
# roughness and sometimes a generated or photographed texture; the pass sorts each material into a
# family by those and gives the family a texture set for its floors and one for its walls, at the set's
# real size. A family a map does not list is left as it was. `files` names photographed textures by file:
# "replace" swaps it for a set, "keep" keeps it as the colour and adds a set's relief and grain.
#
# Families (surface.gd `_family`):
#   metal   metallic, or a generated panel / bronze / brushed sheet   plate   generated tread (diamond plate)
#   concrete  grey      light  pale grey or white      dark  nearly black      brick  red-brown, saturated
#   earth   brown, dull      green  green      painted  any strong colour      vcol  colour in the vertices
#   container  the Yard's shipping containers
# Rule keys: floor, wall (set names in surface/sets.gd), mix (1: the builder's colour carries the set's
# light and dark; 0: the set's own colour), contrast, depth (normal strength), grime, streaks, panels.
# Place keys: macro, moss, dust, dust_colour, wet, salt, seed.

const URBAN := {
	"concrete": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall"},
	"light": {"floor": "concrete_pavement", "wall": "painted_plaster_wall"},
	"dark": {"floor": "asphalt_02", "wall": "concrete_tile_facade", "contrast": 0.8},
	"brick": {"floor": "rectangular_paving", "wall": "factory_brick", "mix": 0.75},
	"earth": {"floor": "gravel_floor", "wall": "red_brick_plaster_patch_02", "mix": 0.8},
	"green": {"floor": "sparse_grass", "wall": "painted_plaster_wall", "mix": 0.75},
	"painted": {"floor": "concrete_floor_worn_001", "wall": "painted_plaster_wall", "contrast": 0.55, "grime": 0.3},
	"metal": {"floor": "metal_plate", "wall": "box_profile_metal_sheet", "contrast": 0.7},
	"plate": {"floor": "metal_plate", "wall": "metal_plate"},
}

const MAPS := {
	# Bridgeworks: heavy infrastructure, poured concrete with its formwork, weathered structural steel.
	MapCatalog.BRIDGEWORKS: {"macro": 0.16, "seed": 1.0, "streaks": 0.55, "families": {
		"concrete": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall"},
		"light": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall"},
		"dark": {"floor": "metal_plate", "wall": "box_profile_metal_sheet", "contrast": 0.8},
		"metal": {"floor": "metal_plate", "wall": "rusty_metal_02", "contrast": 0.45, "scale": 2.0, "sat": 0.2},
		"plate": {"floor": "metal_plate", "wall": "metal_plate", "scale": 1.6, "sat": 0.2},
		"brick": {"floor": "concrete_floor_worn_001", "wall": "rusty_metal_02", "contrast": 0.5},
		"earth": {"floor": "gravel_floor", "wall": "rock_face", "mix": 0.8},
		"painted": {"floor": "concrete_floor_worn_001", "wall": "box_profile_metal_sheet", "contrast": 0.55},
	}},
	# Reactor Foundry: soot, oil, rusted plate and brick round the furnaces.
	MapCatalog.FOUNDRY: {"macro": 0.18, "seed": 2.0, "streaks": 0.5, "dust": 0.2, "dust_colour": Color(0.20, 0.18, 0.16), "families": {
		"concrete": {"floor": "concrete_floor_worn_001", "wall": "factory_brick", "mix": 0.85},
		"light": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall"},
		"dark": {"floor": "metal_grate_rusty", "wall": "rusty_metal_shutter", "contrast": 0.7},
		"metal": {"floor": "metal_grate_rusty", "wall": "rusty_metal_02", "contrast": 0.5},
		"plate": {"floor": "metal_plate", "wall": "metal_plate"},
		"brick": {"floor": "concrete_floor_worn_001", "wall": "factory_brick", "mix": 0.7},
		"earth": {"floor": "burned_ground_01", "wall": "factory_brick", "mix": 0.7},
		"painted": {"floor": "concrete_floor_worn_001", "wall": "rusty_metal_shutter", "contrast": 0.55},
	}},
	# Helix Station: layered technical panelling, catwalk plate, lit seams; the tiers keep their colours.
	MapCatalog.HELIX: {"macro": 0.1, "seed": 3.0, "streaks": 0.15, "grime": 0.3, "families": {
		"concrete": {"floor": "metal_plate", "wall": "rectangular_facade_tiles", "panels": 0.6, "contrast": 0.8, "scale": 1.6, "sat": 0.2},
		"light": {"floor": "interior_tiles", "wall": "rectangular_facade_tiles", "panels": 0.5, "contrast": 0.7},
		"dark": {"floor": "metal_plate", "wall": "concrete_tile_facade", "panels": 0.8, "scale": 1.6, "sat": 0.2},
		"metal": {"floor": "metal_plate", "wall": "blue_metal_plate", "panels": 0.5, "contrast": 0.7, "scale": 1.6, "sat": 0.25},
		"plate": {"floor": "metal_plate", "wall": "metal_plate"},
		"painted": {"floor": "metal_plate", "wall": "blue_metal_plate", "contrast": 0.5, "panels": 0.5},
		"brick": {"floor": "metal_plate", "wall": "box_profile_metal_sheet", "contrast": 0.6},
		"earth": {"floor": "metal_grate_rusty", "wall": "box_profile_metal_sheet", "contrast": 0.6},
	}},
	# Salvage Yard: packed dirt and oil, corrugated scrap, rust everywhere.
	MapCatalog.YARD: {"macro": 0.2, "seed": 4.0, "streaks": 0.5, "dust": 0.3, "dust_colour": Color(0.42, 0.36, 0.28), "families": {
		"concrete": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall"},
		"light": {"floor": "concrete_floor_worn_001", "wall": "corrugated_iron_02"},
		"dark": {"floor": "brown_mud_02", "wall": "rusty_metal_shutter", "contrast": 0.8},
		"metal": {"floor": "metal_plate", "wall": "rusty_corrugated_iron", "contrast": 0.55},
		"plate": {"floor": "metal_plate", "wall": "metal_plate"},
		"brick": {"floor": "gravel_floor", "wall": "rusty_corrugated_iron", "mix": 0.6},
		"earth": {"floor": "gravel_floor", "wall": "rusty_metal_02", "mix": 0.55},
		"green": {"floor": "sparse_grass", "wall": "rusty_corrugated_iron", "mix": 0.7},
		"painted": {"floor": "concrete_floor_worn_001", "wall": "corrugated_iron_02", "contrast": 0.6},
		"container": {"floor": "rusty_metal_02", "wall": "corrugated_iron_02", "contrast": 0.8},
	}},
	# Psychosis Basin: old stone, broken masonry, black rock. Its glowing floor is its own shader and stays.
	MapCatalog.PSYCHOSIS_BASIN: {"macro": 0.2, "seed": 5.0, "any_generated": true, "streaks": 0.4, "moss": 0.2, "moss_colour": Color(0.16, 0.18, 0.2), "families": {
		"vcol": {"floor": "concrete_moss", "wall": "concrete_moss", "mix": 1.0},
		"concrete": {"floor": "old_stone_wall", "wall": "castle_brick_07", "mix": 0.9},
		"light": {"floor": "old_stone_wall", "wall": "old_stone_wall", "mix": 0.9},
		"dark": {"floor": "dark_rock", "wall": "dark_rock", "mix": 0.85},
		"metal": {"floor": "metal_plate", "wall": "rusty_metal_02", "contrast": 0.5},
		"brick": {"floor": "old_stone_wall", "wall": "castle_brick_07", "mix": 0.8},
		"earth": {"floor": "burned_ground_01", "wall": "rock_face", "mix": 0.8},
		"painted": {"floor": "old_stone_wall", "wall": "castle_brick_07", "contrast": 0.6},
		"plate": {"floor": "metal_plate", "wall": "metal_plate"},
	}},
	# Stone Quarry: the terrain's colour is in its vertices; gravel on the benches, rock on the faces.
	MapCatalog.QUARRY: {"macro": 0.22, "seed": 6.0, "any_generated": true, "streaks": 0.3, "dust": 0.35, "dust_colour": Color(0.55, 0.52, 0.46), "families": {
		"vcol": {"floor": "gravel_floor", "wall": "rock_face", "mix": 0.9, "grime": 0.25},
		"concrete": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall"},
		"light": {"floor": "gravel_floor", "wall": "rock_face", "mix": 0.9},
		"dark": {"floor": "dark_rock", "wall": "dark_rock", "mix": 0.9},
		"metal": {"floor": "metal_plate", "wall": "rusty_metal_02", "contrast": 0.5},
		"plate": {"floor": "metal_plate", "wall": "metal_plate"},
		"earth": {"floor": "gravel_floor", "wall": "rock_face", "mix": 0.8},
		"brick": {"floor": "gravel_floor", "wall": "rusty_corrugated_iron", "mix": 0.7},
		"painted": {"floor": "concrete_floor_worn_001", "wall": "corrugated_iron_02", "contrast": 0.55},
	}},
	# Dustbowl Divide: its sand is its own shader; the built things are dusty, sun-bleached and cracked.
	MapCatalog.DUSTBOWL: {"macro": 0.2, "seed": 7.0, "any_generated": true, "streaks": 0.2, "dust": 0.55, "dust_colour": Color(0.66, 0.53, 0.38), "families": {
		"vcol": {"floor": "mud_cracked_dry_03", "wall": "rock_face", "mix": 0.9},
		"concrete": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall"},
		"light": {"floor": "mud_cracked_dry_03", "wall": "painted_plaster_wall"},
		"dark": {"floor": "dry_ground_01", "wall": "rusty_metal_shutter", "contrast": 0.8},
		"metal": {"floor": "metal_plate", "wall": "rusty_corrugated_iron", "contrast": 0.5},
		"plate": {"floor": "metal_plate", "wall": "metal_plate"},
		"earth": {"floor": "red_sand", "wall": "rock_face", "mix": 0.75},
		"brick": {"floor": "red_sand", "wall": "red_brick_plaster_patch_02", "mix": 0.7},
		"painted": {"floor": "concrete_floor_worn_001", "wall": "painted_plaster_wall", "contrast": 0.55},
		"green": {"floor": "sparse_grass", "wall": "painted_plaster_wall", "mix": 0.7},
	}},
	# Lowline: the street and facades are the city shader (arena_art.gd); the rest is housing estate.
	MapCatalog.LOWLINE: {"macro": 0.15, "seed": 8.0, "streaks": 0.5, "moss": 0.12, "families": URBAN},
	# Blackwater Lock: flood engineering, saturated concrete, moss and mineral bloom.
	MapCatalog.BLACKWATER_LOCK: {"macro": 0.18, "seed": 9.0, "streaks": 0.7, "moss": 0.45, "wet": 0.3, "families": {
		"concrete": {"floor": "concrete_moss", "wall": "concrete_slab_wall", "mix": 0.9},
		"light": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall"},
		"dark": {"floor": "concrete_moss", "wall": "concrete_tile_facade", "mix": 0.9},
		"metal": {"floor": "metal_grate_rusty", "wall": "rusty_metal_02", "contrast": 0.55},
		"plate": {"floor": "metal_plate", "wall": "metal_plate"},
		"brick": {"floor": "concrete_moss", "wall": "factory_brick", "mix": 0.75},
		"earth": {"floor": "brown_mud_02", "wall": "rock_face", "mix": 0.75},
		"green": {"floor": "concrete_moss", "wall": "concrete_slab_wall", "mix": 0.6},
		"painted": {"floor": "concrete_floor_worn_001", "wall": "rusty_metal_shutter", "contrast": 0.55},
	}},
	# Vice District: wet nightlife streets; the city shader carries most of it.
	MapCatalog.VICE_DISTRICT: {"macro": 0.14, "seed": 10.0, "streaks": 0.55, "wet": 0.3, "families": {
		"concrete": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall"},
		"light": {"floor": "interior_tiles", "wall": "long_white_tiles", "contrast": 0.8},
		"dark": {"floor": "asphalt_02", "wall": "concrete_tile_facade", "contrast": 0.8},
		"brick": {"floor": "herringbone_pavement", "wall": "red_brick_plaster_patch_02", "mix": 0.8},
		"earth": {"floor": "herringbone_pavement", "wall": "factory_brick", "mix": 0.8},
		"metal": {"floor": "metal_plate", "wall": "rusty_metal_shutter", "contrast": 0.6},
		"plate": {"floor": "metal_plate", "wall": "metal_plate"},
		"painted": {"floor": "terrazzo_tiles", "wall": "painted_plaster_wall", "contrast": 0.55, "grime": 0.35},
		"green": {"floor": "sparse_grass", "wall": "painted_plaster_wall", "mix": 0.7},
	}},
	# Orbital Siege: its photographed hull stays; the station's bare boxes become panelling.
	MapCatalog.ORBITAL_SIEGE: {"macro": 0.1, "seed": 11.0, "streaks": 0.1, "grime": 0.3, "keep_textured": true, "families": {
		"concrete": {"floor": "metal_plate", "wall": "box_profile_metal_sheet", "panels": 0.6, "contrast": 0.7},
		"light": {"floor": "interior_tiles", "wall": "rectangular_facade_tiles", "panels": 0.5, "contrast": 0.7},
		"dark": {"floor": "metal_plate", "wall": "concrete_tile_facade", "panels": 0.7},
		"metal": {"floor": "metal_plate", "wall": "box_profile_metal_sheet", "panels": 0.5, "contrast": 0.6},
		"earth": {"floor": "moon_dusted_02", "wall": "dark_rock", "mix": 0.8},
		"keep": {"floor": "metal_plate", "wall": "box_profile_metal_sheet", "detail": 0.3},
		"plate": {"floor": "metal_plate", "wall": "metal_plate"},
		"painted": {"floor": "metal_plate", "wall": "blue_metal_plate", "contrast": 0.5},
	}},
	# Kickflip District: poured skate concrete, cracked pavements, sheds and brick round the canal.
	MapCatalog.KICKFLIP_DISTRICT: {"macro": 0.16, "seed": 12.0, "streaks": 0.45, "moss": 0.1, "families": URBAN, "files": {
		"walk.jpg": {"floor": "concrete_pavement", "wall": "concrete_slab_wall"},
		"concrete.jpg": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall", "rough_add": -0.1},
		"road.jpg": {"floor": "asphalt_02", "wall": "concrete_slab_wall"},
		"stooge_asphalt.png": {"keep": true, "floor": "worn_asphalt", "wall": "concrete_slab_wall", "detail": 0.5},
		"Concrete_Barricade_Texture.png": {"keep": true, "floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall", "detail": 0.5},
		"Concrete_Floor_Texture.png": {"keep": true, "floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall", "detail": 0.5},
		"brick_modern_04.jpg": {"keep": true, "floor": "rectangular_paving", "wall": "factory_brick", "detail": 0.25},
		"Shed_Corrugated_Texture.png": {"keep": true, "floor": "metal_plate", "wall": "corrugated_iron_02", "detail": 0.3},
	}},
	# Neon Shores: bright resort; pale paving, salt on everything near the sea, painted render.
	MapCatalog.NEON_SHORES: {"macro": 0.12, "seed": 13.0, "streaks": 0.35, "dust": 0.18, "dust_colour": Color(0.84, 0.82, 0.76),
		"binds": {"city_ground.gdshader": {"pave": "rectangular_paving"}, "city_wall.gdshader": {"render": "painted_plaster_wall"}}, "families": {
		"concrete": {"floor": "concrete_pavement", "wall": "painted_plaster_wall"},
		"light": {"floor": "rectangular_paving", "wall": "painted_plaster_wall", "contrast": 0.8},
		"dark": {"floor": "asphalt_02", "wall": "concrete_tile_facade", "contrast": 0.8},
		"brick": {"floor": "herringbone_pavement", "wall": "red_brick_plaster_patch_02", "mix": 0.8},
		"earth": {"floor": "wood_floor_deck", "wall": "weathered_planks", "mix": 0.6},
		"metal": {"floor": "metal_plate", "wall": "box_profile_metal_sheet", "contrast": 0.6},
		"plate": {"floor": "metal_plate", "wall": "metal_plate"},
		"painted": {"floor": "terrazzo_tiles", "wall": "painted_plaster_wall", "contrast": 0.5, "grime": 0.25},
		"green": {"floor": "sparse_grass", "wall": "painted_plaster_wall", "mix": 0.7},
	}, "files": {
		"walk.jpg": {"floor": "rectangular_paving", "wall": "painted_plaster_wall", "mix": 0.55},
		"concrete.jpg": {"floor": "concrete_pavement", "wall": "painted_plaster_wall"},
		"road.jpg": {"floor": "asphalt_02", "wall": "concrete_slab_wall"},
		"sand.jpg": {"keep": true, "floor": "coast_sand_01", "wall": "coast_sand_rocks_02", "detail": 0.6},
		"terrazzo.png": {"keep": true, "floor": "terrazzo_tiles", "wall": "painted_plaster_wall", "detail": 0.25},
		"Concrete_Barricade_Texture.png": {"keep": true, "floor": "concrete_pavement", "wall": "concrete_slab_wall", "detail": 0.5},
		"Pallet-Texture.png": {"keep": true, "floor": "weathered_planks", "wall": "weathered_planks", "detail": 0.3},
	}},
	# Fogbound: a damp motel strip in the fog; moss, mud and soaked concrete.
	MapCatalog.FOGBOUND: {"macro": 0.18, "seed": 14.0, "streaks": 0.6, "moss": 0.4, "wet": 0.35, "families": {
		"concrete": {"floor": "concrete_moss", "wall": "concrete_slab_wall", "mix": 0.9},
		"light": {"floor": "concrete_floor_worn_001", "wall": "painted_plaster_wall"},
		"dark": {"floor": "worn_asphalt", "wall": "concrete_tile_facade", "mix": 0.9},
		"brick": {"floor": "brown_mud_02", "wall": "red_brick_plaster_patch_02", "mix": 0.8},
		"earth": {"floor": "brown_mud_02", "wall": "weathered_planks", "mix": 0.7},
		"green": {"floor": "forest_leaves_02", "wall": "concrete_moss", "mix": 0.6},
		"metal": {"floor": "metal_grate_rusty", "wall": "rusty_corrugated_iron", "contrast": 0.55},
		"plate": {"floor": "metal_plate", "wall": "metal_plate"},
		"painted": {"floor": "concrete_floor_worn_001", "wall": "painted_plaster_wall", "contrast": 0.55},
	}, "files": {
		"fogbound_stooge_asphalt.png": {"keep": true, "floor": "worn_asphalt", "wall": "concrete_slab_wall", "detail": 0.5},
		"fogbound_Concrete_Barricade_Texture.png": {"keep": true, "floor": "concrete_moss", "wall": "concrete_slab_wall", "detail": 0.5},
		"fogbound_Concrete_Floor_Texture.png": {"keep": true, "floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall", "detail": 0.5},
		"fogbound_Shed_Corrugated_Texture.png": {"keep": true, "floor": "metal_plate", "wall": "rusty_corrugated_iron", "detail": 0.3},
		"fogbound_Pallet-Texture.png": {"keep": true, "floor": "weathered_planks", "wall": "weathered_planks", "detail": 0.3},
	}},
	# Jurassic Island: its ground shader is already photographed; the park's structures gain moss and mud.
	MapCatalog.JURASSIC: {"macro": 0.16, "seed": 15.0, "streaks": 0.5, "moss": 0.45, "moss_colour": Color(0.20, 0.27, 0.11), "families": {
		"concrete": {"floor": "concrete_moss", "wall": "concrete_slab_wall", "mix": 0.9},
		"light": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall"},
		"dark": {"floor": "brown_mud_02", "wall": "dark_rock", "mix": 0.85},
		"earth": {"floor": "brown_mud_02", "wall": "rock_face", "mix": 0.75},
		"metal": {"floor": "metal_grate_rusty", "wall": "rusty_metal_02", "contrast": 0.5},
		"plate": {"floor": "metal_plate", "wall": "metal_plate"},
		"green": {"floor": "forest_leaves_02", "wall": "concrete_moss", "mix": 0.6},
	}, "files": {
		"weathered_brown_planks.jpg": {"keep": true, "floor": "weathered_planks", "wall": "weathered_planks", "detail": 0.25},
		"sandstone_blocks_05.jpg": {"keep": true, "floor": "old_stone_wall", "wall": "old_stone_wall", "detail": 0.25},
		"blue_metal_plate.jpg": {"keep": true, "floor": "blue_metal_plate", "wall": "blue_metal_plate", "detail": 0.2},
	}},
	# Redline City: racing streets. Its streets and walls are the city kit's shaders; these are the rest.
	MapCatalog.REDLINE_CITY: {"macro": 0.14, "seed": 16.0, "streaks": 0.45, "families": URBAN,
		"binds": {"city_ground.gdshader": {"asph": "worn_asphalt"}}, "files": {
		"concrete.jpg": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall"},
		"road.jpg": {"floor": "worn_asphalt", "wall": "concrete_slab_wall", "mix": 0.9},
		"walk.jpg": {"floor": "concrete_pavement", "wall": "concrete_slab_wall"},
		"Concrete_Barricade_Texture.png": {"keep": true, "floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall", "detail": 0.5},
	}},
	# Midnight Interchange: dark, rough asphalt and rain-stained retaining walls.
	MapCatalog.MIDNIGHT: {"macro": 0.14, "seed": 17.0, "streaks": 0.55, "moss": 0.15, "families": URBAN, "files": {
		"concrete.jpg": {"floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall"},
		"road.jpg": {"floor": "asphalt_02", "wall": "concrete_slab_wall", "rough_add": 0.05},
		"walk.jpg": {"floor": "concrete_pavement", "wall": "concrete_slab_wall"},
		"Concrete_Barricade_Texture.png": {"keep": true, "floor": "concrete_floor_worn_001", "wall": "concrete_slab_wall", "detail": 0.5},
	}},
}

# Sets whose pattern is a course or a grid (brick, tiles, planks, sheet): sampled once so the courses hold.
const REGULAR := ["concrete_pavement", "rectangular_paving", "herringbone_pavement", "hexagonal_concrete_paving",
	"factory_brick", "red_brick_plaster_patch_02", "concrete_slab_wall", "concrete_tile_facade", "rectangular_facade_tiles",
	"interior_tiles", "long_white_tiles", "marble_tiles", "rusty_corrugated_iron", "corrugated_iron_02", "metal_plate",
	"metal_grate_rusty", "box_profile_metal_sheet", "rusty_metal_shutter", "castle_brick_07", "old_stone_wall",
	"weathered_planks", "wood_floor_deck", "blue_metal_plate"]

static func of(map: int) -> Dictionary:
	return MAPS.get(map, {})
