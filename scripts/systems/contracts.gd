class_name ContractsSys
## ---------------------------------------------------------------------------
## Contracts, SLAs, client churn and support tickets.
## A contract is a promise: bandwidth, storage, RAM, compute/GPU, latency,
## uptime and security. Fail the promise and you pay.
## ---------------------------------------------------------------------------

static func new_id() -> String:
	return "%d_%d" % [Time.get_ticks_msec(), randi() % 100000]


static func demand(s: Dictionary) -> Dictionary:
	var d := {"bw": 0.0, "storage": 0.0, "ram": 0.0, "compute": 0.0, "gpu": 0.0}
	for c in s.contracts.active:
		d.bw += float(c.bw)
		d.storage += float(c.storage)
		d.ram += float(c.ram)
		d.compute += float(c.compute)
		d.gpu += float(c.gpu)
	return d


static func satisfaction_factor(c: Dictionary) -> float:
	return 0.72 + clampf(float(c.satisfaction) / 100.0, 0.0, 1.0) * 0.38


static func contract_income(s: Dictionary, c: Dictionary) -> float:
	if c.get("breached", false):
		return 0.0
	return float(c.pay_h) * satisfaction_factor(c)


## Create one offer that the player can actually serve.
static func make_offer(s: Dictionary) -> Dictionary:
	var stats: Dictionary = Simulation.compute_stats(s)
	var pool: Array = DB.client_ids_for_level(int(s.level))
	if pool.is_empty():
		pool = ["website"]
	var cid: String = pool[randi() % pool.size()]
	var base: Dictionary = DB.CLIENTS[cid]

	var scale := 0.55 + float(s.level) * 0.07 + randf() * 0.30
	# Keep offers inside what the player can deliver, so the choice is real.
	var max_bw_scale: float = float(stats.bw) * 0.85 / maxf(float(base.bw), 1.0)
	var max_st_scale: float = float(stats.storage) * 0.55 / maxf(float(base.storage), 0.1)
	scale = minf(scale, maxf(0.35, minf(max_bw_scale, max_st_scale)))
	var req_scale: float = maxf(0.35, scale)

	var rep_bonus: float = 1.0 + clampf((float(s.reputation) - 50.0) / 200.0, -0.15, 0.25)
	var pay: float = float(base.pay) * req_scale * rep_bonus
	pay *= Game.market_mod("pay", 1.0)
	if cid == "ai":
		pay *= Game.market_mod("ai", 1.0)

	var name: String = DB.CLIENT_NAMES[randi() % DB.CLIENT_NAMES.size()]
	if randf() < 0.4:
		name += " " + ["Ltd", "Group", "Inc", "Labs"][randi() % 4]

	var hours: float = float(base.hours) * (0.8 + randf() * 0.6)
	var offer := {
		"id": new_id(), "cid": cid, "name": name,
		"client_type": base.name,
		"location": s.active_location,
		"scale": req_scale,
		"bw": roundf(float(base.bw) * req_scale),
		"storage": roundf(float(base.storage) * req_scale * 10.0) / 10.0,
		"ram": roundf(float(base.ram) * req_scale),
		"compute": roundf(float(base.compute) * req_scale),
		"gpu": float(base.gpu),
		"latency": int(base.latency),
		"uptime": float(base.uptime),
		"security": float(base.security),
		"pay_h": roundf(pay),
		"hours": roundf(hours * 10.0) / 10.0,
		"left": roundf(hours * 3600.0),
		"color": base.color, "icon": base.icon,
		"risk": base.risk, "expires": 150.0,
	}
	if cid == "ai" and Game.market_mod("ai_offers", 1.0) > 1.0:
		offer.expires = 240.0
	return offer


static func generate_offers(s: Dictionary, force := false) -> void:
	var cap := 3 + int(s.halls)
	if s.contracts.offers.size() >= cap and not force:
		return
	if s.contracts.offers.size() >= cap + 2:
		return
	s.contracts.offers.append(make_offer(s))


## Every offer's requirements compared to the live stats - used by the UI.
static func check_offer(s: Dictionary, o: Dictionary, stats: Dictionary) -> Dictionary:
	var problems: Array = []
	if float(o.bw) > float(stats.bw):
		problems.append("Bandwidth %.0f/%.0f Mbps" % [o.bw, stats.bw])
	if float(o.storage) > float(stats.storage):
		problems.append("Storage %.1f/%.1f TB" % [o.storage, stats.storage])
	if float(o.ram) > float(stats.ram):
		problems.append("RAM %.0f/%.0f GB" % [o.ram, stats.ram])
	if float(o.compute) > float(stats.compute):
		problems.append("Compute %.0f/%.0f" % [o.compute, stats.compute])
	if float(o.gpu) > float(stats.gpu_units):
		problems.append("GPU racks %.0f/%.0f" % [o.gpu, stats.gpu_units])
	if float(o.latency) < float(stats.latency):
		problems.append("Latency %d/%d ms" % [o.latency, int(stats.latency)])
	if float(o.uptime) > float(stats.uptime) + 0.02:
		problems.append("Uptime %.2f%%/%.2f%%" % [o.uptime, stats.uptime])
	if float(o.security) > float(stats.security):
		problems.append("Security %.0f/%.0f" % [o.security, stats.security])
	# Already committed capacity counts against the new client.
	var used: Dictionary = demand(s)
	if float(stats.bw_used) + float(o.bw) > float(stats.bw):
		problems.append("Not enough free bandwidth")
	if float(stats.storage_used) + float(o.storage) > float(stats.storage):
		problems.append("Not enough free storage")
	return {"ok": problems.is_empty(), "problems": problems}


