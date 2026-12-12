extends RefCounted
# The marks of what has happened in Crawling Out of Hell, set into its architecture rather than strewn
# over it, and told in three ages of blood: old (black-brown, matte, cracked at the rim), settled (dark
# red, dull) and fresh (bright, wet, catching light). Everything is one faceted mesh per room (sculpt.gd)
# on the creatures' lit material, so it takes the storm's light with them.
#   pool       a recessed floor pool with a dried ring round it
#   trail      a smear on the floor, a drag: it ends where something was taken
#   bleed      runs of blood down a wall from a height
#   bones      a heap: ribs, long bones, a skull
#   stake      a pole with a body left on it
#   cage       a hanging cage with remains, a chain to the roof, drips below
#   growth     flesh pushed out through masonry, veined with sick light
#   altar      a slab with channels cut to a bowl, for the ritual chambers

const Sculpt = preload("res://sky/sculpt.gd")
const Beasts = preload("res://sky/hell_beasts.gd")

const OLD := Color(0.16, 0.04, 0.035, 1.0)
const SETTLED := Color(0.17, 0.02, 0.024, 0.88)
const FRESH := Color(0.33, 0.022, 0.026, 0.6)
const BONE := Color(0.50, 0.44, 0.33, 1.0)
const IRON := Color(0.14, 0.13, 0.15, 0.8)
const FLESH := Color(0.42, 0.14, 0.13, 0.7)
const SICK := Color(0.45, 0.62, 0.2, 0.0)
const SLAB := Color(0.12, 0.10, 0.11, 1.0)

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func _r(sc, a: float, b: float) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233 + sc.salt) * 43758.5453, 1.0)

static func pool(sc, at: Vector3, radius: float) -> void:
	sc.blob(at + v(0, 0.0, 0), v(radius * 1.25, 0.025, radius * 1.15), OLD, 0.25, 2, 9)
	sc.blob(at + v(radius * 0.05, 0.025, 0), v(radius, 0.03, radius * 0.9), SETTLED, 0.2, 2, 9)
	sc.blob(at + v(-radius * 0.1, 0.05, radius * 0.1), v(radius * 0.55, 0.03, radius * 0.5), FRESH, 0.15, 2, 8)

# A drag along `points` on the floor, narrowing as it goes, ending in a smear.
static func trail(sc, points: Array, width: float) -> void:
	for i in range(1,points.size()):
		var a: Vector3 = points[i-1] + Vector3.UP*0.025
		var b: Vector3 = points[i] + Vector3.UP*0.025
		var across := (b-a).cross(Vector3.UP).normalized()*width
		var tip := across*(0.52+0.3*_r(sc,i,2))
		sc.sheet(a-across,[a+across,b+tip,b-tip],OLD.lerp(SETTLED,_r(sc,i,3)),0.01)

# Runs down a wall. `at` is the top of the first run, `along` runs across the wall, `out` away from it.
static func bleed(sc, at: Vector3, along: Vector3, out: Vector3, runs: int, length: float) -> void:
	# Threads, not banners: several to each run, close, of unlike length.
	for i in runs * 5:
		var base := at + along * (i - runs * 2.5) * 0.18 * (0.6 + 0.8 * _r(sc, i, 5.0)) + out * 0.03
		var l := length * (0.08 + 1.1 * pow(_r(sc, i, 7.0), 2.0))
		var w := 0.015 + 0.045 * _r(sc, i, 9.0)
		var col := (FRESH if _r(sc, i, 11.0) < 0.2 else (SETTLED if _r(sc, i, 12.0) < 0.5 else OLD)) * Color(0.6, 0.5, 0.5, 1.0)
		var foot := base + v(0, -l, 0) + along * 0.04 * (_r(sc, i, 3.0) - 0.5)
		sc.tube([[base, w * 1.3, 0.01], [base.lerp(foot, 0.5), w * 0.8, 0.01], [foot, w * 0.6, 0.01], [foot + v(0, -w * 2.0, 0), 0.0, 0.0]], col, 4, 0.1)

