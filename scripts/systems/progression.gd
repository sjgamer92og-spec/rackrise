class_name Progression
## ---------------------------------------------------------------------------
## Achievements, daily missions and cosmetic blueprint unlocks.
## ---------------------------------------------------------------------------

static func has_ach(s: Dictionary, id: String) -> bool:
	return id in s.achievements


static func check_achievements(s: Dictionary) -> void:
	var st: Dictionary = Game.stats
	for a in DB.ACHIEVEMENTS:
		if has_ach(s, a.id):
			continue
		if not _condition(s, a.id, st):
			continue
		s.achievements.append(a.id)
		s.money = float(s.money) + float(a.reward)
		Bus.notify.emit("Achievement: %s (+%s)" % [a.name, DB.fmt_money(a.reward)], "good")
		unlock_blueprint_for(s, "ach:" + a.id)
		Game.push_news("Achievement unlocked: %s" % a.name)


static func _condition(s: Dictionary, id: String, st: Dictionary) -> bool:
	match id:
		"first_contract": return int(s.contracts.completed) + s.contracts.active.size() >= 1
		"ten_racks": return int(s.hw.rack) >= 10
		"millionaire": return float(s.money) >= 1_000_000.0
		"uptime_king": return float(s.uptime) >= 99.99 and s.contracts.active.size() >= 3
		"ai_launch": return bool(s.ai.deployed)
		"first_patch": return int(s.stats.patches) >= 1
		"green_hero": return float(st.get("green", 0.0)) >= 80.0
		"no_fires": return float(s.stats.get("hot_streak", 0.0)) >= 600.0
		"three_locations": return s.locations.size() >= 3
		"ten_contracts": return int(s.contracts.completed) >= 10
		"rival_beaten": return RivalsSys.player_rank(s, st) == 1
		"prestige": return int(s.prestige.tier) >= 2
		"warehouse": return int(s.warehouse.orders_done) >= 10
		"tickets_50": return int(s.stats.tickets_done) >= 50
		"challenge_win": return s.chal.done.size() >= 1
		"photo": return int(s.stats.photos) >= 1
		"insurance": return int(s.insurance) >= 1
		"quarter_billion": return float(s.money) >= 250_000_000.0
		"full_research": return s.research.done.size() >= 10
		"merge": return int(s.stats.merges) >= 1
	return false


static func on_contract_signed(s: Dictionary) -> void:
	check_achievements(s)


static func on_contract_done(s: Dictionary) -> void:
	check_achievements(s)
	Game.track_mission(s, "contracts", 1.0)


# ---------------------------------------------------------------------------
# BLUEPRINTS
# ---------------------------------------------------------------------------
static func owns_blueprint(s: Dictionary, id: String) -> bool:
	return id in s.blueprints.owned


static func unlock_blueprint_for(s: Dictionary, cost_tag: String) -> void:
	for b in DB.BLUEPRINTS:
		if b.cost == cost_tag and not owns_blueprint(s, b.id):
			s.blueprints.owned.append(b.id)
			s.money = float(s.money) + 1200.0
			Bus.notify.emit("Blueprint unlocked: %s" % b.name, "good")


static func equip_blueprint(s: Dictionary, id: String) -> String:
	if not owns_blueprint(s, id):
		return "Blueprint not owned."
	for b in DB.BLUEPRINTS:
		if b.id != id:
			continue
		if b.kind == "rack":
			s.blueprints.rack = id
		elif b.kind == "ui":
			s.blueprints.ui = id
		elif b.kind == "led":
			s.blueprints.led = id
		Bus.state_changed.emit()
		return "Applied %s." % b.name
	return "Unknown blueprint."


static func rack_color(s: Dictionary) -> Color:
	for b in DB.BLUEPRINTS:
		if b.id == s.blueprints.get("rack", "rack_cyan"):
			return Color(b.value)
	return Color("#2ce8f5")


static func ui_color(s: Dictionary) -> Color:
	for b in DB.BLUEPRINTS:
		if b.id == s.blueprints.get("ui", "ui_neon"):
			return Color(b.value)
	return Color("#2ce8f5")


static func led_mode(s: Dictionary) -> String:
	for b in DB.BLUEPRINTS:
		if b.id == s.blueprints.get("led", "led_pulse"):
			return b.value
	return "pulse"


# ---------------------------------------------------------------------------
# DAILY MISSIONS
# ---------------------------------------------------------------------------
static func ensure_daily(s: Dictionary) -> void:
	var day: int = int(Time.get_unix_time_from_system() / 86400.0)
	if int(s.missions.get("day", -1)) == day and not s.missions.get("items", []).is_empty():
		return
	s.missions.day = day
	var items: Array = []
	var pool: Array = DB.MISSIONS.duplicate()
	pool.shuffle()
	for i in range(3):
		var t: Dictionary = pool[i % pool.size()]
		items.append({
			"id": t.id, "target": float(t.target), "progress": 0.0,
			"reward": float(t.reward), "claimed": false,
			"text": String(t.text).replace("{target}", str(int(t.target))),
		})
	s.missions.items = items


static func track_mission(s: Dictionary, kind: String, amount: float) -> void:
	ensure_daily(s)
	for m in s.missions.items:
		if m.id != kind or bool(m.claimed):
			continue
		if float(m.progress) >= float(m.target):
			continue
		m.progress = minf(float(m.target), float(m.progress) + amount)
		if float(m.progress) >= float(m.target):
			Bus.notify.emit("Mission complete! Claim the reward.", "good")


static func claim_mission(s: Dictionary, index: int) -> String:
	ensure_daily(s)
	if index < 0 or index >= s.missions.items.size():
		return "No mission."
	var m: Dictionary = s.missions.items[index]
	if bool(m.claimed):
		return "Already claimed."
	if float(m.progress) < float(m.target):
		return "Mission not complete."
	m.claimed = true
	s.money = float(s.money) + float(m.reward)
	Game.xp_gain(float(m.reward) * 0.02)
	Bus.notify.emit("Mission reward: %s" % DB.fmt_money(m.reward), "good")
	return "Reward claimed."
