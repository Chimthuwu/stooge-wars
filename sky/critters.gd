extends Node3D
# Everything alive or impossible in the sky worlds: the creatures round you, their spit,
# the giants on the horizon and the motes in the air. Each creature is one merged mesh
# (one draw), only so many exist at once and they are cleared behind you. Each player's
# game runs its own. Creatures sit on their own collision layer: shots hit them, you
# never stand on them.

const Biomes = preload("res://sky/biomes.gd")

const MOST := 22             # creatures alive at once
const NEAREST := 28.0        # none appears closer than this
const FURTHEST := 85.0
const GONE := 135.0
const CALM := 90.0           # round the start, nothing that hurts
const SIGHT := 34.0
const BREATHER := 1.2        # seconds between two hurts, whatever is biting
const LAYER := 8
const BLACK := Color(0.02, 0.0, 0.02, 0.0)

# Colours with no alpha are painted as they are; the rest are shades of the creature's skin.
const SKIN := Color(1, 1, 1, 1)
const SHADE := Color(0.5, 0.5, 0.5, 1)

# act: what it does. size: how big a target. hurt: damage. shove: push speed.
const KINDS := {
	"manta": {"act": "drift", "shape": "manta", "size": 1.6, "hp": 3, "one": Color(0.07, 0.01, 0.1), "two": Color(1.0, 0.1, 0.55), "flap": 0.35},
	"pilgrim": {"act": "speak", "shape": "pilgrim", "size": 1.0, "hp": 4, "one": Color(0.05, 0.02, 0.04), "two": Color(0.5, 0.16, 0.6)},
	"eyebat": {"act": "dive", "shape": "bat", "size": 0.8, "hp": 2, "hurt": 8, "one": Color(0.12, 0.0, 0.03), "two": Color(1.0, 0.3, 0.02), "flap": 0.8},
	"gazer": {"act": "spit", "shape": "eye", "size": 1.1, "hp": 3, "hurt": 7, "one": Color(0.14, 0.02, 0.12), "two": Color(0.75, 0.1, 0.9)},
	"butt": {"act": "ram", "shape": "skull", "size": 1.0, "hp": 3, "shove": 14.0, "one": Color(0.12, 0.1, 0.07), "two": Color(0.9, 0.75, 0.3)},
	"wasp": {"act": "dive", "shape": "wasp", "size": 0.8, "hp": 2, "hurt": 7, "one": Color(0.08, 0.05, 0.0), "two": Color(0.8, 1.0, 0.05), "flap": 0.7},
	"maw": {"act": "stalk", "shape": "maw", "size": 1.2, "hp": 4, "hurt": 10, "one": Color(0.04, 0.12, 0.02), "two": Color(1.0, 0.05, 0.4)},
	"puff": {"act": "ram", "shape": "spiky", "size": 1.1, "hp": 1, "shove": 11.0, "one": Color(0.2, 0.0, 0.3), "two": Color(0.4, 1.0, 0.2)},
	"moth": {"act": "follow", "shape": "moth", "size": 0.8, "hp": 1, "one": Color(0.3, 0.05, 0.4), "two": Color(1.0, 0.85, 0.2), "flap": 1.0},
	"jelly": {"act": "dance", "shape": "jelly", "size": 1.2, "hp": 2, "one": Color(0.5, 0.0, 0.4), "two": Color(0.95, 0.95, 0.1), "breathe": 0.14},
	"bass": {"act": "ram", "shape": "speaker", "size": 1.2, "hp": 4, "shove": 17.0, "one": Color(0.06, 0.0, 0.08), "two": Color(1.0, 0.05, 0.75), "breathe": 0.1},
	"worm": {"act": "dance", "shape": "worm", "size": 1.5, "hp": 3, "one": Color(0.1, 0.9, 0.2), "two": Color(1.0, 0.1, 0.6), "flap": 0.25},
	"dj": {"act": "spit", "shape": "imp", "size": 1.0, "hp": 3, "hurt": 7, "one": Color(0.15, 0.0, 0.2), "two": Color(0.2, 1.0, 0.3)},
	"watcher": {"act": "watch", "shape": "mask", "size": 1.2, "hp": 5, "hurt": 14, "one": Color(0.5, 0.52, 0.48), "two": Color(0.85, 0.9, 0.85)},
	"static": {"act": "blink", "shape": "cubes", "size": 1.0, "hp": 2, "hurt": 6, "one": Color(0.9, 0.95, 0.9), "two": Color(0.95, 0.02, 0.25)},
	"deadfish": {"act": "drift", "shape": "fish", "size": 1.1, "hp": 2, "one": Color(0.03, 0.09, 0.08), "two": Color(0.2, 1.0, 0.65)},
}

