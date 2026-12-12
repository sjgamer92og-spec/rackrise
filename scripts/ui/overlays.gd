class_name Overlays
extends Control
## Tutorial cards, attack minigame, alerts, confirmations and photo mode.

var hud: HUD
var _stack: Array[Control] = []

# minigame state
var _mg_root: Control
var _mg_hits := 0
var _mg_total := 10
var _mg_time := 10.0
var _mg_spawn := 0.0
var _mg_active := false
var _mg_bar: ProgressBar
var _mg_label: Label
var _mg_area: Control

# photo state
var _photo_bar: PanelContainer
var _filter_rect: ColorRect
var _filter_index := 0
var _photo_on := false
var _photo_status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_photo_bar()


func busy() -> bool:
	return not _stack.is_empty() or _mg_active or _photo_on


func close_top() -> bool:
	if _mg_active:
		_finish_minigame(0.0)
		return true
	if _photo_on:
		exit_photo()
		return true
	if _stack.is_empty():
		return false
	var top: Control = _stack.pop_back()
	top.queue_free()
	return true


func _modal(content: Control, dim_alpha := 0.62) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, dim_alpha)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	content.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(content)
	add_child(root)
	_stack.append(root)
	return root


func _close_modal(root: Control) -> void:
	if is_instance_valid(root):
		_stack.erase(root)
		root.queue_free()


