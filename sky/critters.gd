extends Node3D
# Everything alive or impossible in the sky worlds: the creatures round you, their spit,
# the giants on the horizon and the motes in the air. Each creature is one merged mesh
# (one draw), only so many exist at once and they are cleared behind you. Each player's
# game runs its own, except in a room (shared.gd). Creatures sit on their own collision layer: shots hit them, you
# never stand on them.

const Biomes = preload("res://sky/biomes.gd")
const Bar = preload("res://sky/enemy_bar.gd")
const Kinds = preload("res://sky/enemy_kinds.gd")
const Shared = preload("res://sky/shared.gd")
const Eyes = preload("res://sky/eyes.gd")
const Beasts = preload("res://sky/hell_beasts.gd")
const HellAI = preload("res://sky/hell_ai.gd")

const ONLY_BOSSES := true    # every ordinary creature is gone for now: only the big flying bosses come
# A world that places its creatures by hand (Crawling Out of Hell) sets this: any kind may be asked for
# with request(), while the ambient populating, packs and trap waves stay off.
var authored := false
signal died(entry: Dictionary)
const MOST := 30             # creatures alive at once
const SCATTERED := 26        # strays in the open sky; the rest of the fights are the packs
const PACKED := 46           # the most alive once packs are counted
const PACK_NEAR := 32.0      # a pack is placed while you are this far from its platform...
const PACK_FAR := 115.0      # ...up to this far
const PACK_AGAIN := 150.0    # seconds before the same platform is held again
const MOST_ELITE := 1
const BOSS_FIRST := 150.0     # seconds before the first boss may come
const BOSS_AGAIN := 300.0    # and between one and the next
const NEAREST := 28.0        # none appears closer than this
const FURTHEST := 85.0
const GONE := 135.0
const CALM := 90.0           # round the start, nothing that hurts
const SIGHT := 34.0
const BREATHER := 1.2        # seconds between two hurts, whatever is biting
const LAYER := 8
var growl_at := 0.0
const BLACK := Color(0.02, 0.0, 0.02, 0.0)
const HP_SCALE := 0.55      # how much of the listed health they keep: they were too hard to kill
const HURT_SCALE := 0.8     # and how much of the listed damage they deal

# Colours with no alpha are painted as they are; the rest are shades of the creature's skin.
const SKIN := Color(1, 1, 1, 1)
const SHADE := Color(0.5, 0.5, 0.5, 1)

# The ladder, the zones and the bosses are in enemy_kinds.gd.
const KINDS := Kinds.KINDS
const GENTLE := ["manta", "manta", "moth", "jelly", "worm", "deadfish"]
const LINES := ["THE MOON IS NOT A ROCK", "YOU HAVE FALLEN HERE BEFORE", "COUNT THE PLATFORMS. THEN COUNT AGAIN",
	"IT BREATHES WHEN YOU DO NOT LOOK", "UP IS ONLY A RUMOUR", "THE TEETH ARE FRIENDLY. MOSTLY",
	"NOBODY BUILT THIS", "KEEP CLIMBING, MEAT"]

const SKIN_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform vec3 one;
uniform vec3 two;
uniform vec3 haze;
uniform float flap = 0.0;
uniform float breathe = 0.04;
uniform float bands = 4.0;
uniform float fade = 0.0015;
// 0 plain, 1 a threat (dark body, eyes and edge in its own colour), 2 harmless (pale, soft).
uniform int mood = 0;
uniform bool torn = false;
varying vec3 at;
varying float away;

void vertex() {
	VERTEX *= 1.0 + sin(TIME * 2.1 + VERTEX.y * bands) * breathe;
	VERTEX.y += sin(TIME * 7.0 - abs(VERTEX.x) * 1.6 - VERTEX.z) * flap * abs(VERTEX.x);
	if (mood == 1) {
		// Now and then a shudder runs through it.
		VERTEX.x += step(0.92, sin(TIME * 1.9 + NODE_POSITION_WORLD.x)) * sin(TIME * 34.0 + VERTEX.y * 9.0) * 0.07;
	}
	at = VERTEX;
	away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 colour = COLOR.rgb;
	if (COLOR.a > 0.5) {
		float wave = sin(at.y * bands + sin(at.x * bands * 0.7 + TIME) * 2.0 + at.z * bands * 0.6 - TIME * 2.4);
		colour = mix(one, two, smoothstep(0.25, 0.95, wave)) * COLOR.r;
		// A lit edge, so the shape reads against a dark sky.
		colour += two * 0.45 * pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	}
	float far_mix = clamp(away * fade, 0.0, 0.72);
	if (mood == 1) {
		float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
		if (COLOR.a > 0.5) {
			float blotch = sin(at.x * 11.0 + sin(at.z * 7.0) * 2.0) * sin(at.y * 13.0 + sin(at.x * 5.0) * 2.0);
			colour = (one * 0.55 + vec3(0.02) + max(blotch, 0.0) * two * 0.12) * (0.5 + COLOR.r);
			if (torn && blotch > 0.44) colour = mix(two * 0.35, vec3(0.74, 0.66, 0.48), step(0.73, blotch));
		} else if (max(colour.r, max(colour.g, colour.b)) - min(colour.r, min(colour.g, colour.b)) > 0.4) {
			colour = two * 1.15;
		} else {
			colour *= 0.4;
		}
		// The lit edge grows with distance, so a far one still reads.
		colour += two * 0.95 * edge * clamp(0.6 + away * 0.012, 0.6, 1.3);
		far_mix = min(far_mix, 0.2);
	} else if (mood == 2) {
		float light = dot(colour, vec3(0.3, 0.55, 0.15));
		colour = mix(vec3(light), colour, 0.2) * 0.45 + vec3(0.3, 0.33, 0.31);
		colour *= 0.7 + 0.3 * abs(dot(normalize(NORMAL), normalize(VIEW)));
	}
	ALBEDO = mix(colour, haze, far_mix);
}
"""

# Motes hang in a box round the camera, wrapping as it moves.
const MOTE_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, blend_add, depth_draw_never;

uniform vec3 one;
uniform vec3 two;
varying float mixing;
varying vec2 spot;

void vertex() {
	vec3 seed = MODEL_MATRIX[3].xyz;
	vec3 drift = vec3(sin(TIME * 0.3 + seed.z), TIME * 0.6 + sin(TIME * 0.5 + seed.x), cos(TIME * 0.27 + seed.y));
	vec3 place = mod(seed + drift - CAMERA_POSITION_WORLD + 30.0, 60.0) - 30.0 + CAMERA_POSITION_WORLD;
	float size = (0.7 + 0.3 * sin(TIME * 0.4 + seed.x * 3.0)) * smoothstep(2.0, 7.0, distance(place, CAMERA_POSITION_WORLD));
	vec3 corner = (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place + corner, 1.0);
	mixing = fract(seed.x * 0.37 + seed.z * 0.21);
	spot = UV * 2.0 - 1.0;
}

void fragment() {
	ALBEDO = mix(one, two, step(0.5, mixing));
	ALPHA = max(0.0, 1.0 - length(spot)) * 0.8;
}
"""

# Dust in the air: ash, spores, paper, static. Dim, so nothing here reads as a threat.
const MOTES := [[Color(0.2, 0.18, 0.15), Color(0.2, 0.13, 0.07)], [Color(0.18, 0.26, 0.07), Color(0.16, 0.13, 0.08)],
	[Color(0.3, 0.07, 0.22), Color(0.16, 0.12, 0.15)], [Color(0.28, 0.34, 0.33), Color(0.18, 0.18, 0.17)]]

static var shaders: Dictionary = {}
static var materials: Dictionary = {}
static var meshes: Dictionary = {}

var world
var game
var alive: Array = []      # of Dictionary
var orbs: Array = []
var next_spawn := 0.0
var pack_wait := 0.0
var held: Dictionary = {}    # platform -> when its pack was placed
var gore_at := 0
var gore_mesh: BoxMesh
var hurt_wait := 0.0
var age := 0.0
var shift_wait := 0.0      # between two biome welcome packs
var filled := false
var haze := Color(0.1, 0.05, 0.12)
var mote_material: ShaderMaterial
var shapes: Array = []     # [node, spin axis, speed, breath]
var whales: Array = []     # [node, radius, height, speed, phase]
var eye: AnimatableBody3D
var serpent_bodies: Array[AnimatableBody3D] = []
var serpent: MultiMeshInstance3D
var giants: Array = []     # hidden when you are deep
var drops: Array = []
var dying: Array = []      # [visual, time left, whole time, scale]
var boss: Dictionary = {}
var boss_wait := BOSS_FIRST
var marked: Dictionary = {}  # the last elite you hit, for the bar
var marked_time := 0.0
var marker_wait := 0.0
var bar
var net                    # the creatures of a room, see shared.gd

# ---------------------------------------------------------------- materials and meshes

static func _shader(code: String) -> Shader:
	if not shaders.has(code):
		var made := Shader.new()
		made.code = code
		shaders[code] = made
	return shaders[code]

static func skin(one: Color, two: Color, haze_colour: Color, flap: float = 0.0, breathe: float = 0.04, bands: float = 4.0, fade: float = 0.0015, mood: int = 0) -> ShaderMaterial:
	var key := [one, two, haze_colour, flap, breathe, bands, fade, mood]
	if not materials.has(key):
		var made := ShaderMaterial.new()
		made.shader = _shader(SKIN_CODE)
		made.set_shader_parameter("one", Vector3(one.r, one.g, one.b))
		made.set_shader_parameter("two", Vector3(two.r, two.g, two.b))
		made.set_shader_parameter("haze", Vector3(haze_colour.r, haze_colour.g, haze_colour.b))
		made.set_shader_parameter("flap", flap)
		made.set_shader_parameter("breathe", breathe)
		made.set_shader_parameter("bands", bands)
		made.set_shader_parameter("fade", fade)
		made.set_shader_parameter("mood", mood)
		materials[key] = made
	return materials[key]

