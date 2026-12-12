class_name HUD
extends Control
## ---------------------------------------------------------------------------
## HUD - top bar, news ticker, bottom navigation, panel sheets, toasts and
## overlay hosting. Panels are loaded lazily and refreshed through one API.
## ---------------------------------------------------------------------------

const TABS := ["center", "contracts", "shop", "staff", "research", "stats", "more"]
const TAB_LABELS := {"center": "hall", "contracts": "contracts", "shop": "shop",
	"staff": "staff", "research": "research", "stats": "stats", "more": "more"}

var active_tab := "center"
var active_panel: Control = null
var sheet: PanelContainer
var sheet_box: VBoxContainer
var sheet_title: Label
var body: Control
var overlays: Overlays
var world: DataCenter3D

var _nav_buttons: Dictionary = {}
var _content: Control
var _money: Label
var _level: Label
var _xp: ProgressBar
var _rp: Label
var _power: Label
var _temp: Label
var _uptime: Label
var _green: Label
var _fps: Label
var _tier: Label
var _ticker: Label
var _ticker_index := 0
var _ticker_t := 0.0
var _alerts_btn: Button
var _alerts: Array = []
var _toast_box: VBoxContainer
var _rack_card: PanelContainer
var _rack_labels: Dictionary = {}
var _hall_income: Label
var _hall_contracts: Label
var _hall_build: Label
var _hall_event: Label
var _toolbar: HBoxContainer
var _speed_btn: Button
var _pause_btn: Button
var _safe: MarginContainer
var _hidden := false
var _tutorial_queue: Array = []
var _tut_timer := 0.0
var _panels: Dictionary = {}


func _ready() -> void:
	theme = UITheme.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	Bus.state_changed.connect(_on_state)
	Bus.stats_tick.connect(_on_stats)
	Bus.notify.connect(_on_notify)
	Bus.alert.connect(_on_alert)
	Bus.tutorial_feature.connect(_queue_tutorial)
	Bus.minigame_request.connect(_on_minigame)
	Bus.selected_rack.connect(show_rack_info)
	Bus.panel_request.connect(_on_panel_request)
	get_viewport().size_changed.connect(_layout_sheet)
	_layout_sheet()
	_refresh_top()
	set_tab("center")
	_tut_timer = 1.2
	_ticker_t = 0.0
	if not TutorialSys.has_done(Game.s, "intro"):
		_queue_tutorial("intro")
	else:
		TutorialSys.check_unlocks(Game.s)


func T(key: String, fallback: String) -> String:
	var lang: String = "en"
	if not Game.s.is_empty():
		lang = String(Game.s.settings.get("lang", "en"))
	var dict: Dictionary = DB.LANG.get(lang, DB.LANG.en)
	return String(dict.get(key, fallback))


# ---------------------------------------------------------------------------
# BUILD
# ---------------------------------------------------------------------------
func _build() -> void:
	_safe = MarginContainer.new()
	_safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_safe)
	_apply_safe_area()

	var root := UITheme.vbox(6)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(root)

	root.add_child(_build_top())
	root.add_child(_build_ticker())

	body = Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(body)

	_build_sheet()
	_build_hall_tools()
	_build_hall_info()
	_build_rack_card()

	root.add_child(_build_nav())

	_toast_box = VBoxContainer.new()
	_toast_box.alignment = BoxContainer.ALIGNMENT_END
	_toast_box.add_theme_constant_override("separation", 6)
	_toast_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_box.custom_minimum_size = Vector2(560, 0)
	_toast_box.position = Vector2(-280, -250)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)

	overlays = Overlays.new()
	overlays.hud = self
	add_child(overlays)