static func accept(s: Dictionary, offer_id: String) -> Dictionary:
	var idx := -1
	for i in range(s.contracts.offers.size()):
		if s.contracts.offers[i].id == offer_id:
			idx = i
			break
	if idx < 0:
		return {"ok": false, "msg": "Offer expired."}
	var cap: int = 2 + int(s.halls) + int(s.level) / 5
	if s.contracts.active.size() >= cap:
		return {"ok": false, "msg": "Contract limit reached. Expand or level up."}
	var o: Dictionary = s.contracts.offers[idx]
	s.contracts.offers.remove_at(idx)
	o["satisfaction"] = 80.0
	o["bad_time"] = 0.0
	o["state"] = "ok"
	o["total"] = o.left
	o["breached"] = false
	s.contracts.active.append(o)
	Game.add_reputation(1.0)
	Bus.notify.emit("Contract signed: %s" % o.name, "good")
	Progression.on_contract_signed(s)
	return {"ok": true, "msg": "Contract signed."}


static func cancel(s: Dictionary, id: String) -> void:
	for i in range(s.contracts.active.size()):
		if s.contracts.active[i].id == id:
			var c: Dictionary = s.contracts.active[i]
			var fee: float = float(c.pay_h) * 2.0
			s.money = maxf(0.0, float(s.money) - fee)
			s.contracts.active.remove_at(i)
			Game.add_reputation(-3.0)
			Bus.notify.emit("Contract cancelled: -%s fee" % DB.fmt_money(fee), "bad")
			return


## SLA check + income-facing satisfaction, called each game tick.
static func tick(s: Dictionary, dt: float, stats: Dictionary) -> void:
	var grace: float = 0.03
	for i in range(s.contracts.active.size() - 1, -1, -1):
		var c: Dictionary = s.contracts.active[i]
		c.left = float(c.left) - dt
		var bad: Array = []
		if float(stats.bw_used) > float(stats.bw) * 1.01:
			bad.append("bandwidth overload")
		if float(stats.storage_used) > float(stats.storage) * 1.01:
			bad.append("storage full")
		if float(stats.ram_used) > float(stats.ram) * 1.01:
			bad.append("RAM full")
		if float(stats.compute_used) > float(stats.compute) * 1.02:
			bad.append("compute overload")
		if float(stats.latency) > float(c.latency) * 1.15:
			bad.append("latency too high")
		if float(stats.uptime) + grace < float(c.uptime):
			bad.append("uptime below SLA")
		if float(stats.security) < float(c.security):
			bad.append("security below requirement")
		if float(stats.temp) > 88.0:
			bad.append("overheating")

		if bad.is_empty():
			c.state = "ok"
			c.bad_time = maxf(0.0, float(c.bad_time) - dt * 3.0)
			c.satisfaction = minf(100.0, float(c.satisfaction) + dt * 0.35)
		else:
			c.state = "warn"
			c.bad_time = float(c.bad_time) + dt
			c.satisfaction = maxf(0.0, float(c.satisfaction) - dt * 1.0)
			if float(c.bad_time) > 180.0:
				# Hard breach: fine, reputation loss, client walks.
				var fine: float = float(c.pay_h) * 3.0
				fine *= 1.0 - float(s.insurance) * 0.22
				s.money = maxf(0.0, float(s.money) - fine)
				s.contracts.breaches += 1
				s.stats.breach = int(s.stats.breach) + 1
				Game.add_reputation(-4.0)
				s.contracts.active.remove_at(i)
				Bus.notify.emit("SLA breach: %s left, fine %s" % [c.name, DB.fmt_money(fine)], "bad")
				Bus.alert.emit("%s cancelled the contract after an SLA breach." % c.name, "bad")
				RivalsSys.on_client_lost(s)
				continue
		if float(c.left) <= 0.0:
			# Completed successfully: bonus + renewal offer.
			var bonus: float = float(c.pay_h) * (0.5 + float(c.satisfaction) / 200.0)
			s.money = float(s.money) + bonus
			s.contracts.completed += 1
			Game.xp_gain(bonus * 0.05)
			Game.add_reputation(1.5)
			s.contracts.active.remove_at(i)
			Bus.notify.emit("%s contract complete. Bonus %s" % [c.name, DB.fmt_money(bonus)], "good")
			Progression.on_contract_done(s)

	if float(s.contracts.next_offer) > 0.0:
		s.contracts.next_offer = float(s.contracts.next_offer) - dt
	if float(s.contracts.next_offer) <= 0.0:
		s.contracts.next_offer = 35.0
		generate_offers(s)
	for i in range(s.contracts.offers.size() - 1, -1, -1):
		var o: Dictionary = s.contracts.offers[i]
		o.expires = float(o.expires) - dt
		if float(o.expires) <= 0.0:
			s.contracts.offers.remove_at(i)


