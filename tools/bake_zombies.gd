extends SceneTree
# Bake the Polyy.AI "3D Zombies Pack" (CC0) into runtime scenes under res://zombie_art/.
# One scene per zombie, normalised to 1.75 m and turned to face -Z, with the five clips
# kept and their loop modes set. Run from the editor build only, with the source pack on Z:.
#   godot_console --headless --path . --script res://tools/bake_zombies.gd

const Lab := preload("res://tools/invasion_lib.gd")
const SRC := "Z:/GITHUB/_ASSETS/invasion_originals/_extracted/polyyai_zombies/3D_Zombies_Pack/3D Zombies Pack/rigged"
const OUT := "res://zombie_art/"
const WANT := 1.75
const CLIPS := {
	"idle": "Zombie Idle", "walk": "Zombie Shamble", "drag": "Zombie Drag",
	"reach": "Zombie Reach", "attack": "Zombie Attack",
}
const LOOPS := ["Zombie Idle", "Zombie Shamble", "Zombie Drag", "Zombie Reach"]


func _initialize():
	bake.call_deferred()


func bake() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var dir := DirAccess.open(SRC)
	if dir == null:
		push_error("missing pack: " + SRC)
		quit(1)
		return
	var names: Array[String] = []
	for f in dir.get_files():
		if f.get_extension().to_lower() == "glb":
			names.append(f.get_basename())
	names.sort()
	var done := 0
	for id in names:
		var model := Lab.load_model(SRC + "/" + id + ".glb")
		if model == null:
			push_error("failed " + id)
			continue
		var player := Lab.player_of(model)
		Lab.rest_skeletons(model)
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
		mount.add_child(model)
		holder.scale = Vector3.ONE * k
		holder.rotation.y = PI          # the models face +Z, the body's forward is -Z
		holder.position.y = -box.position.y * k
		if player:
			for key in LOOPS:
				if player.has_animation(key):
					player.get_animation(key).loop_mode = Animation.LOOP_LINEAR
			for clip in player.get_animation_list():
				if clip not in CLIPS.values() and clip != "RESET":
					var parts := clip.split("/")
					player.get_animation_library(parts[0] if parts.size() > 1 else "").remove_animation(parts[-1])
		_prepare_surfaces(model)
		holder.set_meta("motion", {"clips": CLIPS, "height": WANT})
		for child in holder.find_children("*", "", true, false):
			child.owner = holder
		var scene := PackedScene.new()
		if scene.pack(holder) == OK and ResourceSaver.save(scene, OUT + id + ".scn", ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES) == OK:
			done += 1
			print("BAKED ", id)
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