func _build_top() -> Control:
	var p := UITheme.card(10)
	p.name = "TopBar"
	var v := UITheme.vbox(6)
	p.add_child(v)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)

	var brand := UITheme.label("RACKRISE", 20, UITheme.accent())
	brand.add_theme_constant_override("outline_size", 6)
	brand.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	brand.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(brand)
	_tier = UITheme.label("T1", 12, UITheme.accent())
	_tier.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(_tier)
	row.add_child(UITheme.spacer())

	_money = UITheme.label("$0", 24, UITheme.WARN)
	_money.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(_money)

	_level = UITheme.label("LV 1", 13, UITheme.TEXT)
	_level.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(_level)
	_xp = UITheme.bar(0, 100, UITheme.accent(), 8)
	_xp.custom_minimum_size = Vector2(110, 8)
	_xp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_xp)

	_rp = UITheme.label("RP 0", 13, UITheme.VIOLET)
	_rp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(_rp)

	_alerts_btn = UITheme.small_button("ALERTS", _show_alerts, UITheme.BAD)
	_alerts_btn.custom_minimum_size = Vector2(96, 44)
	row.add_child(_alerts_btn)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	v.add_child(row2)

	_power = _chip(row2, "PWR", UITheme.ACCENT, "TopPower")
	_temp = _chip(row2, "TMP", UITheme.WARN, "TopTemp")
	_uptime = _chip(row2, "UPTIME", UITheme.GOOD, "TopUptime")
	_green = _chip(row2, "ECO", Color("#8dff6a"), "TopGreen")
	_fps = _chip(row2, "FPS", UITheme.DIM)
	_fps.visible = false
	row2.add_child(UITheme.spacer())
	var hint := UITheme.label("Tap a rack • Drag to pan • Pinch to zoom", 11, UITheme.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	hint.size_flags_horizontal = Control.SIZE_SHRINK_END
	row2.add_child(hint)
	return p


func _chip(parent: HBoxContainer, name: String, color: Color, node_name := "") -> Label:
	var c := PanelContainer.new()
	if node_name != "":
		c.name = node_name
	c.add_theme_stylebox_override("panel", UITheme.sb(color.darkened(0.8), 8.0, 1.0, color.darkened(0.4)))
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var l := UITheme.label("%s 0" % name, 12, color)
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.add_child(l)
	parent.add_child(c)
	return l


func _build_ticker() -> Control:
	var p := PanelContainer.new()
	var style := UITheme.sb(Color("#0a1522"), 8.0, 1.0, Color("#16293b"))
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", style)
	p.name = "Ticker"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var tag := UITheme.label("NEWS", 10, UITheme.accent())
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_child(tag)
	_ticker = UITheme.label("", 12, UITheme.DIM)
	_ticker.clip_text = true
	_ticker.autowrap_mode = TextServer.AUTOWRAP_OFF
	_ticker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_ticker)
	return p


