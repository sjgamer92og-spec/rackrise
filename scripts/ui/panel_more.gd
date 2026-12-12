class_name MorePanel
extends PanelBase
## Everything beyond the four main tabs: warehouse, events, prestige, AI,
## rivals, market, legal, insurance, maintenance, buildings, challenges,
## cosmetics, achievements, M&A, photo mode and save/settings.

var _section := ""
var _supplier := "standard"
var _qty := 10

const SECTIONS := [
	["warehouse", "Warehouse"], ["events", "Events Calendar"], ["prestige", "Prestige"],
	["ai", "AI Hosting"], ["rivals", "Rivals"], ["market", "Market & News"],
	["legal", "Privacy & Legal"], ["insurance", "Insurance & Loans"],
	["maintenance", "Maintenance"], ["buildings", "Company Buildings"],
	["challenges", "Challenges & Sandbox"], ["blueprints", "Blueprints"],
	["achievements", "Missions & Achievements"], ["tickets", "Support Tickets"],
	["ma", "Mergers & Acquisitions"], ["photo", "Photo Mode"],
	["settings", "Settings & Save"],
]


func _build() -> void:
	if _section == "":
		_build_menu()
	else:
		_build_section()


func open_section(id: String) -> void:
	_section = id
	refresh()


func _build_menu() -> void:
	var s: Dictionary = Game.s
	var head := UITheme.card(12)
	var hv := UITheme.vbox(4)
	head.add_child(hv)
	hv.add_child(UITheme.label(Game.company_name(s) + "  ·  Tier %d  ·  Level %d" % [
		int(s.prestige.tier), int(s.level)], 18, UITheme.TEXT))
	hv.add_child(UITheme.label("Reputation %.0f · Rank #%d · Credit %d · Insurance tier %d" % [
		float(s.reputation), RivalsSys.player_rank(s, Game.stats), int(s.credit), int(s.insurance)],
		12, UITheme.DIM))
	list.add_child(head)
	list.add_child(UITheme.label("Tap a department to open it.", 12, UITheme.DIM))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	list.add_child(grid)
	for entry in SECTIONS:
		var b := UITheme.button(String(entry[1]), func(): open_section(String(entry[0])))
		b.custom_minimum_size = Vector2(0, 64)
		b.add_theme_font_size_override("font_size", 15)
		grid.add_child(b)
	# Badges row
	var info := UITheme.card(10)
	var iv := UITheme.vbox(4)
	info.add_child(iv)
	iv.add_child(UITheme.label("Today", 14, UITheme.ACCENT))
	iv.add_child(UITheme.label("Contracts %d · Tickets %d · Orders %d · Holes %d · Milestones %d" % [
		s.contracts.active.size(), s.tickets.size(), s.warehouse.orders.size(),
		s.bounty.holes.size(), s.achievements.size()], 12, UITheme.DIM))
	list.add_child(info)


