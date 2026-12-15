extends "res://tools/city_shot.gd"

var configured := false

func _process(dt: float) -> bool:
	var done := super._process(dt)
	if camera and not configured:
		configured = true
		shots.clear()
		index = -1
		for site in w.districts.sites:
			var p: Vector3 = site.base
			print("DISTRICT ",site.kind," ",p)
			for route in site.routes:
				var last := p+Vector3.BACK*8
				for point in route + [site.finish]:
					assert(point.y-last.y <= 0.91 and point.distance_to(last) < 8.0)
					last = point
			shots.append({"pos":p+Vector3(12,16,15),"look":p+Vector3(0,9,-10),"name":"hub%d"%site.kind,"biome":site.kind})
		_next()
	return done