static func motes() -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.22
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = quad
	many.instance_count = 260
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for i in many.instance_count:
		many.set_instance_transform(i, Transform3D(Basis(), Vector3(rng.randf(), rng.randf(), rng.randf()) * 60.0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	var material := ShaderMaterial.new()
	material.shader = _shader(MOTE_CODE)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0)
	return node

static func ball(radius: float, sides: int = 10) -> Mesh:
	var made := SphereMesh.new()
	made.radius = radius
	made.height = radius * 2.0
	made.radial_segments = sides
	made.rings = maxi(3, sides / 2)
	return made

static func cone(bottom: float, top: float, height: float, sides: int = 7) -> Mesh:
	var made := CylinderMesh.new()
	made.bottom_radius = bottom
	made.top_radius = top
	made.height = height
	made.radial_segments = sides
	made.rings = 1
	return made

static func slab(x: float, y: float, z: float) -> Mesh:
	var made := BoxMesh.new()
	made.size = Vector3(x, y, z)
	return made

static func hoop(radius: float, thick: float) -> Mesh:
	var made := TorusMesh.new()
	made.inner_radius = radius - thick
	made.outer_radius = radius + thick
	made.rings = 32
	made.ring_segments = 6
	return made

# Many primitives as one mesh. Each part: [mesh, place, colour, tilt].
static func merge(parts: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var order := PackedInt32Array()
	for part in parts:
		var arrays: Array = part[0].get_mesh_arrays()
		var turn := Basis.from_euler(part[3] if part.size() > 3 else Vector3.ZERO)
		var base := points.size()
		for point in arrays[Mesh.ARRAY_VERTEX]:
			points.append(turn * point + part[1])
			colours.append(part[2])
		for normal in arrays[Mesh.ARRAY_NORMAL]:
			normals.append(turn * normal)
		for index in arrays[Mesh.ARRAY_INDEX]:
			order.append(base + index)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colours
	data[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return made

# An eye looking down -z, which is the way look_at() points things.
static func _eyeball(at: Vector3, radius: float, iris: Color) -> Array:
	return [[ball(radius), at, Color(0.85, 0.8, 0.6, 0.0)],
		[ball(radius * 0.55, 8), at + Vector3(0, 0, -radius * 0.62), iris],
		[ball(radius * 0.25, 6), at + Vector3(0, 0, -radius * 1.05), BLACK]]

static func shape(name: String) -> ArrayMesh:
	if meshes.has(name):
		return meshes[name]
	var red := Color(1.0, 0.08, 0.02, 0.0)
	var bone := Color(0.85, 0.8, 0.65, 0.0)
	var acid := Color(0.5, 1.0, 0.05, 0.0)
	var parts: Array = []
	var pair := [-1.0, 1.0]
	match name:
		"jester":
			parts = [[hoop(0.46, 0.1), Vector3(0,-0.87,0), BLACK, Vector3(0,0,PI/2)],
				[slab(0.12,0.7,0.14), Vector3(0,-0.45,0), bone],
				[cone(0.3,0.23,0.85),Vector3.ZERO,SKIN], [ball(0.27),Vector3(0,0.64,0),bone],
				[cone(0.95,0,0.44),Vector3(-0.54,1.48,0),SKIN],
				[slab(0.06,1.1,0.06),Vector3(-0.54,0.82,0),bone],
				[slab(0.17,0.18,0.63),Vector3(0.48,0.25,-0.35),BLACK]]
			for side in pair:
				parts.append([slab(0.48,0.14,0.16), Vector3(side*0.29,0.25,0), SHADE])
				parts.append([cone(0.13,0,0.42),Vector3(side*0.19,0.91,0),red,Vector3(0,0,-side*0.6)])
		"manta":
			parts = [[ball(0.6), Vector3.ZERO, SKIN], [cone(0.14, 0.0, 2.4), Vector3(0, 0, 1.6), SHADE, Vector3(PI * 0.5, 0, 0)]]
			for s in pair:
				parts.append_array([[slab(1.1, 0.14, 1.2), Vector3(s * 0.8, 0, 0.1), SKIN, Vector3(0, -s * 0.25, 0)],
					[slab(1.0, 0.08, 0.7), Vector3(s * 1.7, 0, 0.35), SHADE, Vector3(0, -s * 0.4, 0)],
					[ball(0.11, 6), Vector3(s * 0.28, 0.2, -0.5), acid]])
		"pilgrim":
			parts = [[cone(0.65, 0.18, 1.7), Vector3.ZERO, SKIN], [ball(0.34), Vector3(0, 1.0, 0), SHADE],
				[ball(0.2, 8), Vector3(0, 0.98, -0.22), BLACK], [hoop(0.6, 0.04), Vector3(0, 1.5, 0), Color(1.0, 0.75, 0.15, 0.0)]]
			for s in pair:
				parts.append_array([[ball(0.05, 5), Vector3(s * 0.08, 1.02, -0.4), bone], [ball(0.13, 6), Vector3(s * 0.65, 0.2, -0.2), SHADE]])
		"bat":
			parts = _eyeball(Vector3.ZERO, 0.38, red)
			parts.append([ball(0.45), Vector3(0, 0, 0.12), SHADE])
			for s in pair:
				parts.append_array([[slab(0.9, 0.05, 0.6), Vector3(s * 0.8, 0, 0.15), SKIN, Vector3(0, -s * 0.3, 0)],
					[cone(0.09, 0.0, 0.5), Vector3(s * 0.25, 0.45, 0.1), bone, Vector3(0, 0, -s * 0.4)],
					[cone(0.16, 0.0, 0.7), Vector3(s * 1.45, 0, 0.35), SHADE, Vector3(PI * 0.5, 0, 0)]])
		"eye":
			parts = _eyeball(Vector3.ZERO, 0.75, Color(0.7, 0.05, 0.9, 0.0))
			for i in 7:
				var a := i * TAU / 7.0
				parts.append([cone(0.14, 0.02, 1.6), Vector3(cos(a) * 0.55, sin(a) * 0.55, 0.9), SKIN, Vector3(PI * 0.5 - sin(a) * 0.35, cos(a) * 0.35, 0)])
		"skull":
			parts = [[ball(0.75), Vector3.ZERO, SKIN], [slab(0.7, 0.35, 0.6), Vector3(0, -0.65, -0.2), SHADE]]
			for s in pair:
				parts.append_array([[ball(0.2, 8), Vector3(s * 0.26, 0.05, -0.65), BLACK], [ball(0.07, 5), Vector3(s * 0.26, 0.05, -0.83), red],
					[cone(0.22, 0.0, 1.1), Vector3(s * 0.65, 0.65, -0.1), bone, Vector3(-0.35, 0, -s * 0.8)]])
			for i in 5:
				parts.append([cone(0.05, 0.0, 0.22, 4), Vector3((i - 2) * 0.13, -0.5, -0.52), bone, Vector3(PI, 0, 0)])
		"wasp":
			parts = [[ball(0.3), Vector3(0, 0, -0.2), SHADE], [cone(0.34, 0.0, 1.1), Vector3(0, 0, 0.6), SKIN, Vector3(PI * 0.5, 0, 0)],
				[cone(0.06, 0.0, 0.45), Vector3(0, 0, 1.3), bone, Vector3(PI * 0.5, 0, 0)]]
			for s in pair:
				parts.append_array([[ball(0.14, 7), Vector3(s * 0.17, 0.08, -0.42), red], [slab(0.95, 0.03, 0.35), Vector3(s * 0.65, 0.25, 0), SKIN, Vector3(0, -s * 0.35, 0)]])
		"maw":
			parts = [[ball(0.55), Vector3(0, 0, 0.2), SHADE], [ball(0.4), Vector3(0, 0, -0.1), Color(0.5, 0.0, 0.08, 0.0)],
				[cone(0.2, 0.05, 2.0), Vector3(0, -0.7, 0.9), SKIN, Vector3(0.9, 0, 0)]]
			for i in 8:
				var a := i * TAU / 8.0
				var out := Vector3(cos(a), sin(a), 0)
				parts.append([cone(0.3, 0.0, 1.0, 5), out * 0.75 + Vector3(0, 0, -0.25), SKIN, Vector3(-sin(a) * 0.5 - 0.4, 0, a - PI * 0.5)])
				parts.append([cone(0.07, 0.0, 0.35, 4), out * 0.36 + Vector3(0, 0, -0.55), bone, Vector3(0, 0, a + PI * 0.5)])
		"spiky":
			parts = [[ball(0.55), Vector3.ZERO, SKIN]]
			for dir in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(1, 1, 1), Vector3(-1, 1, -1), Vector3(1, -1, -1), Vector3(-1, -1, 1)]:
				var d: Vector3 = dir.normalized()
				parts.append([cone(0.12, 0.0, 0.7, 5), d * 0.8, SHADE, Basis(Quaternion(Vector3.UP, d) if d.y > -0.99 else Quaternion(Vector3.RIGHT, PI)).get_euler()])
				parts.append([ball(0.07, 5), d * 1.15, acid])
		"moth":
			parts = [[cone(0.12, 0.05, 0.8), Vector3.ZERO, SHADE, Vector3(PI * 0.5, 0, 0)]]
			for s in pair:
				parts.append_array([[ball(0.1, 6), Vector3(s * 0.1, 0.08, -0.42), Color(1.0, 0.8, 0.2, 0.0)],
					[slab(0.8, 0.03, 0.55), Vector3(s * 0.5, 0, -0.18), SKIN, Vector3(0, s * 0.35, 0)],
					[slab(0.55, 0.03, 0.4), Vector3(s * 0.38, 0, 0.3), SKIN, Vector3(0, -s * 0.5, 0)]])
		"jelly":
			parts = [[ball(0.75, 12), Vector3(0, 0.3, 0), SKIN], [hoop(0.7, 0.07), Vector3(0, 0.05, 0), Color(0.95, 0.9, 0.1, 0.0)]]
			for i in 7:
				var a := i * TAU / 7.0
				parts.append([cone(0.02, 0.09, 1.8, 4), Vector3(cos(a) * 0.45, -0.8, sin(a) * 0.45), SHADE])
				parts.append([ball(0.09, 5), Vector3(cos(a) * 0.45, -1.7, sin(a) * 0.45), acid])
		"speaker":
			parts = [[slab(1.5, 1.7, 0.9), Vector3.ZERO, SHADE]]
			for y in [0.38, -0.42]:
				parts.append_array([[hoop(0.38, 0.07), Vector3(0, y, -0.47), SKIN, Vector3(PI * 0.5, 0, 0)], [ball(0.2, 7), Vector3(0, y, -0.4), BLACK]])
			for s in pair:
				parts.append_array([[cone(0.1, 0.1, 1.0), Vector3(s * 0.95, -0.4, 0), SKIN, Vector3(0, 0, s * 0.8)], [ball(0.12, 6), Vector3(s * 0.35, 0.95, -0.3), red]])
		"worm":
			for i in 9:
				parts.append([ball(0.45 - i * 0.035), Vector3(sin(i * 0.8) * 0.35, 0, i * 0.55 - 1.8), SKIN if i % 2 == 0 else SHADE])
			for s in pair:
				parts.append([ball(0.12, 6), Vector3(s * 0.2, 0.2, -2.18), acid])
		"imp":
			parts = [[ball(0.45), Vector3.ZERO, SKIN], [ball(0.32), Vector3(0, -0.6, 0), SHADE], [hoop(0.7, 0.06), Vector3.ZERO, SKIN, Vector3(1.2, 0, 0)],
				[slab(0.5, 0.09, 0.06), Vector3(0, -0.14, -0.44), acid]]
			for s in pair:
				parts.append_array([[ball(0.11, 6), Vector3(s * 0.18, 0.1, -0.42), bone], [cone(0.12, 0.0, 0.6), Vector3(s * 0.32, 0.55, 0), SHADE, Vector3(0, 0, -s * 0.5)]])
		"mask":
			parts = [[cone(0.25, 0.7, 1.9, 8), Vector3.ZERO, SKIN], [slab(0.7, 0.18, 0.3), Vector3(0, -0.45, -0.38), BLACK]]
			for s in pair:
				parts.append_array([[ball(0.2, 8), Vector3(s * 0.25, 0.35, -0.52), BLACK], [ball(0.05, 5), Vector3(s * 0.25, 0.35, -0.72), red],
					[ball(0.24, 7), Vector3(s * 1.05, -0.3, -0.3), SHADE]])
				for f in 3:
					parts.append([cone(0.06, 0.0, 0.7, 4), Vector3(s * 1.05 + (f - 1) * 0.16, -0.75, -0.3), SHADE, Vector3(PI, 0, 0)])
		"cubes":
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			for i in 14:
				var size := rng.randf_range(0.18, 0.55)
				parts.append([slab(size, size, size), Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.8, 0.8), rng.randf_range(-0.5, 0.5)), SKIN if i % 3 else SHADE])
			parts.append([slab(0.5, 0.12, 0.1), Vector3(0, 0.1, -0.75), red])
		"fish":
			parts = [[ball(0.6), Vector3.ZERO, SHADE], [cone(0.45, 0.05, 1.3), Vector3(0, 0, 0.9), SKIN, Vector3(PI * 0.5, 0, 0)],
				[slab(0.06, 1.1, 0.5), Vector3(0, 0, 1.7), SKIN]]
			for i in 5:
				parts.append([hoop(0.55 - i * 0.07, 0.03), Vector3(0, 0, i * 0.3), bone, Vector3(PI * 0.5, 0, 0)])
			for s in pair:
				parts.append([ball(0.18, 7), Vector3(s * 0.35, 0.15, -0.42), acid])
		"orb":
			parts = [[ball(0.28, 8), Vector3.ZERO, SKIN], [hoop(0.45, 0.05), Vector3.ZERO, SKIN, Vector3(1.0, 0.3, 0)]]
		"yeti":
			parts = [[ball(0.85, 12), Vector3(0, -0.1, 0.1), SKIN], [ball(0.5, 10), Vector3(0, 0.75, -0.15), SKIN],
				[slab(0.5, 0.2, 0.1), Vector3(0, 0.68, -0.6), BLACK], [cone(0.3, 0.12, 0.5), Vector3(0, -0.75, 0.15), SHADE]]
			for s in pair:
				parts.append_array([[ball(0.07, 5), Vector3(s * 0.18, 0.82, -0.62), Color(1.0, 0.7, 0.1, 0.0)],
					[cone(0.22, 0.14, 1.5, 7), Vector3(s * 1.0, -0.15, -0.3), SKIN, Vector3(-0.5, 0, -s * 0.9)],
					[ball(0.26, 7), Vector3(s * 1.45, -0.7, -0.75), SHADE],
					[cone(0.14, 0.0, 0.55, 5), Vector3(s * 0.38, 1.15, -0.1), bone, Vector3(0, 0, -s * 0.5)]])
			for i in 6:
				var a := i * TAU / 6.0
				parts.append([cone(0.14, 0.0, 0.5, 4), Vector3(cos(a) * 0.7, 0.2 + sin(i * 1.7) * 0.4, sin(a) * 0.7), SHADE, Vector3(cos(a) * 1.0, 0, -sin(a) * 1.0)])
		"shard":
			parts = [[cone(0.0, 0.3, 1.6, 6), Vector3(0, 0, -0.5), SKIN, Vector3(-PI * 0.5, 0, 0)], [cone(0.0, 0.18, 1.0, 5), Vector3(0.28, -0.1, -0.2), SHADE, Vector3(-PI * 0.5, 0.2, 0)],
				[cone(0.0, 0.15, 0.8, 5), Vector3(-0.25, 0.12, 0), SHADE, Vector3(-PI * 0.5, -0.25, 0)], [ball(0.16, 6), Vector3(0, 0, 0.35), Color(0.7, 1.0, 1.0, 0.0)]]
		"prism":
			parts = [[cone(0.0, 0.55, 0.9, 4), Vector3(0, 0.45, 0), SKIN], [cone(0.55, 0.0, 0.9, 4), Vector3(0, -0.45, 0), SHADE],
				[hoop(0.85, 0.04), Vector3.ZERO, Color(1.0, 0.9, 0.2, 0.0), Vector3(0.5, 0, 0)], [hoop(0.75, 0.04), Vector3.ZERO, acid, Vector3(-0.4, 0, 1.0)],
				[ball(0.2, 8), Vector3(0, 0, -0.25), Color(1.0, 1.0, 1.0, 0.0)]]
			for i in 4:
				var a := i * TAU / 4.0
				parts.append([slab(0.16, 0.16, 0.16), Vector3(cos(a) * 1.0, 0.0, sin(a) * 1.0), SKIN, Vector3(a, a, 0)])
		"mandala":
			parts = [[ball(0.3, 8), Vector3(0, 0, 0), BLACK], [ball(0.12, 6), Vector3(0, 0, -0.27), Color(1.0, 0.9, 0.2, 0.0)]]
			for i in 4:
				parts.append([hoop(0.5 + i * 0.28, 0.05), Vector3(0, 0, i * 0.05), SKIN if i % 2 == 0 else SHADE, Vector3(PI * 0.5, 0, 0)])
			for i in 8:
				var a := i * TAU / 8.0
				parts.append([cone(0.08, 0.0, 0.5, 4), Vector3(cos(a) * 1.5, sin(a) * 1.5, 0.1), acid, Vector3(0, 0, a - PI * 0.5)])
		"pixelbug":
			var grid := ["..#.#..", ".#####.", "##.#.##", "#######", "#.###.#", "#.#.#.#", "..#.#.."]
			for row in grid.size():
				for column in 7:
					if grid[row][column] == "#":
						parts.append([slab(0.2, 0.2, 0.2), Vector3((column - 3) * 0.2, (3 - row) * 0.2, 0), SKIN if (row + column) % 3 else SHADE])
			for s in pair:
				parts.append([slab(0.12, 0.12, 0.12), Vector3(s * 0.2, 0.2, -0.16), Color(1.0, 1.0, 0.2, 0.0)])
		"golem":
			parts = [[slab(1.2, 1.2, 1.0), Vector3.ZERO, SKIN], [slab(0.7, 0.6, 0.6), Vector3(0, 0.95, -0.1), SHADE], [slab(0.5, 0.1, 0.1), Vector3(0, 0.98, -0.42), Color(1.0, 0.9, 0.1, 0.0)]]
			for s in pair:
				parts.append_array([[slab(0.55, 0.55, 0.55), Vector3(s * 1.2, -0.1, -0.35), SHADE], [slab(0.22, 0.7, 0.22), Vector3(s * 0.9, 0.2, -0.1), SKIN, Vector3(0, 0, -s * 0.5)],
					[slab(0.12, 0.12, 0.12), Vector3(s * 0.2, 0.98, -0.45), BLACK]])
			parts.append([slab(0.5, 0.5, 0.5), Vector3(0, -1.0, 0.1), SHADE, Vector3(0.4, 0.5, 0.2)])
		"crow":
			parts = [[ball(0.3, 8), Vector3.ZERO, SHADE], [ball(0.2, 7), Vector3(0, 0.08, -0.32), SHADE], [cone(0.07, 0.0, 0.3, 4), Vector3(0, 0.05, -0.6), bone, Vector3(-PI * 0.5, 0, 0)],
				[cone(0.14, 0.0, 0.7, 4), Vector3(0, 0, 0.55), SKIN, Vector3(PI * 0.5, 0, 0)]]
			for s in pair:
				parts.append_array([[ball(0.05, 5), Vector3(s * 0.08, 0.14, -0.46), red], [slab(0.9, 0.03, 0.5), Vector3(s * 0.62, 0.1, 0.05), SKIN, Vector3(0, -s * 0.3, s * 0.25)]])
		"doll":
			parts = [[cone(0.8, 0.15, 1.3, 9), Vector3(0, -0.4, 0), SKIN], [ball(0.38, 10), Vector3(0, 0.55, 0), Color(0.85, 0.78, 0.7, 0.0)],
				[slab(0.4, 0.22, 0.1), Vector3(0, 0.83, -0.2), SHADE], [slab(0.22, 0.05, 0.05), Vector3(0, 0.34, -0.36), red], [cone(0.12, 0.0, 0.4, 4), Vector3(0, 0.62, -0.1), SHADE, Vector3(0.3, 0, 0)]]
			for s in pair:
				parts.append_array([[ball(0.1, 6), Vector3(s * 0.14, 0.6, -0.34), BLACK], [ball(0.04, 5), Vector3(s * 0.14, 0.6, -0.42), red],
					[slab(0.08, 0.7, 0.08), Vector3(s * 0.55, -0.1, -0.1), bone, Vector3(0, 0, -s * 0.5)], [ball(0.1, 5), Vector3(s * 0.75, -0.42, -0.1), bone]])
			parts.append([slab(0.45, 0.14, 0.1), Vector3(0, 0.9, 0.0), red])
		"lanky":
			parts = [[cone(0.12, 0.2, 2.2, 6), Vector3(0, 0, 0), SKIN], [ball(0.28, 8), Vector3(0, 1.35, -0.05), SHADE]]
			for s in pair:
				parts.append_array([[ball(0.07, 5), Vector3(s * 0.1, 1.4, -0.28), Color(1.0, 1.0, 1.0, 0.0)],
					[slab(0.07, 1.9, 0.07), Vector3(s * 0.45, 0.2, -0.2), SKIN, Vector3(-0.3, 0, -s * 0.25)], [cone(0.09, 0.0, 0.5, 4), Vector3(s * 0.62, -0.78, -0.45), bone, Vector3(PI * 0.9, 0, -s * 0.2)],
					[slab(0.08, 1.1, 0.08), Vector3(s * 0.18, -1.35, 0.1), SHADE, Vector3(0, 0, s * 0.05)]])
		"lancer":
			parts = [[cone(0.5, 0.18, 1.2, 8), Vector3(0, -0.1, 0.1), SKIN], [ball(0.34, 9), Vector3(0, 0.75, -0.05), SHADE], [slab(0.4, 0.1, 0.1), Vector3(0, 0.78, -0.34), red],
				[cone(0.09, 0.0, 2.6, 5), Vector3(0.5, 0.15, -1.5), bone, Vector3(-PI * 0.5, 0, 0)], [cone(0.6, 0.1, 1.0, 6), Vector3(0, -0.4, 0.55), SHADE, Vector3(-0.6, 0, 0)]]
			for s in pair:
				parts.append_array([[ball(0.28, 7), Vector3(s * 0.55, 0.45, 0), SKIN], [cone(0.0, 0.12, 0.45, 4), Vector3(s * 0.12, 1.05, 0), bone, Vector3(0, 0, -s * 0.3)]])
			parts.append([slab(0.15, 0.95, 0.7), Vector3(-0.55, 0.0, -0.35), SHADE])
		"bomber":
			parts = [[ball(0.62, 10), Vector3.ZERO, SKIN], [cone(0.2, 0.12, 0.3, 6), Vector3(0, 0.66, 0), SHADE], [cone(0.025, 0.025, 0.45, 4), Vector3(0.05, 1.0, 0), bone, Vector3(0, 0, -0.3)],
				[ball(0.1, 6), Vector3(0.13, 1.25, 0), Color(1.0, 0.55, 0.05, 0.0)]]
			for i in 4:
				var a := i * TAU * 0.25 + 0.4
				parts.append([slab(0.06, 0.5, 0.4), Vector3(cos(a) * 0.55, -0.15, sin(a) * 0.55), SHADE, Vector3(0, -a, 0.4)])
			for s in pair:
				parts.append([ball(0.1, 6), Vector3(s * 0.22, 0.12, -0.56), red])
		# ---- the giants
		"colossus_eye":
			parts = _eyeball(Vector3.ZERO, 45.0, Color(0.9, 0.25, 0.02, 0.0))
			parts.append_array([[hoop(68.0, 3.0), Vector3.ZERO, SKIN, Vector3(PI * 0.5, 0, 0)], [hoop(84.0, 1.5), Vector3.ZERO, SHADE, Vector3(1.1, 0.4, 0)]])
			for i in 14:
				var a := i * TAU / 14.0
				parts.append([cone(4.0, 0.0, 38.0, 5), Vector3(cos(a), sin(a), 0) * 66.0, SHADE, Vector3(0, 0, a - PI * 0.5)])
		"whale":
			parts = [[ball(16.0, 14), Vector3.ZERO, SKIN], [cone(15.0, 3.0, 62.0, 12), Vector3(0, 0, 38), SKIN, Vector3(PI * 0.5, 0, 0)],
				[slab(34.0, 1.5, 11.0), Vector3(0, 0, 71), SHADE]]
			for s in pair:
				parts.append_array([[slab(30.0, 1.5, 11.0), Vector3(s * 24, -5, 6), SHADE, Vector3(0, -s * 0.45, -s * 0.2)],
					[ball(2.4, 8), Vector3(s * 12.5, 3, -10), red]])
			for i in 11:
				parts.append([ball(1.6, 5), Vector3(0, 15.5 - i * 0.7, -4 + i * 5.5), acid])
		"medusa":
			parts = [[ball(30.0, 16), Vector3.ZERO, SKIN], [hoop(31.0, 2.0), Vector3(0, -6, 0), Color(0.9, 0.1, 0.5, 0.0)]]
			for i in 9:
				var a := i * TAU / 9.0
				for k in 5:
					parts.append([cone(0.5, 2.2 - k * 0.3, 20.0, 5), Vector3(cos(a) * (22 + sin(k * 1.7 + i) * 4), -30 - k * 18, sin(a) * (22 + cos(k * 1.3 + i) * 4)), SHADE])
		"gyre":
			parts = [[hoop(60.0, 3.0), Vector3.ZERO, SKIN], [hoop(46.0, 2.5), Vector3.ZERO, SKIN, Vector3(PI * 0.5, 0, 0)],
				[hoop(33.0, 2.0), Vector3.ZERO, SKIN, Vector3(0, 0, PI * 0.5)], [ball(11.0, 4), Vector3.ZERO, SHADE]]
		"impossible":
			# Cubes inside cubes, edges only, none of them agreeing which way is up.
			for n in 3:
				var half := 55.0 - n * 17.0
				var turn := Basis.from_euler(Vector3(n * 0.5, n * 0.7, n * 0.3))
				for a in pair:
					for b in pair:
						for edge in [[Vector3(0, a, b), Vector3(half * 2, 3, 3)], [Vector3(a, 0, b), Vector3(3, half * 2, 3)], [Vector3(a, b, 0), Vector3(3, 3, half * 2)]]:
							parts.append([slab(edge[1].x, edge[1].y, edge[1].z), turn * (edge[0] * half), SKIN, turn.get_euler()])
		"bloom":
			parts = [[ball(18.0, 8), Vector3.ZERO, SHADE]]
			for i in 26:
				var y := 1.0 - (i + 0.5) / 13.0
				var d := Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), y, sin(i * 2.39996) * sqrt(1.0 - y * y))
				parts.append([cone(6.0, 0.0, 55.0, 4), d * 38.0, SKIN, Basis(Quaternion(Vector3.UP, d)).get_euler()])
	meshes[name] = merge(parts)
	return meshes[name]

