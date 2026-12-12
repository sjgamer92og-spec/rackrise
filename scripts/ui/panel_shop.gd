class_name ShopPanel
extends PanelBase
## Build and upgrade hardware, cooling, power and halls.

var _money_label: Label
var _build_bars: Dictionary = {}


func _build() -> void:
	var s: Dictionary = Game.s
	var st: Dictionary = Game.stats
	var head := UITheme.hbox(8)
	var money := UITheme.label("Balance " + DB.fmt_money(float(s.money)), 16, UITheme.WARN)
	head.add_child(money)
	head.add_child(UITheme.label("Racks %d/%d" % [int(s.hw.rack), Simulation.max_racks(s)], 13, UITheme.DIM))
	list.add_child(head)

	var note := UITheme.label("Spare parts in the warehouse give a 12% discount and appear in the 3D hall when built.", 12, UITheme.DIM)
	list.add_child(note)

	list.add_child(UITheme.section("Infrastructure"))
	_hw_section("hw", ["rack", "cpu", "gpu", "ram", "storage", "switch", "router", "firewall", "cable"])

	list.add_child(UITheme.section("Cooling"))
	_hw_section("cooling", ["ac", "airflow", "liquid", "quantum"])

	list.add_child(UITheme.section("Power"))
	_hw_section("power", ["grid", "solar", "gen", "battery"])
	_power_extras()

	list.add_child(UITheme.section("Expansion"))
	_hall_card()
	_location_cards()


func _hw_section(table: String, keys: Array) -> void:
	var db_table: Dictionary = Game.table_for(table)
	for key in keys:
		var row: Dictionary = db_table[key]
		var lvl: int = int(Game.s[table].get(key, 0))
		var maxed: bool = lvl >= int(row.max)
		var unlocked: bool = int(Game.s.level) >= int(row.unlock)
		var entry: Variant = _build_entry(table, key)
		var cost: float = DB.cost(db_table, key, lvl + 1)
		var minutes := DB.build_time(db_table, key, lvl + 1)
		var sub := "Lv %d/%d" % [lvl, int(row.max)]
		var desc: String = String(row.desc)
		if key == "cable":
			desc = "Now: %s. Next: %s. Multiplies switch bandwidth." % [
				DB.cable_name(lvl), DB.cable_name(mini(lvl + 1, 4))]
		desc += "  Build %.0fs" % minutes
		var action: Control
		if maxed:
			action = UITheme.chip("MAX", UITheme.GOOD)
		elif not unlocked:
			action = UITheme.chip("LV %d" % int(row.unlock), UITheme.WARN)
		elif entry is Dictionary and not entry.is_empty():
			var v := UITheme.vbox(2)
			var pr := ProgressBar.new()
			pr.max_value = 100.0
			pr.value = clampf((1.0 - float(entry.t) / maxf(float(entry.total), 0.1)) * 100.0, 0.0, 100.0)
			pr.show_percentage = false
			pr.custom_minimum_size = Vector2(150, 12)
			pr.add_theme_stylebox_override("background", UITheme.sb(Color("#0c1724"), 6.0))
			pr.add_theme_stylebox_override("fill", UITheme.sb(UITheme.WARN, 6.0))
			v.add_child(pr)
			v.add_child(UITheme.label("Building %.0fs" % float(entry.t), 11, UITheme.WARN))
			action = v
			_build_bars["%s/%s" % [table, key]] = pr
		else:
			var b := UITheme.button("BUY " + DB.fmt_money(cost), func(): _buy(table, key), true)
			b.custom_minimum_size = Vector2(160, 46)
			if float(Game.s.money) < cost:
				b.disabled = true
			action = b
		list.add_child(item_card(String(row.name), sub, desc, action,
			UITheme.ACCENT if table == "hw" else (UITheme.WARN if table == "power" else Color("#8fd8ff"))))


func _build_entry(table: String, key: String) -> Variant:
	for b in Game.s.build:
		if b.table == table and b.key == key:
			return b
	return {}


func _buy(table: String, key: String) -> void:
	var msg := Game.purchase(table, key)
	say(msg)
	hud.world.call_deferred("_on_state_changed")


func _power_extras() -> void:
	var s: Dictionary = Game.s
	var fuel_card := UITheme.card(12)
	var h := UITheme.hbox(10)
	fuel_card.add_child(h)
	var v := UITheme.vbox(3)
	v.add_child(UITheme.label("Diesel fuel", 16, UITheme.TEXT))
	v.add_child(UITheme.label("Generators burn fuel when the grid fails. Tank %.0f/500 L." % float(s.fuel), 12, UITheme.DIM))
	h.add_child(v)
	var buy := UITheme.button("+100 L  $700", func(): say(Game.buy_fuel()), false)
	buy.custom_minimum_size = Vector2(140, 46)
	if float(s.money) < 700.0:
		buy.disabled = true
	h.add_child(buy)
	list.add_child(fuel_card)


func _hall_card() -> void:
	var s: Dictionary = Game.s
	var max_hall := int(s.halls) >= 5
	var cost := Game.hall_cost()
	var action: Control
	if max_hall:
		action = UITheme.chip("ALL HALLS", UITheme.GOOD)
	else:
		var b := UITheme.button("EXPAND " + DB.fmt_money(cost), func(): say(Game.expand_hall()), true)
		b.custom_minimum_size = Vector2(180, 46)
		if float(s.money) < cost or int(s.level) < int(s.halls) * 4:
			b.disabled = true
		action = b
	list.add_child(item_card("Data Hall %d" % int(s.halls),
		"Racks %d/%d" % [int(s.hw.rack), Simulation.hall_capacity(s)],
		"Each hall holds 8 more racks and a new 3D floor. Unlocks every 4 levels.",
		action))


func _location_cards() -> void:
	list.add_child(UITheme.label("Locations (open More > Company > Locations for full details)", 12, UITheme.DIM))
	for id in DB.LOCATION_ORDER:
		var row: Dictionary = DB.LOCATIONS[id]
		if id in Game.s.locations:
			continue
		var b := UITheme.button("OPEN " + DB.fmt_money(float(row.cost)), func(): say(Game.take_location(id)), true)
		b.custom_minimum_size = Vector2(170, 46)
		if float(Game.s.money) < float(row.cost) or int(Game.s.level) < int(row.unlock):
			b.disabled = true
		var text := "%s · %d ms · power x%.1f · tax %d%% · unlock Lv %d" % [
			row.name, int(row.latency), float(row.energy), int(float(row.tax) * 100.0), int(row.unlock)]
		list.add_child(item_card(String(row.name), "NEW SITE", text, b, UITheme.VIOLET))


func live() -> void:
	for key in _build_bars:
		var parts: PackedStringArray = String(key).split("/")
		var entry: Variant = _build_entry(parts[0], parts[1])
		if entry is Dictionary and not entry.is_empty():
			var pr: ProgressBar = _build_bars[key]
			if is_instance_valid(pr):
				pr.value = clampf((1.0 - float(entry.t) / maxf(float(entry.total), 0.1)) * 100.0, 0.0, 100.0)