static func bones(sc, at: Vector3, size: float) -> void:
	for i in 9:
		var a := _r(sc, i, 1.0) * TAU
		var d := _r(sc, i, 2.0) * size
		var p := at + v(cos(a) * d, 0.0, sin(a) * d)
		match i % 3:
			0:
				sc.tube([[p, 0.05 * size, 0.05 * size], [p + v(cos(a + 1.0), 0.06 * size, sin(a + 1.0)) * size * 0.35, 0.04 * size, 0.04 * size], [p + v(cos(a + 1.0), 0.0, sin(a + 1.0)) * size * 0.7, 0.0, 0.0]], BONE, 4, 0.1)
			1:
				sc.spike(p, v(cos(a) * size * 0.5, size * (0.2 + 0.5 * _r(sc, i, 4.0)), sin(a) * size * 0.5), size * 0.05, BONE, v(0, -size * 0.2, 0), 4)
			2:
				sc.blob(p + v(0, size * 0.12, 0), v(size * 0.14, size * 0.12, size * 0.16), BONE, 0.2, 3, 6)
	# A skull on top, and the thing that is left of a hand.
	sc.blob(at + v(0, size * 0.28, 0), v(size * 0.16, size * 0.14, size * 0.2), BONE, 0.15, 3, 7)
	sc.blob(at + v(size * 0.07, size * 0.3, -size * 0.14), v(size * 0.035, size * 0.03, size * 0.03), Color(0.02, 0.01, 0.01, 1.0), 0.0, 2, 4)
	sc.blob(at + v(-size * 0.07, size * 0.3, -size * 0.14), v(size * 0.035, size * 0.03, size * 0.03), Color(0.02, 0.01, 0.01, 1.0), 0.0, 2, 4)
	pool(sc, at + v(size * 0.3, 0.0, size * 0.25), size * 0.4)

static func stake(sc, at: Vector3, height: float) -> void:
	sc.tube([[at, 0.08, 0.08], [at + v(0, height * 0.5, 0), 0.06, 0.06], [at + v(0, height + 0.5, 0), 0.0, 0.0]], IRON, 5, 0.1)
	# Impaled: a torso slumped on it, arms down, a head to one side, blood down the pole.
	var c := at + v(0, height * 0.7, 0)
	sc.blob(c, v(0.25, 0.4, 0.17), FLESH, 0.25, 3, 6)
	for s in [-1.0, 1.0]:
		sc.tube([[c + v(s * 0.2, 0.3, 0), 0.06, 0.06], [c + v(s * 0.42, -0.1, 0.05), 0.05, 0.05], [c + v(s * 0.4, -0.55, 0.1), 0.0, 0.0]], FLESH, 4, 0.15)
	for i in 4:
		sc.spike(c + v(0.18, 0.28 - i * 0.12, -0.05), v(0.2, -0.04, -0.1), 0.02, BONE, Vector3.ZERO, 3)
		sc.spike(c + v(-0.18, 0.28 - i * 0.12, -0.05), v(-0.2, -0.04, -0.1), 0.02, BONE, Vector3.ZERO, 3)
	sc.blob(c + v(0.2, 0.55, 0), v(0.14, 0.17, 0.15), BONE, 0.15, 3, 6)
	sc.tube([[c + v(0, 0.1, 0.1), 0.08, 0.02], [at + v(0, height * 0.35, 0.1), 0.06, 0.02], [at + v(0, 0.1, 0.12), 0.0, 0.0]], SETTLED, 4, 0.15)
	pool(sc, at + v(0, 0.0, 0), 0.8)

