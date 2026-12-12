extends Node
## ---------------------------------------------------------------------------
## Game - owns the save state and runs the simulation clock.
## UI reads `Game.s` and `Game.stats`; it never changes them directly.
## ---------------------------------------------------------------------------

var s: Dictionary = {}
var stats: Dictionary = {}
var world_time := 0.0
var paused := false
var speed := 1.0
var loaded := false

var _tick_acc := 0.0
var _credit_acc := 0.0
var _autosave := 0.0
var _slow_acc := 0.0
var _loan_acc := 0.0
var _chal_backup: Dictionary = {}


func _ready() -> void:
	randomize()
	load_or_new()
	set_process(true)
	Bus.quality_changed.emit(int(s.settings.quality))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			if loaded:
				save_now()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			if loaded and float(s.last_save) > 0.0:
				var away: float = Time.get_unix_time_from_system() - float(s.last_save)
				if away > 90.0:
					apply_offline(away)
		NOTIFICATION_WM_GO_BACK_REQUEST:
			Bus.panel_request.emit("back")


# ---------------------------------------------------------------------------
# STATE
# ---------------------------------------------------------------------------
func new_state(keep_prestige := false) -> Dictionary:
	var st := {
		"v": DB.SAVE_VERSION,
		"money": DB.START_MONEY, "xp": 0.0, "level": 1, "rp": 0.0,
		"reputation": 50.0, "uptime": 99.5,
		"hw": {"rack": 1, "cpu": 1, "gpu": 0, "ram": 1, "storage": 1, "switch": 1, "router": 1, "firewall": 1, "cable": 1},
		"cooling": {"ac": 1, "airflow": 0, "liquid": 0, "quantum": 0},
		"power": {"grid": 1, "solar": 0, "gen": 0, "battery": 0},
		"battery": 0.0, "fuel": 80.0,
		"buildings": {"office": 0, "training": 0, "rd": 0, "soc": 0},
		"halls": 1,
		"locations": ["pakistan"], "active_location": "pakistan",
		"build": [],
		"staff": {},
		"research": {"done": [], "active": {}},
		"contracts": {"offers": [], "active": [], "completed": 0, "breaches": 0, "next_offer": 6.0},
		"tickets": [],
		"warehouse": {"cap_lvl": 1, "parts": {"cpu": 2, "ram": 1, "psu": 2, "fan": 2}, "orders": [], "orders_done": 0},
		"insurance": 0, "loans": [], "credit": 750,
		"condition": {"rack": 100.0, "cpu": 100.0, "cooling": 100.0},
		"preventive_t": 0.0,
		"ai": {"unlocked": false, "level": 0, "training": 0.0, "deployed": false},
		"bounty": {"level": 0, "holes": [], "timer": 90.0, "patched": 0},
		"legal": {"compliance": {"pakistan": true}},
		"rivals": [], "rival_churn_t": 0.0,
		"market": {},
		"calendar": {"idx": -1, "id": "", "name": "", "t": 0.0, "rewarded": false},
		"event_next": 100.0, "pending": {}, "flags": {}, "event_log": [], "news": [],
		"achievements": [], "missions": {"day": -1, "items": []},
		"prestige": {"tier": 1, "mult": 1.0, "total": 0},
		"blueprints": {"owned": ["rack_cyan", "ui_neon"], "rack": "rack_cyan", "ui": "ui_neon", "led": "led_pulse"},
		"tutorials": {"done": []},
		"chal": {"active": false, "done": [], "backup": null},
		"sandbox": false, "sold": false,
		"settings": {"quality": 1, "sfx": true, "music": false, "fps": false, "lang": "en", "tutorial": true},
		"stats": {"income": 0.0, "expense": 0.0, "downtime": 0.0, "playtime": 0.0, "tickets_done": 0,
			"tickets_ignored": 0, "patches": 0, "events_blocked": 0, "hot_streak": 0.0, "photos": 0,
			"merges": 0, "preventive": 0, "blackout": 0, "breach": 0, "power_ok": 0.0},
		"company_name": "RackRise Labs",
		"last_save": Time.get_unix_time_from_system(),
		"created": Time.get_unix_time_from_system(),
	}
	EventSys.reset_market(st)
	RivalsSys.init(st)
	st.market.next = 150.0
	return st


