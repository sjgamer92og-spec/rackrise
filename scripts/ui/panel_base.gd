class_name PanelBase
extends Control
## Base for every sheet panel: scrollable list + shared helpers.

var hud: HUD
var scroll: ScrollContainer
var list: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	scroll = UITheme.scroll()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	list = UITheme.vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)


func clear() -> void:
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()


func refresh() -> void:
	if not is_inside_tree():
		return
	clear()
	_build()


func _build() -> void:
	pass


func live() -> void:
	pass


func say(msg: String) -> void:
	if msg != "":
		var kind := "good" if msg.contains("started") or msg.contains("done") or msg.contains("Hired") \
			or msg.contains("signed") or msg.contains("bought") or msg.contains("upgraded") \
			or msg.contains("complete") or msg.contains("patched") or msg.contains("Bought") \
			or msg.contains("approved") or msg.contains("acquired") or msg.contains("Acquired") \
			else "warn"
		hud.toast(msg, kind)
	hud.refresh_active()


## Standard item card: title row, description, and a right-side action column.
func item_card(title: String, subtitle: String, desc: String, action: Control, accent := UITheme.ACCENT) -> PanelContainer:
	var c := UITheme.card(12)
	var h := UITheme.hbox(10)
	c.add_child(h)
	var v := UITheme.vbox(3)
	h.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	var t := UITheme.label(title, 16, UITheme.TEXT)
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	head.add_child(t)
	if subtitle != "":
		var chip := UITheme.chip(subtitle, accent)
		head.add_child(chip)
	var d := UITheme.label(desc, 12, UITheme.DIM)
	v.add_child(d)
	if action != null:
		action.size_flags_horizontal = Control.SIZE_SHRINK_END
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(action)
	return c


func action_col(button: Button, caption: String) -> VBoxContainer:
	var v := UITheme.vbox(2)
	v.size_flags_horizontal = Control.SIZE_SHRINK_END
	if caption != "":
		var l := UITheme.label(caption, 11, UITheme.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		l.custom_minimum_size = Vector2(120, 0)
		v.add_child(l)
	v.add_child(button)
	return v


func chevron(text: String) -> Label:
	var l := UITheme.label(text, 18, UITheme.accent(), HORIZONTAL_ALIGNMENT_RIGHT)
	l.size_flags_horizontal = Control.SIZE_SHRINK_END
	return l
