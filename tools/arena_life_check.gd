extends SceneTree
# The people and the paint of the inhabited arenas, held against the solid they are meant to be on:
# standing people have a floor under them and no crate round them, seats are the height their
# furniture says over the floor, walkers have ground all the way and nothing through them, and
# every sprayed piece has a wall behind its middle and corners.
#   MAP=12 godot --headless --path . --script res://tools/arena_life_check.gd      (all of them without MAP)
# Headless: says nothing about how any of it looks.

const Corpse := preload("res://corpse.gd")
const LEAST := {7: 60, 8: 200, 10: 300, 12: 80, 13: 400, 14: 60}
var game: Node
var passed := 0
var failed := 0

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

func check(label: String, ok: bool, detail := "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s %s" % ["PASS" if ok else "FAIL", label, detail])

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	if OS.get_environment("FORCE_FAIL") == "1":
		check("forced failure", false)
	var maps: Array = LEAST.keys()
	if OS.get_environment("MAP") != "":
		maps = [int(OS.get_environment("MAP"))]
	for map: int in maps:
		await _map(map)
	print("RESULT arena_life passed=%d failed=%d" % [passed, failed])
	quit(1 if failed or passed == 0 else 0)

func _map(map: int) -> void:
	game.arena_choice = map
	game.mp.bot_count = 0
	game._build_arena()
	for i in 6:
		await physics_frame
	var top: Node3D = game.arena_root
	var space: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	var total := 0
	var standing: Array = []
	var seated: Array = []
	var walking: Array = []
	for crowd in get_nodes_in_group("civilians"):
		if not top.is_ancestor_of(crowd):
			continue
		total += crowd.people.size()
		for p in crowd.people:
			var name := "%s #%d %s" % [p.role, p.number, str(p.home.snapped(Vector3.ONE * 0.1))]
			if p.role in crowd.STANDING:
				crowd._find_feet(p)
				var under := Corpse.ground(space, crowd.to_global(p.home), 0.4, 0.5)
				var gap: float = 9.0 if under.is_empty() else crowd.to_global(p.home).y - under.position.y
				if absf(gap) > 0.16 or not crowd._room(space, p.home):
					standing.append("%s gap %.2f" % [name, gap])
			elif p.role == "sit":
				var feet: Vector3 = crowd.to_global(Vector3(p.home.x, p.seat_height, p.home.z) + Vector3(-sin(p.facing), 0, -cos(p.facing)) * 0.35)
				var floor_ := Corpse.ground(space, feet, 0.02, 2.0)
				var high: float = 9.0 if floor_.is_empty() else feet.y - floor_.position.y
				# A foot may rest on a rail or a kerb, so only air under the feet is a fault.
				if high - p.stool > 0.16:
					seated.append("%s seat %.2f over the floor, drawn for %.2f" % [name, high, p.stool])
			elif p.role == "walk":
				crowd._survey(p)
				for i in p.ground.size():
					var at: Vector3 = p.a.lerp(p.b, float(i) / maxi(1, p.ground.size() - 1))
					at.y = p.ground[i]
					var under := Corpse.ground(space, crowd.to_global(at), 0.3, 0.4)
					if under.is_empty() or not crowd._room(space, at):
						walking.append("%s at %s %s" % [name, str(at.snapped(Vector3.ONE * 0.1)), "no floor" if under.is_empty() else "solid"])
						break
	check("%d has its people" % map, total >= LEAST.get(map, 1), "%d" % total)
	check("%d standing people stand on something, clear of it" % map, standing.is_empty(), str(standing.slice(0, 8)) + " %d" % standing.size())
	check("%d seated people have their feet near a floor" % map, seated.is_empty(), str(seated.slice(0, 8)) + " %d" % seated.size())
	check("%d walkers keep to the ground" % map, walking.is_empty(), str(walking.slice(0, 8)) + " %d" % walking.size())
	var loose: Array = []
	var pieces := 0
	for art: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
		var skin = art.material_override
		if not art.mesh is QuadMesh or not skin is StandardMaterial3D or skin.albedo_texture == null \
				or not ("art/graffiti" in skin.albedo_texture.resource_path or "art/kickflip" in skin.albedo_texture.resource_path):
			continue
		pieces += 1
		var size: Vector2 = art.mesh.size * 0.42
		var out: Vector3 = art.global_basis.z.normalized()
		var held := 0
		for spot in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var at: Vector3 = art.global_transform * Vector3(spot.x * size.x, spot.y * size.y, 0)
			if not Corpse.still(space, at + out * 0.12, at - out * 0.3).is_empty() or _drawn(top, art, at + out * 0.02, at - out * 0.3):
				held += 1
		if held < 4:
			loose.append("%s %d/5 %s" % [str(art.global_position.snapped(Vector3.ONE * 0.1)), held, skin.albedo_texture.resource_path.get_file()])
	if pieces:
		check("%d every piece is on a wall" % map, loose.is_empty(), str(loose.slice(0, 10)) + " %d of %d" % [loose.size(), pieces])

# Some walls are a panel that is only drawn (the Vice sewer's, a train's side): is there a face behind the paint?
var _faces := {}
func _drawn(top: Node, art: MeshInstance3D, from: Vector3, to: Vector3) -> bool:
	if _faces.is_empty():
		for m: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
			if m.mesh != null and not m.mesh is QuadMesh and m.is_visible_in_tree():
				_faces[m] = [m.global_transform * m.get_aabb(), null]
	for m: MeshInstance3D in _faces:
		var entry: Array = _faces[m]
		if m == art or not (entry[0] as AABB).grow(0.05).intersects_segment(from, to):
			continue
		if entry[1] == null:
			entry[1] = m.mesh.generate_triangle_mesh()
		if entry[1] == null:
			continue
		var back := m.global_transform.affine_inverse()
		if not (entry[1] as TriangleMesh).intersect_segment(back * from, back * to).is_empty():
			return true
	return false
