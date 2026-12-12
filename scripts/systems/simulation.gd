class_name Simulation
## ---------------------------------------------------------------------------
## Simulation - the single place where hardware becomes live numbers.
## Everything the dashboard shows is computed here from owned hardware, so a
## new rack visibly changes speed, heat, power and income.
## ---------------------------------------------------------------------------

## Sum of one numeric effect across all finished research.
static func res_sum(s: Dictionary, key: String) -> float:
	var total := 0.0
	for id in s.research.done:
		var node: Dictionary = DB.RESEARCH.get(id, {})
		if node.is_empty():
			continue
		total += float(node.effect.get(key, 0.0))
	return total


static func staff_effect(s: Dictionary, role: String) -> float:
	## 0..~3. Morale and skill scale the role bonus.
	if not s.staff.has(role):
		return 0.0
	var st: Dictionary = s.staff[role]
	var morale: float = clampf(float(st.morale) / 100.0, 0.0, 1.2)
	var skill: float = 1.0 + (float(st.skill) - 1.0) * 0.25
	var burn: float = clampf(1.0 - float(st.burnout) / 100.0, 0.0, 1.0)
	return morale * skill * burn


static func hall_capacity(s: Dictionary) -> int:
	return int(s.halls) * 8


static func max_racks(s: Dictionary) -> int:
	return min(int(DB.HW.rack.max), hall_capacity(s))


static func location(s: Dictionary) -> Dictionary:
	return DB.LOCATIONS.get(s.active_location, DB.LOCATIONS.pakistan)


static func total_compute(s: Dictionary) -> float:
	var hw: Dictionary = s.hw
	var cond: float = 0.55 + 0.45 * float(s.condition.cpu) / 100.0
	var cpu: float = float(hw.cpu) * 12.0 * (1.0 + res_sum(s, "compute"))
	var gpu: float = float(hw.gpu) * 30.0 * (1.0 + res_sum(s, "gpu") + res_sum(s, "compute") * 0.5)
	return float(hw.rack) * (cpu + gpu) * cond


static func total_cooling(s: Dictionary) -> float:
	var cap := 0.0
	for key in DB.COOLING:
		cap += float(s.cooling[key]) * float(DB.COOLING[key]["cap"])
	cap *= (1.0 + res_sum(s, "cooling")) * (0.6 + 0.4 * float(s.condition.cooling) / 100.0)
	# Hot/cold aisle layout lowers the heat load itself.
	return cap


static func green_score(s: Dictionary) -> float:
	var solar_share := 0.0
	var total_src: float = float(s.power.grid) + float(s.power.solar) + float(s.power.gen) * 0.6
	if total_src > 0.0:
		solar_share = float(s.power.solar) / total_src
	var score := 28.0 + solar_share * 38.0
	score += float(s.cooling.airflow) * 1.2 + float(s.cooling.liquid) * 2.4 + float(s.cooling.quantum) * 4.0
	score += float(s.buildings.rd) * 0.4
	score -= float(s.power.gen) * 2.2
	score += res_sum(s, "green")
	score += float(s.condition.rack) * 0.06
	return clampf(score, 0.0, 100.0)