# ---------------------------------------------------------------- setting up

func setup(owner_world) -> void:
	world = owner_world
	game = world.game
	haze = world.Air.LOOKS[world.look_index].haze
	var cloud := motes()
	mote_material = cloud.material_override
	add_child(cloud)
	_set_motes(Biomes.PLAIN)
	_build_giants()
	bar = Bar.new()
	add_child(bar)
	net = Shared.new()
	net.setup(self)

func _set_motes(biome: int) -> void:
	for i in 2:
		var colour: Color = MOTES[mini(biome, 3)][i]
		mote_material.set_shader_parameter(["one", "two"][i], Vector3(colour.r, colour.g, colour.b))

func _giant(name: String, at: Vector3, one: Color, two: Color, scale_by: float = 1.0, bands: float = 0.12) -> AnimatableBody3D:
	var mesh := shape(name)
	var body := _giant_body(mesh.create_trimesh_shape())
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = skin(one, two, haze, 0.0, 0.05, bands, 0.0004)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(visual)
	# A body the physics engine keeps in step forgets a place given to it once it is in the world.
	body.sync_to_physics = false
	body.position = at
	body.scale = Vector3.ONE * scale_by
	giants.append(body)
	return body

func _giant_body(shape_resource: Shape3D) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.collision_layer = 3
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = shape_resource
	body.add_child(collider)
	add_child(body)
	return body

