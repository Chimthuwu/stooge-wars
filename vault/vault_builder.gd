extends Node3D

const Site = preload("res://arena_site.gd")
var info: Dictionary

static func connected(nodes: Dictionary, edges: Array) -> bool:
	if nodes.is_empty(): return false
	var graph := {}
	for id in nodes: graph[id] = []
	for edge in edges:
		if edge.size() != 2 or not graph.has(edge[0]) or not graph.has(edge[1]): return false
		graph[edge[0]].append(edge[1])
		graph[edge[1]].append(edge[0])
	var todo := [nodes.keys()[0]]
	var seen := {}
	while not todo.is_empty():
		var id = todo.pop_back()
		if seen.has(id): continue
		seen[id] = true
		todo.append_array(graph[id])
	return seen.size() == nodes.size()

static func prepare(index: int):
	var path := "res://vault/" + str(MapCatalog.VAULT[index])
	for ext in [".tscn",".glb"]:
		if not ResourceLoader.exists(path + ext): return null
	var scene := load(path + ".tscn") as PackedScene
	var art := load(path + ".glb") as PackedScene
	if not scene or not art: return null
	var vault = new()
	vault.name = "Vault"
	var level := scene.instantiate()
	vault.add_child(level)
	if not vault.read_markers(level, index):
		vault.free()
		return null
	vault.add_child(art.instantiate())
	var effects = load(path + "_live.gd").new()
	effects.name = "Live"
	vault.add_child(effects)
	return vault

func read_markers(level: Node, index: int) -> bool:
	var s := Site.new()
	var ids := {}
	for m in level.get_children():
		if not m is Marker3D: continue
		var id := str(m.get_meta("id", ""))
		var role := str(m.get_meta("role", ""))
		var key := role + "/" + id
		if id.is_empty() or ids.has(key) or not m.transform.is_finite(): return false
		ids[key] = true
		match role:
			"spawn": s.spawns.append(m.position)
			"weapon": s.spots.append(m.position)
			"node": s.node(id,m.position)
			"road": s.vnode(id,m.position)
			"pickup":
				if m.get_meta("kind","") not in ["health","sniper","rail","launcher","shotgun"]: return false
				s.pickups.append({"pos":m.position,"kind":m.get_meta("kind"),"fixed":true})
			"bay":
				if m.get_meta("kind","") not in ["car","bike"]: return false
				s.vspawns.append({"pos":m.position,"kind":m.get_meta("kind"),"yaw":m.rotation.y})
			_: return false
	if s.spawns.size() < 2 or s.spots.size() < 13: return false
	var routes: Dictionary = level.get_meta("routes",{})
	s.edges = routes.get("edges",[])
	s.vedges = routes.get("vedges",[])
	s.ramps = routes.get("ramps",[])
	if not connected(s.nav,s.edges): return false
	if MapCatalog.has_vehicles(index) and (s.vspawns.is_empty() or not connected(s.vnodes,s.vedges)): return false
	info = s.info(-15, routes.get("extra",{}))
	return true

static func grade(index: int) -> Dictionary:
	return load("res://vault/%s_live.gd" % MapCatalog.VAULT[index]).grade()

static func panorama(look: Dictionary) -> Texture2D:
	if look.has("panorama") and ResourceLoader.exists(look.panorama):
		return load(look.panorama)
	var image := Image.create(128,64,false,Image.FORMAT_RGB8)
	for y in 64:
		image.fill_rect(Rect2i(0,y,128,1),look.sky.lerp(look.horizon,smoothstep(0,32,y)))
	return ImageTexture.create_from_image(image)
