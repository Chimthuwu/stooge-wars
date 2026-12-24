extends SceneTree
# Prints what horizon/profiles.gd needs to know about each arena: the walkable extent, the built extent,
# the ground and any water. Diagnostic.
#   godot --headless --path . --script res://tools/horizon_probe.gd -- 0,1,3

var game
var maps: Array = []
var at := 0
var wait := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for part in (args[0] if args.size() > 0 else "0").split(","):
		maps.append(int(part))
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)

func _process(_d: float) -> bool:
	if game.warming: return false
	if wait > 0:
		wait -= 1
		return false
	if at >= maps.size():
		quit(0)
		return true
	if wait == 0 and game.get_meta("probe_built", -1) != at:
		game.arena_choice = maps[at]
		game.mp.bot_count = 0
		game._build_arena()
		game.set_meta("probe_built", at)
		wait = 30
		return false
	var info: Dictionary = game.arena_info
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for p in info.get("nav_nodes", {}).values() + info.get("spawn_points", []) + info.get("vehicle_nodes", {}).values():
		lo = lo.min(p)
		hi = hi.max(p)
	var box := AABB()
	var first := true
	var waters := []
	for node in game.arena_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null: continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		var lname := String(mi.name).to_lower()
		if lname.contains("sea") or lname.contains("water") or lname.contains("ocean") or mi.mesh is PlaneMesh:
			if b.size.x * b.size.z > 2000.0:
				waters.append([mi.name, snappedf(b.position.y + b.size.y * 0.5, 0.1), Vector2(snappedf(b.position.x, 1), snappedf(b.position.z, 1)), Vector2(snappedf(b.size.x, 1), snappedf(b.size.z, 1))])
		if b.size.length() > 6000.0: continue
		box = b if first else box.merge(b)
		first = false
	print("PROBE map=%d walk=%s..%s built=%s..%s waters=%s far=%s fog=%s" % [maps[at], lo.snapped(Vector3.ONE), hi.snapped(Vector3.ONE), box.position.snapped(Vector3.ONE), box.end.snapped(Vector3.ONE), waters, game.camera.far, game.world_environment.environment.fog_density])
	at += 1
	game.set_meta("probe_built", -1)
	return false