func load_or_new() -> void:
	var data := SaveSystem.load_main()
	if data.is_empty():
		s = new_state()
		RivalsSys.init(s)
		Progression.ensure_daily(s)
		stats = Simulation.compute_stats(s)
		loaded = true
		Bus.notify.emit("Welcome to RackRise. Tap Start Tutorial in Settings to replay help.", "info")
		return
	s = _merge_defaults(data, new_state())
	if s.contracts.offers.size() > 8:
		s.contracts.offers = s.contracts.offers.slice(0, 8)
	RivalsSys.init(s)
	Progression.ensure_daily(s)
	stats = Simulation.compute_stats(s)
	loaded = true
	var away: float = Time.get_unix_time_from_system() - float(s.last_save)
	if away > 90.0:
		apply_offline(away)


## Fill any new keys added by a later version so old saves keep working.
func _merge_defaults(data: Dictionary, defaults: Dictionary) -> Dictionary:
	var out := defaults.duplicate(true)
	for k in data:
		if k in out and out[k] is Dictionary and data[k] is Dictionary:
			out[k] = _merge_defaults(data[k], out[k])
		else:
			out[k] = data[k]
	return out


func save_now() -> void:
	if not loaded or s.is_empty():
		return
	s.last_save = Time.get_unix_time_from_system()
	SaveSystem.save(s)


func apply_offline(seconds: float) -> void:
	var cap: float = (2.0 + Simulation.res_sum(s, "offline")) * 3600.0
	var used: float = minf(seconds, cap)
	var per_hour: float = maxf(0.0, float(stats.get("net_h", 0.0)))
	var gain: float = per_hour * (used / 3600.0) * 0.65
	if gain > 1.0:
		s.money = float(s.money) + gain
		Bus.alert.emit("Offline earnings: %s for %s away." % [DB.fmt_money(gain), DB.fmt_time(seconds)], "good")
	s.last_save = Time.get_unix_time_from_system()


func reset_save() -> void:
	SaveSystem.delete_save()
	s = new_state()
	RivalsSys.init(s)
	Progression.ensure_daily(s)
	stats = Simulation.compute_stats(s)
	world_time = 0.0
	loaded = true
	Bus.notify.emit("Save reset. New company created.", "warn")
	Bus.state_changed.emit()


# ---------------------------------------------------------------------------
# CLOCK
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if not loaded or s.is_empty():
		return
	if not paused:
		var frame: float = delta * speed
		world_time += frame
		s.stats.playtime = float(s.stats.playtime) + frame
		_tick_acc += frame
		var guard := 0
		while _tick_acc >= 0.25 and guard < 16:
			_tick_acc -= 0.25
			guard += 1
			tick(0.25)
		_autosave += delta
		if _autosave >= 20.0:
			_autosave = 0.0
			save_now()


