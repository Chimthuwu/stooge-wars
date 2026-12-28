extends SceneTree
# Run after tools/make_bayou_signs.py. Self-contained texture for exported builds.
func _initialize() -> void:
	var image := Image.load_from_file("res://.godot/bayou_boards.png")
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://.godot/bayou_boards.json"))
	if image == null or not index is Dictionary or index.size() != 42:
		quit(1)
		return
	image.generate_mipmaps()
	var atlas := PortableCompressedTexture2D.new()
	atlas.keep_compressed_buffer = true
	atlas.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	atlas.set_meta("boards", index)
	quit(ResourceSaver.save(atlas, "res://art/bayou/lettering.res"))