## Full derived stat block. Called every tick (2 Hz) and after every purchase.
static func compute_stats(s: Dictionary) -> Dictionary:
	var loc := location(s)
	var hw: Dictionary = s.hw
	var racks := float(hw.rack)
	var cond_cpu: float = float(s.condition.cpu) / 100.0

	var compute := total_compute(s)
	var ram := racks * float(hw.ram) * 16.0 * (1.0 + res_sum(s, "ram"))
	var storage := float(hw.storage) * 8.0 * (1.0 + res_sum(s, "storage")) + (float(s.halls) - 1.0) * 5.0
	var bw := float(hw.switch) * 120.0 * DB.cable_mult(int(hw.cable))
	bw *= (1.0 + float(hw.router) * 0.06) * (1.0 + res_sum(s, "bandwidth"))
	bw *= (0.7 + 0.3 * cond_cpu)
	if s.flags.get("ddos_t", 0.0) > 0.0:
		bw *= 0.55
	if s.flags.get("isp_t", 0.0) > 0.0:
		bw *= 0.15

	var latency := float(loc.latency) + 12.0 - float(hw.router) * 2.4
	latency -= res_sum(s, "latency") + staff_effect(s, "network_engineer") * 3.0
	latency = maxf(6.0, latency)

	var security := float(hw.firewall) * 9.0 + 6.0
	security += staff_effect(s, "security_manager") * 14.0
	security += float(s.buildings.soc) * 8.0 + res_sum(s, "security")
	security += float(s.insurance) * 3.0

	# --- contracts and AI put load on the hardware -------------------------
	var demand: Dictionary = ContractsSys.demand(s)
	var ai_load := 0.0
	if int(s.ai.level) > 0 and s.ai.deployed:
		ai_load = 18.0 * float(s.ai.level) * (1.0 + res_sum(s, "ai"))
	var compute_used: float = float(demand.compute) + ai_load
	var bw_used: float = float(demand.bw)
	var storage_used: float = float(demand.storage)
	var ram_used: float = float(demand.ram)
	var gpu_needed: float = float(demand.gpu)

	var cooling_cap := total_cooling(s)
	var load_ratio: float = clampf(compute_used / maxf(compute, 0.01), 0.0, 2.0)
	var heat := compute * (0.35 + 0.65 * minf(load_ratio, 1.2)) * 1.55
	if float(s.cooling.airflow) > 0.0:
		heat *= 0.92
	if s.condition.cooling < 60.0:
		heat *= 1.12
	if s.flags.get("overheat_t", 0.0) > 0.0:
		heat *= 1.6
	var temp := 23.0 + (heat / maxf(cooling_cap, 1.0)) * 42.0
	temp = clampf(temp, 20.0, 110.0)

	var throttle := 1.0
	if temp > 92.0:
		throttle = 0.0
	elif temp > 84.0:
		throttle = 0.35
	elif temp > 76.0:
		throttle = 0.7
	if float(gpu_needed) > float(hw.gpu) * 1.0 + 0.001:
		throttle *= 0.85

	# --- power -------------------------------------------------------------
	var price := float(loc.energy) * Game.market_mod("energy", 1.0)
	price *= (1.0 - minf(0.35, staff_effect(s, "power_manager") * 0.12))
	var demand_kw := 1.6 + compute * 0.045 + cooling_cap * 0.0022 + storage * 0.02
	demand_kw *= (1.0 - res_sum(s, "power"))
	if s.flags.get("surge_t", 0.0) > 0.0:
		demand_kw *= 1.25

	var daylight := 1.0
	var hour := fmod(Game.world_time / 60.0, 24.0)
	if hour < 6.0 or hour > 19.0:
		daylight = 0.1
	var solar_kw := float(s.power.solar) * 10.0 * daylight * (1.0 + res_sum(s, "solar"))
	var gen_kw := 0.0
	if float(s.fuel) > 0.1:
		gen_kw = float(s.power.gen) * 26.0
	var grid_kw := float(s.power.grid) * 14.0
	if s.flags.get("blackout_t", 0.0) > 0.0:
		grid_kw = 0.0
	var supply_kw := grid_kw + solar_kw + gen_kw

	var batt_cap := float(s.power.battery) * 45.0
	var batt_pct := 0.0
	var batt_kw := 0.0
	if batt_cap > 0.0:
		batt_pct = clampf(float(s.battery) / batt_cap * 100.0, 0.0, 100.0)
		batt_kw = minf(batt_cap / 45.0 * 12.0, float(s.battery) * 3.0)

	# A shortage throttles compute first. Total shutdown only at extreme deficit.
	var power_ratio: float = (supply_kw + batt_kw) / maxf(demand_kw, 0.01)
	var power_short: bool = power_ratio < 0.99
	if power_short:
		throttle *= clampf(power_ratio, 0.35, 0.95)

	var income := 0.0
	for c in s.contracts.active:
		income += ContractsSys.contract_income(s, c)
	var rep_factor: float = 0.7 + clampf(float(s.reputation) / 100.0, 0.0, 1.0) * 0.5
	var income_mod: float = rep_factor * float(s.prestige.mult)
	income_mod *= (1.0 + float(s.buildings.office) * 0.04 + res_sum(s, "income"))
	income_mod *= (1.0 + staff_effect(s, "finance_manager") * 0.10 + staff_effect(s, "ceo") * 0.05)
	income_mod *= Game.market_mod("pay", 1.0) * EventSys.calendar_pay_mod(s)
	income *= income_mod

	var ai_income := 0.0
	if s.ai.deployed:
		ai_income = 2500.0 * float(s.ai.level) * float(s.prestige.mult) * (1.0 + res_sum(s, "ai") + staff_effect(s, "ceo") * 0.05)
		ai_income *= Game.market_mod("ai", 1.0)

	var expense := 0.0
	var salary_per_hr: float = 120.0 / 60.0  # staff salaries are per game hour below
	for role in s.staff:
		var st: Dictionary = s.staff[role]
		salary_per_hr += float(st.count) * float(DB.STAFF[role]["salary"]) * (0.6 + float(st.salary))
	var staff_cost := salary_per_hr * 4.0
	expense += staff_cost
	expense += demand_kw * price * 6.0
	expense += float(s.insurance) * 900.0
	expense += LegalSys.compliance_cost(s)
	expense += float(s.warehouse.cap_lvl) * 25.0
	for l in s.loans:
		expense += float(l.payment)
	expense -= float(s.buildings.rd) * 0.0
	var tax: float = float(loc.tax)
	var net := income * (1.0 - tax) + ai_income - expense

	var used_ratio: float = maxf(
		bw_used / maxf(bw, 1.0),
		maxf(storage_used / maxf(storage, 0.01), ram_used / maxf(ram, 0.01)))
	var overload: bool = used_ratio > 1.02 or compute_used > compute * 1.02

	var out := {
		"compute": compute, "compute_used": compute_used, "gpu_units": float(hw.gpu),
		"ram": ram, "ram_used": ram_used, "storage": storage, "storage_used": storage_used,
		"bw": bw, "bw_used": bw_used, "latency": latency, "security": security,
		"cooling": cooling_cap, "heat": heat, "temp": temp, "throttle": throttle,
		"power_demand": demand_kw, "power_supply": supply_kw, "power_price": price,
		"solar_kw": solar_kw, "gen_kw": gen_kw, "grid_kw": grid_kw,
		"batt_pct": batt_pct, "batt_cap": batt_cap, "battery": float(s.battery),
		"income_h": income + ai_income, "ai_income_h": ai_income, "expense_h": expense,
		"net_h": net, "green": green_score(s), "overload": overload,
		"uptime": float(s.uptime), "capacity_racks": hall_capacity(s), "max_racks": max_racks(s),
		"staff_cost_h": staff_cost, "demand": demand,
		"shutdown": temp >= 100.0 or power_ratio < 0.45,
		"power_short": power_short, "power_ratio": power_ratio,
		"batt_kw": batt_kw,
		"halls": int(s.halls),
	}
	out["score"] = (compute * 1.2 + bw * 0.4 + storage * 2.0 + security * 6.0 + float(s.reputation) * 80.0)
	return out
