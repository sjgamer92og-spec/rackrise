class_name DataCenter3D
extends Node3D
## ---------------------------------------------------------------------------
## The 2.5D hall: a real 3D scene with an orthographic isometric camera.
## Racks use MultiMesh instancing, props are pooled nodes rebuilt only when the
## hardware changes. Touch: tap = select rack, drag = pan, pinch = zoom,
## long-press = info.
## ---------------------------------------------------------------------------

var cam: Camera3D
var world: Node3D
var cam_size := 12.0
var pivot := Vector3(0, 0, 0)
var selected := -1
var game: Node

var _rack_mm: MultiMeshInstance3D
var _panel_mm: MultiMeshInstance3D
var _led_mm: MultiMeshInstance3D
var _rack_positions: Array[Vector3] = []
var _last_signature := ""
var _last_quality := 1
var _last_halls := -1
var _prop_root: Node3D
var _led_mat: StandardMaterial3D
var _time := 0.0

var _touches: Dictionary = {}
var _press_pos := Vector2.ZERO
var _press_time := 0.0
var _pressing := false
var _long_fired := false
var _dragged := false
var _pinch_dist := 0.0
var _target_size := 12.0
var photo_mode := false


func setup(g: Node) -> void:
	game = g
	_build_environment()
	_rebuild()
	Bus.state_changed.connect(_on_state_changed)
	Bus.quality_changed.connect(_on_quality)
	Bus.photo_mode.connect(func(on): photo_mode = on)


func _build_environment() -> void:
	world = Node3D.new()
	add_child(world)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#070d16")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#5f7d9c")
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false
	env.ssao_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.15
	sun.light_color = Color("#dceaff")
	sun.shadow_enabled = false
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.35
	fill.light_color = Color("#2ce8f5")
	fill.shadow_enabled = false
	add_child(fill)

	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = cam_size
	cam.near = 0.1
	cam.far = 200.0
	add_child(cam)
	_update_camera()


func _update_camera() -> void:
	if cam == null:
		return
	cam.size = lerpf(cam.size, _target_size, 0.25)
	var offset := Vector3(12, 13, 12)
	cam.position = pivot + offset
	cam.look_at(pivot, Vector3.UP)


func _process(delta: float) -> void:
	_time += delta
	if cam == null:
		return
	_update_camera()
	# LED animation (pulse or chase) - one shared material, no per-rack cost.
	if _led_mat != null and is_instance_valid(_led_mat):
		var mode := "pulse"
		if game != null and not game.s.is_empty():
			mode = Progression.led_mode(game.s)
		if mode == "chase":
			_led_mat.emission_energy_multiplier = 0.5 + 1.6 * absf(sin(_time * 2.2))
		else:
			_led_mat.emission_energy_multiplier = 1.1 + 0.5 * sin(_time * 1.5)
	# Long-press detection
	if _pressing and not _dragged and not _long_fired and Time.get_ticks_msec() / 1000.0 - _press_time > 0.5:
		_long_fired = true
		_emit_rack_info(_pick_rack(_press_pos))


func _on_quality(_q: int) -> void:
	_rebuild()


func _on_state_changed() -> void:
	if game == null or game.s.is_empty():
		return
	var sig := "%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d" % [
		int(game.s.hw.rack), int(game.s.cooling.ac), int(game.s.power.solar),
		int(game.s.power.gen), int(game.s.power.battery), int(game.s.halls),
		int(game.s.buildings.office), int(game.s.buildings.rd), int(game.s.buildings.soc),
		int(game.s.buildings.training), int(game.s.warehouse.cap_lvl), int(game.s.hw.gpu)]
	if sig == _last_signature:
		return
	_last_signature = sig
	_rebuild()


func _clear_children(n: Node) -> void:
	for c in n.get_children():
		c.queue_free()
		n.remove_child(c)