func tick(dt: float) -> void:
	if s.is_empty():
		return
	# --- build queue -------------------------------------------------------
	for i in range(s.build.size() - 1, -1, -1):
		var b: Dictionary = s.build[i]
		b.t = float(b.t) - dt
		if float(b.t) <= 0.0:
			_finish_build(b)
			s.build.remove_at(i)

	ResearchSys.tick(s, dt)
	stats = Simulation.compute_stats(s)

	# --- battery / fuel flow ----------------------------------------------
	_update_power(dt, stats)

	# --- systems -----------------------------------------------------------
	ContractsSys.tick(s, dt, stats)
	ContractsSys.tick_tickets(s, dt)
	StaffSys.tick(s, dt)
	WarehouseSys.tick(s, dt)
	WarehouseSys.wear(s, dt, stats)
	LegalSys.tick(s, dt)
	EventSys.tick(s, dt, stats)
	tick_ai(dt)

	# --- money ------------------------------------------------------------
	var before: float = float(s.money)
	s.money = float(s.money) + float(stats.net_h) * dt / 3600.0
	var earned: float = maxf(0.0, float(s.money) - before)
	if earned > 0.0:
		s.stats.income = float(s.stats.income) + earned
		xp_gain(earned * 0.30)
		track_mission(s, "earn", earned)
	if float(s.money) < 0.0:
		s.money = 0.0
		# A company running at a loss loses credit slowly, not every tick.
		_credit_acc += dt
		if _credit_acc >= 60.0:
			_credit_acc = 0.0
			credit_hit(10)
			Bus.alert.emit("Negative cash flow. Credit score dropped 10 points.", "bad")
	else:
		_credit_acc = 0.0

	# --- uptime -----------------------------------------------------------
	var down: bool = bool(stats.shutdown) or bool(stats.overload) or float(stats.bw_used) > float(stats.bw)
	if down:
		s.uptime = clampf(float(s.uptime) - dt * 0.12, 0.0, 100.0)
		s.stats.downtime = float(s.stats.downtime) + dt
	else:
		# Recovery is fast enough to save a contract after one bad event.
		var rec: float = 0.22 * (1.0 + Simulation.res_sum(s, "reputation"))
		s.uptime = clampf(float(s.uptime) + dt * rec, 0.0, 100.0)
		s.stats.power_ok = float(s.stats.power_ok) + dt
		track_mission(s, "power", dt / 60.0)

	if float(stats.temp) < 60.0:
		s.stats.hot_streak = float(s.stats.hot_streak) + dt
	else:
		s.stats.hot_streak = 0.0

	# --- loans are paid every game hour -----------------------------------
	_loan_acc += dt
	if _loan_acc >= 60.0:
		_loan_acc -= 60.0
		_pay_loans()

	# --- slow systems (2 Hz) ----------------------------------------------
	_slow_acc += dt
	if _slow_acc >= 2.0:
		_slow_acc = 0.0
		RivalsSys.tick(s, 2.0, stats)
		Progression.check_achievements(s)
		check_ai_unlock()
		Bus.stats_tick.emit(stats)
		Bus.state_changed.emit()


func _update_power(dt: float, st: Dictionary) -> void:
	var surplus: float = float(st.power_supply) - float(st.power_demand)
	var cap: float = float(st.batt_cap)
	if cap > 0.0:
		if surplus > 0.0:
			s.battery = minf(cap, float(s.battery) + surplus * dt / 3600.0)
		else:
			var need: float = -surplus * dt / 3600.0
			var take: float = minf(float(s.battery), need)
			s.battery = float(s.battery) - take
	# Generators burn fuel when running.
	if float(s.power.gen) > 0 and float(s.fuel) > 0.0:
		var burn: float = float(s.power.gen) * 0.055 * dt
		s.fuel = maxf(0.0, float(s.fuel) - burn)
		if float(s.fuel) <= 0.0:
			Bus.alert.emit("Generators are out of fuel.", "bad")


func batt_out(st: Dictionary, _demand: float) -> float:
	var kw: float = float(st.batt_cap) / 45.0 * 12.0
	return minf(kw, float(st.battery) * 3.0)


func _finish_build(b: Dictionary) -> void:
	var table: String = b.table
	var key: String = b.key
	match table:
		"hw", "cooling", "power":
			s[table][key] = int(s[table][key]) + 1
		"buildings":
			s.buildings[key] = int(s.buildings[key]) + 1
		"hall":
			s.halls = int(s.halls) + 1
	var label: String = key
	if DB.HW.has(key):
		label = DB.HW[key].name
	elif DB.COOLING.has(key):
		label = DB.COOLING[key].name
	elif DB.POWER.has(key):
		label = DB.POWER[key].name
	elif DB.BUILDINGS.has(key):
		label = DB.BUILDINGS[key].name
	elif key == "hall":
		label = "Data Hall"
	stats = Simulation.compute_stats(s)
	s.stats.income = float(s.stats.income)
	Bus.notify.emit("Build finished: %s L%d" % [label, current_level(table, key)], "good")
	Bus.state_changed.emit()
	Progression.check_achievements(s)
	TutorialSys.check_feature(s, "buildings" if table == "buildings" else "hardware")


# ---------------------------------------------------------------------------
# PURCHASES
# ---------------------------------------------------------------------------
func table_for(table: String) -> Dictionary:
	match table:
		"hw": return DB.HW
		"cooling": return DB.COOLING
		"power": return DB.POWER
		"buildings": return DB.BUILDINGS
	return {}