static func cage(sc, top: Vector3, drop: float) -> void:
	var c := top + v(0, -drop, 0)
	sc.tube([[top, 0.05, 0.05], [top + v(0.1, -drop * 0.5, 0), 0.05, 0.05], [c + v(0, 0.9, 0), 0.05, 0.05]], IRON, 4, 0.2)
	for i in 8:
		var a := i * TAU / 8.0
		sc.tube([[c + v(cos(a) * 0.55, 0.9, sin(a) * 0.55), 0.03, 0.03], [c + v(cos(a) * 0.75, 0.0, sin(a) * 0.75), 0.03, 0.03], [c + v(cos(a) * 0.5, -0.9, sin(a) * 0.5), 0.0, 0.0]], IRON, 3, 0.05)
	for y in [0.55, -0.25]:
		sc.tube([[c + v(0.6, y, 0), 0.03, 0.03], [c + v(0, y, 0.6), 0.03, 0.03], [c + v(-0.6, y, 0), 0.03, 0.03], [c + v(0, y, -0.6), 0.03, 0.03], [c + v(0.6, y, 0), 0.03, 0.03]], IRON, 3, 0.05)
	# What is in it: a folded body, a skull, a hand through the bars.
	sc.blob(c + v(0, -0.45, 0), v(0.34, 0.2, 0.28), FLESH, 0.25, 3, 6)
	sc.blob(c + v(0.12, -0.2, 0.1), v(0.13, 0.13, 0.14), BONE, 0.15, 3, 6)
	for i in 3:
		sc.spike(c + v(-0.3, -0.5, 0.1 * i), v(-0.5, -0.1, 0.05), 0.02, BONE, Vector3.ZERO, 3)
	sc.tube([[c + v(0.3, -0.5, 0.2), 0.05, 0.05], [c + v(0.8, -0.4, 0.25), 0.04, 0.04], [c + v(1.0, -0.6, 0.3), 0.0, 0.0]], FLESH, 4, 0.1)
	# Drips, and the stain they have made below.
	sc.tube([[c + v(0, -0.95, 0), 0.03, 0.03], [c + v(0, -drop * 0.0 - 1.6, 0), 0.02, 0.02], [c + v(0, -2.4, 0), 0.0, 0.0]], FRESH, 3, 0.0)

static func growth(sc, at: Vector3, out: Vector3, size: float) -> void:
	var tip := at + out * size * 0.5
	sc.blob(at, v(size, size * 0.9, size * 0.8), FLESH, 0.3, 3, 7)
	sc.blob(at + out * size * 0.35 + v(size * 0.4, size * 0.2, 0), v(size * 0.55, size * 0.5, size * 0.5), FLESH, 0.3, 3, 6)
	sc.blob(tip + v(0, size * 0.3, 0), v(size * 0.18, size * 0.14, size * 0.18), SICK, 0.0, 2, 5)
	for i in 4:
		var a := i * 1.6 + _r(sc, at.x, i) * 2.0
		sc.tube([[at + out * size * 0.2, size * 0.07, size * 0.07], [at + out * size * 0.5 + v(cos(a), sin(a), 0) * size * 0.9, size * 0.05, size * 0.05], [at + v(cos(a) * size * 1.7, sin(a) * size * 1.7, 0), 0.0, 0.0]], SETTLED, 4, 0.2)

static func altar(sc, at: Vector3) -> void:
	sc.plate(at + v(0, 0.55, 0), v(3.4, 1.1, 1.7), SLAB, 0.03)
	sc.plate(at + v(0, 1.15, 0), v(3.8, 0.16, 2.0), IRON, 0.03)
	# Channels cut in the top run to a bowl, and over the edge down the face.
	for i in 3:
		sc.tube([[at + v(-1.4 + i * 0.4, 1.25, -0.7 + i * 0.05), 0.07, 0.02], [at + v(-0.8 + i * 0.3, 1.25, 0.0), 0.07, 0.02], [at + v(0.0, 1.25, 0.0), 0.07, 0.02]], SETTLED, 4, 0.1)
	sc.blob(at + v(0, 1.25, 0), v(0.4, 0.08, 0.4), FRESH, 0.1, 2, 8)
	bleed(sc, at + v(0, 1.14, 0.95), v(1, 0, 0), v(0, 0, 1), 6, 1.0)
	pool(sc, at + v(0, 0.0, 1.5), 1.2)
	for s in [-1.0, 1.0]:
		sc.spike(at + v(s * 2.2, 0.0, -1.0), v(0, 3.4, 0), 0.12, BONE, Vector3.ZERO, 4)
		sc.blob(at + v(s * 2.2, 3.5, -1.0), v(0.2, 0.2, 0.24), BONE, 0.15, 3, 6)

