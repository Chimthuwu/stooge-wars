extends SceneTree
# Bake the Polyy.AI "3D Zombies Pack" (CC0) into runtime scenes under res://zombie_art/.
# One scene per zombie, normalised to 1.75 m and turned to face -Z, with the five Polyy clips kept
# and their loop modes set. The pack has no run, crawl, death or hit clip, so those are retargeted
# onto every zombie from two more zombie rigs (tools/zombie_retarget.gd):
#   run                         "Animated Zombie" by Quaternius, CC-BY 3.0 (poly.pizza/m/jkrEvQZb8J)
#   crawl, crawl_fast, death,   "Zombie" by bachosoftdesign, CC-BY 3.0 (poly.pizza/m/xqEzosAVYX)
#   death_b, hit, scream, crawl_bite, headbutt
# Each scene's "motion" meta records the clip names and the ground speed every locomotion clip was
# animated for ("speeds", m/s at 1.75 m), so the game can play a stride at the speed it is moving.
# Run from the editor build only, with the source packs on Z:.
#   godot_console --headless --path . --script res://tools/bake_zombies.gd

const Lab := preload("res://tools/invasion_lib.gd")
const Retarget := preload("res://tools/zombie_retarget.gd")
const SRC := "Z:/GITHUB/_ASSETS/invasion_originals/_extracted/polyyai_zombies/3D_Zombies_Pack/3D Zombies Pack/rigged"
const DONORS := "Z:/GITHUB/_ASSETS/invasion_originals/polypizza_singles/"
const OUT := "res://zombie_art/"
const WANT := 1.75
const CLIPS := {
	"idle": "Zombie Idle", "walk": "Zombie Shamble", "drag": "Zombie Drag",
	"reach": "Zombie Reach", "attack": "Zombie Attack",
}
const LOOPS := ["Zombie Idle", "Zombie Shamble", "Zombie Drag", "Zombie Reach"]
# key -> [donor file, donor clip, loops]
const GRAFTS := {
	"run": ["Animated_Zombie_jkrEvQZb8J.glb", "Zombie|ZombieRun", true],
	"stride": ["Animated_Zombie_jkrEvQZb8J.glb", "Zombie|ZombieWalk", true],
	"lurch": ["Zombie_xqEzosAVYX.glb", "Armature|Walk", true],
	"lurch_b": ["Zombie_xqEzosAVYX.glb", "Armature|Walk2", true],
	"crawl": ["Zombie_xqEzosAVYX.glb", "Armature|Crawl", true],
	"crawl_fast": ["Zombie_xqEzosAVYX.glb", "Armature|Running_Crawl", true],
	"crawl_bite": ["Zombie_xqEzosAVYX.glb", "Armature|Bite_ground", false],
	"death": ["Zombie_xqEzosAVYX.glb", "Armature|Die", false],
	"death_b": ["Zombie_xqEzosAVYX.glb", "Armature|Die2", false],
	"hit": ["Zombie_xqEzosAVYX.glb", "Armature|Hit_reaction", false],
	"scream": ["Zombie_xqEzosAVYX.glb", "Armature|Scream", false],
	"headbutt": ["Zombie_xqEzosAVYX.glb", "Armature|Headbutt", false],
}
const LOCOMOTION := ["walk", "drag", "reach", "stride", "lurch", "lurch_b", "run", "crawl", "crawl_fast"]

var donors := {}


func _initialize():
	bake.call_deferred()


func _donor(file: String) -> Array:
	if not donors.has(file):
		var m := Lab.load_model(DONORS + file)
		if m:
			root.add_child(m)   # an AnimationPlayer outside the tree does not pose its skeleton
			m.position = Vector3(0, -100, 0)
		donors[file] = [m, Lab.player_of(m)] if m else [null, null]
	return donors[file]


func _track_base(player: AnimationPlayer) -> String:
	for name in player.get_animation_list():
		var a := player.get_animation(name)
		for t in a.get_track_count():
			var path := str(a.track_get_path(t))
			if path.contains(":"):
				return path.get_slice(":", 0)
	return "Skeleton3D"