func current_level(table: String, key: String) -> int:
	match table:
		"hw", "cooling", "power":
			return int(s[table].get(key, 0))
		"buildings":
			return int(s.buildings.get(key, 0))
		"hall":
			return int(s.halls)
	return 0


func purchase(table: String, key: String) -> String:
	var db_table: Dictionary = table_for(table)
	if db_table.is_empty() or not db_table.has(key):
		return "Unknown item."
	var row: Dictionary = db_table[key]
	var cur: int = current_level(table, key)
	if int(s.level) < int(row.unlock):
		return "Unlocks at level %d." % int(row.unlock)
	if cur >= int(row.max):
		return "Already at maximum level."
	if table == "hw" and key == "rack" and cur >= Simulation.max_racks(s):
		return "Hall capacity reached. Expand the data center."
	for b in s.build:
		if b.table == table and b.key == key:
			return "This item is already under construction."
	var cost: float = DB.cost(db_table, key, cur + 1)
	if table == "buildings":
		cost = float(DB.BUILDINGS[key].cost) * pow(DB.BUILDINGS[key].growth, cur) * market_mod("hw_price", 1.0)
	if float(s.money) < cost:
		return "Not enough money."
	var part: String = WarehouseSys.part_for(table, key)
	var discount: bool = false
	if part != "" and WarehouseSys.has_part(s, part):
		discount = true
		WarehouseSys.take_part(s, part)
		cost *= 0.88
	s.money = float(s.money) - cost
	var total: float = DB.build_time(db_table, key, cur + 1)
	if table == "buildings":
		total = float(row.time) * (1.0 + cur * 0.2) * market_mod("build", 1.0)
	s.build.append({"table": table, "key": key, "level": cur + 1, "t": total, "total": total,
		"cost": cost, "used_part": discount})
	s.stats.expense = float(s.stats.expense) + cost
	track_mission(s, "upgrades", 1.0)
	Bus.state_changed.emit()
	if total <= 0.25:
		_finish_build(s.build[s.build.size() - 1])
		s.build.remove_at(s.build.size() - 1)
		return "Built instantly."
	return "Construction started (%.0fs)." % total


func hall_cost() -> float:
	return floor(9000.0 * pow(2.3, int(s.halls) - 1))

func expand_hall() -> String:
	if int(s.halls) >= 5:
		return "All five halls are built."
	var unlock_lvl: int = int(s.halls) * 4
	if int(s.level) < unlock_lvl:
		return "Hall unlocks at level %d." % unlock_lvl
	for b in s.build:
		if b.table == "hall":
			return "Hall expansion already in progress."
	var cost := hall_cost()
	if float(s.money) < cost:
		return "Not enough money."
	s.money = float(s.money) - cost
	var total := 30.0 + int(s.halls) * 15.0
	s.build.append({"table": "hall", "key": "hall", "level": int(s.halls) + 1, "t": total, "total": total, "cost": cost})
	Bus.notify.emit("Hall construction started.", "info")
	return "New hall under construction."


func buy_fuel() -> String:
	var cost := 700.0
	if float(s.money) < cost:
		return "Not enough money."
	if float(s.fuel) > 480.0:
		return "Fuel tank is almost full."
	s.money = float(s.money) - cost
	s.fuel = minf(500.0, float(s.fuel) + 100.0)
	return "Bought 100 L of diesel."


func take_location(loc: String) -> String:
	if not DB.LOCATIONS.has(loc):
		return "Unknown location."
	if loc in s.locations:
		return "Already operating there."
	var row: Dictionary = DB.LOCATIONS[loc]
	if int(s.level) < int(row.unlock):
		return "Unlocks at level %d." % int(row.unlock)
	if float(s.money) < float(row.cost):
		return "Not enough money."
	s.money = float(s.money) - float(row.cost)
	s.locations.append(loc)
	s.legal.compliance[loc] = false
	stats = Simulation.compute_stats(s)
	Bus.notify.emit("New location: %s" % row.name, "good")
	TutorialSys.check_feature(s, "locations")
	Progression.check_achievements(s)
	return "Expanded to %s." % row.name


