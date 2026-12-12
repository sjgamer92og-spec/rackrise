class_name EventSys
## ---------------------------------------------------------------------------
## Attacks, disasters, power failures, legal audits, market news, calendar.
## Frequency scales with company size. Most big events show a warning first.
## ---------------------------------------------------------------------------

static func reset_market(s: Dictionary) -> void:
	s.market = {"event": "", "name": "", "text": "", "t": 0.0, "next": 120.0,
		"hw_price": 1.0, "build": 1.0, "pay": 1.0, "ai": 1.0, "churn": 1.0,
		"energy": 1.0, "gpu_price": 1.0, "rep": 1.0, "ai_offers": 1.0}


static func tick(s: Dictionary, dt: float, stats: Dictionary) -> void:
	tick_market(s, dt)
	tick_calendar(s, dt)
	tick_pending(s, dt)

	# --- random event scheduler -------------------------------------------
	s.event_next = float(s.event_next) - dt
	if s.event_next <= 0.0:
		var level: float = float(s.level)
		# Early company: an event every ~3 minutes. Busy company: every ~45s.
		var interval: float = maxf(45.0, 200.0 - level * 4.5)
		interval *= 1.0 / maxf(0.5, Game.challenge_mod(s, "attack", 1.0))
		s.event_next = interval * (0.7 + randf() * 0.6)
		fire_random(s, stats)

	# --- tick active effects ----------------------------------------------
	for key in ["blackout_t", "surge_t", "overheat_t", "ddos_t", "isp_t", "ai_boost_t"]:
		if float(s.flags.get(key, 0.0)) > 0.0:
			s.flags[key] = maxf(0.0, float(s.flags[key]) - dt)


static func tick_pending(s: Dictionary, dt: float) -> void:
	if s.pending.is_empty():
		return
	s.pending.t = float(s.pending.t) - dt
	if float(s.pending.t) <= 0.0:
		var key: String = s.pending.key
		s.pending = {}
		Game.resolve_event(key, 0.0)


static func tick_market(s: Dictionary, dt: float) -> void:
	var m: Dictionary = s.market
	if float(m.t) > 0.0:
		m.t = maxf(0.0, float(m.t) - dt)
		if float(m.t) <= 0.0:
			var old_name: String = m.name
			reset_market(s)
			Bus.notify.emit("Market normalised after %s." % old_name, "info")
		return
	m.next = float(m.next) - dt
	if float(m.next) > 0.0:
		return
	var keys: Array = DB.MARKET.keys()
	var id: String = keys[randi() % keys.size()]
	var ev: Dictionary = DB.MARKET[id]
	m.event = id
	m.name = ev.name
	m.text = ev.text
	m.t = float(ev.dur)
	m.next = 999999.0
	for k in ev:
		if k in ["name", "text", "dur"]:
			continue
		m[k] = ev[k]
	Bus.notify.emit("Market: %s" % ev.name, "warn")
	Game.push_news(ev.text)


static func tick_calendar(s: Dictionary, dt: float) -> void:
	var cal: Dictionary = s.calendar
	if float(cal.t) > 0.0:
		cal.t = maxf(0.0, float(cal.t) - dt)
		if float(cal.t) <= 0.0:
			var done_name: String = cal.name
			cal.idx = -1
			cal.id = ""
			cal.name = ""
			cal.rewarded = false
			Bus.notify.emit("%s event ended." % done_name, "info")
		return
	# Rotate the calendar every 10 minutes of play.
	var idx := int(Game.world_time / 600.0) % DB.CALENDAR.size()
	if idx == int(cal.idx):
		return
	cal.idx = idx
	var ev: Dictionary = DB.CALENDAR[idx]
	cal.id = ev.id
	cal.name = ev.name
	cal.t = float(ev.dur)
	cal.rewarded = false
	Game.push_news("Event: %s - %s" % [ev.name, ev.text])
	Bus.notify.emit("Limited event: %s" % ev.name, "good")
	# Special contract offer for the event.
	if idx >= 0:
		ContractsSys.generate_offers(s, true)
		if not s.contracts.offers.is_empty():
			var o: Dictionary = s.contracts.offers[s.contracts.offers.size() - 1]
			o.pay_h = roundf(float(o.pay_h) * 1.5)
			o.name = ev.name + " Special"
			if ev.has("pay_type") and ev.pay_type != "":
				o.cid = ev.pay_type
			o.event = ev.id


static func calendar_pay_mod(s: Dictionary) -> float:
	var cal: Dictionary = s.calendar
	if float(cal.get("t", 0.0)) <= 0.0:
		return 1.0
	for ev in DB.CALENDAR:
		if ev.id == cal.get("id", ""):
			return float(ev.get("pay", 1.0))
	return 1.0


static func fire_random(s: Dictionary, stats: Dictionary) -> void:
	var options: Array = []
	var level: int = int(s.level)
	for key in DB.EVENT_KEYS:
		var ev: Dictionary = DB.EVENTS[key]
		if level < int(ev.min_level):
			continue
		var w: int = int(ev.weight)
		# Climate risk per location makes disasters more likely.
		if ev.kind == "disaster":
			w = int(w * float(Simulation.location(s).risk))
		for i in range(maxi(1, w)):
			options.append(key)
	if options.is_empty():
		return
	var key: String = options[randi() % options.size()]
	var ev: Dictionary = DB.EVENTS[key]
	var warn: float = float(ev.warn) * (1.0 + float(s.buildings.soc) * 0.03)
	if float(s.staff.get("security_manager", {}).get("skill", 1.0)) > 2.0:
		warn += 3.0
	if warn > 0.0:
		s.pending = {"key": key, "t": warn, "total": warn}
		Bus.alert.emit("Warning: %s in %ds. %s" % [ev.name, int(warn), ev.desc], "warn")
		Bus.event_started.emit({"key": key, "ev": ev, "warning": true, "t": warn})
		if bool(ev.get("minigame", false)) and not Game.auto_defense(s):
			Bus.minigame_request.emit({"key": key, "ev": ev, "t": warn})
	else:
		Game.resolve_event(key, 0.0)


