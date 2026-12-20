extends SceneTree
# Rebuild the playable placeholders using the exact measured rigs, clip grafts
# and stand heights from the creature lab. Run in the editor build only.
const Lab := preload("res://tools/invasion_lib.gd")
const OUT := "res://invasion_art/roster/"
const ORIGINAL := ["giant_mutant","psx_drone","qspider"]

func _initialize():
	bake.call_deferred()

func bake():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var audit = JSON.parse_string(FileAccess.get_file_as_string("res://docs/invasion/audit.json"))
	var done := 0
	for entry in Lab.read_manifest():
		if entry.id in ORIGINAL or entry.id == "egg" or entry.status == "rejected": continue
		var id: String = entry.id
		var rig := Lab.load_entry(entry)
		if not rig:
			push_error("Missing "+id)
			continue
		var holder := Node3D.new()
		holder.name = "Creature"
		root.add_child(holder)
		var mount := Node3D.new()
		mount.name = "Mount"
		holder.add_child(mount)
		mount.add_child(rig)
		Lab.stand(mount,entry,rig)
		var report = audit.filter(func(r): return r.id==id)[0]
		var clips: Dictionary = report.roles
		if clips.walk == "": clips.walk = clips.run if clips.run != "" else clips.idle
		if clips.idle == "": clips.idle = clips.walk
		var player := Lab.player_of(rig)
		var length := 0.95
		var windup := 0.45
		for clip in report.clips:
			if clip.name == clips.attack:
				length = clip.length
				windup = clampf(clip.peak_time, length*0.24, length*0.7)
		if id in ["wolf_mutant","raptor"]:
			for key in ["walk","run"]:
				if clips[key] == "": continue
				var anim := player.get_animation(clips[key])
				for i in anim.get_track_count():
					if anim.track_get_type(i) != Animation.TYPE_POSITION_3D or anim.track_get_key_count(i)<2: continue
					var first: Vector3 = anim.track_get_key_value(i,0)
					var last: Vector3 = anim.track_get_key_value(i,anim.track_get_key_count(i)-1)
					var drift := Vector3(last.x-first.x,0,last.z-first.z)
					for k in anim.track_get_key_count(i):
						anim.track_set_key_value(i,k,anim.track_get_key_value(i,k)-drift*anim.track_get_key_time(i,k)/anim.length)
		player.stop(true)
		# Keep only gameplay clips and bounded textures in the exported scenes.
		for clip in player.get_animation_list():
			if clip not in clips.values() and clip != "RESET":
				var parts := clip.split("/")
				player.get_animation_library(parts[0] if parts.size()>1 else "").remove_animation(parts[-1])
		_prepare_surfaces(rig,id)
		holder.set_meta("motion",{"clips":clips,"length":length,"windup":windup})
		for child in holder.find_children("*","",true,false):
			child.owner = holder
		var scene := PackedScene.new()
		if scene.pack(holder)==OK and ResourceSaver.save(scene, OUT+id+".scn", ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)==OK:
			done += 1
			print("BAKED ",id," ",mount.scale.y," ",mount.position.y)
		holder.free()
	print("RESULT baked ",done)
	quit(0 if done == 45 else 1)

func _prepare_surfaces(rig: Node3D, id: String):
	var textures := {}
	var processed := {}
	for obj in rig.find_children("*","MeshInstance3D",true,false):
		if not obj.mesh: continue
		for i in obj.mesh.get_surface_count():
			var mat = obj.get_active_material(i)
			if not mat is BaseMaterial3D or mat in processed: continue
			processed[mat] = true
			for slot in BaseMaterial3D.TEXTURE_MAX:
				var tex = mat.get_texture(slot)
				if not tex or maxi(tex.get_width(),tex.get_height()) <= 512: continue
				if not textures.has(tex):
					var img: Image = tex.get_image()
					if img.is_compressed(): img.decompress()
					var scale := 512.0/maxi(img.get_width(),img.get_height())
					img.resize(maxi(1,roundi(img.get_width()*scale)),maxi(1,roundi(img.get_height()*scale)),Image.INTERPOLATE_LANCZOS)
					img.generate_mipmaps()
					textures[tex] = ImageTexture.create_from_image(img)
				mat.set_texture(slot,textures[tex])
			if id == "octaminator":
				mat.albedo_color = Color("564576")
				mat.metallic = 0.35