func bake() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var only := OS.get_cmdline_user_args()
	var dir := DirAccess.open(SRC)
	if dir == null:
		push_error("missing pack: " + SRC)
		quit(1)
		return
	var names: Array[String] = []
	for f in dir.get_files():
		if f.get_extension().to_lower() == "glb" and (only.is_empty() or f.get_basename() in only):
			names.append(f.get_basename())
	names.sort()
	var done := 0
	for id in names:
		var model := Lab.load_model(SRC + "/" + id + ".glb")
		if model == null:
			push_error("failed " + id)
			continue
		root.add_child(model)
		var player := Lab.player_of(model)
		Lab.rest_skeletons(model)
		var clips := CLIPS.duplicate()
		if player:
			var base := _track_base(player)
			var library := AnimationLibrary.new()
			for key in GRAFTS:
				var g: Array = GRAFTS[key]
				var donor := _donor(g[0])
				if donor[0] == null:
					continue
				var anim := Retarget.retarget(donor[0], donor[1], g[1], model, base)
				if anim == null:
					push_warning("no graft %s for %s" % [key, id])
					continue
				anim.loop_mode = Animation.LOOP_LINEAR if g[2] else Animation.LOOP_NONE
				library.add_animation(key, anim)
				clips[key] = "x/" + key
			player.add_animation_library("x", library)
		var meshes := Lab.gather_meshes(model, 700)
		Lab.pose_at(model, player, CLIPS.idle, 0.0)
		var box := Lab.bounds_of(Lab.pose_points(meshes))
		var native := maxf(box.size.y, 0.001)
		var k := WANT / native
		var holder := Node3D.new()
		holder.name = "Zombie"
		root.add_child(holder)
		var mount := Node3D.new()
		mount.name = "Mount"
		holder.add_child(mount)
		model.reparent(mount, false)
		holder.scale = Vector3.ONE * k
		holder.rotation.y = PI          # the models face +Z, the body's forward is -Z
		holder.position.y = -box.position.y * k
		var speeds := {}
		if player:
			for key in LOOPS:
				if player.has_animation(key):
					player.get_animation(key).loop_mode = Animation.LOOP_LINEAR
			for clip in player.get_animation_list():
				if clip not in clips.values() and clip != "RESET":
					var parts := clip.split("/")
					player.get_animation_library(parts[0] if parts.size() > 1 else "").remove_animation(parts[-1])
			for key in LOCOMOTION:
				if clips.has(key):
					speeds[key] = snappedf(Retarget.natural_speed(holder, model, player, clips[key], key.begins_with("crawl")), 0.01)
			Lab.rest_skeletons(model)
		_prepare_surfaces(model)
		holder.set_meta("motion", {"clips": clips, "height": WANT, "speeds": speeds})
		for child in holder.find_children("*", "", true, false):
			child.owner = holder
		var scene := PackedScene.new()
		if scene.pack(holder) == OK and ResourceSaver.save(scene, OUT + id + ".scn", ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES) == OK:
			done += 1
			print("BAKED ", id, " speeds ", speeds)
		holder.free()
	print("RESULT baked ", done)
	quit(0 if done == names.size() else 1)


func _prepare_surfaces(rig: Node3D) -> void:
	var textures := {}
	var processed := {}
	for obj in rig.find_children("*", "MeshInstance3D", true, false):
		if not obj.mesh:
			continue
		for i in obj.mesh.get_surface_count():
			var mat: Material = obj.get_active_material(i)
			if not mat is BaseMaterial3D or mat in processed:
				continue
			processed[mat] = true
			var base := mat as BaseMaterial3D
			# The pack marks every surface fully metallic. With no reflection probes the Compatibility
			# renderer draws metal as black, so the zombies came out as silhouettes: skin and cloth.
			base.metallic = 0.0
			base.metallic_texture = null
			base.metallic_specular = 0.35
			base.roughness = 0.82
			base.rim_enabled = true
			base.rim = 0.25
			base.rim_tint = 0.6
			for slot in BaseMaterial3D.TEXTURE_MAX:
				var tex: Texture2D = base.get_texture(slot)
				if not tex or maxi(tex.get_width(), tex.get_height()) <= 512:
					continue
				if not textures.has(tex):
					var img: Image = tex.get_image()
					if img.is_compressed():
						img.decompress()
					var scale := 512.0 / maxi(img.get_width(), img.get_height())
					img.resize(maxi(1, roundi(img.get_width() * scale)), maxi(1, roundi(img.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
					img.generate_mipmaps()
					textures[tex] = ImageTexture.create_from_image(img)
				base.set_texture(slot, textures[tex])