func _rebuild() -> void:
	if game == null or game.s.is_empty() or world == null:
		return
	for c in world.get_children():
		c.queue_free()
		world.remove_child(c)
	_rack_positions.clear()
	var st: Dictionary = game.s
	var accent := Progression.rack_color(st)
	var halls: int = int(st.halls)

	# --- floors, walls and light strips per hall ---------------------------
	for h in range(halls):
		var cx: float = h * 15.0
		var floor_mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(13.5, 11.5)
		floor_mi.mesh = pm
		floor_mi.material_override = MeshFactory.mat(Color("#0f1926"))
		floor_mi.position = Vector3(cx, 0, 0)
		world.add_child(floor_mi)

		var strip := MeshFactory.box(Vector3(12.6, 0.02, 0.08), accent, 0.8)
		strip.position = Vector3(cx, 0.012, -4.2)
		world.add_child(strip)
		var strip2 := MeshFactory.box(Vector3(12.6, 0.02, 0.08), accent, 0.8)
		strip2.position = Vector3(cx, 0.012, 4.2)
		world.add_child(strip2)

		var back := MeshFactory.box(Vector3(13.6, 2.2, 0.2), Color("#121f2e"))
		back.position = Vector3(cx, 1.1, -5.8)
		world.add_child(back)
		var side_l := MeshFactory.box(Vector3(0.2, 1.2, 11.6), Color("#101b28"))
		side_l.position = Vector3(cx - 6.8, 0.6, 0)
		world.add_child(side_l)
		var side_r := MeshFactory.box(Vector3(0.2, 1.8, 11.6), Color("#101b28"))
		side_r.position = Vector3(cx + 6.8, 0.9, 0)
		world.add_child(side_r)

		# Ceiling light bars
		for i in range(3):
			var lamp := MeshFactory.box(Vector3(8.0, 0.05, 0.16), Color("#8fd8ff"), 0.5)
			lamp.position = Vector3(cx, 3.4, -3.0 + i * 3.0)
			world.add_child(lamp)

		# Cables to the wall
		for i in range(3):
			var cb := MeshFactory.cable(2.4, Color("#2ce8f5"))
			cb.position = Vector3(cx - 4.6 + i * 0.3, 0.04, -4.0)
			cb.rotation.y = 0.0
			world.add_child(cb)

	# --- racks (instanced) -------------------------------------------------
	_build_racks(st, accent, halls)

	# --- cooling units along the back --------------------------------------
	var ac_count: int = mini(int(st.cooling.ac), 10)
	for i in range(ac_count):
		var ac := MeshFactory.ac_unit(accent)
		ac.position = Vector3(-5.6 + i * 1.15, 0, -5.0)
		world.add_child(ac)
	if int(st.cooling.liquid) > 0:
		for i in range(mini(int(st.cooling.liquid), 4)):
			var tank := MeshFactory.cyl(0.32, 1.1, Color("#27506b"), 12)
			tank.position = Vector3(5.4, 0.55, -4.8 + i * 0.9)
			world.add_child(tank)
	if int(st.cooling.quantum) > 0:
		var q := MeshFactory.box(Vector3(0.9, 1.3, 0.9), Color("#122330"))
		q.position = Vector3(4.0, 0.65, -5.0)
		world.add_child(q)
		var qled := MeshFactory.box(Vector3(0.5, 0.06, 0.5), Color("#b98cff"), 2.2)
		qled.position = Vector3(4.0, 1.36, -5.0)
		world.add_child(qled)

	# --- power: solar, generators, batteries -------------------------------
	var solar: int = mini(int(st.power.solar), 12)
	for i in range(solar):
		var sp := MeshFactory.solar_panel(accent)
		sp.position = Vector3(-6.0 + (i % 4) * 1.25, 0, 5.4 + (i / 4) * 0.85)
		world.add_child(sp)
	var gens: int = mini(int(st.power.gen), 4)
	for i in range(gens):
		var gen := MeshFactory.generator()
		gen.position = Vector3(4.6 + i * 1.7, 0, 5.0)
		world.add_child(gen)
	var batts: int = mini(int(st.power.battery), 6)
	for i in range(batts):
		var b := MeshFactory.battery_bank(accent)
		b.position = Vector3(4.4 + i * 1.35, 0, 3.0)
		b.rotation.y = PI
		world.add_child(b)

	# --- warehouse and company buildings ----------------------------------
	var wh := MeshFactory.warehouse(int(st.warehouse.cap_lvl))
	wh.position = Vector3(-9.6, 0, 1.0)
	wh.rotation.y = PI / 2
	world.add_child(wh)
	var office := MeshFactory.tower(int(st.buildings.office), accent)
	office.position = Vector3(9.6, 0, -2.0)
	world.add_child(office)
	var lab := MeshFactory.tower(int(st.buildings.rd), Color("#b98cff"), 1.3)
	lab.position = Vector3(9.6, 0, 1.0)
	world.add_child(lab)
	var soc := MeshFactory.tower(int(st.buildings.soc), Color("#ff8f7a"), 1.1)
	soc.position = Vector3(9.6, 0, 3.6)
	world.add_child(soc)
	var train := MeshFactory.tower(int(st.buildings.training), Color("#8dff6a"), 1.2)
	train.position = Vector3(9.6, 0, 6.0)
	world.add_child(train)

	# --- selection marker --------------------------------------------------
	if selected >= 0 and selected < _rack_positions.size():
		var mark := MeshFactory.box(Vector3(0.95, 0.03, 0.9), accent, 2.0)
		mark.position = _rack_positions[selected] + Vector3(0, 1.75, 0)
		world.add_child(mark)

	# Only frame the hall when its count changes. Purchases and rack taps must
	# not move the camera the player has panned to.
	if halls != _last_halls:
		_last_halls = halls
		pivot.x = (halls - 1) * 7.5
		pivot.z = 0.6
	pivot.x = clampf(pivot.x, -6.0, (halls - 1) * 15.0 + 6.0)
	pivot.z = clampf(pivot.z, -7.0, 4.0)
	_update_camera()