# Alpha stores the surface finish. Opaque blood needs surface specular and
# patchy pigment without the creatures' incandescent silhouette lighting.
static var stain_material: ShaderMaterial
static func material() -> ShaderMaterial:
	if stain_material == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode cull_disabled;
varying vec3 position;
void vertex() { position = VERTEX; }
void fragment() {
	vec3 cell = floor(position*18.0);
	float grit = fract(sin(dot(cell,vec3(7.1,37.3,19.7)))*1553.25);
	float tide = sin(position.x*3.4+sin(position.z*5.2))*sin(position.z*4.8+position.y);
	vec3 pigment = COLOR.rgb * (0.72 + 0.23*grit + 0.13*tide);
	float wet = 1.0-smoothstep(0.66,0.99,COLOR.a);
	ALBEDO = pigment;
	ROUGHNESS = mix(0.97,0.36,wet);
	SPECULAR = mix(0.12,0.3,wet);       // flat facets: any glossier and a whole pool flashes white
	EMISSION = pigment * (COLOR.a < 0.2 ? 1.2 : 0.22);
}
"""
		stain_material = ShaderMaterial.new()
		stain_material.shader = shader
	return stain_material

static func node_for(sc, name: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = sc.to_mesh()
	node.material_override = material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

# Local-space surfaces travel with the slab as it rises. Leave the centre and pad lane clear.
static func landing(index: int, half: float, thickness: float, upper: bool) -> MeshInstance3D:
	var sc = Sculpt.new(index + (841 if upper else 127))
	var reach := Vector3.RIGHT.rotated(Vector3.UP, (index % 4) * PI / 2)
	var along := reach.cross(Vector3.UP)
	var lip := reach * half + along * ((_r(sc,1,7)-0.5) * half)
	var stain := lip - reach * half * 0.39
	pool(sc,stain + Vector3.UP * 0.04,half * 0.15)
	trail(sc,[stain,lip - reach * 0.5 + along * 0.3,lip],half * 0.12)
	bleed(sc,lip,along,reach,5 if upper else 3,thickness)
	var underside := lip - Vector3.UP * (thickness + 0.03) - reach * 0.65
	sc.blob(underside,Vector3(1.0,0.14,0.85),SETTLED,0.3)
	for k in 4:
		sc.spike(underside + along * k * 0.24,Vector3.DOWN * (0.3 + _r(sc,k,5)),0.11,FRESH)
	if index % 3 == 0:
		bones(sc,stain + along * 1.2,0.9 if not upper else 2.1)
	elif index % 3 == 1:
		growth(sc,lip - Vector3.UP * 0.8,reach,0.6 if not upper else 1.5)
	if upper:
		for j in 9:
			var offset := reach * ((0.32 + 0.64*_r(sc,j,31))*half) + along * ((_r(sc,j,12)-0.5)*1.68*half)
			sc.blob(offset + Vector3.UP*0.035,Vector3(0.8+_r(sc,j,32)*2,0.022,0.5+_r(sc,j,33)*2.1),OLD if j%3 else SETTLED,0.38,2,8)
		trail(sc,[along*half*0.88,along*half*0.53-reach*1.1,along*half*0.3-reach*2.8],0.82)
		cage(sc,underside + along*2,4 + index % 5)
	return node_for(sc,"Landing remains")