## base_bonus: 0..1 from the defence minigame.
static func resolve(s: Dictionary, key: String, base_bonus: float, stats: Dictionary) -> void:
	if not DB.EVENTS.has(key):
		return
	var ev: Dictionary = DB.EVENTS[key]
	var def_type: String = ev.defense
	var defense := 0.0
	match def_type:
		"security":
			defense = float(stats.security) / 6.0
		"cooling":
			defense = float(stats.cooling) / maxf(1.0, float(stats.heat)) * 6.0
			defense += float(s.cooling.liquid) * 0.4
		"power":
			defense = float(s.power.battery) * 0.8 + float(s.power.gen) * 0.5
		"maintenance":
			defense = (float(s.condition.rack) / 100.0) * 3.0 + float(s.warehouse.parts.get("psu", 0)) * 0.4
		"legal":
			defense = float(s.buildings.office) * 0.3 + Simulation.staff_effect(s, "legal_counsel") * 3.0
	defense += Game.bounty_defense(s)
	defense += base_bonus * 6.0
	if Game.auto_defense(s) and bool(ev.get("minigame", false)):
		defense += 4.0

	var size := 3.0 + float(s.level) * 0.6 + float(s.contracts.active.size()) * 0.8
	var strength := size * (0.8 + randf() * 0.6)
	strength *= Game.challenge_mod(s, "attack", 1.0)
	if key == "hackweek":
		strength *= 1.8

	var defended: bool = defense >= strength
	var insurance_cut: float = 1.0 - float(s.insurance) * 0.20
	var money_loss := 0.0
	var downtime := 0.0
	var cond_loss := 0.0

	if defended:
		Bus.notify.emit("%s blocked. Security held." % ev.name, "good")
		Game.add_reputation(0.4)
		Game.xp_gain(15.0)
		s.stats.events_blocked = int(s.stats.events_blocked) + 1
	else:
		var margin: float = clampf((strength - defense) / maxf(strength, 1.0), 0.1, 1.0)
		money_loss = float(stats.income_h) * (0.25 + margin * 0.75) * insurance_cut
		money_loss = minf(money_loss, float(s.money) * 0.30)
		downtime = (10.0 + margin * 32.0) * (1.0 - float(s.insurance) * 0.15)
		cond_loss = margin * 9.0
		s.money = maxf(0.0, float(s.money) - money_loss)
		s.uptime = clampf(float(s.uptime) - downtime * 0.07, 0.0, 100.0)
		s.stats.downtime = float(s.stats.downtime) + downtime
		Game.add_reputation(-1.6 * float(ev.get("weight", 5)) / 8.0)
		for c in s.contracts.active:
			c.satisfaction = maxf(0.0, float(c.satisfaction) - 6.0 * margin)
		Bus.notify.emit("%s hit: -%s, %.0fs downtime" % [ev.name, DB.fmt_money(money_loss), downtime], "bad")
		EventSys.add_log(s, "%s caused %s damage" % [ev.name, DB.fmt_money(money_loss)])

	# Side effects
	match key:
		"ddos":
			s.flags.ddos_t = maxf(float(s.flags.get("ddos_t", 0.0)), 30.0)
		"isp_outage":
			s.flags.isp_t = maxf(float(s.flags.get("isp_t", 0.0)), 20.0)
		"overheat":
			s.flags.overheat_t = maxf(float(s.flags.get("overheat_t", 0.0)), 25.0)
		"fire":
			cond_loss += 12.0
		"flood":
			cond_loss += 8.0
		"surge":
			s.flags.surge_t = 15.0
			cond_loss += 5.0
		"audit":
			if not LegalSys.is_compliant(s, s.active_location):
				var fine: float = 6000.0 + float(s.level) * 900.0
				fine *= 1.0 - Simulation.staff_effect(s, "legal_counsel") * 0.25
				s.money = maxf(0.0, float(s.money) - fine)
				Game.add_reputation(-3.0)
				Bus.notify.emit("Audit failed: fine %s" % DB.fmt_money(fine), "bad")
			else:
				Bus.notify.emit("Audit passed. Compliance records clean.", "good")
				Game.add_reputation(0.6)
		"lawsuit":
			var fee: float = 4000.0 + float(s.contracts.breaches) * 900.0
			fee *= 1.0 - Simulation.staff_effect(s, "legal_counsel") * 0.3
			s.money = maxf(0.0, float(s.money) - fee)
			Game.add_reputation(-2.0)
			Bus.notify.emit("Court fine: %s" % DB.fmt_money(fee), "bad")

	if cond_loss > 0.0:
		s.condition.rack = maxf(20.0, float(s.condition.rack) - cond_loss)
		s.condition.cooling = maxf(20.0, float(s.condition.cooling) - cond_loss * 0.5)
	Bus.state_changed.emit()


static func add_log(s: Dictionary, text: String) -> void:
	s.event_log.push_front({"t": Time.get_unix_time_from_system(), "text": text})
	if s.event_log.size() > 30:
		s.event_log.pop_back()


static func blackout(s: Dictionary, seconds: float) -> void:
	s.flags.blackout_t = seconds
	s.stats.blackout = int(s.stats.blackout) + 1
	var batt: float = float(s.power.battery) * 45.0
	Bus.alert.emit("Grid blackout! Battery covers %.0f kWh." % float(s.battery), "bad")
	if batt <= 0.0:
		Bus.notify.emit("Blackout with no battery backup. Downtime!", "bad")
