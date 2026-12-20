extends RefCounted
# Data only. Never resolve filenames, scenes or resources from the document.
const Site = preload("res://arena_site.gd")
const LIMIT = 65536

static func read_package(path: String) -> Dictionary:
	if path.get_extension() != "json" or path.replace("\\","/").begins_with("//"): return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > LIMIT: return {}
	var data = JSON.parse_string(file.get_buffer(LIMIT).get_string_from_utf8())
	return data if valid(data) else {}

static func valid(data) -> bool:
	if not data is Dictionary or data.size()!=8: return false
	for key in ["schema","id","author","revision","blocks","spawns","weapons","route"]:
		if not data.has(key): return false
	if data.schema != 1 or not data.revision is float or data.revision != floor(data.revision) or data.revision < 1 or data.revision > 99999: return false
	for name in [data.id,data.author]:
		if not name is String or name.length()>48 or not name.is_valid_identifier(): return false
	var limits := {"blocks":[0,64],"spawns":[2,16],"weapons":[13,32],"route":[3,96]}
	for key in limits:
		var rows = data[key]
		if not rows is Array or rows.size()<limits[key][0] or rows.size()>limits[key][1]: return false
		var seen := {}
		for row in rows:
			if not row is Array or row.size() != (5 if key=="blocks" else 2): return false
			for v in row:
				if not v is float or not is_finite(v) or absf(v)>30: return false
			if key=="blocks":
				if row[1]-row[0]<0.25 or row[3]-row[2]<0.25 or row[4]<0.25 or row[4]>12: return false
			else:
				var p := Vector2(row[0],row[1])
				if seen.has(p): return false
				seen[p] = true
				for b in data.blocks:
					if Rect2(b[0],b[2],b[1]-b[0],b[3]-b[2]).grow(1).has_point(p): return false
	return true

static func build(parent: Node3D, data: Dictionary) -> Dictionary:
	var s := Site.new()
	s.root = parent
	var wall = s.m(Color("ce6844"))
	s.box(-33,33,-33,33,-2,0,s.m(Color("42536d")))
	preload("res://vault/layout.gd").bounds(s,32,32,wall)
	for b in data.blocks: s.box(b[0],b[1],b[2],b[3],0,b[4],wall)
	for p in data.spawns: s.spawns.append(Vector3(p[0],0.2,p[1]))
	for p in data.weapons: s.spots.append(Vector3(p[0],0.8,p[1]))
	var ids := []
	for p in data.route:
		var id := str(ids.size())
		ids.append(id)
		s.node(id,Vector3(p[0],0,p[1]))
	ids.append("0")
	s.chain(ids)
	var portal: Vector3 = s.spots.pop_back() if s.spots.size()>13 else Vector3(0,0.8,31.5)
	return s.info(-10,{"portal_spot":portal})