func set_location(loc: String) -> void:
	if loc in s.locations:
		s.active_location = loc
		stats = Simulation.compute_stats(s)
		Bus.state_changed.emit()


# ---------------------------------------------------------------------------
# INSURANCE / LOANS
# ---------------------------------------------------------------------------
func insurance_cost(level: int) -> float:
	return floor(4500.0 * pow(1.7, level - 1))

func buy_insurance() -> String:
	if int(s.level) < 6:
		return "Insurance unlocks at level 6."
	if int(s.insurance) >= 4:
		return "Maximum coverage."
	var c := insurance_cost(int(s.insurance) + 1)
	if float(s.money) < c:
		return "Not enough money."
	s.money = float(s.money) - c
	s.insurance = int(s.insurance) + 1
	Bus.notify.emit("Insurance upgraded to tier %d." % int(s.insurance), "good")
	Progression.check_achievements(s)
	return "Coverage upgraded."

func loan_options() -> Array:
	var base: float = 15000.0 * pow(2.0, int(s.prestige.tier) - 1)
	var credit_factor: float = clampf(float(s.credit) / 800.0, 0.4, 1.4)
	return [
		{"amount": roundf(base * credit_factor), "rate": 0.09, "hours": 10},
		{"amount": roundf(base * 4.0 * credit_factor), "rate": 0.07, "hours": 16},
		{"amount": roundf(base * 12.0 * credit_factor), "rate": 0.055, "hours": 24},
	]

func take_loan(index: int) -> String:
	if int(s.level) < 5:
		return "Loans unlock at level 5."
	var opts := loan_options()
	if index < 0 or index >= opts.size():
		return "Invalid loan."
	var o: Dictionary = opts[index]
	s.money = float(s.money) + float(o.amount)
	s.loans.append({"amount": float(o.amount), "balance": float(o.amount) * 1.25,
		"payment": float(o.amount) * 1.25 / float(o.hours), "left": int(o.hours)})
	Bus.notify.emit("Loan taken: %s" % DB.fmt_money(o.amount), "info")
	return "Loan approved."

func repay_loan(index: int) -> String:
	if index < 0 or index >= s.loans.size():
		return "No loan."
	var l: Dictionary = s.loans[index]
	if float(s.money) < float(l.balance):
		return "Not enough money for early repayment."
	s.money = float(s.money) - float(l.balance)
	s.loans.remove_at(index)
	s.credit = mini(900, int(s.credit) + 15)
	Bus.notify.emit("Loan repaid in full.", "good")
	return "Loan repaid."

func _pay_loans() -> void:
	for i in range(s.loans.size() - 1, -1, -1):
		var l: Dictionary = s.loans[i]
		var pay: float = float(l.payment) * (1.0 - Simulation.staff_effect(s, "finance_manager") * 0.05)
		if float(s.money) >= pay:
			s.money = float(s.money) - pay
			l.balance = maxf(0.0, float(l.balance) - pay)
			l.left = int(l.left) - 1
			s.credit = mini(900, int(s.credit) + 1)
			if float(l.balance) <= 0.0 or int(l.left) <= 0:
				s.loans.remove_at(i)
				Bus.notify.emit("Loan fully repaid.", "good")
		else:
			l.left = int(l.left) + 1
			s.credit = maxi(200, int(s.credit) - 30)
			add_reputation(-1.0)
			Bus.notify.emit("Missed loan payment. Credit score down.", "bad")

func credit_hit(n: int) -> void:
	s.credit = maxi(200, int(s.credit) - n)


# ---------------------------------------------------------------------------
# AI HOSTING
# ---------------------------------------------------------------------------
func ai_requirements() -> Dictionary:
	return {
		"level": int(s.level) >= 10 or bool(s.ai.unlocked),
		"gpu": int(s.hw.gpu) >= 3,
		"storage": float(stats.get("storage", 0.0)) >= 40.0,
		"cooling": float(stats.get("cooling", 0.0)) >= 900.0,
	}