func _build_giants() -> void:
	var tree: bool = world.look_index == 1
	# Far-off things are dark shapes with a faint edge: never mistaken for something to shoot.
	var dim := Color(0.035, 0.03, 0.032)
	var hot := Color(0.13, 0.17, 0.08) if tree else Color(0.2, 0.09, 0.07)
	var other := Color(0.16, 0.08, 0.15) if tree else Color(0.22, 0.14, 0.07)
	var home: Vector3 = world.home
	eye = _giant("colossus_eye", home + (Vector3(620, 190, 420) if tree else Vector3(-560, 210, -480)), dim, other)
	# Shapes that should not be there: where, which, size, colour.
	for entry in [[Vector3(780, 330, -560), "impossible", 1.5, hot], [Vector3(-900, 120, 380), "gyre", 1.8, other],
			[Vector3(-420, 480, -980), "impossible", 2.2, other]]:
		var node := _giant(entry[1], home + entry[0], dim, entry[3], entry[2])
		var axis: Vector3 = (entry[0] as Vector3).normalized().cross(Vector3.UP).normalized()
		shapes.append([node, (axis + Vector3.UP * 0.6).normalized(), 0.12 / entry[2], entry[2]])
	for i in 3:
		var at: Vector3 = home + [Vector3(-600, 410, 800), Vector3(1000, 470, -100), Vector3(600, 430, 900)][i]  # a km out, above the roofline
		var medusa := _giant("medusa", at, dim, [hot, other, hot][i], [1.0, 1.5, 1.2][i])
		whales.append([medusa, 0.0, at.y, 0.25, i * 2.1])
	for i in 2:
		var node := _giant("whale", Vector3.ZERO, dim, [other, hot][i], [1.4, 0.8][i])
		whales.append([node, [330.0, 190.0][i], home.y + [70.0, -45.0][i], [0.025, -0.045][i], i * 3.0])
	# One serpent, round everything.
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = shape("spiky")
	many.instance_count = 48
	serpent = MultiMeshInstance3D.new()
	serpent.multimesh = many
	serpent.material_override = skin(dim, hot, haze, 0.0, 0.08, 3.0, 0.0006)
	serpent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	serpent.custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0)
	add_child(serpent)
	giants.append(serpent)
	var hull := many.mesh.create_trimesh_shape()
	for i in many.instance_count:
		serpent_bodies.append(_giant_body(hull))

func _physics_process(_delta: float) -> void:
	if not eye or not is_instance_valid(game.camera) or game.camera.global_position.y < world.HIDE_SURFACE:
		return
	var home: Vector3 = world.home
	var motion := fmod(Time.get_unix_time_from_system(), TAU * 200.0)
	var player_at: Vector3 = game.camera.global_position
	if eye.position.distance_squared_to(player_at) > 1.0:
		eye.basis = eye.transform.looking_at(player_at, Vector3.UP).basis
	for entry in shapes:
		var node: AnimatableBody3D = entry[0]
		node.basis = Basis(entry[1], motion * entry[2]) * Basis.from_scale(Vector3.ONE * entry[3] * (1.0 + sin(motion * 0.35 + entry[3] * 4.0) * 0.14))
	for entry in whales:
		var node: AnimatableBody3D = entry[0]
		var turn: float = motion * entry[3] + entry[4]
		if entry[1] == 0.0:
			node.position.y = entry[2] + sin(turn) * 22.0
			continue
		var size := node.scale
		var centre := Vector3(home.x + cos(turn) * entry[1], entry[2] + sin(turn * 2.0) * 18.0, home.z + sin(turn) * entry[1])
		var ahead := Vector3(-sin(turn), 0, cos(turn)) * signf(entry[3])
		node.transform = Transform3D(Basis.looking_at(ahead) * Basis.from_scale(size), centre)
	for i in serpent.multimesh.instance_count:
		var turn := motion * 0.04 - i * 0.026
		var at := Vector3(home.x + cos(turn) * 470.0, home.y + 40.0 + sin(turn * 5.0) * 75.0, home.z + sin(turn) * 470.0)
		var size := 9.0 * (1.0 - i / 60.0) * (1.6 if i == 0 else 1.0)
		var pose := Transform3D(Basis(Vector3(0.3, 1, 0.2).normalized(), motion * 0.4 + i * 0.4) * Basis.from_scale(Vector3.ONE * size), at)
		serpent.multimesh.set_instance_transform(i, pose)
		serpent_bodies[i].transform = pose

# ---------------------------------------------------------------- the creatures

# After a respawn: nothing is waiting for you.
func reset() -> void:
	# In a room they are everyone's: dying clears only what was coming at you.
	if not net.on():
		for entry in alive:
			entry.node.queue_free()
		alive.clear()
	for orb in orbs:
		orb.node.queue_free()
	orbs.clear()
	for drop in drops:
		drop.node.queue_free()
	drops.clear()
	boss = {}
	marked = {}
	boss_wait = maxf(boss_wait, BOSS_FIRST)
	if bar:
		bar.hide_bar()
	filled = false
	hurt_wait = 3.0

# Which part of the world a place is: sky, caves, hell, moon or space.
func zone(at: Vector3) -> String:
	if world._near_moon(at):
		return "moon"
	if at.y < world.SURFACE_FROM:
		return "hell" if world.number_at(at.y) < world.HELL_FROM else "caves"
	return "space" if at.y > world.moon.y + 130.0 else "sky"

# 0 round the start, 4 in hell and out among the planets.
func tier(at: Vector3) -> int:
	match zone(at):
		"hell", "space": return 4
		"caves": return 2 if world.number_at(at.y) > -250 else 3
		"moon": return 2
	var out := at.distance_to(world.home)
	return 0 if out < CALM else (1 if out < 400.0 else (2 if out < 900.0 else 3))

static func hostile(kind: Dictionary) -> bool:
	return kind.has("hurt") or kind.has("shove") or kind.rank >= 3

# Only what can harm you is black with red; the rest are pale.
func _hide(kind: Dictionary) -> ShaderMaterial:
	return skin(kind.one, kind.two, haze, kind.get("flap", 0.0), kind.get("breathe", 0.04), 4.0, 0.0015, 1 if hostile(kind) else 2)

func spawn(name: String, at: Vector3, on_wall: bool = false) -> Dictionary:
	var kind: Dictionary = KINDS[name]
	var rank: int = kind.rank
	var level := tier(at)
	var body := CharacterBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 1
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = kind.size
	collision.shape = sphere
	body.add_child(collision)
	var parts := {}
	var visual: MeshInstance3D
	var material: Material
	if kind.has("rig"):
		# A hand-built creature of Hell: a tree of meshes on one shared material (hell_beasts.gd).
		visual = Beasts.build(kind.rig, parts)
		if game.sky_world != null and game.sky_world.has_method("coat_at"): Beasts.dress(parts, game.sky_world.coat_at(at))
		material = visual.material_override
	else:
		visual = MeshInstance3D.new()
		visual.mesh = shape(kind.shape)
		material = _hide(kind)
		visual.material_override = material
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var big: float = kind.get("big", 1.0)
	visual.scale = Vector3.ONE * big
	if kind.get("rig", "") == "cultist" and parts.has("head"):
		# Where its face should be, an eye: the same mounted eye the visions have, set on every uniform.
		var eye := Eyes.mounted(0.34, Color(0.7, 1.0, 0.9))
		eye.position = Vector3(0, 0.14, -0.255)
		eye.rotation.y = PI
		parts.head.add_child(eye)
	body.add_child(visual)
	body.position = at
	add_child(body)
	# A climber asked for against a wall: it is put on the nearest steep face, holding it.
	var grip := Vector3.ZERO
	# Only the ones that can hold a wall are put on one; any other kind asked for against a wall stands up.
	if on_wall and kind.get("act", "") in ["skitter", "coil"]:
		var face := _face_near(body, body.global_position, kind.size + 1.6)
		if not face.is_empty():
			grip = (face.normal as Vector3).normalized()
			at = (face.position as Vector3) + grip * (kind.size + 0.06)
			body.position = at
	# Further out they are tougher and hit harder.
	var further := maxi(0, level - 1)
	var tough := 1.0 if rank <= 2 else (0.6 if rank == 3 else 0.5)  # elites and bosses were walls of health
	var hp: float = kind.hp * HP_SCALE * tough * (1.0 if rank == 0 else 1.0 + 0.06 * further)
	var entry := {"node": body, "look": visual, "name": name, "kind": kind, "home": at, "hp": hp, "full": hp,
		"hurt": roundi(kind.get("hurt", 0) * HURT_SCALE * (1.0 + 0.08 * further)), "base_hurt": roundi(kind.get("hurt", 0) * HURT_SCALE * (1.0 + 0.08 * further)), "rank": rank, "big": big,
		"skin": material, "id": net.new_id(), "flash": 0.0, "wait": randf_range(1.0, 3.0), "phase": randf() * TAU, "dive": 0.0, "to": at}
	if rank >= 4:
		entry.merge({"move": 0, "tell": 0.0, "met": false, "charge": 0.0})
		entry.wait = 3.0
	if not parts.is_empty():
		entry.merge({"parts": parts, "state": "hunt", "timer": 0.0, "cool": randf_range(0.5, 2.5), "vy": 0.0, "wind": 0.0, "strike": 0.0,
			"dir": Vector3.FORWARD, "mode": "", "gait": 0.0, "moving": 0.0, "last": at, "grip": grip, "let_go": 0.0})
	alive.append(entry)
	return entry

