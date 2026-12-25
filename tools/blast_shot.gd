extends SceneTree
# The Grenadier's explosion (blast_fx.gd) in a real window, frame by frame (diagnostic, no pass/fail):
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/blast_shot.gd -- <output folder> [map]
# Stands on the map, sets one off on the ground 12 m ahead and saves it at several moments, then one
# in the air and one seen from close by.

const MapCatalog = preload("res://map_catalog.gd")
const BlastFx = preload("res://blast_fx.gd")
const MOMENTS := [0.03, 0.1, 0.2, 0.35, 0.6, 1.0, 1.6, 2.4]

var g: Node
var out := "user://blastshots"
var map := MapCatalog.BLACKWATER_LOCK

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		map = int(args[1])
	DirAccess.make_dir_recursive_absolute(out)
	g = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	_run.call_deferred()

func _save(name: String) -> void:
	await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [ProjectSettings.globalize_path(out), name])
	print("SHOT ", name)

func _run() -> void:
	while g.warming:
		await process_frame
	g.mp.bot_count = 0
	g.screen.pending_map = map
	g._choose_arena(map)
	g._start_match()
	for i in 900:
		await process_frame
		if g.game_state == "playing" and g.arena_choice == map:
			break
	for i in 120:
		await process_frame
	var eye: Vector3 = g.camera.global_position
	var forward: Vector3 = -g.camera.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for take in ["ground", "air", "close"]:
		var dist := 12.0 if take != "close" else 6.0
		var probe := eye + forward * dist
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe + Vector3.UP * 0.3, probe - Vector3.UP * 30.0, 1))
		var at: Vector3 = hit.position if not hit.is_empty() else probe
		if take == "air":
			at += Vector3.UP * 4.0
		g.player.velocity = Vector3.ZERO
		BlastFx.spawn(g.arena_root, at + Vector3.UP * 0.1, 1.0)
		var start := Time.get_ticks_msec()
		for moment in MOMENTS:
			while (Time.get_ticks_msec() - start) / 1000.0 < moment:
				await process_frame
			await _save("%s_%02d_%s" % [take, map, str(moment).replace(".", "_")])
		for i in 200:
			await process_frame
	quit(0)
