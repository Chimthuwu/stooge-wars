extends SceneTree
# Offline authoring pass. Keep physics and markers in a native scene and export
# the joined architecture as glTF for the normal Godot import pipeline.
const Site = preload("res://arena_site.gd")

func _initialize():
	for id in MapCatalog.VAULT.values() + ["template"]:
		if not OS.get_cmdline_user_args().is_empty() and not id in OS.get_cmdline_user_args(): continue
		var path := "res://vault/%s" % id
		if id != "template" and load(path + ".gd").get_script_constant_map().get("RUNTIME", false):
			continue
		var site := Site.new()
		site.root = Node3D.new()
		site.root.name = id
		var extra := {}
		if id=="template":
			var sample = preload("res://vault/package.gd")
			var info = sample.build(site.root,sample.read_package("res://vault/relay.json"))
			extra = {"portal_spot":info.portal_spot}
			site.spawns = info.spawn_points
			site.spots = info.weapon_spots
			site.nav = info.nav_nodes
			site.edges = info.nav_edges
		else:
			extra = load(path + ".gd").build(site)
			preload("res://vault/streets.gd").tile_boxes(site.root)
			Site.join_static(site.root)
			var art := Node3D.new()
			art.name = "Architecture"
			for child in site.root.get_children():
				if child is MeshInstance3D:
					child.reparent(art, false)
					child.mesh.surface_set_material(0, child.material_override)
					child.material_override = null
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_scene(art, state) != OK or doc.write_to_filesystem(state, path + ".glb") != OK:
				quit(1)
				return
			art.free()
		for group in ["spawn", "weapon", "node", "road", "bay", "pickup"]:
			var data = {"spawn":site.spawns, "weapon":site.spots, "node":site.nav, "road":site.vnodes, "bay":site.vspawns, "pickup":site.pickups}[group]
			for key in (data.keys() if data is Dictionary else range(data.size())):
				var mark := Marker3D.new()
				mark.name = group + "_" + str(key)
				mark.set_meta("role", group)
				mark.set_meta("id", str(key))
				var value = data[key]
				if value is Dictionary:
					mark.set_meta("kind", value.kind)
					mark.rotation.y = value.get("yaw", 0.0)
					mark.position = value.pos
				else:
					mark.position = value
				site.root.add_child(mark)
		site.root.set_meta("routes", {"edges":site.edges, "vedges":site.vedges, "ramps":site.ramps, "extra":extra})
		for child in site.root.find_children("*", "", true, false):
			child.owner = site.root
		var scene := PackedScene.new()
		if scene.pack(site.root) != OK or ResourceSaver.save(scene, path + ".tscn") != OK:
			quit(1)
			return
		print("Baked ", id)
		site.root.free()
	quit()