# Which kinds turn up where: plain sky, jungle, rave, glitch.
const WHERE := [
	["manta", "manta", "pilgrim", "eyebat", "eyebat", "gazer", "butt"],
	["wasp", "wasp", "maw", "maw", "puff", "moth", "moth", "pilgrim"],
	["jelly", "jelly", "bass", "worm", "dj", "dj", "moth"],
	["watcher", "static", "static", "deadfish", "gazer", "pilgrim"],
]
const GENTLE := ["manta", "manta", "pilgrim", "moth", "jelly", "worm", "deadfish"]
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
varying vec3 at;
varying float away;

void vertex() {
	VERTEX *= 1.0 + sin(TIME * 2.1 + VERTEX.y * bands) * breathe;
	VERTEX.y += sin(TIME * 7.0 - abs(VERTEX.x) * 1.6 - VERTEX.z) * flap * abs(VERTEX.x);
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
	ALBEDO = mix(colour, haze, clamp(away * fade, 0.0, 0.72));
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
	float size = (0.5 + 0.5 * sin(TIME * 1.8 + seed.x * 3.0)) * smoothstep(2.0, 7.0, distance(place, CAMERA_POSITION_WORLD));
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

const MOTES := [[Color(0.6, 0.15, 0.5), Color(0.7, 0.35, 0.05)], [Color(0.3, 0.9, 0.05), Color(0.9, 0.05, 0.5)],
	[Color(0.95, 0.05, 0.7), Color(0.9, 0.85, 0.05)], [Color(0.8, 0.85, 0.85), Color(0.9, 0.02, 0.2)]]

static var shaders: Dictionary = {}
static var materials: Dictionary = {}
static var meshes: Dictionary = {}

var world
var game
var alive: Array = []      # of Dictionary
var orbs: Array = []
var next_spawn := 0.0
var hurt_wait := 0.0
var age := 0.0
var filled := false
var haze := Color(0.1, 0.05, 0.12)
var mote_material: ShaderMaterial
var shapes: Array = []     # [node, spin axis, speed, breath]
var whales: Array = []     # [node, radius, height, speed, phase]
var eye: MeshInstance3D
var serpent: MultiMeshInstance3D

# ---------------------------------------------------------------- materials and meshes

static func _shader(code: String) -> Shader:
	if not shaders.has(code):
		var made := Shader.new()
		made.code = code
		shaders[code] = made
	return shaders[code]

static func skin(one: Color, two: Color, haze_colour: Color, flap: float = 0.0, breathe: float = 0.04, bands: float = 4.0, fade: float = 0.0015) -> ShaderMaterial:
	var key := [one, two, haze_colour, flap, breathe, bands, fade]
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
			parts = [[ball(0.28, 8), Vector3.ZERO, Color(1.0, 0.35, 0.9, 0.0)], [hoop(0.45, 0.05), Vector3.ZERO, acid, Vector3(1.0, 0.3, 0)]]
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

func _set_motes(biome: int) -> void:
	for i in 2:
		var colour: Color = MOTES[biome][i]
		mote_material.set_shader_parameter(["one", "two"][i], Vector3(colour.r, colour.g, colour.b))

func _giant(name: String, at: Vector3, one: Color, two: Color, scale_by: float = 1.0, bands: float = 0.12) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape(name)
	node.material_override = skin(one, two, haze, 0.0, 0.05, bands, 0.0004)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	node.scale = Vector3.ONE * scale_by
	add_child(node)
	return node

func _build_giants() -> void:
	var tree: bool = world.look_index == 1
	var dim := Color(0.05, 0.015, 0.07)
	var hot := Color(0.55, 0.9, 0.1) if tree else Color(0.95, 0.08, 0.5)
	var other := Color(0.7, 0.1, 0.85) if tree else Color(1.0, 0.4, 0.03)
	var home: Vector3 = world.home
	eye = _giant("colossus_eye", home + (Vector3(620, 190, 420) if tree else Vector3(-560, 210, -480)), dim, other)
	# Shapes that should not be there: where, which, size, colour.
	for entry in [[Vector3(780, 330, -560), "impossible", 1.5, hot], [Vector3(-900, 120, 380), "gyre", 1.8, other],
			[Vector3(120, 620, 820), "bloom", 1.3, hot], [Vector3(-420, 480, -980), "impossible", 2.2, other],
			[Vector3(1050, -60, 300), "bloom", 1.6, other], [Vector3(-180, 900, -300), "gyre", 2.6, hot],
			[Vector3(330, -230, -420), "gyre", 1.0, hot]]:
		var node := _giant(entry[1], home + entry[0], dim, entry[3], entry[2])
		var axis: Vector3 = (entry[0] as Vector3).normalized().cross(Vector3.UP).normalized()
		shapes.append([node, (axis + Vector3.UP * 0.6).normalized(), 0.12 / entry[2], entry[2]])
	for i in 3:
		var at: Vector3 = home + [Vector3(-380, 40, 520), Vector3(520, 130, 140), Vector3(80, -40, -640)][i]
		var medusa := _giant("medusa", at, dim, [hot, other, hot][i], [1.0, 1.5, 1.2][i])
		whales.append([medusa, 0.0, at.y, 0.25, i * 2.1])
	for i in 2:
		var node := _giant("whale", Vector3.ZERO, Color(0.03, 0.02, 0.05), [other, hot][i], [1.4, 0.8][i])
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

func _move_giants() -> void:
	var home: Vector3 = world.home
	var player_at: Vector3 = game.camera.global_position
	eye.look_at(player_at)
	eye.scale = Vector3.ONE * (1.0 + sin(age * 0.5) * 0.07)
	for entry in shapes:
		var node: MeshInstance3D = entry[0]
		node.basis = Basis(entry[1], age * entry[2]) * Basis.from_scale(Vector3.ONE * entry[3] * (1.0 + sin(age * 0.35 + entry[3] * 4.0) * 0.14))
	for entry in whales:
		var node: MeshInstance3D = entry[0]
		var turn: float = age * entry[3] + entry[4]
		if entry[1] == 0.0:
			node.position.y = entry[2] + sin(turn) * 22.0
			continue
		var size := node.scale
		node.position = Vector3(home.x + cos(turn) * entry[1], entry[2] + sin(turn * 2.0) * 18.0, home.z + sin(turn) * entry[1])
		var ahead := Vector3(-sin(turn), 0, cos(turn)) * signf(entry[3])
		node.basis = Basis.looking_at(ahead) * Basis.from_scale(size)
	for i in serpent.multimesh.instance_count:
		var turn := age * 0.04 - i * 0.026
		var at := Vector3(home.x + cos(turn) * 470.0, home.y + 40.0 + sin(turn * 5.0) * 75.0, home.z + sin(turn) * 470.0)
		var size := 9.0 * (1.0 - i / 60.0) * (1.6 if i == 0 else 1.0)
		serpent.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3(0.3, 1, 0.2).normalized(), age * 0.4 + i * 0.4) * Basis.from_scale(Vector3.ONE * size), at))

