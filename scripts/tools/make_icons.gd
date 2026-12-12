extends SceneTree
## Tool: rasterise icon.svg into launcher PNGs. Run:
##   godot --headless --path . --script res://scripts/tools/make_icons.gd

func _init() -> void:
	var tex: Texture2D = load("res://icon.svg")
	if tex == null:
		print("ICON_FAIL")
		quit(1)
		return
	var img: Image = tex.get_image()
	if img == null:
		print("ICON_FAIL")
		quit(1)
		return
	img.convert(Image.FORMAT_RGBA8)
	var sizes := {"res://icon_192.png": 192, "res://icon_432.png": 432, "res://icon_512.png": 512}
	for path in sizes:
		var copy := img.duplicate()
		copy.resize(int(sizes[path]), int(sizes[path]), Image.INTERPOLATE_BILINEAR)
		copy.save_png(ProjectSettings.globalize_path(path))
	print("ICON_OK")
	quit(0)
