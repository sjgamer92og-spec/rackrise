class_name StatsPanel
extends PanelBase
## Live performance dashboard computed from owned hardware.

var _bw_graph: SparkGraph
var _temp_graph: SparkGraph
var _power_graph: SparkGraph
var _money_graph: SparkGraph
var _live_labels: Dictionary = {}


func _build() -> void:
	var st: Dictionary = Game.stats
	var s: Dictionary = Game.s

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	list.add_child(grid)
	grid.add_child(UITheme.tile("NETWORK", "%.0f Mbps" % float(st.bw), UITheme.ACCENT))
	grid.add_child(UITheme.tile("PING", "%.0f ms" % float(st.latency), UITheme.GOOD if float(st.latency) < 60.0 else UITheme.WARN))
	grid.add_child(UITheme.tile("COMPUTE", "%.0f" % float(st.compute), UITheme.TEXT))
	grid.add_child(UITheme.tile("RAM", "%.0f GB" % float(st.ram), UITheme.TEXT))
	grid.add_child(UITheme.tile("STORAGE", "%.1f TB" % float(st.storage), UITheme.TEXT))
	grid.add_child(UITheme.tile("SECURITY", "%.0f" % float(st.security), UITheme.VIOLET))
	grid.add_child(UITheme.tile("TEMPERATURE", "%.0f°C" % float(st.temp), UITheme.BAD if float(st.temp) > 84.0 else UITheme.GOOD))
	grid.add_child(UITheme.tile("POWER", "%.0f/%.0f kW" % [float(st.power_demand), float(st.power_supply)], UITheme.ACCENT))
	grid.add_child(UITheme.tile("UPTIME", "%.2f%%" % float(st.uptime), UITheme.GOOD))
	grid.add_child(UITheme.tile("INCOME", DB.fmt_money(float(st.income_h)) + "/h", UITheme.WARN))
	grid.add_child(UITheme.tile("EXPENSE", "-" + DB.fmt_money(float(st.expense_h)) + "/h", UITheme.BAD))
	grid.add_child(UITheme.tile("NET", DB.fmt_money(float(st.net_h)) + "/h", UITheme.GOOD if float(st.net_h) >= 0.0 else UITheme.BAD))

	list.add_child(UITheme.section("Bandwidth usage (Mbps)"))
	_bw_graph = SparkGraph.new()
	_bw_graph.color = UITheme.ACCENT
	_bw_graph.label_text = "live"
	list.add_child(_bw_graph)

	list.add_child(UITheme.section("Temperature (°C)"))
	_temp_graph = SparkGraph.new()
	_temp_graph.color = UITheme.BAD
	_temp_graph.fixed_max = 100.0
	_temp_graph.label_text = "live"
	list.add_child(_temp_graph)

	list.add_child(UITheme.section("Power demand vs supply (kW)"))
	_power_graph = SparkGraph.new()
	_power_graph.color = UITheme.WARN
	_power_graph.label_text = "demand"
	list.add_child(_power_graph)

	list.add_child(UITheme.section("Net profit per hour"))
	_money_graph = SparkGraph.new()
	_money_graph.color = UITheme.GOOD
	_money_graph.label_text = "live"
	list.add_child(_money_graph)

	list.add_child(UITheme.section("Load vs capacity"))
	var loads := UITheme.card(12)
	var lv := UITheme.vbox(6)
	loads.add_child(lv)
	lv.add_child(_usage_row("Bandwidth", float(st.bw_used), float(st.bw), " Mbps"))
	lv.add_child(_usage_row("Storage", float(st.storage_used), float(st.storage), " TB"))
	lv.add_child(_usage_row("RAM", float(st.ram_used), float(st.ram), " GB"))
	lv.add_child(_usage_row("Compute", float(st.compute_used), float(st.compute), ""))
	lv.add_child(_usage_row("Cooling", float(st.heat), float(st.cooling), " W"))
	list.add_child(loads)

	list.add_child(UITheme.section("Hardware condition"))
	var cond := UITheme.card(12)
	var cv := UITheme.vbox(6)
	cond.add_child(cv)
	cv.add_child(UITheme.bar_row("Racks", float(s.condition.rack), 100.0, "%.0f%%" % float(s.condition.rack), UITheme.ACCENT))
	cv.add_child(UITheme.bar_row("CPU", float(s.condition.cpu), 100.0, "%.0f%%" % float(s.condition.cpu), UITheme.ACCENT))
	cv.add_child(UITheme.bar_row("Cooling", float(s.condition.cooling), 100.0, "%.0f%%" % float(s.condition.cooling), Color("#8fd8ff")))
	var rep := HBoxContainer.new()
	rep.add_theme_constant_override("separation", 6)
	cv.add_child(rep)
	rep.add_child(UITheme.small_button("REPAIR RACKS " + DB.fmt_money(WarehouseSys.repair_cost(s, "rack")),
		func(): say(WarehouseSys.repair(Game.s, "rack")), UITheme.ACCENT))
	rep.add_child(UITheme.small_button("REPAIR CPU " + DB.fmt_money(WarehouseSys.repair_cost(s, "cpu")),
		func(): say(WarehouseSys.repair(Game.s, "cpu")), UITheme.ACCENT))
	rep.add_child(UITheme.small_button("PREVENTIVE " + DB.fmt_money(WarehouseSys.preventive_cost(s)),
		func(): say(WarehouseSys.preventive(Game.s)), UITheme.GOOD))
	list.add_child(cond)

	list.add_child(UITheme.section("Owned hardware"))
	var hw_card := UITheme.card(12)
	var hv := UITheme.vbox(4)
	hw_card.add_child(hv)
	for key in ["rack", "cpu", "gpu", "ram", "storage", "switch", "router", "firewall"]:
		var lvl: int = int(s.hw[key])
		hv.add_child(UITheme.stat_row(String(DB.HW[key].name),
			"Lv %d" % lvl if key != "cable" else DB.cable_name(lvl)))
	hv.add_child(UITheme.stat_row("Cooling total", "%.0f W" % float(st.cooling)))
	hv.add_child(UITheme.stat_row("Heat load", "%.0f W" % float(st.heat)))
	hv.add_child(UITheme.stat_row("Battery", "%.0f%% (%.0f kWh)" % [float(st.batt_pct), float(s.battery)]))
	hv.add_child(UITheme.stat_row("Fuel", "%.0f L" % float(s.fuel)))
	list.add_child(hw_card)

	_feed()


func _usage_row(name: String, used: float, cap: float, unit: String) -> HBoxContainer:
	var ratio: float = used / maxf(cap, 0.01)
	var color := UITheme.GOOD
	if ratio > 1.0:
		color = UITheme.BAD
	elif ratio > 0.8:
		color = UITheme.WARN
	return UITheme.bar_row(name, used, maxf(cap, 0.01), "%.1f/%.1f%s" % [used, cap, unit], color)


func _feed() -> void:
	var st: Dictionary = Game.stats
	if is_instance_valid(_bw_graph):
		_bw_graph.push(float(st.bw_used))
	if is_instance_valid(_temp_graph):
		_temp_graph.push(float(st.temp))
	if is_instance_valid(_power_graph):
		_power_graph.push(float(st.power_demand))
	if is_instance_valid(_money_graph):
		_money_graph.push(float(st.net_h))


func live() -> void:
	_feed()
