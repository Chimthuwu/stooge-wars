extends SceneTree
# Draws each sky world from above and from the side, to check that no two look alike.
#   godot --headless --path . --script res://tools/map.gd -- <output folder>

const WORLDS := {"tower_city": "res://sky/tower_city.gd", "great_tree": "res://sky/great_tree.gd"}
const ArenaBuilder := preload("res://arena_builder.gd")
const SPAN := 300.0      # metres each way from the middle
const PX := 600

class Stub:
	var ArenaBuilder = preload("res://arena_builder.gd")
	var jump_pads: Array = []
	var camera = null
	var player = null
	var game_state := "map"
	var mp = null
	func _tone_sound(_a, _b): return null

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else "."
	for name in WORLDS:
		var world = load(WORLDS[name]).new()
		world.game = Stub.new()
		root.add_child(world)
		world.setup(world.game)
		var reach := ceili(SPAN / world.CHUNK.x)
		for x in range(-reach, reach):
			for y in range(int(450.0 / world.CHUNK.y), int(760.0 / world.CHUNK.y)):
				for z in range(-reach, reach):
					if not world.chunks.has(Vector3i(x, y, z)):
						world.build_chunk(Vector3i(x, y, z))
		var above := Image.create(PX, PX, false, Image.FORMAT_RGB8)
		var side := Image.create(PX, PX, false, Image.FORMAT_RGB8)
		# The moon's ground is a mesh, far above what the maps cover.
		var solids: Array = world.find_children("*", "CollisionShape3D", true, false).filter(func(s): return not s.shape is ConcavePolygonShape3D)
		# Lowest first, so what is higher draws on top.
		solids.sort_custom(func(a, b): return _at(a, world).origin.y < _at(b, world).origin.y)
		for solid in solids:
			var place := _at(solid, world)
			var size := Vector3.ZERO
			if solid.shape is BoxShape3D:
				size = solid.shape.size
				var turned := absf(sin(place.basis.get_euler().y))
				size = Vector3(lerpf(size.x, size.z, turned), size.y, lerpf(size.z, size.x, turned))
			elif solid.shape is SphereShape3D:
				size = Vector3.ONE * solid.shape.radius * 2.0
			else:
				size = Vector3(solid.shape.radius * 2.0, solid.shape.height, solid.shape.radius * 2.0)
			var shade := clampf((place.origin.y - 450.0) / 300.0, 0.15, 1.0)
			var colour := Color(shade, shade * 0.8, 1.0 - shade * 0.6)
			_draw(above, place.origin.x, place.origin.z, size.x, size.z, colour)
			_draw(side, place.origin.x, 600.0 - place.origin.y, size.x, size.y, colour)
		above.save_png(folder.path_join(name + "_above.png"))
		side.save_png(folder.path_join(name + "_side.png"))
		print("%s: %d solid pieces" % [name, solids.size()])
		world.free()
	quit()

func _at(solid: Node3D, world: Node) -> Transform3D:
	var place := solid.transform
	var node := solid.get_parent()
	while node != world:
		place = node.transform * place
		node = node.get_parent()
	return place

func _draw(image: Image, x: float, y: float, w: float, h: float, colour: Color) -> void:
	var scale := PX / (SPAN * 2.0)
	var box := Rect2i(int((x - w * 0.5 + SPAN) * scale), int((y - h * 0.5 + SPAN) * scale), maxi(1, int(w * scale)), maxi(1, int(h * scale)))
	box = box.intersection(Rect2i(0, 0, PX, PX))
	if box.has_area():
		image.fill_rect(box, colour)
