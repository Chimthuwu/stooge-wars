extends SceneTree
# Offline equirectangular skies. Sample a sphere to give the seam and poles
# the same density and noise coordinates as the rest of the sky.
func _initialize():
	for id in ["fogbound","neon_shores","kickflip_district"]:
		var grade: Dictionary = load("res://vault/"+id+"_live.gd").grade()
		var cloud := FastNoiseLite.new()
		cloud.seed = id.hash()
		cloud.frequency = 0.043
		cloud.fractal_octaves = 5
		var img := Image.create(1024,512,false,Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new()
		rng.seed = id.hash()
		var pale := Color("d3e0cf") if id=="fogbound" else Color("ffba83")
		var axis := Vector3(-0.48,0.34,-0.83).normalized()
		if id=="neon_shores":
			pale = Color("ff426b")
			axis = Vector3(0.7,0.42,0.6).normalized()
		for row in 512:
			var elevation := PI*(0.5-row/512.0)
			var h := sin(elevation)
			var r := cos(elevation)
			var sky: Color = grade.sky.lerp(grade.horizon,pow(1.0-maxf(h,0),3))
			for x in 1024:
				var a := x*TAU/1024
				var dir := Vector3(sin(a)*r,h,cos(a)*r)
				var p := dir*55
				var haze := cloud.get_noise_3d(p.x,p.y*3.5,p.z)
				var fine := cloud.get_noise_3d(p.x*4,p.y*16,p.z*4)
				var clouds := smoothstep(-0.32,0.42,haze+fine*0.3)
				var dist := dir.distance_to(axis)
				var edge := smoothstep(0.1,0.11,dist)
				var c := sky.lerp(sky.lightened(0.15),pow(clouds,3))
				if rng.randf()>0.993 and h>0.08 and id!="fogbound":
					c = c.lightened((1-clouds)*rng.randf_range(0.16,0.8))
				c = c.lerp(pale,0.46*exp(-dist*6))
				if dist<0.15:
					var disk := pale.darkened(clampf(0.15+fine*0.28,0,0.5))
					if id=="neon_shores": disk = Color("230f27").lerp(pale,smoothstep(0.081,0.098,dist))
					c = c.lerp(disk,1.0-edge)
				img.set_pixel(x,row,c.lerp(sky.darkened(0.29),clouds*0.68))
		img.generate_mipmaps()
		var out: String = "res://vault/"+id+"_sky.png"
		if img.save_png(out)!=OK:
			quit(1)
			return
		print("Sky ",id)
	quit()
