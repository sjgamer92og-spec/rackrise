class_name UITheme
## ---------------------------------------------------------------------------
## Shared look: dark panel, neon accent, large touch targets.
## All widgets are built here so every screen stays consistent.
## ---------------------------------------------------------------------------

const BG := Color("#070d16")
const BG2 := Color("#0b1421")
const CARD := Color("#111d2d")
const CARD2 := Color("#16263a")
const STROKE := Color("#1f3550")
const TEXT := Color("#e8f4ff")
const DIM := Color("#93aec6")
const ACCENT := Color("#2ce8f5")
const GOOD := Color("#59e08c")
const WARN := Color("#ffd166")
const BAD := Color("#ff5c7a")
const VIOLET := Color("#b98cff")


static func accent() -> Color:
	if Game.s.is_empty():
		return ACCENT
	return Progression.ui_color(Game.s)


static func sb(color: Color, radius := 12.0, border := 0.0, border_color := STROKE) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.corner_radius_top_left = int(radius)
	b.corner_radius_top_right = int(radius)
	b.corner_radius_bottom_left = int(radius)
	b.corner_radius_bottom_right = int(radius)
	b.content_margin_left = 12
	b.content_margin_right = 12
	b.content_margin_top = 10
	b.content_margin_bottom = 10
	if border > 0.0:
		b.border_width_left = int(border)
		b.border_width_right = int(border)
		b.border_width_top = int(border)
		b.border_width_bottom = int(border)
		b.border_color = border_color
	return b


static func make_theme() -> Theme:
	var a := accent()
	var t := Theme.new()
	t.default_font_size = 16
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", sb(CARD, 14.0, 1.0, STROKE))
	t.set_stylebox("panel", "PopupPanel", sb(CARD, 14.0, 1.0, STROKE))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())

	t.set_stylebox("normal", "Button", sb(CARD2, 12.0, 1.0, STROKE))
	t.set_stylebox("hover", "Button", sb(CARD2.lightened(0.06), 12.0, 1.0, a))
	t.set_stylebox("pressed", "Button", sb(a.darkened(0.55), 12.0, 1.0, a))
	t.set_stylebox("disabled", "Button", sb(Color("#0d1622"), 12.0, 1.0, Color("#1a2836")))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("#556a7d"))
	t.set_font_size("font_size", "Button", 17)

	t.set_stylebox("panel", "Panel", sb(CARD, 14.0, 1.0, STROKE))
	t.set_color("font_color", "RichTextLabel", TEXT)
	t.set_font_size("normal_font_size", "RichTextLabel", 15)

	var bg := sb(Color("#101c2b"), 8.0)
	bg.set_content_margin_all(0)
	t.set_stylebox("background", "ProgressBar", bg)
	var fill := sb(a, 8.0)
	fill.set_content_margin_all(0)
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_color("font_color", "ProgressBar", TEXT)
	t.set_font_size("font_size", "ProgressBar", 12)

	t.set_stylebox("normal", "LineEdit", sb(Color("#0a1420"), 10.0, 1.0, STROKE))
	t.set_stylebox("focus", "LineEdit", sb(Color("#0a1420"), 10.0, 1.0, a))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_font_size("font_size", "LineEdit", 16)

	t.set_stylebox("slider", "HSlider", sb(Color("#0d1926"), 6.0))
	t.set_stylebox("grabber_area", "HSlider", sb(a.darkened(0.2), 6.0))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(a, 6.0))
	t.set_stylebox("scroll", "HScrollBar", sb(Color("#0d1926"), 6.0))
	t.set_stylebox("grabber", "HScrollBar", sb(a.darkened(0.2), 6.0))
	t.set_stylebox("scroll", "VScrollBar", sb(Color("#0d1926"), 6.0))
	t.set_stylebox("grabber", "VScrollBar", sb(a.darkened(0.2), 6.0))
	return t


# ---------------------------------------------------------------------------
# WIDGETS
# ---------------------------------------------------------------------------
static func label(text: String, size := 15, color := TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func title(text: String, size := 22) -> Label:
	var l := label(text, size, TEXT)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.4))
	return l


