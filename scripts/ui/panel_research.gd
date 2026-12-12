class_name ResearchPanel
extends PanelBase
## Research tree grouped by branch.

var _progress: ProgressBar
var _progress_label: Label


func _build() -> void:
	var s: Dictionary = Game.s
	var head := UITheme.hbox(8)
	head.add_child(UITheme.label("Research points %.0f" % float(s.rp), 18, UITheme.VIOLET))
	head.add_child(UITheme.label("R&D Lab Lv %d: +%d%% RP, faster research" % [
		int(s.buildings.rd), int(s.buildings.rd) * 10], 12, UITheme.DIM))
	list.add_child(head)
	list.add_child(UITheme.label("Points accumulate from uptime and active clients. Each project is permanent.", 12, UITheme.DIM))

	if not s.research.active.is_empty():
		var a: Dictionary = s.research.active
		var card := UITheme.card(12)
		var v := UITheme.vbox(5)
		card.add_child(v)
		v.add_child(UITheme.label("In progress: " + String(DB.RESEARCH[a.id].name), 15, UITheme.ACCENT))
		_progress = UITheme.bar((1.0 - float(a.t) / maxf(float(a.total), 0.1)) * 100.0, 100.0, UITheme.ACCENT, 12)
		v.add_child(_progress)
		_progress_label = UITheme.label("%.0fs left" % float(a.t), 12, UITheme.DIM)
		v.add_child(_progress_label)
		list.add_child(card)

	for branch in DB.RESEARCH_BRANCHES:
		list.add_child(UITheme.section(branch))
		for id in DB.RESEARCH:
			if String(DB.RESEARCH[id].branch) != branch:
				continue
			list.add_child(_node_card(id))


func _node_card(id: String) -> PanelContainer:
	var s: Dictionary = Game.s
	var node: Dictionary = DB.RESEARCH[id]
	var done: bool = ResearchSys.is_done(s, id)
	var active: bool = not s.research.active.is_empty() and String(s.research.active.id) == id
	var chk := ResearchSys.can_start(s, id)
	var desc: String = String(node.desc) + "  Cost %.0f RP · %.0fs" % [float(node.rp), ResearchSys.duration(s, id)]
	if not node.req.is_empty():
		desc += " · Requires: " + ", ".join(node.req)
	var action: Control
	if done:
		action = UITheme.chip("DONE", UITheme.GOOD)
	elif active:
		action = UITheme.chip("RUNNING", UITheme.ACCENT)
	else:
		var b := UITheme.button("START", func(): say(ResearchSys.start(Game.s, id)), true)
		b.custom_minimum_size = Vector2(140, 44)
		if not bool(chk.ok):
			b.disabled = true
			b.tooltip_text = String(chk.msg)
		action = action_col(b, String(chk.msg) if not bool(chk.ok) else "")
	return item_card(String(node.name), node.branch, desc, action,
		UITheme.GOOD if done else UITheme.VIOLET)


func live() -> void:
	if Game.s.research.active.is_empty():
		return
	var a: Dictionary = Game.s.research.active
	if is_instance_valid(_progress) and is_instance_valid(_progress_label):
		_progress.value = clampf((1.0 - float(a.t) / maxf(float(a.total), 0.1)) * 100.0, 0.0, 100.0)
		_progress_label.text = "%.0fs left" % float(a.t)
