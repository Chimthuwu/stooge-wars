extends RefCounted
# Paint on walls, for every arena. A piece is lettering cut out of nothing and laid 3 cm off a real
# surface; the caller gives the surface's size and the piece is made to fit inside it, so none can
# hang past an edge. art/graffiti is painted by tools/make_graffiti_art.py, art/kickflip by
# tools/make_kickflip_art.py. Nothing here collides.

const OFF := 0.03
# Big work, small work, and big work gone old. Neighbours in a list are different hands, and new
# names are only ever added at the end of NAMES' folders, never renamed.
const PIECES := ["piece_hellman", "mural_6", "piece_greedo", "piece_doz", "mural_0", "piece_slooma", "piece_gleegack", "mural_3",
	"piece_dixon", "piece_chimi", "mural_5", "piece_skullfuck", "piece_gooch", "mural_1", "stencil_doz", "old_gleegack", "mural_4", "piece_peta", "mural_7"]
const TAGS := ["tag_hellman", "tag_greedo", "tag_0", "tag_dixon", "tag_gooch", "tag_gleegack", "tag_2", "tag_slooma", "tag_doz", "tag_chimi", "tag_4", "tag_peta", "tag_skullfuck"]
const WORN := ["old_hellman", "stencil_doz", "old_gleegack", "piece_peta", "old_doz", "stencil_gooch", "old_dixon"]

static var _mats := {}

static func path(name: String) -> String:
	var own := "res://art/graffiti/%s.png" % name
	return own if ResourceLoader.exists(own) else "res://art/kickflip/%s.png" % name

# Lists are walked with a stride that visits every piece before one comes round again.
static func piece(n: int) -> String:
	return PIECES[posmod(n * 7, PIECES.size())]

static func tag(n: int) -> String:
	return TAGS[posmod(n * 5, TAGS.size())]

static func worn(n: int) -> String:
	return WORN[posmod(n * 3, WORN.size())]

static func material(name: String, glow := 0.12) -> StandardMaterial3D:
	var key := "%s %.2f" % [name, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		var picture: Texture2D = load(path(name))
		m.albedo_texture = picture
		m.roughness = 0.95
		if glow > 0.0:
			m.emission_enabled = true
			m.emission_texture = picture
			m.emission = Color.BLACK
			m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
			m.emission_energy_multiplier = glow
		if not name.begins_with("poster"):
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
		_mats[key] = m
	return _mats[key]

# `at` is the middle of the free wall, `out` the way the wall faces, `room` how much wall there is
# (width, height). `up` is which way is up along the surface, for banks and floors.
static func spray(parent: Node3D, name: String, at: Vector3, out: Vector3, room: Vector2, up := Vector3.UP, glow := 0.12) -> MeshInstance3D:
	var mat := material(name, glow)
	var picture := mat.albedo_texture
	var ratio := float(picture.get_height()) / picture.get_width()
	var width := minf(room.x, room.y / ratio)
	var quad := QuadMesh.new()
	quad.size = Vector2(width, width * ratio)
	var node := MeshInstance3D.new()
	node.name = "Art"
	node.mesh = quad
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var z := out.normalized()
	var x := up.cross(z).normalized()
	node.transform = Transform3D(Basis(x, z.cross(x), z), at + z * OFF)
	parent.add_child(node)
	return node