func check_ai_unlock() -> void:
	if bool(s.ai.unlocked) or int(s.level) < 10:
		return
	var req := ai_requirements()
	if bool(req.gpu) and bool(req.storage) and bool(req.cooling):
		s.ai.unlocked = true
		Bus.notify.emit("AI hosting unlocked! Open More > AI Hosting.", "good")
		TutorialSys.check_feature(s, "ai")

func ai_train_cost() -> float:
	return roundf(25000.0 * pow(2.1, int(s.ai.level)))

func ai_train_time() -> float:
	var t := 70.0 + int(s.ai.level) * 35.0
	return t * (1.0 - Simulation.res_sum(s, "ai") * 0.25)

func start_ai_training() -> String:
	if not bool(s.ai.unlocked):
		return "Reach level 10 with GPU racks, storage and cooling."
	if float(s.ai.training) > 0.0:
		return "Training already running."
	var c := ai_train_cost()
	if float(s.money) < c:
		return "Not enough money."
	s.money = float(s.money) - c
	s.ai.training = ai_train_time()
	Bus.notify.emit("AI model training started.", "info")
	return "Training started."

func tick_ai(dt: float) -> void:
	if float(s.ai.training) <= 0.0:
		return
	s.ai.training = maxf(0.0, float(s.ai.training) - dt)
	if float(s.ai.training) <= 0.0:
		s.ai.level = int(s.ai.level) + 1
		s.ai.deployed = true
		add_reputation(2.0)
		xp_gain(120.0)
		Bus.notify.emit("AI model v%d deployed. API income started." % int(s.ai.level), "good")
		Progression.check_achievements(s)
		stats = Simulation.compute_stats(s)


# ---------------------------------------------------------------------------
# EVENTS / HELPERS
# ---------------------------------------------------------------------------
func resolve_event(key: String, bonus: float) -> void:
	stats = Simulation.compute_stats(s)
	EventSys.resolve(s, key, bonus, stats)
	stats = Simulation.compute_stats(s)


func resolve_minigame(ratio: float) -> void:
	if s.pending.is_empty():
		return
	var key: String = s.pending.key
	s.pending = {}
	resolve_event(key, clampf(ratio, 0.0, 1.0))


func auto_defense(st: Dictionary) -> bool:
	if not st.staff.has("security_manager"):
		return false
	return float(st.staff.security_manager.skill) >= 1.5 and float(st.staff.security_manager.morale) > 40.0


func bounty_defense(st: Dictionary) -> float:
	return LegalSys.defense_bonus(st)


func market_mod(key: String, dflt: float) -> float:
	if s.is_empty() or not s.has("market"):
		return dflt
	return float(s.market.get(key, dflt))


func challenge_mod(st: Dictionary, key: String, dflt: float) -> float:
	if st.is_empty() or not bool(st.chal.active):
		return dflt
	var mods: Dictionary = st.chal.get("mods", {})
	return float(mods.get(key, dflt))


func add_reputation(v: float) -> void:
	s.reputation = clampf(float(s.reputation) + v * market_mod("rep", 1.0), 0.0, 100.0)


func xp_gain(v: float) -> void:
	if v <= 0.0:
		return
	s.xp = float(s.xp) + v * float(s.prestige.mult)
	var guard := 0
	while float(s.xp) >= xp_needed(int(s.level)) and guard < 40:
		s.xp = float(s.xp) - xp_needed(int(s.level))
		s.level = int(s.level) + 1
		guard += 1
		s.money = float(s.money) + 300.0 * int(s.level)
		Bus.notify.emit("Company level %d. New options unlocked." % int(s.level), "good")
		TutorialSys.check_unlocks(s)
		Bus.state_changed.emit()


func xp_needed(level: int) -> float:
	return roundf(70.0 * pow(level, 1.35))


func track_mission(st: Dictionary, kind: String, amount: float) -> void:
	Progression.track_mission(st, kind, amount)


func ticket_satisfaction(st: Dictionary, client: String, delta: float) -> void:
	for c in st.contracts.active:
		if c.name == client:
			c.satisfaction = clampf(float(c.satisfaction) + delta, 0.0, 100.0)
			return
	for o in st.contracts.offers:
		if o.name == client:
			o.satisfaction_bonus = float(o.get("satisfaction_bonus", 0.0)) + delta
			return


