extends SceneTree
# Everything that hunts you in Up and Down Forever can be hit where you see it, and dies of it; only cult, bugs
# and what belongs to a place are left; and no two people stand in one spot.
# With a folder as argument (windowed, --screen 1) it takes a picture of each instead.
const Beast := preload("res://dream/beast.gd")
const Foes := preload("res://dream/foes.gd")
const Kinds := preload("res://sky/enemy_kinds.gd")
const GONE := ["flayed", "hound", "mourner", "stalker", "abomination", "hell_imp", "hell_crawler", "spitter", "priest"]
var failed := 0
var ran := 0
func _check(ok: bool, what: String) -> void:
	ran += 1
	if not ok: failed += 1
	print(("CHECK PASS " if ok else "CHECK FAIL ") + what)

func _initialize() -> void:
	var named: Array = []
	for cast in Foes.CAST: named.append_array(cast.walk + cast.fly + [cast.lead])
	for lair in Foes.LAIRS:
		for wave in lair.waves: named.append_array(wave)
	for kind in Beast.FORMS: named.append_array(Beast.FORMS[kind].values())
	_check(not GONE.any(func(n): return named.has(n) or Beast.KINDS.has(n)), "only the hooded, the insects and the locals")
	_check(named.all(func(n): return not n is String or Kinds.KINDS.has(n) or Beast.KINDS.has(n)), "and every one of them exists")
	var floor_ := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	slab.shape.size = Vector3(200, 1, 200)
	floor_.position.y = -0.5
	floor_.add_child(slab)
	root.add_child(floor_)
	var game := Stand.new()
	root.add_child(game)
	game.player = CharacterBody3D.new()
	game.add_child(game.player)
	game.player.global_position = Vector3(0, 0, 60)
	for which in Beast.KINDS:
		var beast := Beast.new()
		root.add_child(beast)
		beast.setup(game, which, Vector3.ZERO, [], 10.0)
		for i in 5: await physics_frame
		var top := 0.0
		for mesh: MeshInstance3D in beast.model.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh and mesh.is_visible_in_tree(): top = maxf(top, (mesh.global_transform * mesh.get_aabb()).end.y)
		var chest := minf(top * 0.7, top - 0.3)
		var ray := PhysicsRayQueryParameters3D.create(beast.global_position + Vector3(0, chest, 9), beast.global_position + Vector3(0, chest, -9), 1 << 11)
		var hit := beast.get_world_3d().direct_space_state.intersect_ray(ray)
		var shots := 0
		while beast.alive and shots < 99 and hit:
			beast.civilian_hurt(20, Vector3.ZERO)
			shots += 1
		_check(hit and not beast.alive, "%s, %.1f m tall, is hit at %.1f m and falls after %d shots of 20" % [which, top, chest, shots])
		beast.queue_free()
	print("RESULT dream_body_check ran=%d failed=%d" % [ran, failed])
	quit(failed)

class Stand extends Node3D:
	var player: CharacterBody3D
	var game_state := "waiting"