# The wall a clinging insect is set against: the nearest steep face within reach of its spawn.
func _face_near(body: CharacterBody3D, at: Vector3, reach: float) -> Dictionary:
	var space := body.get_world_3d().direct_space_state
	if space == null:
		return {}
	var best := {}
	var nearest := reach
	for i in 8:
		var a := i * TAU / 8.0
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3(cos(a), 0.0, sin(a)) * reach, 1, [body.get_rid()]))
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.55:
			continue
		var d: float = (hit.position as Vector3).distance_to(at)
		if d < nearest:
			nearest = d
			best = hit
	return best

# One creature a layer asked for (world.request_creature). A few over MOST are allowed.
func request(name: String, at: Vector3, on_wall: bool = false) -> Dictionary:
	if not KINDS.has(name) or (ONLY_BOSSES and not authored and KINDS[name].rank < 4):
		return {}
	if not net.on():
		if alive.size() >= MOST + 6:
			return {}
	elif not net.runs():
		game.mp.send({"t": "cr", "to": game.mp.host_id, "k": name, "p": [at.x, at.y, at.z]})
		return {}
	# Two people arriving together get one welcome.
	elif net.count(at) >= MOST + 6 or (KINDS[name].rank >= 4 and alive.any(func(e): return e.name == name and e.node.position.distance_to(at) < GONE)):
		return {}
	var entry := spawn(name, at, on_wall)
	if entry.rank >= 4 and boss.is_empty():
		boss = entry
	return entry

func _elites(at: Vector3) -> int:
	return alive.filter(func(e): return e.rank == 3 and (not net.on() or e.node.position.distance_to(at) < GONE)).size()

# others: in a room, the players none may appear on top of.
func _sky_zone(at: Vector3) -> String:
	if not net.on():
		return Kinds.SKY[world.biome]
	var chosen: int = world.biome
	var distance: float = game.player.position.distance_squared_to(at)
	for peer in game.mp.peers.values():
		if peer.playing and not peer.bot and peer.position.distance_squared_to(at) < distance:
			distance = peer.position.distance_squared_to(at)
			chosen = int(peer.get("fate", 0))
	return Kinds.SKY[chosen]

func _populate(player_at: Vector3, others: Array = []) -> void:
	if ONLY_BOSSES:
		return
	var angle := randf() * TAU
	var out := randf_range(NEAREST, FURTHEST)
	var at := player_at + Vector3(cos(angle) * out, randf_range(-8.0, 16.0), sin(angle) * out)
	if at.y < world.depths.floor_y() + 4.0:
		return
	if others.any(func(p): return at.distance_to(p.chest) < NEAREST - 4.0):
		return
	# A layer's pool: [] is nobody. Otherwise it names the ordinary ones there, and the
	# zone's own natives, swarms and elites still come among them.
	var asked = world.creature_pool(at)
	if asked != null and asked.is_empty():
		return
	var pool: Array = []
	var count := 1
	if at.distance_to(world.home) < CALM:
		pool = GENTLE
	else:
		var here := zone(at)
		var table: Dictionary = Kinds.ZONES[_sky_zone(at) if here == "sky" else here]
		var level := tier(at)
		var elite: float = [0.0, 0.0, 0.03, 0.05, 0.1][level]
		var roll := randf()
		if roll < elite and _elites(at) < MOST_ELITE and not world.climb.near(at):
			pool = table.elite
		elif roll > (0.72 if level < 2 else 0.8):
			pool = table.swarm
		elif asked == null:
			pool = table.usual
			# Early on the small ones are commoner than the fighters.
			if level < 4:
				var small: Array = table.usual.filter(func(n): return KINDS[n].rank <= 1)
				pool = pool + small + small
		else:
			pool = asked.filter(func(n): return KINDS.has(n) and KINDS[n].rank < 4)
			pool.append_array(Kinds.NATIVES.get(here, []))
	if pool.is_empty():
		return
	var name: String = pool[randi() % pool.size()]
	if at.distance_to(world.home) < CALM and not name in GENTLE:
		name = GENTLE[randi() % GENTLE.size()]
	if KINDS[name].rank == 0:
		count = randi_range(4, 6)
	for i in count:
		spawn(name, at + (Vector3.ZERO if i == 0 else Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-3, 3))))

func strays(at: Vector3) -> int:
	return SCATTERED if zone(at) == "sky" else MOST

# Packs hold the middles and the far ends of the routes. One route in three is left quiet,
# and so are their first platforms, so there are stretches where nothing happens.
func _packs(chest: Vector3, others: Array = []) -> void:
	if ONLY_BOSSES:
		return
	if zone(chest) != "sky" or not world.paths:
		return
	var cell := Vector3i((chest / world.paths.CELL).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				var here := cell + Vector3i(x, y, z)
				if posmod(hash([here, "quiet"]), 3) == 0:
					continue
				for pieces in world.paths._route(here).values():
					for piece in pieces:
						if piece.get("prize", false) or piece.get("mid", false):
							_pack(piece, chest, others)

func _pack(piece: Dictionary, chest: Vector3, others: Array) -> void:
	var at: Vector3 = piece.at + Vector3(0, 3.0, 0)
	var far := at.distance_to(chest)
	if far < PACK_NEAR or far > PACK_FAR or age - float(held.get(piece.at, -PACK_AGAIN)) < PACK_AGAIN:
		return
	if at.distance_to(world.home) < CALM or zone(at) != "sky" or world.climb.near(at):
		return
	if others.any(func(p): return at.distance_to(p.chest) < PACK_NEAR):
		return
	var asked = world.creature_pool(at)
	if asked != null and asked.is_empty():
		return
	var count := 5 if piece.get("prize", false) else 3
	if (net.count(at) if net.on() else alive.size()) + count > PACKED:
		return
	held[piece.at] = age
	var table: Dictionary = Kinds.ZONES[_sky_zone(at)]
	var pool: Array = table.usual.filter(func(n): return hostile(KINDS[n]))
	# One species to a pack, so it reads as a group. Prizes further out have a leader.
	var name: String = pool[randi() % pool.size()]
	var lead: bool = piece.get("prize", false) and tier(at) >= 2 and _elites(at) < MOST_ELITE
	for i in count:
		var spot := at + Vector3(cos(i * TAU / count) * 3.5, randf_range(-0.5, 2.5), sin(i * TAU / count) * 3.5)
		spawn(table.elite[randi() % table.elite.size()] if lead and i == 0 else name, spot)

# Dark blood thrown off a hit, and more of it from a death.
func _gore(at: Vector3, away: Vector3, amount: int, speed: float) -> void:
	if not gore_mesh:
		gore_mesh = BoxMesh.new()
		gore_mesh.size = Vector3(0.11, 0.08, 0.16)
		var blood := StandardMaterial3D.new()
		blood.albedo_color = Color(0.07, 0.01, 0.15) if authored else Color(0.2, 0.006, 0.004)
		blood.roughness = 0.35
		blood.emission_enabled = true
		blood.emission = Color(0.03, 0.0, 0.09) if authored else Color(0.09, 0.0, 0.0)
		gore_mesh.material = blood
	var bits := CPUParticles3D.new()
	bits.position = at
	bits.one_shot = true
	bits.explosiveness = 0.96
	bits.amount = amount
	bits.lifetime = 0.6
	bits.direction = away
	bits.spread = 55.0
	bits.initial_velocity_min = speed * 0.35
	bits.initial_velocity_max = speed
	bits.gravity = Vector3(0, -16.0, 0)
	bits.angle_max = 360.0
	bits.scale_amount_min = 0.5
	bits.scale_amount_max = 1.7
	bits.mesh = gore_mesh
	add_child(bits)
	get_tree().create_timer(0.75).timeout.connect(bits.queue_free)

# Landing in a new biome calls its own creatures in, as SkyJump3D does: a pack of the
# biome's species arrives at once. In a room only the host does it; shared.gd sends them.
func biome_shift(kind: int) -> void:
	if ONLY_BOSSES:
		return
	if game.game_state != "playing":
		return
	var chest: Vector3 = game.player.global_position + Vector3.UP * 0.8
	if kind == Biomes.RAIN and not alive.any(func(e): return e.name == "jester"):
		request("jester", chest + Vector3(6, 12, -8))
	if shift_wait > 0.0 or (net.on() and not net.runs()) or chest.distance_to(world.home) < CALM:
		return
	shift_wait = 7.0
	var table: Dictionary = Kinds.ZONES[Kinds.SKY[kind]]
	for i in randi_range(2, 4):
		if alive.size() >= MOST:
			return
		var pool: Array = table.swarm if i == 0 else table.usual
		var name: String = pool[randi() % pool.size()]
		var at := chest + Vector3(randf_range(-20.0, 20.0), randf_range(-4.0, 9.0), randf_range(-20.0, 20.0))
		if at.y < world.depths.floor_y() + 4.0 or world._near_moon(at):
			continue
		spawn(name, at)

# Fate changes the resident in place. Identity, wounds and network ownership survive.
func _form(entry: Dictionary, fate: int) -> void:
	if entry.rank >= 3 or entry.name == "jester" or entry.has("parts"):
		return
	var turned: bool = fate == Biomes.GLITCH and entry.name in GENTLE
	var fish: bool = fate == Biomes.RAIN
	var form := 2 if fish else (1 if turned else 0)
	if int(entry.get("form", 0)) == form:
		return
	entry.form = form
	var original: Dictionary = KINDS[entry.name]
	entry.kind = original
	if turned:
		entry.kind = original.duplicate()
		entry.kind.act = "stalk"
		entry.kind.hurt = 8
	entry.hurt = 8 if turned else entry.base_hurt
	entry.look.mesh = shape("fish" if fish else original.shape)
	entry.skin = _hide(entry.kind)
	if turned:
		entry.skin = entry.skin.duplicate()
		entry.skin.set_shader_parameter("torn", true)
	entry.look.material_override = entry.skin
	if turned and (not net.on() or net.runs()):
		_cue("growl", entry.node.position)

# A trap platform's wave: a small pack of the place's own, returned so it can be watched.
func surprise_pack(at: Vector3, count: int) -> Array:
	if ONLY_BOSSES:
		return []
	var made: Array = []
	var here := zone(at)
	var table: Dictionary = Kinds.ZONES[_sky_zone(at) if here == "sky" else here]
	for i in count:
		if alive.size() >= MOST + 6:
			break
		var pool: Array = table.usual
		if i == 0 and tier(at) >= 2:
			pool = table.elite
		var name: String = pool[randi() % pool.size()]
		var entry := request(name, at + Vector3(randf_range(-4, 4), randf_range(0, 3), randf_range(-4, 4)))
		if not entry.is_empty():
			made.append(entry)
	return made

# One big one at a time, well away from the start and never on the climb.
func _call_boss(chest: Vector3) -> void:
	if authored:
		return   # Crawling Out of Hell: bosses come only where the level puts them
	var here := zone(chest)
	if (here == "sky" and tier(chest) < 3) or world.climb.near(chest):
		return
	var asked = world.creature_pool(chest)
	if asked != null and asked.is_empty():
		return
	var angle := randf() * TAU
	var at := chest + Vector3(cos(angle) * 44.0, 7.0, sin(angle) * 44.0)
	if at.y < world.depths.floor_y() + 8.0 or at.distance_to(world.home) < CALM * 2.0:
		return
	boss = spawn(Kinds.BOSS[_sky_zone(chest) if here == "sky" else here], at)

var turn_ := 0
func step(delta: float, biome: int) -> void:
	age += delta
	shift_wait = maxf(0.0, shift_wait - delta)
	var deep: bool = game.camera.global_position.y < world.HIDE_SURFACE
	for node in giants:
		node.visible = not deep

	_set_motes(biome)
	_fade_dying(delta)
	if net.on():
		net.step(delta)
		return
	if game.game_state != "playing":
		bar.hide_bar()
		return
	hurt_wait = maxf(0.0, hurt_wait - delta)
	marker_wait = maxf(0.0, marker_wait - delta)
	marked_time = maxf(0.0, marked_time - delta)
	var player: CharacterBody3D = game.player
	var chest := player.global_position + Vector3.UP * 0.8
	for i in range(alive.size() - 1, -1, -1):
		if alive[i].node.position.distance_to(chest) > (GONE * 1.6 if alive[i].rank >= 4 else GONE):
			alive[i].node.queue_free()
			alive.remove_at(i)
	if not boss.is_empty() and (not is_instance_valid(boss.node) or boss.node.is_queued_for_deletion()):
		boss = {}
		boss_wait = maxf(boss_wait, 30.0)
	next_spawn -= delta
	if not filled:
		filled = true
		for i in strays(chest):
			if alive.size() < strays(chest):
				_populate(chest)
	elif next_spawn <= 0.0 and alive.size() < strays(chest):
		next_spawn = 0.5
		_populate(chest)
	pack_wait -= delta
	if pack_wait <= 0.0:
		pack_wait = 1.0
		_packs(chest)
	if boss.is_empty():
		boss_wait -= delta
		if boss_wait <= 0.0:
			boss_wait = 5.0
			_call_boss(chest)
	turn_ += 1
	for entry in alive.duplicate():
		if not entry.node.is_queued_for_deletion():
			# In a world that keeps its own crowds (authored), whoever is far off thinks one tick in three.
			if authored and entry.rank < 4 and entry.node.position.distance_squared_to(chest) > 400.0:
				if (turn_ + int(entry.id)) % 3 == 0: _behave(entry, delta * 3.0, chest)
			else: _behave(entry, delta, chest)
		if game.game_state != "playing":
			return
	_update_orbs(delta, chest)
	_catch_pellets()
	_update_drops(delta, chest)
	_update_bar(chest)

# Whatever is under the crosshair: its entry, a monkey, or null.
func _aimed():
	var eye: Camera3D = game.camera
	var from := eye.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - eye.global_transform.basis.z * 70.0, LAYER | 1)
	query.exclude = [game.player.get_rid()]
	var hit := eye.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	if hit.collider.is_in_group("sky_creatures"):
		return hit.collider
	for entry in alive:
		if entry.node == hit.collider:
			return entry
	return null