func push_news(text: String) -> void:
	s.news.push_front({"text": text, "t": world_time})
	if s.news.size() > 20:
		s.news.pop_back()


func company_name(st: Dictionary) -> String:
	return String(st.get("company_name", "RackRise Labs"))


# ---------------------------------------------------------------------------
# PRESTIGE / M&A / CHALLENGES
# ---------------------------------------------------------------------------
func can_prestige() -> bool:
	return int(s.level) >= 25

func prestige() -> String:
	if not can_prestige():
		return "Prestige unlocks at level 25."
	var tier: int = int(s.prestige.tier) + 1
	var mult: float = 1.0 + tier * 0.25
	var keep := {
		"prestige": {"tier": tier, "mult": mult, "total": int(s.prestige.total) + 1},
		"achievements": s.achievements.duplicate(),
		"blueprints": s.blueprints.duplicate(true),
		"tutorials": s.tutorials.duplicate(true),
		"chal": {"active": false, "done": s.chal.done.duplicate(), "backup": null},
		"settings": s.settings.duplicate(true),
		"company_name": s.company_name,
	}
	var research_keep: Array = s.research.done.duplicate()
	s = new_state()
	for k in keep:
		s[k] = keep[k]
	s.research.done = research_keep
	RivalsSys.init(s)
	Progression.ensure_daily(s)
	world_time = 0.0
	stats = Simulation.compute_stats(s)
	save_now()
	Bus.notify.emit("Prestige! You are now a Tier %d company (x%.2f income)." % [tier, mult], "good")
	Bus.state_changed.emit()
	Progression.check_achievements(s)
	return "Prestige into Tier %d." % tier


## Pause and speed control. Speed multiplies game time only.
func toggle_pause() -> bool:
	paused = not paused
	Bus.state_changed.emit()
	return paused


func cycle_speed() -> float:
	speed = 1.0 if speed >= 3.0 else speed + 1.0
	Bus.state_changed.emit()
	return speed


func sell_company() -> String:
	if int(s.level) < 20:
		return "Buyers appear at level 20."
	var payout: float = float(stats.get("score", 0.0)) * 120.0 + 250000.0
	var tier: int = int(s.prestige.tier) + 1
	var mult: float = 1.0 + tier * 0.25
	var keep := {
		"prestige": {"tier": tier, "mult": mult, "total": int(s.prestige.total) + 1},
		"achievements": s.achievements.duplicate(),
		"blueprints": s.blueprints.duplicate(true),
		"tutorials": s.tutorials.duplicate(true),
		"settings": s.settings.duplicate(true),
		"company_name": s.company_name,
	}
	var research_keep: Array = s.research.done.duplicate()
	# New Game+: the buyer takes the company, you keep your meta progress and
	# start a fresh operation with the payout as capital.
	s = new_state()
	for k in keep:
		s[k] = keep[k]
	s.research.done = research_keep
	s.money = payout
	RivalsSys.init(s)
	Progression.ensure_daily(s)
	world_time = 0.0
	stats = Simulation.compute_stats(s)
	save_now()
	Bus.notify.emit("Company sold for %s. New Game+ at Tier %d (x%.2f income)." % [DB.fmt_money(payout), tier, mult], "good")
	Bus.state_changed.emit()
	Progression.check_achievements(s)
	return "Sold for %s. Prestige tier %d." % [DB.fmt_money(payout), tier]


func buyout_price(id: int) -> float:
	return RivalsSys.buyout_price(s, id)


func buyout_rival(id: int) -> String:
	for i in range(s.rivals.size()):
		var r: Dictionary = s.rivals[i]
		if int(r.id) != id:
			continue
		var price := RivalsSys.buyout_price(s, id)
		if float(s.money) < price:
			return "Not enough money (need %s)." % DB.fmt_money(price)
		s.money = float(s.money) - price
		s.rivals.remove_at(i)
		s.stats.merges = int(s.stats.merges) + 1
		add_reputation(6.0)
		xp_gain(400.0)
		Bus.notify.emit("Acquired %s. Clients absorbed." % r.name, "good")
		Progression.check_achievements(s)
		return "Acquired %s." % r.name
	return "Rival not found."