# ---------------------------------------------------------------- the creatures

# After a respawn: nothing is waiting for you.
func reset() -> void:
	for entry in alive:
		entry.node.queue_free()
	alive.clear()
	for orb in orbs:
		orb.node.queue_free()
	orbs.clear()
	filled = false
	hurt_wait = 3.0

func spawn(name: String, at: Vector3) -> Dictionary:
	var kind: Dictionary = KINDS[name]
	var body := CharacterBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = kind.size
	collision.shape = sphere
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	visual.mesh = shape(kind.shape)
	visual.material_override = skin(kind.one, kind.two, haze, kind.get("flap", 0.0), kind.get("breathe", 0.04))
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(visual)
	body.position = at
	add_child(body)
	var entry := {"node": body, "look": visual, "name": name, "kind": kind, "home": at, "hp": float(kind.hp),
		"wait": randf_range(1.0, 3.0), "phase": randf() * TAU, "dive": 0.0, "to": at}
	alive.append(entry)
	return entry

func _populate(player_at: Vector3) -> void:
	var angle := randf() * TAU
	var out := randf_range(NEAREST, FURTHEST)
	var at := player_at + Vector3(cos(angle) * out, randf_range(-8.0, 16.0), sin(angle) * out)
	if at.y < world.LOWEST + 4.0:
		return
	var pool: Array = WHERE[Biomes.at(at, world.home)]
	var name: String = pool[randi() % pool.size()]
	if at.distance_to(world.home) < CALM:
		name = GENTLE[randi() % GENTLE.size()]
	spawn(name, at)