static func dim(text: String, size := 13) -> Label:
	return label(text, size, DIM)


static func button(text: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	if primary:
		b.add_theme_stylebox_override("normal", sb(accent().darkened(0.62), 12.0, 1.0, accent()))
		b.add_theme_stylebox_override("hover", sb(accent().darkened(0.5), 12.0, 1.0, accent()))
		b.add_theme_stylebox_override("pressed", sb(accent().darkened(0.3), 12.0, 1.0, accent()))
		b.add_theme_color_override("font_color", Color.WHITE)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


static func small_button(text: String, cb: Callable, color := Color.TRANSPARENT) -> Button:
	var b := button(text, cb, false)
	b.custom_minimum_size = Vector2(84, 40)
	b.add_theme_font_size_override("font_size", 14)
	if color != Color.TRANSPARENT:
		b.add_theme_stylebox_override("normal", sb(color.darkened(0.55), 10.0, 1.0, color))
		b.add_theme_stylebox_override("hover", sb(color.darkened(0.4), 10.0, 1.0, color))
		b.add_theme_stylebox_override("pressed", sb(color.darkened(0.2), 10.0, 1.0, color))
	return b


static func card(pad := 12) -> PanelContainer:
	var c := PanelContainer.new()
	var style := sb(CARD, 14.0, 1.0, STROKE)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = pad
	style.content_margin_bottom = pad
	c.add_theme_stylebox_override("panel", style)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func soft_card(color: Color) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", sb(color.darkened(0.72), 12.0, 1.0, color.darkened(0.25)))
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func divider() -> ColorRect:
	var r := ColorRect.new()
	r.color = STROKE
	r.custom_minimum_size = Vector2(0, 1)
	return r


static func chip(text: String, color := DIM) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", sb(color.darkened(0.78), 999.0, 1.0, color.darkened(0.35)))
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var l := label(text, 12, color)
	l.add_theme_constant_override("outline_size", 0)
	c.add_child(l)
	return c


static func bar(value: float, maxv := 100.0, color := ACCENT, height := 10) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = 0.0
	b.max_value = maxv
	b.value = clampf(value, 0.0, maxv)
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	var bg := sb(Color("#0c1724"), height / 2.0)
	bg.set_content_margin_all(0)
	var fill := sb(color, height / 2.0)
	fill.set_content_margin_all(0)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fill)
	return b


## Labeled bar row: name on the left, bar in the middle, value on the right.
static func bar_row(name: String, value: float, maxv: float, suffix := "", color := ACCENT) -> HBoxContainer:
	var h := hbox(8)
	var n := label(name, 12, DIM)
	n.custom_minimum_size = Vector2(86, 0)
	h.add_child(n)
	var b := bar(value, maxv, color, 9)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	var v := label(suffix, 12, TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	v.custom_minimum_size = Vector2(72, 0)
	h.add_child(v)
	return h


## A stat tile: small caption + big value.
static func tile(caption: String, value: String, color := TEXT) -> PanelContainer:
	var c := card(10)
	var v := vbox(2)
	v.add_child(label(caption, 11, DIM))
	var val := label(value, 20, color)
	val.name = "Value"
	v.add_child(val)
	c.add_child(v)
	return c


static func stat_row(name: String, value: String, color := TEXT) -> HBoxContainer:
	var h := hbox(6)
	h.add_child(label(name, 13, DIM))
	var v := label(value, 13, color, HORIZONTAL_ALIGNMENT_RIGHT)
	h.add_child(v)
	return h


static func scroll() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s


## Section header with an accent bar.
static func section(text: String) -> HBoxContainer:
	var h := hbox(8)
	var bar_c := ColorRect.new()
	bar_c.color = accent()
	bar_c.custom_minimum_size = Vector2(4, 20)
	bar_c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bar_c)
	h.add_child(label(text, 17, TEXT))
	return h


static func icon_glyph(kind: String) -> String:
	match kind:
		"power": return "⚡"
		"temp": return "🌡"
		"uptime": return "▲"
		"green": return "♻"
		"money": return "$"
		"rep": return "★"
		"rp": return "◆"
	return "•"


static func money(v: float) -> String:
	return DB.fmt_money(v)