func _build_racks(st: Dictionary, accent: Color, halls: int) -> void:
	var count: int = mini(int(st.hw.rack), 40)
	var quality: int = int(st.settings.quality)
	_rack_positions.clear()
	for i in range(count):
		var hall: int = i / 8
		var k: int = i % 8
		var col: int = k % 4
		var row: int = k / 4
		var pos := Vector3(hall * 15.0 + (col - 1.5) * 1.25, 0.85, (row - 0.5) * 1.6)
		_rack_positions.append(pos)

	if count == 0:
		return
	var colour := Progression.rack_color(st)
	_rack_mm = _make_multimesh(MeshFactory.rack_mesh(), count)
	world.add_child(_rack_mm)
	_panel_mm = _make_multimesh(MeshFactory.panel_mesh(), count)
	world.add_child(_panel_mm)
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = colour
	_led_mat.emission_enabled = true
	_led_mat.emission = colour
	_led_mat.emission_energy_multiplier = 1.4
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_led_mm = _make_multimesh(MeshFactory.led_mesh(), count)
	_led_mm.material_override = _led_mat
	world.add_child(_led_mm)

	for i in range(count):
		var p := _rack_positions[i]
		var t := Transform3D(Basis(), p)
		_rack_mm.multimesh.set_instance_transform(i, t)
		_rack_mm.multimesh.set_instance_color(i, Color("#233b52") if i % 2 == 0 else Color("#1c3145"))
		_panel_mm.multimesh.set_instance_transform(i, Transform3D(Basis(), p + Vector3(0, 0.05, 0.365)))
		_panel_mm.multimesh.set_instance_color(i, Color("#16283a"))
		# LED strip; quality low shows fewer strips by moving extras inside.
		if quality > 0:
			_led_mm.multimesh.set_instance_transform(i, Transform3D(Basis(), p + Vector3(0, 0.62, 0.40)))
			_led_mm.multimesh.set_instance_color(i, color_for_led(colour))
		else:
			_led_mm.multimesh.set_instance_transform(i, Transform3D(Basis(), p + Vector3(0, 0.35, 0.40)))
			_led_mm.multimesh.set_instance_color(i, Color(0, 0, 0))


