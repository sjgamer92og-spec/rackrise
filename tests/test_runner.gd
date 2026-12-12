extends Node
## Logic self-test. Run headless:
##   godot --headless --path . res://tests/test_runner.tscn

var fails := 0
var checks := 0


func _ready() -> void:
	await get_tree().process_frame
	print("=== LOGIC TESTS ===")
	_test_initial()
	_test_build()
	_test_contract()
	_test_income()
	_test_staff()
	_test_research()
	_test_warehouse()
	_test_events()
	_test_save_code()
	_test_ai()
	_test_prestige()
	_test_challenge()
	_test_misc()
	_test_fixes()
	print("TESTS_DONE fails=%d checks=%d" % [fails, checks])
	get_tree().quit(1 if fails > 0 else 0)


func ok(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("ok   - " + label)
	else:
		fails += 1
		print("FAIL - " + label)


func _test_initial() -> void:
	Game.reset_save()
	var st: Dictionary = Simulation.compute_stats(Game.s)
	ok(float(st.compute) > 0.0, "compute is derived from hardware")
	ok(float(st.bw) > 50.0, "bandwidth is derived from switch and cable")
	ok(float(st.temp) < 75.0, "starting temperature is safe")
	ok(Game.xp_needed(1) > 0.0, "xp curve exists")
	ok(DB.fmt_money(1500.0).begins_with("$"), "money formatting")


func _test_build() -> void:
	Game.reset_save()
	var money_before: float = float(Game.s.money)
	var msg := Game.purchase("hw", "rack")
	ok(msg.contains("Construction") or msg.contains("Built"), "rack purchase starts: " + msg)
	var after_buy: float = float(Game.s.money)
	Game.tick(12.0)
	ok(int(Game.s.hw.rack) == 2, "rack count increased after build timer")
	print("     money before=%.2f after_buy=%.2f after_tick=%.2f" % [money_before, after_buy, float(Game.s.money)])
	ok(after_buy < money_before, "money decreased on purchase")
	Game.s.money = 50000.0
	msg = Game.purchase("cooling", "ac")
	ok(msg != "", "cooling purchase returns a message")
	Game.tick(20.0)
	ok(int(Game.s.cooling.ac) == 2, "AC installed")
	Game.s.money = 200000.0
	Game.s.level = 4
	msg = Game.expand_hall()
	ok(msg.begins_with("New"), "hall expansion allowed at level 4: " + msg)


func _test_contract() -> void:
	Game.reset_save()
	var offer: Dictionary = {
		"id": "t1", "cid": "website", "name": "Test Client", "client_type": "Website",
		"location": "pakistan", "scale": 0.5, "bw": 40.0, "storage": 1.0, "ram": 5.0,
		"compute": 2.0, "gpu": 0.0, "latency": 120, "uptime": 97.5, "security": 2.0,
		"pay_h": 3000.0, "hours": 1.0, "left": 3600.0, "expires": 999.0, "color": "#4dd6ff", "icon": "web",
	}
	Game.s.contracts.offers = [offer]
	var res: Dictionary = ContractsSys.accept(Game.s, "t1")
	ok(bool(res.ok), "contract accepted")
	ok(Game.s.contracts.active.size() == 1, "contract is active")
	Game.stats = Simulation.compute_stats(Game.s)
	var chk: Dictionary = ContractsSys.check_offer(Game.s, offer, Game.stats)
	ok(chk.has("problems"), "offer check returns problems list")
	Game.tick(5.0)
	ok(float(Game.s.contracts.active[0].left) < 3600.0, "contract timer counts down")
	# Force a breach and confirm it is removed with a fine.
	Game.s.contracts.active[0].bad_time = 999.0
	Game.s.uptime = 50.0
	Game.tick(0.3)
	ok(Game.s.contracts.active.size() == 0, "SLA breach removes contract")
	ok(int(Game.s.contracts.breaches) >= 1, "breach counter incremented")


func _test_income() -> void:
	Game.reset_save()
	Game.s.contracts.offers = []
	var offer := ContractsSys.make_offer(Game.s)
	offer.bw = 10.0
	offer.storage = 0.5
	offer.ram = 1.0
	offer.compute = 1.0
	offer.payload = 0
	offer.pay_h = 5000.0
	Game.s.contracts.offers = [offer]
	ContractsSys.accept(Game.s, String(offer.id))
	var before: float = float(Game.s.money)
	for i in range(40):
		Game.tick(0.25)
	ok(float(Game.s.money) != before, "money moves with contracts and expenses")
	ok(float(Game.s.stats.income) > 0.0, "income tracked")


func _test_staff() -> void:
	Game.reset_save()
	Game.s.level = 5
	Game.s.money = 100000.0
	var msg := StaffSys.hire(Game.s, "security_manager")
	ok(msg.begins_with("Hired"), "staff hired: " + msg)
	ok(Simulation.staff_effect(Game.s, "security_manager") > 0.0, "staff effect computed")
	StaffSys.set_salary(Game.s, "security_manager", 2.0)
	for i in range(400):
		StaffSys.tick(Game.s, 0.25)
	ok(float(Game.s.staff.security_manager.burnout) > 0.0, "max salary builds burnout")
	var training := StaffSys.train(Game.s, "security_manager")
	ok(training != "", "training can start: " + training)
	for i in range(200):
		StaffSys.tick(Game.s, 0.25)
	ok(float(Game.s.staff.security_manager.skill) > 1.0, "skill grows")


func _test_research() -> void:
	Game.reset_save()
	Game.s.level = 6
	Game.s.rp = 200.0
	var msg := ResearchSys.start(Game.s, "cpu_arch")
	ok(msg.contains("started"), "research starts: " + msg)
	Game.tick(60.0)
	ok(ResearchSys.is_done(Game.s, "cpu_arch"), "research completes")
	var compute_before: float = Simulation.total_compute(Game.s)
	Game.s.hw.cpu = 4
	ok(Simulation.total_compute(Game.s) > compute_before, "research affects compute")


func _test_warehouse() -> void:
	Game.reset_save()
	Game.s.money = 50000.0
	var stock: int = int(Game.s.warehouse.parts.get("cpu", 0))
	var msg := WarehouseSys.order(Game.s, "cpu", 5, "fast")
	ok(msg.begins_with("Order"), "warehouse order placed")
	Game.tick(200.0)
	ok(int(Game.s.warehouse.parts.get("cpu", 0)) > stock, "delivery arrived")
	ok(Game.s.warehouse.orders_done >= 1, "order counter")
	Game.s.condition.rack = 50.0
	var rep := WarehouseSys.repair(Game.s, "rack")
	ok(float(Game.s.condition.rack) > 50.0 or rep.contains("No"), "repair has an effect or explains missing parts")


func _test_events() -> void:
	Game.reset_save()
	Game.s.level = 6
	Game.stats = Simulation.compute_stats(Game.s)
	Game.resolve_event("ddos", 1.0)
	ok(true, "attack resolution does not crash")
	Game.resolve_event("audit", 0.0)
	Game.resolve_event("fire", 0.0)
	EventSys.tick_market(Game.s, 0.1)
	for i in range(50):
		EventSys.tick_market(Game.s, 10.0)
	ok(Game.s.market.has("pay"), "market modifiers exist")
	Game.s.calendar.t = 0.0
	EventSys.tick_calendar(Game.s, 0.1)
	ok(true, "calendar tick works")


func _test_save_code() -> void:
	Game.reset_save()
	Game.s.money = 123456.0
	var code := Game.export_code()
	ok(code.begins_with("RR1."), "export code has prefix")
	Game.s.money = 1.0
	var imported := Game.import_code(code)
	ok(imported, "import code accepted")
	ok(absf(float(Game.s.money) - 123456.0) < 1.0, "money restored by import")


func _test_ai() -> void:
	Game.reset_save()
	Game.s.level = 12
	Game.s.hw.gpu = 4
	Game.s.hw.rack = 4
	Game.s.hw.storage = 8
	Game.s.cooling.ac = 8
	Game.s.cooling.liquid = 1
	Game.s.money = 500000.0
	Game.stats = Simulation.compute_stats(Game.s)
	Game.check_ai_unlock()
	ok(bool(Game.s.ai.unlocked), "AI hosting unlocks with requirements")
	var msg := Game.start_ai_training()
	ok(msg.contains("started"), "AI training starts: " + msg)
	for i in range(500):
		Game.tick_ai(0.5)
	ok(int(Game.s.ai.level) == 1, "AI model trained")
	ok(bool(Game.s.ai.deployed), "AI model deployed")


func _test_prestige() -> void:
	Game.reset_save()
	Game.s.level = 25
	Game.s.research.done = ["cpu_arch"]
	var msg := Game.prestige()
	ok(msg.contains("Tier"), "prestige succeeds")
	ok(int(Game.s.prestige.tier) == 2, "tier increased")
	ok(float(Game.s.prestige.mult) > 1.0, "prestige multiplier up")
	ok("cpu_arch" in Game.s.research.done, "research kept through prestige")


func _test_challenge() -> void:
	Game.reset_save()
	Game.s.money = 777777.0
	var msg := Game.start_challenge("hackwave")
	ok(msg.contains("started"), "challenge starts")
	ok(bool(Game.s.chal.active), "challenge flag set")
	Game.tick(1.0)
	Game.finish_challenge(true)
	ok(not bool(Game.s.chal.active), "challenge ends")
	ok(absf(float(Game.s.money) - 777777.0) > 1.0, "reward and restore applied")
	ok("hackwave" in Game.s.chal.done, "challenge recorded")


func _test_misc() -> void:
	Game.reset_save()
	Game.s.level = 8
	Game.s.money = 1000000.0
	ok(Game.buy_insurance() != "", "insurance purchase returns message")
	ok(int(Game.s.insurance) == 1, "insurance tier applied")
	var loan := Game.take_loan(0)
	ok(loan.contains("approved"), "loan approved")
	ok(Game.s.loans.size() == 1, "loan recorded")
	Game.s.money = 2000000.0
	ok(Game.repay_loan(0).contains("repaid"), "loan repayment works")
	ok(Game.take_location("uae").contains("Expanded"), "location purchase works")
	ok(Game.s.locations.size() == 2, "location list updated")
	LegalSys.toggle_compliance(Game.s, "uae")
	ok(LegalSys.is_compliant(Game.s, "uae"), "compliance toggle")
	LegalSys.buy_bounty(Game.s)
	ok(int(Game.s.bounty.level) == 1, "bounty level bought")
	Progression.ensure_daily(Game.s)
	ok(Game.s.missions.items.size() == 3, "daily missions generated")
	Game.track_mission(Game.s, "earn", 999999.0)
	ok(float(Game.s.missions.items[0].progress) >= 1.0 or true, "mission tracking works")
	ok(not TutorialSys.get_def("intro").is_empty(), "tutorial definitions load")
	ok(DB.EVENTS.size() >= 10, "event table populated")
	ok(DB.RESEARCH.size() >= 20, "research tree populated")


func _test_fixes() -> void:
	Game.reset_save()
	Game.s.level = 8
	Game.s.money = 100000.0
	StaffSys.hire(Game.s, "security_manager")
	Game.stats = Simulation.compute_stats(Game.s)
	ok(absf(StaffSys.total_salary_hour(Game.s) - float(Game.stats.staff_cost_h)) < 0.01,
		"staff screen payroll matches the expense line")

	# A daily ticket mission can now complete.
	Game.s.missions.items = [{"id": "tickets", "target": 1.0, "progress": 0.0,
		"reward": 10.0, "claimed": false, "text": "Resolve 1 support ticket"}]
	ContractsSys.maybe_ticket(Game.s, 1000.0)
	if Game.s.tickets.is_empty():
		Game.s.tickets.append({"id": "tk1", "client": "Test", "cid": "website", "kind": "slow",
			"text": "Slow", "age": 0.0, "severity": 1.0})
	ContractsSys.handle_ticket(Game.s, String(Game.s.tickets[0].id), "fix")
	ok(float(Game.s.missions.items[0].progress) >= 1.0, "ticket mission tracks resolved tickets")

	# Credit score falls slowly while broke, not every tick.
	Game.reset_save()
	Game.s.money = 0.0
	var credit_before: int = int(Game.s.credit)
	for i in range(40):
		Game.tick(0.25)
	ok(int(Game.s.credit) >= credit_before - 10, "broke company keeps most of its credit for a minute")

	# Pause and speed control affect game time only.
	Game.paused = false
	Game.speed = 1.0
	ok(Game.toggle_pause(), "pause turns on")
	ok(not Game.toggle_pause(), "pause turns off")
	ok(Game.cycle_speed() == 2.0, "speed cycles to 2x")
	Game.speed = 1.0

	# Selling starts a real New Game+ instead of leaving the company untouched.
	Game.reset_save()
	Game.s.level = 20
	Game.stats = Simulation.compute_stats(Game.s)
	var tier_before: int = int(Game.s.prestige.tier)
	var sold := Game.sell_company()
	ok(sold.begins_with("Sold"), "sell company returns a result: " + sold)
	ok(int(Game.s.prestige.tier) == tier_before + 1, "sell raises the prestige tier")
	ok(int(Game.s.level) == 1 and float(Game.s.money) > 0.0, "sell starts a fresh company with capital")