func start_challenge(id: String) -> String:
	if bool(s.chal.active):
		return "Finish or abandon the current challenge first."
	var def := {}
	for c in DB.CHALLENGES:
		if c.id == id:
			def = c
	if def.is_empty():
		return "Unknown challenge."
	_chal_backup = s.duplicate(true)
	SaveSystem.write_json("user://challenge_backup.json", _chal_backup)
	s = new_state()
	s.prestige = {"tier": 1, "mult": 1.0, "total": 0}
	s.chal = {"active": true, "id": id, "name": def.name, "goal": def.goal,
		"target": def.target, "t": def.time, "mods": def.mods, "backup": null}
	s.money = float(def.mods.get("start_money", DB.START_MONEY))
	s.flags = {}
	s.contracts.next_offer = 2.0
	if def.mods.has("ai_unlock"):
		s.ai.unlocked = true
		s.hw.gpu = 2
		s.hw.rack = 3
		s.cooling.ac = 3
		s.power.grid = 3
		s.money = 60000.0
		s.level = 8
	s.tutorials.done = TutorialSys.all_ids()
	s.settings.tutorial = false
	RivalsSys.init(s)
	Progression.ensure_daily(s)
	stats = Simulation.compute_stats(s)
	Bus.notify.emit("Challenge started: %s" % def.name, "warn")
	return "Challenge started."


func finish_challenge(win: bool) -> void:
	if not bool(s.chal.active):
		return
	var def_id: String = s.chal.get("id", "")
	var def := {}
	for c in DB.CHALLENGES:
		if c.id == def_id:
			def = c
	var reward: float = float(def.get("reward", 0.0))
	if _chal_backup.is_empty():
		_chal_backup = SaveSystem.read_json("user://challenge_backup.json")
	var restored: Dictionary = _chal_backup.duplicate(true) if not _chal_backup.is_empty() else new_state()
	var done_list: Array = []
	if restored.has("chal") and restored.chal is Dictionary:
		done_list = restored.chal.get("done", [])
	_chal_backup = {}
	s = _merge_defaults(restored, new_state())
	s.chal = {"active": false, "done": done_list, "backup": null}
	if win:
		s.money = float(s.money) + reward
		if not def_id in s.chal.done:
			s.chal.done.append(def_id)
		s.achievements = s.achievements if s.achievements else []
		if not "challenge_win" in s.achievements:
			s.achievements.append("challenge_win")
		Bus.notify.emit("Challenge complete! Reward %s" % DB.fmt_money(reward), "good")
	else:
		Bus.notify.emit("Challenge failed. Company restored.", "bad")
	stats = Simulation.compute_stats(s)
	save_now()
	Bus.state_changed.emit()
	Progression.check_achievements(s)


func abandon_challenge() -> void:
	finish_challenge(false)


func sandbox_toggle(on: bool) -> void:
	s.sandbox = on
	if on:
		s.money = 999_999_999.0
		Bus.notify.emit("Sandbox mode: unlimited money. Achievements still work.", "warn")
	else:
		Bus.notify.emit("Sandbox mode off.", "info")
	Bus.state_changed.emit()


# ---------------------------------------------------------------------------
# SAVE CODES
# ---------------------------------------------------------------------------
func export_code() -> String:
	s.last_save = Time.get_unix_time_from_system()
	return SaveSystem.export_code(s)


func import_code(code: String) -> bool:
	var data := SaveSystem.import_code(code)
	if data.is_empty() or not data.has("hw") or not data.has("v"):
		return false
	if int(data.get("v", 0)) > DB.SAVE_VERSION:
		return false
	s = _merge_defaults(data, new_state())
	RivalsSys.init(s)
	Progression.ensure_daily(s)
	stats = Simulation.compute_stats(s)
	save_now()
	Bus.notify.emit("Save imported.", "good")
	Bus.state_changed.emit()
	return true


func set_setting(key: String, value: Variant) -> void:
	s.settings[key] = value
	if key == "quality":
		Bus.quality_changed.emit(int(value))
	save_now()
	Bus.settings_changed.emit()
	Bus.state_changed.emit()