static func color_for_led(c: Color) -> Color:
	return c.lightened(0.15)


func _make_multimesh(mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.7
	material.metallic = 0.2
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


# ---------------------------------------------------------------------------
# TOUCH CAMERA
# ---------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			_press_pos = event.position
			_press_time = Time.get_ticks_msec() / 1000.0
			_pressing = true
			_dragged = false
			_long_fired = false
			if _touches.size() == 2:
				var pts: Array = _touches.values()
				_pinch_dist = pts[0].distance_to(pts[1])
		else:
			if _touches.has(event.index):
				_touches.erase(event.index)
			var dur: float = Time.get_ticks_msec() / 1000.0 - _press_time
			if _pressing and not _dragged and not _long_fired and dur < 0.4:
				_select_at(event.position)
			_pressing = _touches.size() > 0
			if _touches.size() < 2:
				_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() == 2:
			var pts: Array = _touches.values()
			var d: float = pts[0].distance_to(pts[1])
			if _pinch_dist > 0.0:
				var factor: float = _pinch_dist / maxf(d, 1.0)
				_target_size = clampf(_target_size * factor, 5.0, 30.0)
			_pinch_dist = d
			_dragged = true
		elif _touches.size() == 1:
			if event.position.distance_to(_press_pos) > 14.0:
				_dragged = true
			if _dragged:
				_pan(event.relative)
		elif event.button_mask != 0:
			_pan(event.relative)


func _pan(rel: Vector2) -> void:
	var scale: float = _target_size / 720.0
	pivot.x = clampf(pivot.x - rel.x * scale, -6.0, 66.0)
	pivot.z = clampf(pivot.z - rel.y * scale * 1.4, -7.0, 7.0)
	if pivot.z > 4.0:
		pivot.z = 4.0


func zoom_by(factor: float) -> void:
	_target_size = clampf(_target_size * factor, 5.0, 30.0)


func reset_camera() -> void:
	pivot = Vector3((int(game.s.halls) - 1) * 7.5, 0.6, 0)
	_target_size = 12.0


func _select_at(screen: Vector2) -> void:
	var idx := _pick_rack(screen)
	selected = idx
	_emit_rack_info(idx)
	# Repaint only the marker cheaply: full rebuild is fine at 2 Hz max.
	_rebuild()


func _pick_rack(screen: Vector2) -> int:
	if cam == null:
		return -1
	var origin: Vector3 = cam.project_ray_origin(screen)
	var dir: Vector3 = cam.project_ray_normal(screen)
	if absf(dir.y) < 0.0001:
		return -1
	var t: float = -origin.y / dir.y
	var hit: Vector3 = origin + dir * t
	var best := -1
	var best_d := 1.1
	for i in range(_rack_positions.size()):
		var p := _rack_positions[i]
		var d := Vector2(p.x, p.z).distance_to(Vector2(hit.x, hit.z))
		if d < best_d:
			best_d = d
			best = i
	return best


func _emit_rack_info(idx: int) -> void:
	if idx < 0 or game == null:
		Bus.selected_rack.emit({})
		return
	var st: Dictionary = game.s
	var per := maxf(1.0, float(st.hw.rack))
	var info := {
		"index": idx,
		"name": "Rack R-%02d" % (idx + 1),
		"hall": idx / 8 + 1,
		"cpu": int(st.hw.cpu), "gpu": int(st.hw.gpu),
		"temp": float(game.stats.get("temp", 0.0)),
		"condition": float(st.condition.rack),
		"load": clampf(float(game.stats.get("compute_used", 0.0)) / maxf(float(game.stats.get("compute", 1.0)), 1.0) * 100.0, 0.0, 100.0),
	}
	Bus.selected_rack.emit(info)
