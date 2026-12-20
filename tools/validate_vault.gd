extends SceneTree
const Vault = preload("res://vault/vault_builder.gd")
const Package = preload("res://vault/package.gd")
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size():
		var valid := not Package.read_package(args[0]).is_empty()
		print("Package accepted" if valid else "Package rejected")
		quit(0 if valid else 1)
		return
	var failures := 0
	var sample := Package.read_package("res://vault/relay.json")
	if sample.is_empty():
		quit(1)
		return
	for key in ["script","pck","url","resource"]:
		var invalid := sample.duplicate(true)
		invalid[key] = "res://Main.tscn"
		if Package.valid(invalid): failures += 1
	if not Package.read_package("untrusted.pck").is_empty(): failures += 1
	var template := preload("res://vault/template.tscn").instantiate()
	var reader := Vault.new()
	if not reader.read_markers(template,MapCatalog.ORBITAL_SIEGE): failures += 1
	reader.free()
	template.free()
	var seen := {}
	for index in MapCatalog.VAULT:
		var id = MapCatalog.VAULT[index]
		var v = Vault.prepare(index)
		if not v or seen.has(id):
			failures += 1
			push_error("Duplicate or missing map: "+id)
			continue
		seen[id] = true
		for r in v.info.ramps:
			if not r.entry.is_finite() or not r.landing.is_finite() or absf(r.entry.y-r.landing.y) > sin(deg_to_rad(25))*r.entry.distance_to(r.landing):
				push_error("Bad ramp in "+id)
				failures += 1
		print(id, " ", v.info.weapon_spots.size(), " weapon spots")
		v.free()
	print("RESULT validate_vault failed=",failures)
	quit(1 if failures or seen.is_empty() else 0)