# A threat that has just come close says so, once.
func _growl(chest: Vector3) -> void:
	if age < growl_at:
		return
	for entry in alive:
		if not entry.has("heard") and hostile(entry.kind) and entry.node.position.distance_to(chest) < SIGHT:
			entry.heard = true
			growl_at = age + 2.5
			game._play_cue_3d("growl", entry.node.position)
			return

func _update_bar(chest: Vector3) -> void:
	_growl(chest)
	var seen = _aimed()
	if not boss.is_empty() and boss.node.position.distance_to(chest) < 75.0:
		bar.show_bar(boss.kind.title, boss.hp / boss.full, true)
	elif seen is Dictionary and authored and seen.kind.rank < 4:
		bar.hide_bar()   # Crawling Out of Hell: ordinary creatures show their wounds, not a bar
	elif seen is Dictionary:
		var threat := hostile(seen.kind)
		bar.show_bar(seen.kind.get("title", ("HOSTILE " if threat else "HARMLESS ") + str(seen.name).to_upper()), seen.hp / seen.full, false, threat)
	elif seen:
		var label = seen.get("title")
		if label == null:
			label = "HOSTILE ALPHA APE" if seen.alpha else "HOSTILE APE"
		bar.show_bar(label, seen.hp / seen.full, false)
	elif marked_time > 0.0 and not marked.is_empty() and marked.hp > 0.0 and not (authored and marked.kind.rank < 4):
		bar.show_bar(marked.kind.title, marked.hp / marked.full, false)
	else:
		bar.hide_bar()

func _behave(entry: Dictionary, delta: float, chest: Vector3) -> void:
	var node: CharacterBody3D = entry.node
	var fate: int = world.biome if net.target == 0 else int(game.mp.peers.get(net.target, {}).get("fate", 0))
	var wait_for_glance := false
	if fate == Biomes.GLITCH and int(entry.get("form", 0)) == 0 and entry.name in GENTLE:
		var facing: Vector3 = -game.camera.global_basis.z if net.target == 0 else Vector3.FORWARD.rotated(Vector3.UP, net.target_yaw)
		wait_for_glance = facing.dot(chest.direction_to(node.position)) > 0.45
	if not wait_for_glance:
		_form(entry, fate if zone(node.position) == "sky" else 0)
	var kind: Dictionary = entry.kind
	var at := node.position
	var away := chest - at
	var far := away.length()
	var toward := away / maxf(far, 0.001)
	var home: Vector3 = entry.home
	var phase: float = entry.phase
	var t := age + phase
	var safe: bool = chest.distance_to(world.home) < CALM * 0.6
	var big: float = entry.big
	var angry: bool = far < SIGHT * (1.4 if entry.rank == 3 else 1.0) and not safe
	var speed: float = kind.get("speed", 1.0)
	if entry.flash > 0.0:
		entry.flash -= delta
		if entry.flash <= 0.0:
			if entry.has("parts"):
				Beasts.paint(entry.parts, false)
			else:
				entry.look.material_override = entry.skin
				entry.look.scale = Vector3.ONE * big
	if entry.has("parts"):
		_pose(entry, delta)
	# Staggered: for the length of the flash it neither moves nor bites.
	if entry.flash > 0.0 and entry.rank <= 2 and not kind.get("steady", false):
		return
	var face := Vector3.ZERO     # which way to look
	entry.wait = maxf(0.0, entry.wait - delta)
	match kind.act:
		"boss":
			_boss(entry, delta, chest, safe)
			return
		"imp", "crawl", "flay", "stomp", "gob", "lurk", "skitter", "hang", "still", "coil", "flit", "cult":
			HellAI.step(self, entry, delta, chest)
			return
		"ride":
			face = Vector3(toward.x, 0, toward.z)
			var grounded := node.test_move(node.global_transform, Vector3.DOWN * 0.24)
			entry.look.rotation.z = 0.12 * sin(t * (4.0 if grounded else 1.2))
			at += face * (4.2 if grounded else 1.7) * delta
			at.y -= 3.0 * delta
			if angry and entry.wait <= 0:
				_spit(node.position + toward * 1.4, toward, entry.hurt)
				entry.wait = 3.4
		"swarm":
			if angry:
				var near_you := chest + Vector3(cos(t * 3.1) * 3.0, sin(t * 4.3) * 1.6, sin(t * 2.7) * 3.0)
				if sin(t * 1.3) > 0.75:
					near_you = chest
				face = near_you - at
				at = at.move_toward(near_you, 9.0 * speed * delta)
				if far < 1.3 and entry.wait <= 0.0:
					entry.wait = 2.5
					_hurt(entry.hurt, at, "BITTEN")
					at -= toward * 3.0
			else:
				var loiter: Vector3 = home + Vector3(cos(t * 2.0) * 2.5, sin(t * 3.0), sin(t * 2.3) * 2.5)
				face = loiter - at
				at = at.move_toward(loiter, 6.0 * delta)
		"drift":
			var next: Vector3 = home + Vector3(cos(t * 0.22) * 14.0, sin(t * 0.7) * 2.0, sin(t * 0.22) * 14.0)
			face = next - at
			at = at.move_toward(next, 7.0 * delta)
		"dance":
			var beat := absf(sin(t * 3.2))
			at = home + Vector3(cos(t * 0.7) * 4.0, beat * 2.2, sin(t * 0.7) * 4.0)
			entry.look.rotation.y += delta * 2.5
			entry.look.scale = Vector3(1.0 + beat * 0.12, 1.0 - beat * 0.1, 1.0 + beat * 0.12) * big
		"speak":
			at = home + Vector3(0, sin(t * 0.9) * 0.8, 0)
			face = toward
			if far < 9.0 and entry.wait <= 0.0:
				entry.wait = 14.0
				_say(LINES[randi() % LINES.size()], 2.6, 1)
		"follow":
			if far < 26.0:
				var beside := chest + Vector3(cos(t * 1.3) * 4.0, 1.4 + sin(t * 2.0), sin(t * 1.3) * 4.0)
				face = beside - at
				at = at.move_toward(beside, 8.0 * delta)
		"stalk":
			if angry:
				at += toward * 4.2 * speed * delta
				face = toward
				if far < kind.size + 0.6 and entry.wait <= 0.0:
					entry.wait = 2.5
					_hurt(entry.hurt, at, "CHOMPED")
					at -= toward * 5.0
			else:
				at = at.move_toward(home + Vector3(0, sin(t), 0), 3.0 * delta)
		"dive":
			if entry.dive > 0.0:
				entry.dive -= delta
				var line: Vector3 = entry.to - at
				face = line
				at = at.move_toward(entry.to, 17.0 * delta)
				if far < kind.size + 0.6 and entry.wait <= 0.0:
					entry.wait = 3.5
					entry.dive = 0.0
					_hurt(entry.hurt, at, "STUNG")
			else:
				var circle: Vector3 = home + Vector3(cos(t * 0.9) * 7.0, sin(t * 1.7) * 1.5, sin(t * 0.9) * 7.0)
				if angry:
					circle = chest + Vector3(cos(t * 0.9) * 10.0, 6.0, sin(t * 0.9) * 10.0)
				face = circle - at
				at = at.move_toward(circle, 9.0 * delta)
				if angry and entry.wait <= 0.0 and far < 16.0:
					# It stops and shrieks a moment before it comes, and goes where you were.
					entry.wait = 4.0
					entry.dive = 1.5
					entry.to = chest + toward * 3.0
					_cue("pellet_bounce", at)
		"spit":
			var perch: Vector3 = home + Vector3(sin(t * 0.5) * 3.0, sin(t * 0.9) * 2.0, cos(t * 0.4) * 3.0)
			at = at.move_toward(perch, 3.0 * delta)
			if angry:
				face = toward
				# It swells before it spits.
				entry.look.scale = Vector3.ONE * big * (1.0 + maxf(0.0, 0.7 - entry.wait) * 0.5)
				if entry.wait <= 0.0:
					entry.wait = randf_range(2.6, 4.0)
					_fan(at + toward * (kind.size + 0.3), toward, entry.hurt, kind.get("burst", 1))
		"ram":
			if entry.dive > 0.0:
				entry.dive -= delta
				at += (entry.to as Vector3) * 14.0 * delta
				face = entry.to
				if far < kind.size + 0.7 and entry.wait <= 0.0:
					entry.wait = 3.0
					entry.dive = 0.0
					_shove(toward, kind.shove)
					if entry.hurt > 0:
						_hurt(entry.hurt, at, "RAMMED")
			else:
				at = at.move_toward(home + Vector3(0, sin(t * 1.4) * 1.2, 0), 5.0 * delta)
				if angry:
					face = toward
					if entry.wait <= 0.0 and far < 20.0:
						entry.wait = 3.0
						entry.dive = 1.6
						entry.to = toward
						_cue("mantle", at)
		"watch":
			face = toward
			# It only moves while you are looking elsewhere.
			var looking: Vector3 = -game.camera.global_transform.basis.z if net.target == 0 else Vector3.FORWARD.rotated(Vector3.UP, net.target_yaw)
			var seen: bool = looking.dot(-toward) > 0.55
			if angry and not seen:
				at += toward * 7.5 * delta
				if far < kind.size + 0.6 and entry.wait <= 0.0:
					entry.wait = 4.0
					_hurt(entry.hurt, at, "IT TOUCHED YOU")
					at = chest - toward * 18.0
		"blink":
			face = toward
			if entry.wait <= 0.0:
				entry.wait = randf_range(0.7, 1.5)
				if angry:
					at += toward * minf(7.0, far - 1.0) + Vector3(randf_range(-2, 2), randf_range(-1, 1), randf_range(-2, 2))
				else:
					at = home + Vector3(randf_range(-5, 5), randf_range(-2, 3), randf_range(-5, 5))
			if far < kind.size + 0.8 and angry and (hurt_wait <= 0.0 or net.target != 0):
				_hurt(entry.hurt, at, "CORRUPTED")
				at = chest - toward * 12.0
			entry.look.scale = (Vector3(randf_range(0.7, 1.4), randf_range(0.8, 1.2), 1.0) if randf() < 0.12 else Vector3.ONE) * big
	var contact := node.move_and_collide(at - node.position)
	if contact:
		node.move_and_collide(contact.get_remainder().slide(contact.get_normal()))
	if face.length_squared() > 0.01 and absf(face.normalized().y) < 0.98:
		node.basis = Basis.looking_at(face)