func step(delta: float, biome: int) -> void:
	age += delta
	_move_giants()
	_set_motes(biome)
	if game.game_state != "playing":
		return
	hurt_wait = maxf(0.0, hurt_wait - delta)
	var player: CharacterBody3D = game.player
	var chest := player.global_position + Vector3.UP * 0.8
	for i in range(alive.size() - 1, -1, -1):
		if alive[i].node.position.distance_to(chest) > GONE:
			alive[i].node.queue_free()
			alive.remove_at(i)
	next_spawn -= delta
	if not filled:
		filled = true
		for i in MOST:
			_populate(chest)
	elif next_spawn <= 0.0 and alive.size() < MOST:
		next_spawn = 0.5
		_populate(chest)
	for entry in alive:
		_behave(entry, delta, chest)
		if game.game_state != "playing":
			return
	_update_orbs(delta, chest)
	_catch_pellets()

func _behave(entry: Dictionary, delta: float, chest: Vector3) -> void:
	var node: CharacterBody3D = entry.node
	var kind: Dictionary = entry.kind
	var at := node.position
	var away := chest - at
	var far := away.length()
	var toward := away / maxf(far, 0.001)
	var home: Vector3 = entry.home
	var phase: float = entry.phase
	var t := age + phase
	var safe: bool = chest.distance_to(world.home) < CALM * 0.6
	var angry := far < SIGHT and not safe
	var face := Vector3.ZERO     # which way to look
	entry.wait = maxf(0.0, entry.wait - delta)
	match kind.act:
		"drift":
			var next: Vector3 = home + Vector3(cos(t * 0.22) * 14.0, sin(t * 0.7) * 2.0, sin(t * 0.22) * 14.0)
			face = next - at
			at = at.move_toward(next, 7.0 * delta)
		"dance":
			var beat := absf(sin(t * 3.2))
			at = home + Vector3(cos(t * 0.7) * 4.0, beat * 2.2, sin(t * 0.7) * 4.0)
			entry.look.rotation.y += delta * 2.5
			entry.look.scale = Vector3(1.0 + beat * 0.12, 1.0 - beat * 0.1, 1.0 + beat * 0.12)
		"speak":
			at = home + Vector3(0, sin(t * 0.9) * 0.8, 0)
			face = toward
			if far < 9.0 and entry.wait <= 0.0:
				entry.wait = 14.0
				game._feedback(LINES[randi() % LINES.size()], 2.6, 1)
		"follow":
			if far < 26.0:
				var beside := chest + Vector3(cos(t * 1.3) * 4.0, 1.4 + sin(t * 2.0), sin(t * 1.3) * 4.0)
				face = beside - at
				at = at.move_toward(beside, 8.0 * delta)
		"stalk":
			if angry:
				at += toward * 4.2 * delta
				face = toward
				if far < 1.7 and entry.wait <= 0.0:
					entry.wait = 2.5
					_hurt(kind.hurt, at, "CHOMPED")
					at -= toward * 5.0
			else:
				at = at.move_toward(home + Vector3(0, sin(t), 0), 3.0 * delta)
		"dive":
			if entry.dive > 0.0:
				entry.dive -= delta
				var line: Vector3 = entry.to - at
				face = line
				at = at.move_toward(entry.to, 17.0 * delta)
				if far < 1.4 and entry.wait <= 0.0:
					entry.wait = 3.5
					entry.dive = 0.0
					_hurt(kind.hurt, at, "STUNG")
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
					game._play_cue_3d("pellet_bounce", at)
		"spit":
			var perch: Vector3 = home + Vector3(sin(t * 0.5) * 3.0, sin(t * 0.9) * 2.0, cos(t * 0.4) * 3.0)
			at = at.move_toward(perch, 3.0 * delta)
			if angry:
				face = toward
				# It swells before it spits.
				entry.look.scale = Vector3.ONE * (1.0 + maxf(0.0, 0.7 - entry.wait) * 0.5)
				if entry.wait <= 0.0:
					entry.wait = randf_range(2.6, 4.0)
					_spit(at + toward * 1.4, toward, kind.hurt)
		"ram":
			if entry.dive > 0.0:
				entry.dive -= delta
				at += (entry.to as Vector3) * 14.0 * delta
				face = entry.to
				if far < kind.size + 0.7 and entry.wait <= 0.0:
					entry.wait = 3.0
					entry.dive = 0.0
					_shove(toward, kind.shove)
			else:
				at = at.move_toward(home + Vector3(0, sin(t * 1.4) * 1.2, 0), 5.0 * delta)
				if angry:
					face = toward
					if entry.wait <= 0.0 and far < 20.0:
						entry.wait = 3.0
						entry.dive = 1.6
						entry.to = toward
						game._play_cue_3d("mantle", at)
		"watch":
			face = toward
			# It only moves while you are looking elsewhere.
			var seen: bool = (-game.camera.global_transform.basis.z).dot(-toward) > 0.55
			if angry and not seen:
				at += toward * 7.5 * delta
				if far < 1.8 and entry.wait <= 0.0:
					entry.wait = 4.0
					_hurt(kind.hurt, at, "IT TOUCHED YOU")
					at = chest - toward * 18.0
		"blink":
			face = toward
			if entry.wait <= 0.0:
				entry.wait = randf_range(0.7, 1.5)
				if angry:
					at += toward * minf(7.0, far - 1.0) + Vector3(randf_range(-2, 2), randf_range(-1, 1), randf_range(-2, 2))
				else:
					at = home + Vector3(randf_range(-5, 5), randf_range(-2, 3), randf_range(-5, 5))
			if far < 1.8 and angry and hurt_wait <= 0.0:
				_hurt(kind.hurt, at, "CORRUPTED")
				at = chest - toward * 12.0
			entry.look.scale = Vector3(randf_range(0.7, 1.4), randf_range(0.8, 1.2), 1.0) if randf() < 0.12 else Vector3.ONE
	node.position = at
	if face.length_squared() > 0.01 and absf(face.normalized().y) < 0.98:
		node.basis = Basis.looking_at(face)