# ---------------------------------------------------------------------------
# CONFIRM / ALERTS
# ---------------------------------------------------------------------------
func confirm(title: String, text: String, on_yes: Callable) -> void:
	var card := UITheme.card(18)
	card.custom_minimum_size = Vector2(460, 0)
	var v := UITheme.vbox(12)
	card.add_child(v)
	v.add_child(UITheme.title(title, 20))
	v.add_child(UITheme.label(text, 14, UITheme.DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var root := _modal(card)
	var no := UITheme.button("CANCEL", func(): _close_modal(root), false)
	row.add_child(no)
	var yes := UITheme.button("CONFIRM", func():
		_close_modal(root)
		if on_yes.is_valid():
			on_yes.call(), true)
	row.add_child(yes)


func show_alerts(alerts: Array) -> void:
	var card := UITheme.card(18)
	card.custom_minimum_size = Vector2(560, 0)
	var v := UITheme.vbox(8)
	card.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(UITheme.title("Alerts", 20))
	head.add_child(UITheme.spacer())
	var root := _modal(card)
	head.add_child(UITheme.small_button("CLOSE", func(): _close_modal(root)))
	if alerts.is_empty():
		v.add_child(UITheme.label("No alerts. All systems normal.", 13, UITheme.DIM))
	for a in alerts:
		var color := UITheme.ACCENT
		match String(a.kind):
			"good": color = UITheme.GOOD
			"warn": color = UITheme.WARN
			"bad": color = UITheme.BAD
		var row := UITheme.soft_card(color)
		var l := UITheme.label(String(a.text), 13, UITheme.TEXT)
		row.add_child(l)
		v.add_child(row)


func show_settings() -> void:
	if hud != null:
		hud.open_section("more", "settings")


# ---------------------------------------------------------------------------
# TUTORIAL
# ---------------------------------------------------------------------------
func show_tutorial(def: Dictionary) -> void:
	var target_name := String(def.get("target", ""))
	var target: Control = null
	if target_name != "":
		target = hud.find_child(target_name, true, false) as Control
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	# Outline around the target
	if target != null and is_instance_valid(target):
		var outline := PanelContainer.new()
		var st := UITheme.sb(Color(0, 0, 0, 0.0), 12.0, 3.0, UITheme.accent())
		outline.add_theme_stylebox_override("panel", st)
		var r: Rect2 = target.get_global_rect()
		outline.position = r.position - Vector2(6, 6)
		outline.size = r.size + Vector2(12, 12)
		outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(outline)
		# Punch a lighter hole so the target stands out
		var hole := ColorRect.new()
		hole.color = Color(0.02, 0.04, 0.07, 0.0)
		hole.position = r.position
		hole.size = r.size
		hole.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(hole)

	var card := UITheme.card(16)
	card.custom_minimum_size = Vector2(560, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)
	box.add_child(UITheme.label("TUTORIAL", 11, UITheme.accent()))
	box.add_child(UITheme.title(String(def.get("title", "Guide")), 21))
	box.add_child(UITheme.label(String(def.get("text", "")), 15, UITheme.TEXT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var next := UITheme.button("GOT IT", func(): _close_tutorial(root, String(def.id)), true)
	row.add_child(next)
	row.add_child(UITheme.button("SKIP", func(): _close_tutorial(root, String(def.id)), false))

	var pos := 0.72
	if target != null and is_instance_valid(target):
		var r2 := target.get_global_rect()
		var vp := get_viewport_rect().size
		# Put the card away from the highlighted element.
		pos = 0.18 if r2.position.y > vp.y * 0.5 else 0.74
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	card.position = Vector2((get_viewport_rect().size.x - 560.0) / 2.0, get_viewport_rect().size.y * pos - 90.0)
	root.add_child(card)
	_stack.append(root)


func _close_tutorial(root: Control, id: String) -> void:
	TutorialSys.mark_done(Game.s, id)
	_close_modal(root)
	if hud != null:
		hud._tut_timer = 0.5


# ---------------------------------------------------------------------------
# SECURITY MINIGAME
# ---------------------------------------------------------------------------
func show_minigame(ev: Dictionary) -> void:
	if _mg_active:
		return
	_mg_active = true
	_mg_hits = 0
	_mg_time = 10.0
	_mg_spawn = 0.2
	_mg_total = 10

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	_mg_root = root
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.05, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var card := UITheme.card(16)
	card.custom_minimum_size = Vector2(640, 500)
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	card.position = Vector2((get_viewport_rect().size.x - 640.0) / 2.0, (get_viewport_rect().size.y - 500.0) / 2.0)
	root.add_child(card)
	var v := UITheme.vbox(8)
	card.add_child(v)
	var title := String(ev.get("ev", {}).get("name", "Attack"))
	v.add_child(UITheme.title(title, 22))
	v.add_child(UITheme.label("Tap the incoming packets to block them. Security staff and firewalls make this easier.", 12, UITheme.DIM))

	_mg_label = UITheme.label("Blocked 0/%d" % _mg_total, 14, UITheme.accent())
	v.add_child(_mg_label)
	_mg_bar = UITheme.bar(100.0, 100.0, UITheme.BAD, 8)
	v.add_child(_mg_bar)

	_mg_area = Control.new()
	_mg_area.custom_minimum_size = Vector2(600, 300)
	_mg_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mg_area.clip_contents = true
	v.add_child(_mg_area)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	row.add_child(UITheme.button("SKIP (-90% DAMAGE)", func(): _finish_minigame(0.1), false))
	row.add_child(UITheme.label("Staff with a Security Manager at skill 1.5+ run this automatically.", 11, UITheme.DIM))


func _process(delta: float) -> void:
	if not _mg_active:
		return
	_mg_time -= delta
	_mg_spawn -= delta
	if _mg_bar != null and is_instance_valid(_mg_bar):
		_mg_bar.value = clampf(_mg_time / 10.0 * 100.0, 0.0, 100.0)
	if _mg_spawn <= 0.0 and _mg_hits + _missed() < _mg_total:
		_mg_spawn = 0.85
		_spawn_packet()
	if _mg_time <= 0.0:
		_finish_minigame(float(_mg_hits) / float(_mg_total))


func _missed() -> int:
	if _mg_area == null or not is_instance_valid(_mg_area):
		return 0
	return _mg_area.get_child_count()


func _spawn_packet() -> void:
	if _mg_area == null or not is_instance_valid(_mg_area):
		return
	var b := Button.new()
	b.text = "BLOCK"
	b.custom_minimum_size = Vector2(110, 54)
	var area := _mg_area.size
	if area.x < 50.0:
		area = Vector2(600, 300)
	b.position = Vector2(randf_range(0.0, maxf(10.0, area.x - 120.0)), randf_range(0.0, maxf(10.0, area.y - 64.0)))
	b.add_theme_stylebox_override("normal", UITheme.sb(UITheme.BAD.darkened(0.55), 10.0, 2.0, UITheme.BAD))
	b.pressed.connect(func():
		_mg_hits += 1
		if _mg_label != null and is_instance_valid(_mg_label):
			_mg_label.text = "Blocked %d/%d" % [_mg_hits, _mg_total]
		b.queue_free())
	_mg_area.add_child(b)
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_callback(func():
		if is_instance_valid(b):
			b.queue_free())


func _finish_minigame(ratio: float) -> void:
	if not _mg_active:
		return
	_mg_active = false
	if _mg_root != null and is_instance_valid(_mg_root):
		_mg_root.queue_free()
	_mg_root = null
	_mg_area = null
	Game.resolve_minigame(ratio)
	hud.toast("Defence result: %d blocked (%d%% damage cut)." % [_mg_hits, int(ratio * 100.0)], "good" if ratio > 0.5 else "warn")
	hud.refresh_active()


# ---------------------------------------------------------------------------
# PHOTO MODE
# ---------------------------------------------------------------------------
func _build_photo_bar() -> void:
	_filter_rect = ColorRect.new()
	_filter_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_filter_rect.color = Color(1, 1, 1, 0)
	_filter_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filter_rect.visible = false
	add_child(_filter_rect)

	_photo_bar = UITheme.card(10)
	_photo_bar.visible = false
	_photo_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_photo_bar.position = Vector2(-330, -100)
	_photo_bar.custom_minimum_size = Vector2(660, 0)
	add_child(_photo_bar)
	var v := UITheme.vbox(6)
	_photo_bar.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	row.add_child(UITheme.small_button("FILTER: NONE", func(): _cycle_filter(), UITheme.VIOLET))
	row.add_child(UITheme.small_button("CAPTURE", func(): _capture(), UITheme.ACCENT))
	row.add_child(UITheme.small_button("EXIT", func(): exit_photo(), UITheme.BAD))
	_photo_status = UITheme.label("Drag to move the camera. Pinch or use + / - to zoom.", 11, UITheme.DIM)
	v.add_child(_photo_status)


func open_photo() -> void:
	if _photo_on:
		return
	_photo_on = true
	hud.set_ui_hidden(true)
	hud.world.photo_mode = true
	_filter_rect.visible = true
	_photo_bar.visible = true
	Bus.photo_mode.emit(true)
	hud.toast("Photo mode. Use the camera, then Capture.", "info")


func exit_photo() -> void:
	if not _photo_on:
		return
	_photo_on = false
	_photo_bar.visible = false
	_filter_rect.visible = false
	hud.set_ui_hidden(false)
	hud.world.photo_mode = false
	Bus.photo_mode.emit(false)


func _cycle_filter() -> void:
	_filter_index = (_filter_index + 1) % 4
	var colors := [Color(1, 1, 1, 0), Color(1.0, 0.7, 0.35, 0.16), Color(0.3, 0.8, 1.0, 0.16), Color(0.6, 0.2, 0.9, 0.2)]
	var names := ["NONE", "WARM", "COOL", "NEON"]
	_filter_rect.color = colors[_filter_index]
	# Update the button label in place
	var row := _photo_bar.get_child(0).get_child(0)
	if row.get_child_count() > 0:
		var b: Button = row.get_child(0)
		b.text = "FILTER: " + String(names[_filter_index])


func _capture() -> void:
	_photo_status.text = "Saving..."
	_photo_bar.visible = false
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	_photo_bar.visible = true
	if img == null:
		_photo_status.text = "Capture failed on this device."
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://photos"))
	var name := "rackrise_%d.png" % int(Time.get_unix_time_from_system())
	var user_path := "user://photos/" + name
	var err := img.save_png(user_path)
	var gallery_ok := false
	if err == OK:
		var pub := "/storage/emulated/0/Pictures/RackRise"
		if DirAccess.dir_exists_absolute(pub) or DirAccess.make_dir_recursive_absolute(pub) == OK:
			gallery_ok = img.save_png(pub + "/" + name) == OK
	Game.s.stats.photos = int(Game.s.stats.photos) + 1
	Progression.check_achievements(Game.s)
	Game.save_now()
	if gallery_ok:
		_photo_status.text = "Saved to Pictures/RackRise and user://photos."
	else:
		_photo_status.text = "Saved to app storage: " + user_path + " (gallery copy needs storage access)."
	hud.toast("Photo saved.", "good")


func _share(path: String) -> void:
	OS.shell_open(path)