# A rigged creature's skeleton follows its movement and its attacks (hell_beasts.gd). Near ones only.
func _pose(entry: Dictionary, delta: float) -> void:
	var node: CharacterBody3D = entry.node
	var at := node.position
	var last: Vector3 = entry.last
	var walked := (at - last).length()   # all of it: a wall is a floor to these
	entry.last = at
	entry.moving = lerpf(entry.moving, clampf(walked / maxf(delta, 0.001) / 8.0, 0.0, 1.0), minf(1.0, delta * 8.0))
	entry.gait += walked * 2.3
	var wind: float = entry.wind
	var strike: float = entry.strike
	if entry.kind.act == "boss":
		wind = clampf(1.0 - entry.wait / 0.9, 0.0, 1.0) if entry.tell > 0.0 else 0.0
		strike = clampf(entry.charge, 0.0, 1.0)
	if is_instance_valid(game.camera) and game.camera.global_position.distance_squared_to(at) < 90.0 * 90.0:
		Beasts.animate(entry.kind.rig, entry.parts, entry.gait, entry.moving, wind, strike, age + entry.phase, 0.0)
		if entry.kind.act == "hang":
			entry.parts.thread.visible = entry.state != "ground" and entry.state != "drop"
		elif entry.kind.act == "coil":
			_trail(entry)

# A centipede's plates go where its head has been, not where it points.
func _trail(entry: Dictionary) -> void:
	var node: CharacterBody3D = entry.node
	var path: Array = entry.get("path", [])
	if path.is_empty():
		for i in 80:
			path.append(node.position + node.basis.z * i * 0.12)
		entry.path = path
	if node.position.distance_to(path[0]) > 0.12:
		path.push_front(node.position)
		path.resize(80)
	var bugs := Beasts.Bugs
	var ahead: Vector3 = node.position
	var index := 0
	var run := 0.0
	var spots: Array = []
	for i in bugs.SEGMENTS:
		var back: float = 0.3 + i * bugs.SEGMENT_GAP
		while index < path.size() - 1 and run + (path[index] as Vector3).distance_to(ahead) < back:
			run += (path[index] as Vector3).distance_to(ahead)
			ahead = path[index]
			index += 1
		var to: Vector3 = path[index]
		var left := back - run
		var span := ahead.distance_to(to)
		var spot: Vector3 = ahead.lerp(to, clampf(left / span, 0.0, 1.0)) if span > 0.001 else to
		var before: Vector3 = spots[-1] if not spots.is_empty() else node.position
		spots.append(spot)
		var local: Vector3 = node.to_local(spot)
		var way: Vector3 = node.basis.inverse() * (before - spot)
		var seg: Node3D = entry.parts["seg%d" % i]
		# On a wall its own up is the wall's normal, so the plates would sink into it: they sit flat instead.
		var drop := 0.18 if entry.get("grip", Vector3.ZERO) == Vector3.ZERO else 0.0
		seg.position = local + Vector3(0, -drop + sin(age * 9.0 - i * 0.9) * 0.04, 0) - (entry.parts.body as Node3D).position
		seg.rotation = Vector3(0, atan2(-way.x, -way.z) if way.length_squared() > 0.0001 else 0.0, sin(age * 11.0 - i * 1.1) * 0.12)
	entry.spots = spots

# Bites, shoves and words go to whoever is being hunted: you, or someone across the room.
func _hurt(amount: int, from: Vector3, word: String) -> void:
	if net.target != 0:
		net.tell(net.target, ["h", amount, from.x, from.y, from.z, word])
		return
	if hurt_wait > 0.0:
		return
	hurt_wait = BREATHER
	game._narrate(word, 1.0, 2)
	game._player_damage(amount, from, true)

func _say(text: String, seconds: float, rank: int) -> void:
	if net.target != 0:
		net.tell(net.target, ["f", text, seconds, rank])
	else:
		game._narrate(text, seconds, rank)

func _cue(cue: String, at: Vector3) -> void:
	game._play_cue_3d(cue, at)
	if net.on() and net.runs():
		net.tell_near(at, ["c", cue, at.x, at.y, at.z])

func _burst(at: Vector3) -> void:
	game._spawn_double_jump_burst(at)
	if net.on() and net.runs():
		net.tell_near(at, ["b", at.x, at.y, at.z])

# Everyone an attack round a spot might catch: [who (0: you), their chest].
func _victims(chest: Vector3) -> Array:
	if not net.on():
		return [[0, chest]]
	return net.players().map(func(p): return [0 if p.id == game.mp.my_id else p.id, p.chest])

func _shove(toward: Vector3, force: float) -> void:
	if net.target != 0:
		net.tell(net.target, ["v", toward.x, toward.z, force])
		return
	var push := Vector3(toward.x, 0, toward.z).normalized()
	# Gentler on the climb, where a fall costs most.
	if world.climb.near(game.player.position):
		force *= 0.6
	game.player.velocity = push * force + Vector3.UP * 7.0
	game._play_cue_3d("impact", game.player.global_position)

func _spit(from: Vector3, toward: Vector3, hurt: int, speed: float = 15.0, size: float = 1.0, quiet: bool = false) -> void:
	if net.on():
		net.tell_near(from, ["o", from.x, from.y, from.z, toward.x, toward.y, toward.z, hurt, speed, size, quiet])
		if from.distance_to(game.player.global_position) > net.HEARD:
			return
	_orb(from, toward, hurt, speed, size, quiet)

func _orb(from: Vector3, toward: Vector3, hurt: int, speed: float, size: float, quiet: bool) -> void:
	if orbs.size() >= 60:
		return
	var node := MeshInstance3D.new()
	node.mesh = shape("orb")
	node.material_override = skin(Color(0.35, 0.1, 0.9), Color(0.5, 1.0, 0.8), haze) if authored else skin(Color(1.0, 0.08, 0.02), Color(1.0, 0.45, 0.25), haze)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = from
	node.scale = Vector3.ONE * size
	add_child(node)
	orbs.append({"node": node, "velocity": toward * speed, "life": 4.0, "hurt": hurt, "reach": 0.35 + 0.45 * size})
	if not quiet:
		game._play_cue_3d("bot_plasma", from)

func _fan(from: Vector3, toward: Vector3, hurt: int, count: int, speed: float = 15.0, size: float = 1.0) -> void:
	for i in count:
		_spit(from, toward.rotated(Vector3.UP, (i - (count - 1) * 0.5) * 0.16), hurt, speed, size, i > 0)

# A boss hangs off at a distance, swells before each attack and gets quicker once
# half dead. Its attacks come round in turn: see enemy_kinds.gd.
func _boss(entry: Dictionary, delta: float, chest: Vector3, safe: bool) -> void:
	var node: CharacterBody3D = entry.node
	var kind: Dictionary = entry.kind
	var at := node.position
	var away := chest - at
	var far := away.length()
	var toward := away / maxf(far, 0.001)
	var angry := far < 60.0 and not safe
	var raging: bool = entry.hp < entry.full * 0.5
	var big: float = entry.big
	var t: float = age + entry.phase
	if angry and not entry.met and not net.on():
		entry.met = true
		game._narrate(kind.title, 3.0, 3)
		game._play_cue_3d("blast", at)
	if entry.charge > 0.0:
		entry.charge -= delta
		at += (entry.to as Vector3) * 20.0 * delta
		var was: int = net.target
		for victim in _victims(chest):
			if (victim[1] as Vector3).distance_to(node.position) < kind.size + 1.0:
				entry.charge = 0.0
				net.target = victim[0]
				_shove(((victim[1] as Vector3) - node.position).normalized(), 18.0)
				_hurt(entry.hurt + 6, at, "TRAMPLED")
		net.target = was
	else:
		var perch: Vector3 = entry.home + Vector3(sin(t * 0.3) * 8.0, sin(t * 0.8) * 2.0, cos(t * 0.3) * 8.0)
		if angry:
			perch = chest + Vector3(cos(t * 0.35) * 19.0, 5.0 + sin(t * 0.9) * 2.0, sin(t * 0.35) * 19.0)
		at = at.move_toward(perch, (9.0 if raging else 6.0) * delta)
		if angry and entry.wait <= 0.0:
			var moves: Array = kind.moves
			var move: String = moves[entry.move % moves.size()]
			if entry.tell <= 0.0:
				entry.tell = 0.9
				entry.wait = 0.9
				_cue("shield", at)
				if move == "slam":
					for victim in _victims(chest):
						if (victim[1] as Vector3).distance_to(at) < 60.0:
							net.target = victim[0]
							_say("GET BACK", 0.9, 2)
			else:
				entry.tell = 0.0
				entry.move += 1
				entry.wait = 1.8 if raging else 3.0
				_attack(entry, move, at, toward, far, chest, raging)
	if entry.flash <= 0.0 and not entry.has("parts"):
		var swell: float = 1.0 + (0.9 - entry.wait) * 0.35 if entry.tell > 0.0 else 1.0
		entry.look.scale = Vector3.ONE * big * swell
	node.move_and_collide(at - node.position)
	if absf(toward.y) < 0.98:
		node.basis = Basis.looking_at(toward)