func _section_header(text: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var back := UITheme.small_button("< BACK", func(): _section = ""; refresh())
	back.custom_minimum_size = Vector2(94, 40)
	h.add_child(back)
	var t := UITheme.label(text, 18, UITheme.ACCENT)
	h.add_child(t)
	list.add_child(h)


func _build_section() -> void:
	var titles := {}
	for e in SECTIONS:
		titles[e[0]] = e[1]
	_section_header(String(titles.get(_section, "Company")))
	match _section:
		"warehouse": _warehouse()
		"events": _events()
		"prestige": _prestige()
		"ai": _ai()
		"rivals": _rivals()
		"market": _market()
		"legal": _legal()
		"insurance": _insurance()
		"maintenance": _maintenance()
		"buildings": _buildings()
		"challenges": _challenges()
		"blueprints": _blueprints()
		"achievements": _achievements()
		"tickets": _tickets()
		"ma": _ma()
		"photo": _photo()
		"settings": _settings()
		_: _build_menu()


# ---------------------------------------------------------------------------
# WAREHOUSE
# ---------------------------------------------------------------------------
func _warehouse() -> void:
	var s: Dictionary = Game.s
	var w: Dictionary = s.warehouse
	var cap := WarehouseSys.capacity(s)
	var used := WarehouseSys.used(s)
	list.add_child(UITheme.label("Storage %d/%d slots · Orders completed %d" % [used, cap, int(w.orders_done)], 13, UITheme.DIM))
	list.add_child(UITheme.bar_row("Capacity", float(used), float(cap), "%d/%d" % [used, cap], UITheme.ACCENT))
	var up := UITheme.button("EXPAND +40 SLOTS " + DB.fmt_money(WarehouseSys.cap_upgrade_cost(s)),
		func(): say(WarehouseSys.upgrade_capacity(Game.s)), true)
	up.custom_minimum_size = Vector2(300, 46)
	if float(s.money) < WarehouseSys.cap_upgrade_cost(s):
		up.disabled = true
	list.add_child(up)

	list.add_child(UITheme.section("Supplier"))
	var sup_row := HBoxContainer.new()
	sup_row.add_theme_constant_override("separation", 6)
	for sup in WarehouseSys.SUPPLIERS:
		var row: Dictionary = WarehouseSys.SUPPLIERS[sup]
		var b := UITheme.small_button("%s x%.2f · %.0fs" % [row.name, float(row.mult), float(row.eta)],
			func(): _supplier = sup; refresh(),
			UITheme.ACCENT if sup == _supplier else Color.TRANSPARENT)
		b.custom_minimum_size = Vector2(170, 42)
		sup_row.add_child(b)
	list.add_child(sup_row)
	var qty_row := HBoxContainer.new()
	qty_row.add_theme_constant_override("separation", 6)
	qty_row.add_child(UITheme.label("Quantity", 12, UITheme.DIM))
	for q in [5, 10, 25]:
		var qb := UITheme.small_button("x%d" % q, func(): _qty = q; refresh(),
			UITheme.VIOLET if q == _qty else Color.TRANSPARENT)
		qty_row.add_child(qb)
	list.add_child(qty_row)

	list.add_child(UITheme.section("Parts"))
	for part in WarehouseSys.PARTS:
		var p: Dictionary = WarehouseSys.PARTS[part]
		var stock := int(w.parts.get(part, 0))
		var action := UITheme.button("ORDER %d" % _qty, func(): say(WarehouseSys.order(Game.s, part, _qty, _supplier)), true)
		action.custom_minimum_size = Vector2(140, 44)
		list.add_child(item_card(String(p.name), "STOCK %d" % stock,
			"Unit %.0f · used for builds and repairs" % float(p.price), action))

	if not w.orders.is_empty():
		list.add_child(UITheme.section("Incoming"))
		for o in w.orders:
			var eta := maxf(0.0, float(o.eta))
			list.add_child(UITheme.stat_row("%d x %s" % [int(o.qty), WarehouseSys.PARTS[o.part].name],
				("DELAYED " if bool(o.delayed) else "") + DB.fmt_time(eta) + " · " + DB.fmt_money(float(o.total))))

	list.add_child(UITheme.section("Preventive maintenance"))
	list.add_child(UITheme.label("Costs %s plus 1 fan and 1 power supply. Restores every system by 18%%." % DB.fmt_money(WarehouseSys.preventive_cost(s)), 12, UITheme.DIM))
	var pm := UITheme.button("RUN PREVENTIVE MAINTENANCE", func(): say(WarehouseSys.preventive(Game.s)), false)
	pm.custom_minimum_size = Vector2(320, 46)
	list.add_child(pm)


# ---------------------------------------------------------------------------
# EVENTS
# ---------------------------------------------------------------------------
func _events() -> void:
	var s: Dictionary = Game.s
	var cal: Dictionary = s.calendar
	list.add_child(UITheme.label("Limited-time events repeat on a schedule. Special contracts pay 1.5x.", 12, UITheme.DIM))
	if float(cal.get("t", 0.0)) > 0.0:
		var c := UITheme.soft_card(UITheme.ACCENT)
		var v := UITheme.vbox(4)
		c.add_child(v)
		v.add_child(UITheme.label("NOW: " + String(cal.name), 17, UITheme.ACCENT))
		v.add_child(UITheme.label("Ends in " + DB.fmt_time(float(cal.t)), 13, UITheme.TEXT))
		for ev in DB.CALENDAR:
			if ev.id == String(cal.id):
				v.add_child(UITheme.label(String(ev.text), 12, UITheme.DIM))
				if ev.has("reward"):
					var claimed := bool(cal.get("rewarded", false))
					var rb := UITheme.button("CLAIM EVENT REWARD " + DB.fmt_money(float(ev.reward)),
						func(): _claim_event(String(ev.id), float(ev.reward)), true)
					rb.custom_minimum_size = Vector2(300, 46)
					rb.disabled = claimed
					if claimed:
						rb.text = "REWARD CLAIMED"
					v.add_child(rb)
		list.add_child(c)
	else:
		list.add_child(UITheme.label("No limited event is active right now.", 13, UITheme.DIM))

	list.add_child(UITheme.section("Event schedule"))
	for ev in DB.CALENDAR:
		list.add_child(item_card(String(ev.name), "LIMITED", String(ev.text), null, UITheme.VIOLET))

	list.add_child(UITheme.section("Recent event log"))
	if s.event_log.is_empty():
		list.add_child(UITheme.label("No events yet. Attacks scale with company size.", 12, UITheme.DIM))
	for row in s.event_log.slice(0, 8):
		list.add_child(UITheme.stat_row(String(row.text), ""))


func _claim_event(id: String, reward: float) -> void:
	if bool(Game.s.calendar.get("rewarded", false)):
		return
	Game.s.calendar.rewarded = true
	Game.s.money = float(Game.s.money) + reward
	Progression.unlock_blueprint_for(Game.s, "event:" + id)
	hud.toast("Event reward claimed: " + DB.fmt_money(reward), "good")
	hud.refresh_active()


# ---------------------------------------------------------------------------
# PRESTIGE / M&A
# ---------------------------------------------------------------------------
func _prestige() -> void:
	var s: Dictionary = Game.s
	var p: Dictionary = s.prestige
	list.add_child(UITheme.label("Tier %d · income multiplier x%.2f" % [int(p.tier), float(p.mult)], 16, UITheme.ACCENT))
	list.add_child(UITheme.label("Prestige resets money, hardware, staff and contracts. You keep research milestones, achievements, blueprints and tutorials. Each tier adds +25% income and XP.", 12, UITheme.DIM))
	list.add_child(UITheme.bar_row("Level", float(s.level), 25.0, "%d/25" % int(s.level), UITheme.ACCENT))
	var b := UITheme.button("PRESTIGE TO TIER %d" % (int(p.tier) + 1),
		func(): hud.overlays.confirm("Prestige now?", "Your current company will be reset.", _do_prestige), true)
	b.custom_minimum_size = Vector2(330, 52)
	if not Game.can_prestige():
		b.disabled = true
		b.text = "PRESTIGE AT LEVEL 25"
	list.add_child(b)

	list.add_child(UITheme.section("Sell the company"))
	var value := float(Game.stats.get("score", 0.0)) * 120.0 + 250000.0
	list.add_child(UITheme.label("Buyers value the company at %s. Selling banks the cash and raises your prestige tier." % DB.fmt_money(value), 12, UITheme.DIM))
	var sell := UITheme.button("SELL COMPANY", func(): hud.overlays.confirm("Sell the company?",
		"You receive " + DB.fmt_money(value) + " and move to the next tier.", _do_sell), false)
	sell.custom_minimum_size = Vector2(260, 48)
	sell.disabled = int(s.level) < 20
	list.add_child(sell)


func _do_prestige() -> void:
	var msg := Game.prestige()
	hud.toast(msg, "good")
	hud.world.call_deferred("_on_state_changed")
	hud.refresh_active()


func _do_sell() -> void:
	hud.toast(Game.sell_company(), "good")
	hud.refresh_active()


func _ma() -> void:
	var s: Dictionary = Game.s
	list.add_child(UITheme.label("Buy a rival to absorb their clients, or sell your company late-game.", 12, UITheme.DIM))
	for r in s.rivals:
		var price := RivalsSys.buyout_price(s, int(r.id))
		var b := UITheme.button("BUY " + DB.fmt_money(price), func(): say(Game.buyout_rival(int(r.id))), true)
		b.custom_minimum_size = Vector2(170, 44)
		if float(s.money) < price:
			b.disabled = true
		list.add_child(item_card(String(r.name), "RIVAL", "Score %.0f · %d clients" % [float(r.score), int(r.clients)], b, UITheme.VIOLET))
	var sell := UITheme.button("SELL COMPANY FOR " + DB.fmt_money(float(Game.stats.get("score", 0.0)) * 120.0 + 250000.0),
		func(): hud.overlays.confirm("Sell the company?", "You cash out and gain a prestige tier.", _do_sell), false)
	sell.custom_minimum_size = Vector2(380, 50)
	sell.disabled = int(s.level) < 20
	list.add_child(sell)


# ---------------------------------------------------------------------------
# AI
# ---------------------------------------------------------------------------
func _ai() -> void:
	var s: Dictionary = Game.s
	var req := Game.ai_requirements()
	list.add_child(UITheme.label("Train your own model. It uses compute and bandwidth, so it competes with client contracts.", 12, UITheme.DIM))
	var box := UITheme.card(12)
	var v := UITheme.vbox(5)
	box.add_child(v)
	v.add_child(UITheme.stat_row("Level 10 or AI unlocked", ("YES" if bool(req.level) else "NO"), UITheme.GOOD if bool(req.level) else UITheme.BAD))
	v.add_child(UITheme.stat_row("GPU racks 3+", "YES" if bool(req.gpu) else "NO", UITheme.GOOD if bool(req.gpu) else UITheme.BAD))
	v.add_child(UITheme.stat_row("Storage 40 TB+", "YES" if bool(req.storage) else "NO", UITheme.GOOD if bool(req.storage) else UITheme.BAD))
	v.add_child(UITheme.stat_row("Cooling 900 W+", "YES" if bool(req.cooling) else "NO", UITheme.GOOD if bool(req.cooling) else UITheme.BAD))
	list.add_child(box)

	if not bool(s.ai.unlocked):
		list.add_child(UITheme.label("AI hosting is locked. Reach level 10 with GPU racks, storage and cooling.", 13, UITheme.WARN))
		return
	list.add_child(UITheme.label("Model v%d deployed (%s) · API income %s/hour" % [
		int(s.ai.level), "yes" if bool(s.ai.deployed) else "no",
		DB.fmt_money(float(Game.stats.get("ai_income_h", 0.0)))], 14, UITheme.ACCENT))
	if float(s.ai.training) > 0.0:
		list.add_child(UITheme.bar_row("Training", float(s.ai.training), Game.ai_train_time(), "%.0fs" % float(s.ai.training), UITheme.VIOLET))
	else:
		var b := UITheme.button("TRAIN MODEL v%d  %s" % [int(s.ai.level) + 1, DB.fmt_money(Game.ai_train_cost())],
			func(): say(Game.start_ai_training()), true)
		b.custom_minimum_size = Vector2(330, 50)
		if float(s.money) < Game.ai_train_cost():
			b.disabled = true
		list.add_child(b)


# ---------------------------------------------------------------------------
# RIVALS / MARKET
# ---------------------------------------------------------------------------
func _rivals() -> void:
	var s: Dictionary = Game.s
	list.add_child(UITheme.label("Rivals grow every second. High uptime and fair prices keep clients with you.", 12, UITheme.DIM))
	for row in RivalsSys.leaderboard(s, Game.stats):
		var card := UITheme.card(10)
		var h := UITheme.hbox(8)
		card.add_child(h)
		h.add_child(UITheme.label("#%d" % int(row.rank), 18, UITheme.ACCENT if bool(row.you) else UITheme.DIM))
		var v := UITheme.vbox(2)
		h.add_child(v)
		v.add_child(UITheme.label(String(row.name) + (" (you)" if bool(row.you) else ""), 15, UITheme.TEXT))
		v.add_child(UITheme.label("%d clients" % int(row.clients), 12, UITheme.DIM))
		var sc := UITheme.label(DB.fmt_num(float(row.score)), 18, UITheme.GOOD if bool(row.you) else UITheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		h.add_child(sc)
		list.add_child(card)


func _market() -> void:
	var s: Dictionary = Game.s
	var m: Dictionary = s.market
	if String(m.get("name", "")) != "":
		var c := UITheme.soft_card(UITheme.WARN)
		var v := UITheme.vbox(3)
		c.add_child(v)
		v.add_child(UITheme.label("ACTIVE: " + String(m.name), 16, UITheme.WARN))
		v.add_child(UITheme.label(String(m.text), 12, UITheme.DIM))
		v.add_child(UITheme.label("Ends in " + DB.fmt_time(float(m.t)), 12, UITheme.TEXT))
		list.add_child(c)
	else:
		list.add_child(UITheme.label("Market is calm. Next news soon.", 13, UITheme.DIM))
	list.add_child(UITheme.section("Current multipliers"))
	list.add_child(UITheme.stat_row("Hardware price", "x%.2f" % float(m.get("hw_price", 1.0))))
	list.add_child(UITheme.stat_row("GPU price", "x%.2f" % float(m.get("gpu_price", 1.0))))
	list.add_child(UITheme.stat_row("Contract pay", "x%.2f" % float(m.get("pay", 1.0))))
	list.add_child(UITheme.stat_row("Energy price", "x%.2f" % float(m.get("energy", 1.0))))
	list.add_child(UITheme.stat_row("Build time", "x%.2f" % float(m.get("build", 1.0))))
	list.add_child(UITheme.stat_row("AI income", "x%.2f" % float(m.get("ai", 1.0))))
	list.add_child(UITheme.section("News"))
	for n in s.news.slice(0, 10):
		list.add_child(UITheme.label("· " + String(n.text), 12, UITheme.DIM))


# ---------------------------------------------------------------------------
# LEGAL / INSURANCE
# ---------------------------------------------------------------------------
func _legal() -> void:
	var s: Dictionary = Game.s
	list.add_child(UITheme.label("Privacy compliance costs %s/hour. Unpaid locations risk audit fines." % DB.fmt_money(LegalSys.compliance_cost(s)), 12, UITheme.DIM))
	for loc in s.locations:
		var row: Dictionary = DB.LOCATIONS[loc]
		var on := LegalSys.is_compliant(s, loc)
		var b := UITheme.small_button("COMPLIANT" if on else "NOT PAID",
			func(): say(LegalSys.toggle_compliance(Game.s, loc)), UITheme.GOOD if on else UITheme.BAD)
		b.custom_minimum_size = Vector2(140, 40)
		list.add_child(item_card(DB.loc_name(loc), String(row.law),
			"Latency %d ms · energy x%.2f · tax %d%% · disaster risk x%.2f" % [
				int(row.latency), float(row.energy), int(float(row.tax) * 100.0), float(row.risk)], b))

	list.add_child(UITheme.section("Bug bounty program"))
	list.add_child(UITheme.label("Ethical hackers find holes before attackers do. Buyers of bounty levels reduce attack damage.", 12, UITheme.DIM))
	var bb := UITheme.button("UPGRADE BOUNTY  " + DB.fmt_money(LegalSys.bounty_cost(s)),
		func(): say(LegalSys.buy_bounty(s)), true)
	bb.custom_minimum_size = Vector2(300, 46)
	if int(s.bounty.level) >= 5:
		bb.disabled = true
		bb.text = "BOUNTY AT MAX (LV 5)"
	list.add_child(bb)
	list.add_child(UITheme.label("Holes found: %d · Patched: %d · Bounty level %d" % [
		s.bounty.holes.size(), int(s.bounty.patched), int(s.bounty.level)], 12, UITheme.DIM))
	for h in s.bounty.holes:
		var b := UITheme.button("PATCH " + DB.fmt_money(float(h.fix)), func(): say(LegalSys.patch(Game.s, String(h.id))), false)
		b.custom_minimum_size = Vector2(150, 42)
		if float(s.money) < float(h.fix):
			b.disabled = true
		list.add_child(item_card(String(h.name), "SEVERITY %.1f" % float(h.sev), "Found by an ethical hacker.", b, UITheme.WARN))


func _insurance() -> void:
	var s: Dictionary = Game.s
	list.add_child(UITheme.label("Insurance cuts losses from attacks and disasters. Premium is charged every hour.", 12, UITheme.DIM))
	list.add_child(UITheme.bar_row("Coverage", float(s.insurance), 4.0, "TIER %d" % int(s.insurance), UITheme.ACCENT))
	if int(s.insurance) < 4:
		var b := UITheme.button("BUY COVERAGE TIER %d  %s" % [int(s.insurance) + 1, DB.fmt_money(Game.insurance_cost(int(s.insurance) + 1))],
			func(): say(Game.buy_insurance()), true)
		b.custom_minimum_size = Vector2(380, 48)
		if float(s.money) < Game.insurance_cost(int(s.insurance) + 1):
			b.disabled = true
		list.add_child(b)

	list.add_child(UITheme.section("Loans"))
	list.add_child(UITheme.label("Credit score %d/900. Missed payments lower credit and reputation." % int(s.credit), 12, UITheme.DIM))
	for i in range(Game.loan_options().size()):
		var o: Dictionary = Game.loan_options()[i]
		var b := UITheme.button("TAKE " + DB.fmt_money(float(o.amount)), func(): say(Game.take_loan(i)), true)
		b.custom_minimum_size = Vector2(150, 44)
		list.add_child(item_card("Loan option %d" % (i + 1), "%.1f%% / hour" % (float(o.rate) * 100.0),
			"Borrow %s · repay over %d hours · total %.0f" % [DB.fmt_money(float(o.amount)), int(o.hours), float(o.amount) * 1.25], b))
	for i in range(s.loans.size()):
		var l: Dictionary = s.loans[i]
		var rb := UITheme.button("REPAY " + DB.fmt_money(float(l.balance)), func(): say(Game.repay_loan(i)), false)
		rb.custom_minimum_size = Vector2(170, 44)
		list.add_child(item_card("Open loan", "%d h left" % int(l.left),
			"Balance %s · payment %s/hour" % [DB.fmt_money(float(l.balance)), DB.fmt_money(float(l.payment))], rb, UITheme.WARN))


# ---------------------------------------------------------------------------
# MAINTENANCE / BUILDINGS
# ---------------------------------------------------------------------------
func _maintenance() -> void:
	var s: Dictionary = Game.s
	list.add_child(UITheme.label("Hardware wears with heat and load. Low condition cuts compute and raises heat.", 12, UITheme.DIM))
	for group in ["rack", "cpu", "cooling"]:
		list.add_child(UITheme.bar_row(group.capitalize(), float(s.condition[group]), 100.0,
			"%.0f%%" % float(s.condition[group]), UITheme.GOOD if float(s.condition[group]) > 70.0 else UITheme.BAD))
	list.add_child(UITheme.label("Repairs need one power supply part. Preventive maintenance needs 1 fan + 1 PSU and raises all systems by 18%.", 12, UITheme.DIM))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	for group in ["rack", "cpu", "cooling"]:
		var b := UITheme.small_button("REPAIR " + group.to_upper(),
			func(): say(WarehouseSys.repair(Game.s, group)), UITheme.ACCENT)
		b.custom_minimum_size = Vector2(150, 42)
		hb.add_child(b)
	list.add_child(hb)
	var pm := UITheme.button("PREVENTIVE MAINTENANCE  " + DB.fmt_money(WarehouseSys.preventive_cost(s)),
		func(): say(WarehouseSys.preventive(Game.s)), false)
	pm.custom_minimum_size = Vector2(380, 48)
	list.add_child(pm)
	list.add_child(UITheme.label("Spare parts: PSU %d · Fan %d" % [
		int(s.warehouse.parts.get("psu", 0)), int(s.warehouse.parts.get("fan", 0))], 12, UITheme.DIM))


func _buildings() -> void:
	var s: Dictionary = Game.s
	list.add_child(UITheme.label("Buildings give permanent company-wide bonuses and appear next to the hall.", 12, UITheme.DIM))
	for key in DB.BUILDINGS:
		var row: Dictionary = DB.BUILDINGS[key]
		var lvl: int = int(s.buildings[key])
		var cost: float = float(row.cost) * pow(float(row.growth), lvl) * Game.market_mod("hw_price", 1.0)
		var b := UITheme.button("BUILD  " + DB.fmt_money(cost), func(): say(Game.purchase("buildings", key)), true)
		b.custom_minimum_size = Vector2(160, 44)
		if float(s.money) < cost or int(s.level) < int(row.unlock):
			b.disabled = true
		list.add_child(item_card("%s  Lv %d" % [row.name, lvl], "UNLOCK LV %d" % int(row.unlock),
			String(row.desc), b, UITheme.VIOLET))


# ---------------------------------------------------------------------------
# CHALLENGES / COSMETICS / ACHIEVEMENTS
# ---------------------------------------------------------------------------
func _challenges() -> void:
	var s: Dictionary = Game.s
	if bool(s.chal.active):
		var c := UITheme.soft_card(UITheme.WARN)
		var v := UITheme.vbox(4)
		c.add_child(v)
		v.add_child(UITheme.label("ACTIVE: " + String(s.chal.name), 16, UITheme.WARN))
		var goal_txt := ""
		match String(s.chal.goal):
			"money": goal_txt = "Reach " + DB.fmt_money(float(s.chal.target)) + " (now " + DB.fmt_money(float(s.money)) + ")"
			"ai": goal_txt = "Deploy an AI model"
			"uptime": goal_txt = "Reach %.2f%% uptime (now %.2f%%)" % [float(s.chal.target), float(s.uptime)]
		v.add_child(UITheme.label(goal_txt, 13, UITheme.TEXT))
		v.add_child(UITheme.label("Time left " + DB.fmt_time(float(s.chal.t)), 12, UITheme.DIM))
		var ab := UITheme.button("ABANDON CHALLENGE", func(): hud.overlays.confirm("Abandon challenge?",
			"Your normal company will be restored.", func(): Game.abandon_challenge(); hud.refresh_active()), false)
		ab.custom_minimum_size = Vector2(240, 46)
		v.add_child(ab)
		list.add_child(c)
	else:
		for c in DB.CHALLENGES:
			var done: bool = String(c.id) in s.chal.done
			var b := UITheme.button("START", func(): say(Game.start_challenge(String(c.id))), true)
			b.custom_minimum_size = Vector2(140, 44)
			if done:
				b.disabled = true
				b.text = "COMPLETED"
			list.add_child(item_card(String(c.name), "REWARD " + DB.fmt_money(float(c.reward)),
				String(c.desc) + "  Time limit %.0f min." % (float(c.time) / 60.0), b, UITheme.WARN))

	list.add_child(UITheme.section("Sandbox"))
	list.add_child(UITheme.label("Unlimited money and free building. Turn off to play normally.", 12, UITheme.DIM))
	var sb := UITheme.button("SANDBOX: " + ("ON" if bool(s.sandbox) else "OFF"),
		func(): Game.sandbox_toggle(not bool(s.sandbox)); hud.refresh_active(), not bool(s.sandbox))
	sb.custom_minimum_size = Vector2(240, 46)
	list.add_child(sb)


func _blueprints() -> void:
	var s: Dictionary = Game.s
	list.add_child(UITheme.label("Cosmetics are earned from achievements, events and prestige.", 12, UITheme.DIM))
	var groups := {"rack": "Rack colour", "ui": "UI theme", "led": "LED effect"}
	for kind in groups:
		list.add_child(UITheme.section(String(groups[kind])))
		for b in DB.BLUEPRINTS:
			if String(b.kind) != kind:
				continue
			var owned: bool = Progression.owns_blueprint(s, String(b.id))
			var equipped := String(s.blueprints.get(kind, "")) == String(b.id)
			var action: Control
			if equipped:
				action = UITheme.chip("ACTIVE", UITheme.GOOD)
			elif owned:
				var btn := UITheme.small_button("APPLY", func(): say(Progression.equip_blueprint(Game.s, String(b.id))), UITheme.ACCENT)
				btn.custom_minimum_size = Vector2(110, 42)
				action = btn
			else:
				action = UITheme.chip("LOCKED", UITheme.DIM)
			var source := String(b.cost).replace("ach:", "Achievement: ").replace("event:", "Event: ").replace("start", "Starter").replace("prestige", "Prestige")
			list.add_child(item_card(String(b.name), String(b.value).to_upper(), "Source: " + source, action))


func _achievements() -> void:
	var s: Dictionary = Game.s
	Progression.ensure_daily(s)
	list.add_child(UITheme.section("Daily missions"))
	for i in range(s.missions.items.size()):
		var m: Dictionary = s.missions.items[i]
		var pct: float = clampf(float(m.progress) / maxf(float(m.target), 1.0) * 100.0, 0.0, 100.0)
		var card := UITheme.card(10)
		var v := UITheme.vbox(3)
		card.add_child(v)
		v.add_child(UITheme.label(String(m.text), 14, UITheme.TEXT))
		v.add_child(UITheme.bar(pct, 100.0, UITheme.GOOD, 8))
		var b := UITheme.small_button("CLAIM " + DB.fmt_money(float(m.reward)),
			func(): say(Progression.claim_mission(Game.s, i)), UITheme.WARN)
		b.custom_minimum_size = Vector2(150, 40)
		b.disabled = float(m.progress) < float(m.target) or bool(m.claimed)
		if bool(m.claimed):
			b.text = "CLAIMED"
		v.add_child(b)
		list.add_child(card)

	list.add_child(UITheme.section("Achievements %d/%d" % [s.achievements.size(), DB.ACHIEVEMENTS.size()]))
	for a in DB.ACHIEVEMENTS:
		var done: bool = Progression.has_ach(s, String(a.id))
		var card := UITheme.card(8)
		var h := UITheme.hbox(8)
		card.add_child(h)
		h.add_child(UITheme.label("★" if done else "☆", 16, UITheme.WARN if done else UITheme.DIM))
		var v := UITheme.vbox(1)
		h.add_child(v)
		v.add_child(UITheme.label(String(a.name), 14, UITheme.TEXT if done else UITheme.DIM))
		v.add_child(UITheme.label(String(a.desc) + " · " + DB.fmt_money(float(a.reward)), 11, UITheme.DIM))
		list.add_child(card)


func _tickets() -> void:
	var s: Dictionary = Game.s
	if s.tickets.is_empty():
		list.add_child(UITheme.label("No open tickets. Clients raise tickets when service drops.", 12, UITheme.DIM))
		return
	for t in s.tickets:
		var card := UITheme.card(10)
		var v := UITheme.vbox(4)
		card.add_child(v)
		v.add_child(UITheme.label("%s · %s" % [t.client, String(t.kind).to_upper()], 14, UITheme.TEXT))
		v.add_child(UITheme.label(String(t.text) + " · open %.0fs" % float(t.age), 12, UITheme.DIM))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		row.add_child(UITheme.small_button("FIX", func(): say(ContractsSys.handle_ticket(Game.s, t.id, "fix")), UITheme.GOOD))
		row.add_child(UITheme.small_button("COMPENSATE", func(): say(ContractsSys.handle_ticket(Game.s, t.id, "compensate")), UITheme.WARN))
		row.add_child(UITheme.small_button("IGNORE", func(): say(ContractsSys.handle_ticket(Game.s, t.id, "ignore")), UITheme.BAD))
		list.add_child(card)


# ---------------------------------------------------------------------------
# PHOTO / SETTINGS
# ---------------------------------------------------------------------------
func _photo() -> void:
	list.add_child(UITheme.label("Hide the UI, move the camera, pick a filter and save a screenshot.", 12, UITheme.DIM))
	var b := UITheme.button("OPEN PHOTO MODE", func(): hud.overlays.open_photo(), true)
	b.custom_minimum_size = Vector2(300, 52)
	list.add_child(b)
	list.add_child(UITheme.label("Photos are saved to user://photos. On Android the app also tries the public Pictures folder.", 11, UITheme.DIM))


func _settings() -> void:
	var s: Dictionary = Game.s
	var set: Dictionary = s.settings
	list.add_child(UITheme.section("Graphics quality"))
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 6)
	for i in range(3):
		var label: String = ["LOW", "MEDIUM", "HIGH"][i]
		var b := UITheme.small_button(label, func(): _set_opt("quality", i), UITheme.ACCENT if int(set.quality) == i else Color.TRANSPARENT)
		b.custom_minimum_size = Vector2(110, 44)
		qrow.add_child(b)
	list.add_child(qrow)
	list.add_child(UITheme.label("Low: fewer 3D details, best for PowerVR phones. High: full LEDs and props.", 11, UITheme.DIM))

	list.add_child(UITheme.section("Audio"))
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 6)
	arow.add_child(UITheme.small_button("SFX " + ("ON" if bool(set.sfx) else "OFF"),
		func(): _set_opt("sfx", not bool(set.sfx)), UITheme.GOOD if bool(set.sfx) else Color.TRANSPARENT))
	arow.add_child(UITheme.small_button("MUSIC " + ("ON" if bool(set.music) else "OFF"),
		func(): _set_opt("music", not bool(set.music)), UITheme.GOOD if bool(set.music) else Color.TRANSPARENT))
	arow.add_child(UITheme.small_button("FPS " + ("ON" if bool(set.fps) else "OFF"),
		func(): _set_opt("fps", not bool(set.fps)), UITheme.ACCENT if bool(set.fps) else Color.TRANSPARENT))
	list.add_child(arow)

	list.add_child(UITheme.section("Language"))
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 6)
	var langs := {"en": "English", "ur": "اردو", "es": "Español"}
	for code in langs:
		var b := UITheme.small_button(String(langs[code]), func(): _set_lang(code),
			UITheme.ACCENT if String(set.lang) == code else Color.TRANSPARENT)
		b.custom_minimum_size = Vector2(120, 42)
		lrow.add_child(b)
	list.add_child(lrow)
	list.add_child(UITheme.label("Navigation and common labels translate. Game text stays in English.", 11, UITheme.DIM))

	list.add_child(UITheme.section("Tutorial"))
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	trow.add_child(UITheme.button("REPLAY TUTORIALS", func(): hud._replay_tutorial(), true))
	trow.add_child(UITheme.button("SKIP ALL", func(): Game.s.tutorials.done = TutorialSys.all_ids(); hud.toast("Tutorials dismissed.", "info"), false))
	list.add_child(trow)

	list.add_child(UITheme.section("Save codes"))
	var code := Game.export_code()
	var te := TextEdit.new()
	te.text = code
	te.editable = false
	te.custom_minimum_size = Vector2(0, 110)
	te.add_theme_font_size_override("font_size", 11)
	list.add_child(te)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 6)
	crow.add_child(UITheme.button("COPY CODE", func(): DisplayServer.clipboard_set(code); hud.toast("Save code copied.", "good"), false))
	list.add_child(crow)
	var ie := LineEdit.new()
	ie.placeholder_text = "Paste a save code here"
	ie.custom_minimum_size = Vector2(0, 46)
	list.add_child(ie)
	var irow := HBoxContainer.new()
	irow.add_theme_constant_override("separation", 6)
	irow.add_child(UITheme.button("IMPORT CODE", func():
		if Game.import_code(ie.text):
			hud.toast("Save imported.", "good")
			hud.world.call_deferred("_on_state_changed")
			hud.refresh_active()
		else:
			hud.toast("That code is not valid.", "bad"), true))
	list.add_child(irow)

	list.add_child(UITheme.section("Danger zone"))
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 6)
	rrow.add_child(UITheme.button("RESET SAVE", func(): hud.overlays.confirm("Reset everything?",
		"All progress, money and unlocks are deleted.", func():
			Game.reset_save()
			hud.world.call_deferred("_on_state_changed")
			hud.refresh_active()), false))
	list.add_child(rrow)
	list.add_child(UITheme.label("Cloud save and leaderboards are optional: the game is fully playable offline. A pluggable backend path is documented in the README.", 11, UITheme.DIM))


func _set_opt(key: String, value: Variant) -> void:
	Game.set_setting(key, value)
	hud.refresh_active()


func _set_lang(code: String) -> void:
	Game.set_setting("lang", code)
	hud.refresh_language()
	hud.refresh_active()
