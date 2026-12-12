extends Node
## Simulated 20-minute playthrough to sanity-check the economy curve.
## Run: godot --headless --path . res://tests/balance_probe.tscn

var bought := 0


func _ready() -> void:
	await get_tree().process_frame
	Game.reset_save()
	Game.s.tutorials.done = TutorialSys.all_ids()
	var dt := 0.25
	var minutes := 20
	for step in range(int(minutes * 60.0 / dt)):
		Game.tick(dt)
		if step % 8 == 0:
			_act()
		if step % 240 == 0:
			print("t=%2dmin lvl=%d money=%s rp=%.0f rep=%.0f up=%.2f%% temp=%.0f pow=%.0f/%.0f contracts=%d breaches=%d" % [
				int(step * dt / 60.0), int(Game.s.level), DB.fmt_money(float(Game.s.money)),
				float(Game.s.rp), float(Game.s.reputation), float(Game.s.uptime),
				float(Game.stats.temp), float(Game.stats.power_demand), float(Game.stats.power_supply),
				Game.s.contracts.active.size(), int(Game.s.contracts.breaches)])
	print("PROBE_DONE level=%d money=%s contracts=%d completed=%d breaches=%d uptime=%.2f" % [
		int(Game.s.level), DB.fmt_money(float(Game.s.money)), Game.s.contracts.active.size(),
		int(Game.s.contracts.completed), int(Game.s.contracts.breaches), float(Game.s.uptime)])
	get_tree().quit(0)


func _act() -> void:
	# The simulated player plays the defence minigame.
	if not Game.s.pending.is_empty():
		Game.resolve_minigame(0.7)
	# Accept any offer we can serve.
	for o in Game.s.contracts.offers.duplicate():
		var chk: Dictionary = ContractsSys.check_offer(Game.s, o, Game.stats)
		if bool(chk.ok):
			ContractsSys.accept(Game.s, String(o.id))
			Game.stats = Simulation.compute_stats(Game.s)
	# Keep cooling and power ahead of the load.
	if float(Game.stats.temp) > 66.0 or float(Game.stats.heat) > float(Game.stats.cooling) * 0.6:
		_try("cooling", "ac")
		if int(Game.s.level) >= 3:
			_try("cooling", "airflow")
	if float(Game.stats.power_supply) < float(Game.stats.power_demand) * 1.15:
		if int(Game.s.power.grid) < 6:
			_try("power", "grid")
		else:
			_try("power", "solar")
	if float(Game.stats.batt_pct) < 20.0 and int(Game.s.power.battery) < 2:
		_try("power", "battery")
	# Grow hardware, cheapest first. Keep a cash reserve.
	if int(Game.s.hw.rack) < Simulation.hall_capacity(Game.s):
		_try("hw", "rack")
	_try("hw", "ram")
	_try("hw", "storage")
	if int(Game.s.level) >= 3:
		_try("hw", "switch")
	if int(Game.s.level) >= 4:
		_try("hw", "gpu")
	if int(Game.s.level) >= 3:
		_try("hw", "cable")
	# Staff and research once affordable.
	if int(Game.s.level) >= 3 and Game.s.staff.is_empty():
		StaffSys.hire(Game.s, "security_manager")
	if int(Game.s.level) >= 2 and Game.s.staff.is_empty():
		StaffSys.hire(Game.s, "network_engineer")
	if Game.s.research.active.is_empty():
		for id in DB.RESEARCH:
			if bool(ResearchSys.can_start(Game.s, id).ok):
				ResearchSys.start(Game.s, id)
				break


func _try(table: String, key: String) -> void:
	var row: Dictionary = Game.table_for(table)[key]
	var lvl: int = Game.current_level(table, key)
	if int(Game.s.level) < int(row.unlock) or lvl >= int(row.max):
		return
	var used := false
	for b in Game.s.build:
		if b.table == table and b.key == key:
			used = true
	if used:
		return
	var cost: float = DB.cost(Game.table_for(table), key, lvl + 1)
	if float(Game.s.money) > cost + 1200.0:
		Game.purchase(table, key)
		bought += 1
