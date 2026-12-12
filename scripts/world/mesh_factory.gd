class_name MeshFactory
## ---------------------------------------------------------------------------
## Procedural low-poly meshes. No external models: every prop is built from
## Godot primitives with shared, cached materials (small APK, few draw calls).
## ---------------------------------------------------------------------------

static var _mat_cache: Dictionary = {}


static func mat(color: Color, emission := 0.0, unshaded := false) -> StandardMaterial3D:
	var key := "%s|%.2f|%s" % [color.to_html(), emission, str(unshaded)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.75
	m.metallic = 0.15
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cache[key] = m
	return m


static func box(size: Vector3, color: Color, emissive := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(color, emissive)
	return mi


static func cyl(radius: float, height: float, color: Color, sides := 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat(color)
	return mi


static func prism(size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = mat(color)
	return mi


## One server rack (body + front panel + LED bars) - used as MultiMesh source.
static func rack_mesh() -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.78, 1.7, 0.72)
	return bm


static func panel_mesh() -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.66, 1.34, 0.04)
	return bm


static func led_mesh() -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.035, 0.05)
	return bm


## Air conditioning unit.
static func ac_unit(accent: Color) -> Node3D:
	var n := Node3D.new()
	var body := box(Vector3(1.0, 0.75, 0.7), Color("#31445c"))
	body.position.y = 0.38
	n.add_child(body)
	var vent := box(Vector3(0.86, 0.5, 0.04), Color("#0d1724"))
	vent.position = Vector3(0, 0.4, 0.36)
	n.add_child(vent)
	var led := box(Vector3(0.12, 0.04, 0.02), accent, 2.0)
	led.position = Vector3(0.3, 0.66, 0.37)
	n.add_child(led)
	return n


## Solar panel on a small frame.
static func solar_panel(accent: Color) -> Node3D:
	var n := Node3D.new()
	var p := box(Vector3(1.1, 0.05, 0.7), Color("#1b3a63"))
	p.position.y = 0.55
	p.rotation.x = deg_to_rad(-18.0)
	n.add_child(p)
	var cell := box(Vector3(1.02, 0.02, 0.62), accent, 0.35)
	cell.position = Vector3(0, 0.58, 0.0)
	cell.rotation.x = deg_to_rad(-18.0)
	n.add_child(cell)
	var leg := box(Vector3(0.06, 0.55, 0.06), Color("#233246"))
	leg.position.y = 0.27
	n.add_child(leg)
	return n


## Diesel generator with exhaust.
static func generator() -> Node3D:
	var n := Node3D.new()
	var body := box(Vector3(1.5, 0.9, 1.0), Color("#4a3b2c"))
	body.position.y = 0.45
	n.add_child(body)
	var grille := box(Vector3(1.2, 0.4, 0.04), Color("#20180f"))
	grille.position = Vector3(0, 0.55, 0.51)
	n.add_child(grille)
	var pipe := cyl(0.09, 0.7, Color("#6b6b6b"), 8)
	pipe.position = Vector3(0.55, 1.15, -0.3)
	n.add_child(pipe)
	var lamp := box(Vector3(0.12, 0.1, 0.05), Color("#ffd166"), 1.8)
	lamp.position = Vector3(-0.5, 0.75, 0.52)
	n.add_child(lamp)
	return n


## Battery bank cabinet.
static func battery_bank(accent: Color) -> Node3D:
	var n := Node3D.new()
	var body := box(Vector3(1.2, 1.1, 0.65), Color("#20313f"))
	body.position.y = 0.55
	n.add_child(body)
	for i in range(3):
		var cell := box(Vector3(0.9, 0.16, 0.04), accent, 0.9)
		cell.position = Vector3(0, 0.25 + i * 0.3, 0.34)
		n.add_child(cell)
	return n


## Warehouse / storage building.
static func warehouse(level: int) -> Node3D:
	var n := Node3D.new()
	var h: float = 1.6 + level * 0.18
	var body := box(Vector3(3.2, h, 2.2), Color("#2a3b4d"))
	body.position.y = h / 2.0
	n.add_child(body)
	var roof := prism(Vector3(3.3, 0.6, 2.3), Color("#1b2836"))
	roof.position.y = h + 0.3
	n.add_child(roof)
	var door := box(Vector3(1.0, 1.1, 0.05), Color("#101a24"))
	door.position = Vector3(0, 0.55, 1.11)
	n.add_child(door)
	var strip := box(Vector3(2.6, 0.06, 0.03), Color("#2ce8f5"), 1.6)
	strip.position = Vector3(0, h - 0.3, 1.12)
	n.add_child(strip)
	return n


## Generic office / lab / SOC tower. Windows glow with the accent colour.
static func tower(level: int, accent: Color, wide := 1.6) -> Node3D:
	var n := Node3D.new()
	if level <= 0:
		return n
	var h: float = 1.2 + level * 0.55
	var body := box(Vector3(wide, h, wide), Color("#22333f"))
	body.position.y = h / 2.0
	n.add_child(body)
	for floor in range(mini(level, 6)):
		var win := box(Vector3(wide * 0.8, 0.1, 0.04), accent, 1.2 if floor % 2 == 0 else 0.4)
		win.position = Vector3(0, 0.5 + floor * 0.5, wide / 2.0 + 0.02)
		n.add_child(win)
	var cap := box(Vector3(wide * 1.1, 0.08, wide * 1.1), Color("#2ce8f5"), 1.4)
	cap.position.y = h + 0.05
	n.add_child(cap)
	return n


## Cable bundle lying on the floor.
static func cable(length: float, color: Color) -> MeshInstance3D:
	var mi := box(Vector3(0.05, 0.035, length), color, 0.6)
	return mi