func _build_sheet() -> void:
	sheet = PanelContainer.new()
	sheet.name = "Sheet"
	sheet.visible = false
	var st := UITheme.sb(Color(0.055, 0.09, 0.14, 0.98), 16.0, 1.0, Color("#233a52"))
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 10
	st.content_margin_bottom = 12
	sheet.add_theme_stylebox_override("panel", st)
	body.add_child(sheet)

	sheet_box = UITheme.vbox(6)
	sheet.add_child(sheet_box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	sheet_box.add_child(head)
	sheet_title = UITheme.label("", 20, UITheme.TEXT)
	sheet_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_title.clip_text = true
	head.add_child(sheet_title)
	var close_btn := UITheme.small_button("X", close_sheet)
	close_btn.custom_minimum_size = Vector2(46, 40)
	head.add_child(close_btn)
	sheet_box.add_child(UITheme.divider())

	_content = Control.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_box.add_child(_content)


func _build_hall_tools() -> void:
	_toolbar = HBoxContainer.new()
	_toolbar.add_theme_constant_override("separation", 6)
	_toolbar.name = "HallTools"
	body.add_child(_toolbar)
	var b_in := UITheme.small_button("+", func(): world.zoom_by(0.85))
	b_in.custom_minimum_size = Vector2(50, 46)
	_toolbar.add_child(b_in)
	var b_out := UITheme.small_button("-", func(): world.zoom_by(1.18))
	b_out.custom_minimum_size = Vector2(50, 46)
	_toolbar.add_child(b_out)
	var b_reset := UITheme.small_button("CENTER", func(): world.reset_camera())
	_toolbar.add_child(b_reset)
	var b_expand := UITheme.small_button("EXPAND HALL", _expand_hall, UITheme.ACCENT)
	_toolbar.add_child(b_expand)
	var b_photo := UITheme.small_button("PHOTO", func(): overlays.open_photo(), UITheme.VIOLET)
	_toolbar.add_child(b_photo)
	_speed_btn = UITheme.small_button("%dx" % int(Game.speed), _cycle_speed, UITheme.GOOD)
	_speed_btn.custom_minimum_size = Vector2(52, 46)
	_speed_btn.name = "SpeedButton"
	_toolbar.add_child(_speed_btn)
	_pause_btn = UITheme.small_button("PAUSE", _toggle_pause, UITheme.WARN)
	_pause_btn.custom_minimum_size = Vector2(84, 46)
	_pause_btn.name = "PauseButton"
	_toolbar.add_child(_pause_btn)


func _build_hall_info() -> void:
	var card := UITheme.card(10)
	card.name = "HallInfo"
	card.custom_minimum_size = Vector2(330, 0)
	card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	card.position = Vector2(-344, -128)
	body.add_child(card)
	var v := UITheme.vbox(3)
	card.add_child(v)
	v.add_child(UITheme.label("OPERATIONS", 10, UITheme.accent()))
	_hall_income = UITheme.label("", 13, UITheme.TEXT)
	_hall_contracts = UITheme.label("", 12, UITheme.DIM)
	_hall_build = UITheme.label("", 12, UITheme.WARN)
	_hall_event = UITheme.label("", 12, UITheme.DIM)
	v.add_child(_hall_income)
	v.add_child(_hall_contracts)
	v.add_child(_hall_build)
	v.add_child(_hall_event)


func _build_rack_card() -> void:
	_rack_card = UITheme.card(10)
	_rack_card.name = "RackCard"
	_rack_card.visible = false
	_rack_card.custom_minimum_size = Vector2(300, 0)
	body.add_child(_rack_card)
	var v := UITheme.vbox(4)
	_rack_card.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := UITheme.label("Rack", 16, UITheme.accent())
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_rack_labels.title = t
	var x := UITheme.small_button("X", func(): _rack_card.visible = false)
	x.custom_minimum_size = Vector2(36, 32)
	head.add_child(x)
	_rack_labels.hall = UITheme.label("Hall 1", 12, UITheme.DIM)
	v.add_child(_rack_labels.hall)
	_rack_labels.load = UITheme.label("", 12, UITheme.TEXT)
	v.add_child(_rack_labels.load)
	_rack_labels.temp = UITheme.label("", 12, UITheme.TEXT)
	v.add_child(_rack_labels.temp)
	_rack_labels.cond = UITheme.label("", 12, UITheme.TEXT)
	v.add_child(_rack_labels.cond)
	_rack_card.position = Vector2(14, 14)


func _build_nav() -> Control:
	var p := UITheme.card(6)
	p.name = "Nav"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	p.add_child(h)
	for tab in TABS:
		var label := _nav_label(tab)
		var b := Button.new()
		b.text = label
		b.name = "Nav" + tab.capitalize()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_stylebox_override("normal", UITheme.sb(Color.TRANSPARENT, 10.0))
		b.add_theme_stylebox_override("hover", UITheme.sb(Color(1, 1, 1, 0.04), 10.0))
		b.add_theme_stylebox_override("pressed", UITheme.sb(UITheme.accent().darkened(0.6), 10.0))
		b.add_theme_color_override("font_color", UITheme.DIM)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.pressed.connect(func(): set_tab(tab))
		h.add_child(b)
		_nav_buttons[tab] = b
	return p


func refresh_language() -> void:
	for tab in _nav_buttons:
		var b: Button = _nav_buttons[tab]
		b.text = _nav_label(tab)
	if sheet != null and sheet.visible and active_tab != "":
		sheet_title.text = _sheet_title(active_tab)


func _nav_label(tab: String) -> String:
	match tab:
		"center": return T("center", "HALL")
		"contracts": return T("contracts", "CLIENTS")
		"shop": return T("shop", "SHOP")
		"staff": return T("staff", "STAFF")
		"research": return T("research", "RESEARCH")
		"stats": return T("stats", "STATS")
		"more": return T("more", "MORE")
	return tab.to_upper()


func _apply_safe_area() -> void:
	var win := DisplayServer.window_get_size()
	if win.x <= 0 or win.y <= 0:
		return
	var safe := DisplayServer.get_display_safe_area()
	var vp := get_viewport_rect().size
	var sx: float = vp.x / float(win.x)
	var sy: float = vp.y / float(win.y)
	var ml: int = maxi(0, int(safe.position.x * sx))
	var mt: int = maxi(0, int(safe.position.y * sy))
	var mr: int = maxi(0, int((win.x - safe.position.x - safe.size.x) * sx))
	var mb: int = maxi(0, int((win.y - safe.position.y - safe.size.y) * sy))
	_safe.add_theme_constant_override("margin_left", ml)
	_safe.add_theme_constant_override("margin_top", mt)
	_safe.add_theme_constant_override("margin_right", mr)
	_safe.add_theme_constant_override("margin_bottom", mb)


func _layout_sheet() -> void:
	if sheet == null or body == null:
		return
	var w: float = body.size.x
	var h: float = body.size.y
	var landscape: bool = w > h
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	if landscape:
		sheet.offset_left = w - minf(560.0, w * 0.46)
		sheet.offset_right = 0.0
		sheet.offset_top = 0.0
		sheet.offset_bottom = 0.0
	else:
		sheet.offset_left = 0.0
		sheet.offset_right = 0.0
		sheet.offset_top = h - maxf(300.0, h * 0.62)
		sheet.offset_bottom = 0.0
	_toolbar.position = Vector2(14, h - 58.0)
	_rack_card.position = Vector2(14, 14)


# ---------------------------------------------------------------------------
# TABS / PANELS
# ---------------------------------------------------------------------------
func set_tab(tab: String) -> void:
	active_tab = tab
	for t in _nav_buttons:
		var b: Button = _nav_buttons[t]
		var on: bool = t == tab
		b.add_theme_color_override("font_color", UITheme.accent() if on else UITheme.DIM)
		b.add_theme_stylebox_override("normal", UITheme.sb(
			UITheme.accent().darkened(0.72) if on else Color.TRANSPARENT, 10.0))
	if tab == "center":
		close_sheet()
		return
	_open_panel(tab, "")


func _open_panel(tab: String, section: String) -> void:
	active_tab = tab
	_clear_content()
	var panel: Control
	match tab:
		"contracts": panel = ContractsPanel.new()
		"shop": panel = ShopPanel.new()
		"staff": panel = StaffPanel.new()
		"research": panel = ResearchPanel.new()
		"stats": panel = StatsPanel.new()
		"more": panel = MorePanel.new()
		_: panel = ContractsPanel.new()
	panel.hud = self
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(panel)
	active_panel = panel
	sheet_title.text = _sheet_title(tab)
	sheet.visible = true
	if panel.has_method("refresh"):
		panel.refresh()
	if section != "" and panel.has_method("open_section"):
		panel.open_section(section)
	_layout_sheet()


func _sheet_title(tab: String) -> String:
	match tab:
		"contracts": return "Clients and Contracts"
		"shop": return "Build and Upgrade"
		"staff": return "Team"
		"research": return "Research Lab"
		"stats": return "Live Dashboard"
		"more": return "Company"
	return "RackRise"


func _clear_content() -> void:
	if active_panel != null and is_instance_valid(active_panel):
		active_panel.queue_free()
	active_panel = null
	for c in _content.get_children():
		if not c.is_queued_for_deletion():
			c.queue_free()


func close_sheet() -> void:
	_clear_content()
	sheet.visible = false
	active_tab = "center"
	for t in _nav_buttons:
		var b: Button = _nav_buttons[t]
		var on: bool = t == "center"
		b.add_theme_color_override("font_color", UITheme.accent() if on else UITheme.DIM)
		b.add_theme_stylebox_override("normal", UITheme.sb(
			UITheme.accent().darkened(0.72) if on else Color.TRANSPARENT, 10.0))


func refresh_active() -> void:
	if active_panel != null and is_instance_valid(active_panel) and active_panel.has_method("refresh"):
		active_panel.refresh()


func open_section(tab: String, section: String) -> void:
	set_tab(tab)
	_open_panel(tab, section)


# ---------------------------------------------------------------------------
# LIVE DATA
# ---------------------------------------------------------------------------
func _on_stats(st: Dictionary) -> void:
	_refresh_top()
	if active_panel != null and is_instance_valid(active_panel) and active_panel.has_method("live"):
		active_panel.live()
	_update_fps()


func _on_state() -> void:
	_refresh_top()


func _refresh_top() -> void:
	if Game.s.is_empty():
		return
	var s: Dictionary = Game.s
	var st: Dictionary = Game.stats
	_money.text = DB.fmt_money(float(s.money))
	_level.text = "LV %d" % int(s.level)
	var need: float = Game.xp_needed(int(s.level))
	_xp.max_value = need
	_xp.value = float(s.xp)
	_rp.text = "RP %.0f" % float(s.rp)
	_tier.text = "T%d" % int(s.prestige.tier)
	_power.text = "PWR %.0f/%.0f kW" % [float(st.get("power_demand", 0.0)), float(st.get("power_supply", 0.0))]
	_power.add_theme_color_override("font_color",
		UITheme.BAD if float(st.get("power_demand", 0.0)) > float(st.get("power_supply", 0.0)) else UITheme.ACCENT)
	var t: float = float(st.get("temp", 25.0))
	_temp.text = "TMP %.0f°C" % t
	_temp.add_theme_color_override("font_color",
		UITheme.BAD if t > 84.0 else (UITheme.WARN if t > 72.0 else UITheme.GOOD))
	_uptime.text = "UPTIME %.2f%%" % float(s.uptime)
	_uptime.add_theme_color_override("font_color", UITheme.GOOD if float(s.uptime) > 99.0 else UITheme.WARN)
	_green.text = "ECO %.0f" % float(st.get("green", 0.0))
	_alerts_btn.text = "ALERTS %d" % _alerts.size()
	if _hall_income != null:
		_hall_income.text = "Net %s/h · income %s/h" % [DB.fmt_money(float(st.get("net_h", 0.0))), DB.fmt_money(float(st.get("income_h", 0.0)))]
		_hall_income.add_theme_color_override("font_color", UITheme.GOOD if float(st.get("net_h", 0.0)) >= 0.0 else UITheme.BAD)
		_hall_contracts.text = "Clients %d/%d · Rank #%d · Rep %.0f" % [
			s.contracts.active.size(), 2 + int(s.halls) + int(s.level) / 5,
			RivalsSys.player_rank(s, st), float(s.reputation)]
		var btext := "No build running"
		if not s.build.is_empty():
			var b: Dictionary = s.build[0]
			btext = "Building %s · %.0fs" % [String(b.key).capitalize(), float(b.t)]
		_hall_build.text = btext
		var etext := "Systems stable"
		if not s.pending.is_empty():
			etext = "WARNING: %s in %.0fs" % [DB.EVENTS[s.pending.key].name, float(s.pending.t)]
		elif float(s.calendar.get("t", 0.0)) > 0.0:
			etext = "Event: %s · %s" % [s.calendar.get("name", ""), DB.fmt_time(float(s.calendar.t))]
		_hall_event.text = etext
		_hall_event.add_theme_color_override("font_color", UITheme.WARN if not s.pending.is_empty() else UITheme.DIM)
	_fps.visible = bool(s.settings.get("fps", false))
	_update_fps()
	_ticker_up_to_date()


func _update_fps() -> void:
	if _fps == null:
		return
	if not bool(Game.s.settings.get("fps", false)):
		_fps.visible = false
		return
	_fps.text = "FPS %d" % Engine.get_frames_per_second()


func _process(delta: float) -> void:
	if Game.s.is_empty():
		return
	_ticker_t += delta
	if _ticker_t > 4.5:
		_ticker_t = 0.0
		_ticker_index += 1
		_ticker_up_to_date()
	if _tut_timer > 0.0:
		_tut_timer -= delta
		if _tut_timer <= 0.0:
			_show_next_tutorial()


func _ticker_messages() -> Array:
	var out: Array = []
	if not Game.s.calendar.get("name", "") == "":
		out.append("EVENT · %s · %s" % [Game.s.calendar.get("name", ""), DB.fmt_time(float(Game.s.calendar.get("t", 0.0)))])
	if not Game.s.market.get("name", "") == "":
		out.append("MARKET · %s · %s" % [Game.s.market.get("name", ""), Game.s.market.get("text", "")])
	for n in Game.s.news:
		out.append(String(n.text))
	if out.is_empty():
		out.append("Tip: keep temperature under 75°C and power above demand to protect your uptime.")
	out.append("Company rank: #%d · Reputation %.0f · Contracts %d" % [
		RivalsSys.player_rank(Game.s, Game.stats), float(Game.s.reputation), Game.s.contracts.active.size()])
	return out


func _ticker_up_to_date() -> void:
	if _ticker == null:
		return
	var msgs := _ticker_messages()
	if msgs.is_empty():
		return
	_ticker_index = _ticker_index % msgs.size()
	_ticker.text = String(msgs[_ticker_index])


# ---------------------------------------------------------------------------
# TOASTS / ALERTS
# ---------------------------------------------------------------------------
func _on_notify(text: String, kind: String) -> void:
	toast(text, kind)


func toast(text: String, kind := "info") -> void:
	if _toast_box == null:
		return
	if _toast_box.get_child_count() >= 3:
		_toast_box.get_child(0).queue_free()
	var c := PanelContainer.new()
	var col := UITheme.ACCENT
	match kind:
		"good": col = UITheme.GOOD
		"warn": col = UITheme.WARN
		"bad": col = UITheme.BAD
	c.add_theme_stylebox_override("panel", UITheme.sb(col.darkened(0.82), 10.0, 1.0, col.darkened(0.35)))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UITheme.label(text, 13, UITheme.TEXT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(l)
	_toast_box.add_child(c)
	var tw := create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(c, "modulate:a", 0.0, 0.6)
	tw.tween_callback(c.queue_free)


func _on_alert(text: String, kind: String) -> void:
	_alerts.push_front({"text": text, "kind": kind, "t": Time.get_unix_time_from_system()})
	if _alerts.size() > 20:
		_alerts.pop_back()
	toast(text, kind)
	_refresh_top()


func _show_alerts() -> void:
	overlays.show_alerts(_alerts)


# ---------------------------------------------------------------------------
# RACK INFO
# ---------------------------------------------------------------------------
func show_rack_info(info: Dictionary) -> void:
	if info.is_empty():
		_rack_card.visible = false
		return
	_rack_card.visible = true
	_rack_labels.title.text = String(info.get("name", "Rack"))
	_rack_labels.hall.text = "Hall %d · Rack load %.0f%%" % [int(info.get("hall", 1)), float(info.get("load", 0.0))]
	_rack_labels.load.text = "CPU lvl %d · GPU lvl %d" % [int(info.get("cpu", 1)), int(info.get("gpu", 0))]
	_rack_labels.temp.text = "Temperature %.1f°C" % float(info.get("temp", 25.0))
	_rack_labels.cond.text = "Condition %.0f%%" % float(info.get("condition", 100.0))


func _expand_hall() -> void:
	var msg := Game.expand_hall()
	toast(msg, "good" if msg.begins_with("New") else "warn")
	refresh_active()
	world.call_deferred("reset_camera")


# ---------------------------------------------------------------------------
# TUTORIAL
# ---------------------------------------------------------------------------
func _queue_tutorial(feature: String) -> void:
	if feature == "" or Game.s.is_empty():
		return
	if TutorialSys.has_done(Game.s, feature):
		return
	if _tutorial_queue.has(feature):
		return
	_tutorial_queue.append(feature)
	if not overlays.busy():
		_tut_timer = 0.35


func _show_next_tutorial() -> void:
	if _tutorial_queue.is_empty():
		return
	if overlays.busy():
		_tut_timer = 0.8
		return
	var id: String = _tutorial_queue.pop_front()
	var def := TutorialSys.get_def(id)
	if def.is_empty() or TutorialSys.has_done(Game.s, id):
		_tut_timer = 0.1
		return
	overlays.show_tutorial(def)


func _on_minigame(ev: Dictionary) -> void:
	overlays.show_minigame(ev)


func _on_panel_request(what: String) -> void:
	match what:
		"back": back()
		"settings": overlays.show_settings()
		"photo": overlays.open_photo()
		"tutorial": _replay_tutorial()


func _replay_tutorial() -> void:
	TutorialSys.reset_all(Game.s)
	_tutorial_queue = ["intro", "hardware", "cooling", "power", "contracts"]
	_tut_timer = 0.2
	toast("Tutorial replay started.", "info")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()


func _cycle_speed() -> void:
	Game.cycle_speed()
	if _speed_btn != null:
		_speed_btn.text = "%dx" % int(Game.speed)
	toast("Game speed %dx." % int(Game.speed), "info")


func _toggle_pause() -> void:
	var p := Game.toggle_pause()
	if _pause_btn != null:
		_pause_btn.text = "RESUME" if p else "PAUSE"
	toast("Game paused." if p else "Game running.", "warn" if p else "info")


func back() -> void:
	if overlays != null and overlays.close_top():
		return
	if sheet != null and sheet.visible:
		close_sheet()
		return
	if _hidden:
		overlays.exit_photo()
		return
	overlays.confirm("Quit game?", "Your progress is saved automatically.", _quit)


func _quit() -> void:
	Game.save_now()
	get_tree().quit()


func set_ui_hidden(hide: bool) -> void:
	_hidden = hide
	_safe.visible = not hide
	_toast_box.visible = not hide