func _attack(entry: Dictionary, move: String, at: Vector3, toward: Vector3, far: float, chest: Vector3, raging: bool) -> void:
	var kind: Dictionary = entry.kind
	var mouth: Vector3 = at + toward * (kind.size + 0.5)
	var hurt: int = entry.hurt
	match move:
		"volley":
			_fan(mouth, toward, hurt, 7 if raging else 5, 19.0, 1.8)
		"ring":
			# All round, with gaps to stand in, and one at you.
			var many := 18 if raging else 12
			for i in many:
				var a := i * TAU / many + age
				_spit(mouth, Vector3(cos(a), toward.y, sin(a)).normalized(), hurt, 13.0, 1.5, i > 0)
			_spit(mouth, toward, hurt, 17.0, 1.8, true)
		"rain":
			for i in (12 if raging else 8):
				var spot := chest + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
				_spit(spot + Vector3.UP * randf_range(14.0, 24.0), Vector3.DOWN, hurt, 12.0, 1.6, i > 0)
		"charge":
			entry.to = toward
			entry.charge = minf(2.0, (far + 8.0) / 20.0)
			_cue("mantle", at)
		"slam":
			_burst(at)
			_cue("blast", at)
			for i in 12:
				_burst(at + Vector3(cos(i * TAU / 12.0), 0, sin(i * TAU / 12.0)) * (kind.size + 7.0))
			for victim in _victims(chest):
				if (victim[1] as Vector3).distance_to(at) < kind.size + 11.0:
					net.target = victim[0]
					_shove(((victim[1] as Vector3) - at).normalized(), 20.0)
					_hurt(hurt + 4, at, "SLAMMED")
		"summon":
			for i in (0 if ONLY_BOSSES and not authored else 5):
				if (net.count(at) if net.on() else alive.size()) < MOST + 6:
					spawn(kind.brood, at + Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4)))
			_cue("portal_open", at)

func _update_orbs(delta: float, chest: Vector3) -> void:
	for i in range(orbs.size() - 1, -1, -1):
		if i >= orbs.size():  # a death cleared them
			continue
		var orb: Dictionary = orbs[i]
		var node: MeshInstance3D = orb.node
		var start := node.position
		var finish: Vector3 = start + orb.velocity * delta
		node.position = finish
		node.rotate_y(delta * 9.0)
		orb.life -= delta
		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(start, finish, 1, [game.player.get_rid()])
		var wall := space.intersect_ray(query)
		# Sweep only as far as the first wall. Check sideways reach too, so
		# a shot skimming the other side of thin cover can't tag the player.
		var stop: Vector3 = wall.get("position", finish)
		var closest := Geometry3D.get_closest_point_to_segment(chest, start, stop)
		var near: bool = closest.distance_to(chest) < orb.reach
		if near and not closest.is_equal_approx(chest):
			query.from = closest.move_toward(start, 0.005)
			query.to = chest
			near = space.intersect_ray(query).is_empty()
		if near or not wall.is_empty() or orb.life <= 0.0:
			node.queue_free()
			orbs.remove_at(i)
			if near:
				_hurt(orb.hurt, start, "SPAT ON")

# Flak pellets bounce instead of bursting, so they are caught here.
func _catch_pellets() -> void:
	if game.flak_pellets.is_empty():
		return
	var monkeys := get_tree().get_nodes_in_group("sky_creatures")
	for pellet in game.flak_pellets:
		if pellet.life <= 0.0:
			continue
		var at: Vector3 = pellet.node.global_position
		for entry in alive:
			if at.distance_to(entry.node.position) < entry.kind.size + 0.7:
				pellet.life = 0.0
				_damage(entry, 0.6)
				break
		for monkey in monkeys:
			if pellet.life > 0.0 and at.distance_to(monkey.global_position + Vector3.UP * 0.65 * monkey.bulk) < 0.8 * monkey.bulk:
				pellet.life = 0.0
				monkey.die()

# Later weapons without their own bite value deal one standard bite.
const BITES := [1.25, 1.0, 1.0, 7.0, 0.9, 9.0, 0.7, 3.0, 8.0, 14.0]

# A shot landing at `at`. Rifle 1, laser 0.9 a bite, sniper 7, rocket 6 (half at the edge of its blast).
func splash(at: Vector3, radius: float) -> void:
	var rocket := radius > 2.0
	var reach := radius if rocket else 0.35
	var bite: float = BITES[game.selected_weapon] if game.selected_weapon >= 0 and game.selected_weapon < BITES.size() else 1.0
	for entry in alive.duplicate():
		var gap: float = entry.node.position.distance_to(at) - entry.kind.size
		for spot in entry.get("spots", []):
			gap = minf(gap, (spot as Vector3).distance_to(at) - 0.3)   # any plate of a centipede counts
		if gap < reach:
			var damage: float = (6.0 if gap < 1.5 else 3.0) if rocket else bite
			_damage(entry, damage)

func _damage(entry: Dictionary, amount: float) -> void:
	if entry.hp <= 0.0:
		return
	if game.fury_time > 0.0:
		amount *= 2.0
	amount *= game.weapon_power
	if marker_wait <= 0.0:
		marker_wait = 0.1
		game._trigger_hitmarker()
	if entry.rank == 3:
		marked = entry
		marked_time = 4.0
	if net.on() and not net.runs():
		# The host keeps the count.
		_flinch(entry)
		game.mp.send({"t": "cd", "to": game.mp.host_id, "i": entry.id, "d": amount})
		return
	_wound(entry, amount, game.mp.me())

# It flashes white and flinches.
func _flinch(entry: Dictionary) -> void:
	entry.flash = 0.09
	if entry.has("parts"):
		Beasts.paint(entry.parts, true)
	else:
		entry.look.material_override = skin(Color(1.0, 0.95, 0.9), Color.WHITE, haze)
		entry.look.scale = Vector3.ONE * entry.big * (1.06 if entry.rank >= 4 else 1.18)
	# Many pellets land at once: one splash of blood is enough for them.
	if Time.get_ticks_msec() - gore_at > 70:
		gore_at = Time.get_ticks_msec()
		var to_you: Vector3 = (game.camera.global_position - entry.node.position).normalized()
		var at: Vector3 = entry.node.position + to_you * entry.kind.size * 0.7
		_gore(at, (to_you + Vector3.UP).normalized(), 10, 6.0)
		game._play_cue_3d("gore", at)

func _wound(entry: Dictionary, amount: float, by: int) -> void:
	if entry.hp <= 0.0:
		return
	entry.hp -= amount
	if not entry.has("by"):
		entry.by = {}
	entry.by[by] = true
	if entry.hp > 0.0:
		_flinch(entry)
		# The small and middling are knocked back by it.
		if entry.rank <= 2 and not entry.kind.get("steady", false):
			var from: Vector3 = game.camera.global_position
			if by != game.mp.me() and game.mp.peers.has(by):
				from = game.mp.peers[by].position
			entry.node.move_and_collide((entry.node.position - from).normalized() * (0.6 if entry.rank <= 1 else 0.35))
		return
	_die(entry, net.died(entry, by) if net.on() else true)

func _die(entry: Dictionary, rewarded: bool) -> void:
	var node: CharacterBody3D = entry.node
	var at := node.position
	var rank: int = entry.rank
	_gore(at, Vector3.UP, 18 + rank * 8, 8.0 + rank)
	if rank >= 3:
		game._spawn_elimination_burst(at, false)
	for i in [0, 0, 0, 2, 7][rank]:
		game._spawn_elimination_burst(at + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * entry.kind.size, false)
	game._play_cue_3d("blast" if rank >= 3 else "impact", at)
	# The body bursts outwards for a moment.
	var look: MeshInstance3D = entry.look
	look.reparent(self)
	if entry.has("parts"):
		# A creature of Hell does not burst: it drops, folds and goes dark.
		Beasts.paint(entry.parts, false)
		var slump := 2.6 if rank >= 4 else 1.3
		dying.append([look, slump, slump, look.scale, entry.parts, entry.kind.rig])
	else:
		look.material_override = skin(Color(1.0, 0.95, 0.9), Color.WHITE, haze)
		var long := 0.9 if rank >= 4 else 0.22
		dying.append([look, long, long, look.scale])
	node.collision_layer = 0
	node.queue_free()
	alive.erase(entry)
	died.emit(entry)
	if rewarded:
		_reward(at, rank)
	if rank >= 4:
		game._narrate(entry.kind.title + " IS DOWN", 3.0, 3)
		boss_wait = BOSS_AGAIN
		if not boss.is_empty() and boss.node == node:
			boss = {}

func _fade_dying(delta: float) -> void:
	for i in range(dying.size() - 1, -1, -1):
		var item: Array = dying[i]
		item[1] -= delta
		var node: MeshInstance3D = item[0]
		if item[1] <= 0.0:
			node.queue_free()
			dying.remove_at(i)
			continue
		var gone: float = 1.0 - item[1] / item[2]
		if item.size() > 4:
			Beasts.collapse(item[5], item[4], gone)
			node.scale = (item[3] as Vector3) * (1.0 if gone < 0.7 else maxf(0.02, 1.0 - (gone - 0.7) / 0.3))
			continue
		node.scale = (item[3] as Vector3) * (1.0 + gone * 0.7) * maxf(0.05, 1.0 - gone * gone)
		node.rotate_y(delta * 14.0)

# What a kill leaves. Drops fly to you, so one over the void is not lost.
func _reward(at: Vector3, rank: int) -> void:
	match rank:
		0:
			if randf() < 0.1:
				_drop(at, "health", 6)
		1:
			if randf() < 0.22:
				_drop(at, "health", 10)
		2:
			if randf() < 0.45:
				if randf() < 0.6:
					_drop(at, "health", 18)
				else:
					_drop(at, "ammo", 0)
		3:
			_drop(at, "health", 35)
			_drop(at + Vector3.RIGHT * 1.5, "ammo", 0)
		_:
			_drop(at, "health", 100)
			_drop(at + Vector3.UP * 2.0, "boost", 0)
			for i in 4:
				_drop(at + Vector3(cos(i * TAU / 4.0), 0, sin(i * TAU / 4.0)) * 3.0, "ammo", i + 1)

# amount: health given, or which gun (0: any of the four).
func _drop(at: Vector3, what: String, amount: int) -> void:
	var node := MeshInstance3D.new()
	node.mesh = shape("orb")
	var colour: Color = {"health": Color(0.15, 1.0, 0.2), "ammo": Color(1.0, 0.65, 0.05), "boost": Color(0.8, 0.2, 1.0)}[what]
	node.material_override = skin(colour, Color(1.0, 1.0, 0.9), haze)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	add_child(node)
	drops.append({"node": node, "what": what, "amount": amount, "age": 0.0})

func _update_drops(delta: float, chest: Vector3) -> void:
	for i in range(drops.size() - 1, -1, -1):
		var drop: Dictionary = drops[i]
		var node: MeshInstance3D = drop.node
		drop.age += delta
		node.rotate_y(delta * 4.0)
		var far := node.position.distance_to(chest)
		if drop.age > 0.7 and far < 90.0:
			node.position = node.position.move_toward(chest, (6.0 + drop.age * 14.0) * delta)
		if far < 1.8:
			match drop.what:
				"health":
					game.health = mini(100, game.health + drop.amount)
					game._feedback("HEALTH +%d" % drop.amount, 1.2, 1)
				"boost":
					game.boost_time = 20.0
					game._feedback("UNLIMITED ENERGY", 2.0, 2)
				"ammo":
					game.give_weapon(drop.amount if drop.amount > 0 else randi_range(1, 4))
			game._play_cue_3d("pickup", chest)
			game._update_hud()
		elif drop.age < 25.0:
			continue
		node.queue_free()
		drops.remove_at(i)