func _hurt(amount: int, from: Vector3, word: String) -> void:
	if hurt_wait > 0.0:
		return
	hurt_wait = BREATHER
	game._feedback(word, 1.0, 2)
	game._player_damage(amount, from, true)

func _shove(toward: Vector3, force: float) -> void:
	var push := Vector3(toward.x, 0, toward.z).normalized()
	# Gentler on the climb, where a fall costs most.
	if world.climb.near(game.player.position):
		force *= 0.6
	game.player.velocity = push * force + Vector3.UP * 7.0
	game._play_cue_3d("impact", game.player.global_position)

func _spit(from: Vector3, toward: Vector3, hurt: int) -> void:
	var node := MeshInstance3D.new()
	node.mesh = shape("orb")
	node.material_override = skin(Color(0.6, 0.0, 0.4), Color(1.0, 0.7, 0.1), haze)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = from
	add_child(node)
	orbs.append({"node": node, "velocity": toward * 15.0, "life": 4.0, "hurt": hurt})
	game._play_cue_3d("bot_plasma", from)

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
		var near := Geometry3D.get_closest_point_to_segment(chest, start, finish).distance_to(chest) < 0.8
		var query := PhysicsRayQueryParameters3D.create(start, finish, 1, [game.player.get_rid()])
		var blocked := not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
		if near or blocked or orb.life <= 0.0:
			node.queue_free()
			orbs.remove_at(i)
			if near:
				_hurt(orb.hurt, start, "SPAT ON")

# Flak pellets bounce instead of bursting, so they are caught here.
func _catch_pellets() -> void:
	for pellet in game.flak_pellets:
		if pellet.life <= 0.0:
			continue
		var at: Vector3 = pellet.node.global_position
		for entry in alive:
			if at.distance_to(entry.node.position) < entry.kind.size + 0.7:
				pellet.life = 0.0
				_damage(entry, 0.6)
				break

# A shot landing at `at`. Rockets reach further and hit harder.
func splash(at: Vector3, radius: float) -> void:
	var damage := 3.0 if radius > 2.0 else (5.0 if game.selected_weapon == 3 else 1.0)
	var reach := radius if radius > 2.0 else 0.35
	for entry in alive.duplicate():
		if entry.node.position.distance_to(at) < entry.kind.size + reach:
			_damage(entry, damage)

func _damage(entry: Dictionary, amount: float) -> void:
	if entry.hp <= 0.0:
		return
	entry.hp -= amount
	if entry.hp > 0.0:
		return
	game._spawn_elimination_burst(entry.node.position, false)
	game._play_cue_3d("impact", entry.node.position)
	entry.node.queue_free()
	alive.erase(entry)