# ---------------------------------------------------------------------------
# SUPPORT TICKETS
# ---------------------------------------------------------------------------
const TICKET_KINDS := {
	"slow": {"text": "Page load is slow", "fix": 900.0, "rep": 0.4},
	"downtime": {"text": "We saw downtime last night", "fix": 1500.0, "rep": 0.6},
	"billing": {"text": "Invoice looks wrong", "fix": 400.0, "rep": 0.2},
	"security": {"text": "Suspicious login attempts", "fix": 2200.0, "rep": 0.5},
}


static func maybe_ticket(s: Dictionary, dt: float) -> void:
	if s.contracts.active.is_empty():
		return
	if randf() > dt * 0.006 * float(s.contracts.active.size()):
		return
	var c: Dictionary = s.contracts.active[randi() % s.contracts.active.size()]
	var kinds: Array = TICKET_KINDS.keys()
	var kind: String = kinds[randi() % kinds.size()]
	var t := {
		"id": new_id(), "client": c.name, "cid": c.cid, "kind": kind,
		"text": TICKET_KINDS[kind].text, "age": 0.0, "severity": 1.0,
	}
	s.tickets.append(t)
	Bus.notify.emit("New ticket from %s" % c.name, "warn")
	if s.tickets.size() > 12:
		s.tickets.pop_front()


static func handle_ticket(s: Dictionary, ticket_id: String, action: String) -> String:
	for i in range(s.tickets.size()):
		var t: Dictionary = s.tickets[i]
		if t.id != ticket_id:
			continue
		if action == "fix":
			var cost: float = float(TICKET_KINDS[t.kind].fix) * (1.0 - float(s.buildings.office) * 0.02)
			if float(s.money) < cost:
				return "Not enough money."
			s.money = float(s.money) - cost
			s.stats.tickets_done = int(s.stats.tickets_done) + 1
			Game.track_mission(s, "tickets", 1.0)
			Game.add_reputation(0.8)
			Game.ticket_satisfaction(s, t.client, 3.0)
			s.tickets.remove_at(i)
			return "Ticket fixed. Cost %s." % DB.fmt_money(cost)
		elif action == "compensate":
			s.money = float(s.money) - 600.0
			s.stats.tickets_done = int(s.stats.tickets_done) + 1
			Game.track_mission(s, "tickets", 1.0)
			Game.add_reputation(-0.2)
			Game.ticket_satisfaction(s, t.client, 1.0)
			s.tickets.remove_at(i)
			return "Compensated the client."
		elif action == "ignore":
			s.tickets.remove_at(i)
			Game.add_reputation(-1.2)
			Game.ticket_satisfaction(s, t.client, -6.0)
			return "Ticket dismissed. Reputation drops."
	return "Ticket no longer exists."


static func tick_tickets(s: Dictionary, dt: float) -> void:
	for t in s.tickets:
		t.age = float(t.age) + dt
		if float(t.age) > 120.0:
			t.severity = 1.6
	# Support staff auto-answer roughly one ticket every 18 seconds.
	if s.staff.has("support_team"):
		var eff: float = Simulation.staff_effect(s, "support_team")
		if eff > 0.05 and not s.tickets.is_empty() and randf() < dt * 0.06 * eff:
			var t: Dictionary = s.tickets[0]
			var cost: float = float(TICKET_KINDS[t.kind].fix) * 0.5
			if float(s.money) >= cost:
				s.money = float(s.money) - cost
				s.stats.tickets_done = int(s.stats.tickets_done) + 1
				Game.track_mission(s, "tickets", 1.0)
				Game.add_reputation(0.3)
				Game.ticket_satisfaction(s, t.client, 2.0)
				s.tickets.remove_at(0)
				Bus.notify.emit("Support team resolved a %s ticket." % t.kind, "info")
	for i in range(s.tickets.size() - 1, -1, -1):
		if float(s.tickets[i].age) > 240.0:
			Game.add_reputation(-1.5)
			Game.ticket_satisfaction(s, s.tickets[i].client, -8.0)
			s.stats.tickets_ignored = int(s.stats.tickets_ignored) + 1
			s.tickets.remove_at(i)
