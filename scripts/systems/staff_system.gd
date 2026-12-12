class_name StaffSys
## ---------------------------------------------------------------------------
## Staff: hire, pay, train, morale, burnout, skill and quitting.
## Salary slider: 0.0 = starvation pay, 1.0 = normal, 2.0 = max.
## ---------------------------------------------------------------------------

static func hire_cost(role: String) -> float:
	return float(DB.STAFF[role]["salary"]) * 6.0


static func is_hired(s: Dictionary, role: String) -> bool:
	return s.staff.has(role) and int(s.staff[role].count) > 0


static func hire(s: Dictionary, role: String) -> String:
	if not DB.STAFF.has(role):
		return "Unknown role."
	if int(s.level) < int(DB.STAFF[role]["unlock"]):
		return "Unlocks at level %d." % int(DB.STAFF[role]["unlock"])
	if is_hired(s, role):
		return "Already hired."
	var cost := hire_cost(role)
	if float(s.money) < cost:
		return "Not enough money."
	s.money = float(s.money) - cost
	s.staff[role] = {"count": 1, "salary": 1.0, "morale": 78.0, "burnout": 0.0,
		"skill": 1.0, "xp": 0.0, "train_t": 0.0}
	Game.add_reputation(0.2)
	Bus.notify.emit("Hired: %s" % DB.STAFF[role]["name"], "good")
	TutorialSys.check_feature(s, "staff")
	return "Hired %s." % DB.STAFF[role]["name"]


static func fire(s: Dictionary, role: String) -> String:
	if not is_hired(s, role):
		return "Nobody in that role."
	s.staff.erase(role)
	Game.add_reputation(-0.5)
	Bus.notify.emit("Let go: %s" % DB.STAFF[role]["name"], "warn")
	return "Employee left."


static func set_salary(s: Dictionary, role: String, value: float) -> void:
	if not is_hired(s, role):
		return
	s.staff[role].salary = clampf(value, 0.0, 2.0)


static func train_cost(s: Dictionary, role: String) -> float:
	if not is_hired(s, role):
		return 0.0
	return 900.0 * float(s.staff[role].skill) * (1.0 - float(s.buildings.training) * 0.03)


static func train(s: Dictionary, role: String) -> String:
	if not is_hired(s, role):
		return "Nobody in that role."
	var st: Dictionary = s.staff[role]
	if float(st.train_t) > 0.0:
		return "Already training."
	var cost := train_cost(s, role)
	if float(s.money) < cost:
		return "Not enough money."
	s.money = float(s.money) - cost
	st.train_t = 25.0 * (1.0 - float(s.buildings.training) * 0.04)
	Bus.notify.emit("%s started training." % DB.STAFF[role]["name"], "info")
	return "Training started."


static func tick(s: Dictionary, dt: float) -> void:
	for role in s.staff.keys().duplicate():
		var st: Dictionary = s.staff[role]
		var salary: float = float(st.salary)
		# Morale follows pay. Training center adds a floor of happiness.
		var morale_target: float = 40.0 + salary * 32.0 + float(s.buildings.training) * 2.0
		var morale: float = float(st.morale)
		morale += (morale_target - morale) * dt * 0.02
		var burnout: float = float(st.burnout)
		if salary > 1.35:
			burnout += (salary - 1.35) * dt * 0.35
		else:
			burnout -= dt * 0.08
		if morale < 20.0:
			burnout += dt * 0.20
		st.morale = clampf(morale, 0.0, 100.0)
		st.burnout = clampf(burnout, 0.0, 100.0)

		# Skill grows from work; training finishes over time.
		st.xp = float(st.xp) + dt * 0.35 * (1.0 + float(s.buildings.training) * 0.12)
		if float(st.xp) >= 100.0:
			st.xp = 0.0
			st.skill = minf(5.0, float(st.skill) + 0.15)
			Bus.notify.emit("%s reached skill %.1f" % [DB.STAFF[role]["name"], float(st.skill)], "good")
		if float(st.train_t) > 0.0:
			st.train_t = maxf(0.0, float(st.train_t) - dt)
			if float(st.train_t) <= 0.0:
				st.skill = minf(5.0, float(st.skill) + 0.35)
				st.morale = minf(100.0, float(st.morale) + 12.0)
				st.burnout = maxf(0.0, float(st.burnout) - 15.0)
				Bus.notify.emit("%s finished training." % DB.STAFF[role]["name"], "good")

		# Very low pay + low morale makes people quit.
		if float(st.morale) < 8.0 and randf() < dt * 0.02:
			Bus.notify.emit("%s quit: morale collapsed." % DB.STAFF[role]["name"], "bad")
			s.staff.erase(role)
			Game.add_reputation(-1.0)
			break
		if float(st.burnout) > 97.0 and randf() < dt * 0.015:
			Bus.notify.emit("%s burned out and quit." % DB.STAFF[role]["name"], "bad")
			s.staff.erase(role)
			Game.add_reputation(-1.5)
			break


## Real payroll per game hour: base operations payroll plus every employee.
## Simulation.compute_stats uses this exact value, so the Staff screen and the
## expense line always agree.
static func total_salary_hour(s: Dictionary) -> float:
	var total := 8.0
	for role in s.staff:
		var st: Dictionary = s.staff[role]
		total += float(st.count) * float(DB.STAFF[role]["salary"]) * (0.6 + float(st.salary)) * 4.0
	return total
