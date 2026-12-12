class_name StaffPanel
extends PanelBase
## Hire, pay, train and lose staff.

var _sliders: Dictionary = {}


func _build() -> void:
	var s: Dictionary = Game.s
	list.add_child(UITheme.label("Salary slider: 0 = minimum pay, 1 = fair pay, 2 = maximum. Low pay loses morale. Max pay burns people out.", 12, UITheme.DIM))
	list.add_child(UITheme.label("Payroll %s/hour · Training Center +%d staff morale" % [
		DB.fmt_money(StaffSys.total_salary_hour(s)), int(s.buildings.training)], 12, UITheme.DIM))
	for role in DB.STAFF:
		list.add_child(_role_card(role))


func _role_card(role: String) -> PanelContainer:
	var s: Dictionary = Game.s
	var row: Dictionary = DB.STAFF[role]
	var hired: bool = StaffSys.is_hired(s, role)
	var locked: bool = int(s.level) < int(row.unlock)
	var card := UITheme.card(12)
	var h := UITheme.hbox(10)
	card.add_child(h)
	var v := UITheme.vbox(5)
	h.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(UITheme.label(String(row.name), 16, UITheme.TEXT))
	head.add_child(UITheme.chip("HIRED" if hired else ("LV %d" % int(row.unlock) if locked else "OPEN"),
		UITheme.GOOD if hired else (UITheme.WARN if locked else UITheme.DIM)))
	v.add_child(head)
	v.add_child(UITheme.label(String(row.desc), 12, UITheme.DIM))

	var action: Control
	if not hired:
		var b := UITheme.button("HIRE " + DB.fmt_money(StaffSys.hire_cost(role)),
			func(): say(StaffSys.hire(Game.s, role)), true)
		b.custom_minimum_size = Vector2(160, 46)
		if locked or float(s.money) < StaffSys.hire_cost(role):
			b.disabled = true
		action = b
	else:
		var st: Dictionary = s.staff[role]
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 10)
		v.add_child(row2)
		row2.add_child(UITheme.label("Pay", 12, UITheme.DIM))
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 2.0
		slider.step = 0.05
		slider.value = float(st.salary)
		slider.custom_minimum_size = Vector2(200, 30)
		slider.mouse_filter = Control.MOUSE_FILTER_STOP
		var val_label := UITheme.label(_salary_text(float(st.salary)), 12, UITheme.WARN)
		slider.value_changed.connect(func(x):
			StaffSys.set_salary(s, role, x)
			val_label.text = _salary_text(x)
			if x >= 1.9:
				val_label.add_theme_color_override("font_color", UITheme.BAD)
			elif x <= 0.4:
				val_label.add_theme_color_override("font_color", UITheme.BAD)
			else:
				val_label.add_theme_color_override("font_color", UITheme.WARN))
		row2.add_child(slider)
		row2.add_child(val_label)

		v.add_child(UITheme.bar_row("Morale", float(st.morale), 100.0, "%.0f%%" % float(st.morale),
			UITheme.GOOD if float(st.morale) > 50.0 else UITheme.BAD))
		v.add_child(UITheme.bar_row("Burnout", float(st.burnout), 100.0, "%.0f%%" % float(st.burnout),
			UITheme.BAD if float(st.burnout) > 60.0 else UITheme.WARN))
		v.add_child(UITheme.bar_row("Skill", float(st.skill), 5.0, "%.2f" % float(st.skill), UITheme.ACCENT))
		v.add_child(UITheme.label(_effect_line(role), 12, UITheme.ACCENT))

		var buttons := HBoxContainer.new()
		buttons.add_theme_constant_override("separation", 6)
		v.add_child(buttons)
		var train := UITheme.small_button("TRAIN " + DB.fmt_money(StaffSys.train_cost(s, role)),
			func(): say(StaffSys.train(Game.s, role)), UITheme.ACCENT)
		train.custom_minimum_size = Vector2(170, 40)
		if float(st.train_t) > 0.0:
			train.disabled = true
			train.text = "TRAINING %.0fs" % float(st.train_t)
		buttons.add_child(train)
		buttons.add_child(UITheme.small_button("FIRE", func(): say(StaffSys.fire(Game.s, role)), UITheme.BAD))
		action = null
	return card


func _salary_text(v: float) -> String:
	if v < 0.35:
		return "%.0f%% STARVATION" % (v * 100.0)
	if v < 0.8:
		return "%.0f%% LOW" % (v * 100.0)
	if v <= 1.25:
		return "%.0f%% FAIR" % (v * 100.0)
	if v <= 1.7:
		return "%.0f%% HIGH" % (v * 100.0)
	return "%.0f%% MAX" % (v * 100.0)


func _effect_line(role: String) -> String:
	var eff := Simulation.staff_effect(Game.s, role)
	match role:
		"network_engineer": return "Latency reduced by %.1f ms · repairs faster" % (eff * 3.0)
		"security_manager": return "+%.0f security score · auto-blocks at skill 1.5" % (eff * 14.0)
		"support_team": return "Auto-answers tickets · speed x%.2f" % (1.0 + eff)
		"power_manager": return "Energy cost -%.0f%%" % (minf(35.0, eff * 12.0))
		"finance_manager": return "Income +%.1f%% · loan payments down" % (eff * 10.0)
		"legal_counsel": return "Fines reduced by %.0f%%" % (eff * 25.0)
		"ceo": return "All departments +%.1f%%" % (eff * 5.0)
	return "Efficiency x%.2f" % eff
