class_name LegalSys
## ---------------------------------------------------------------------------
## Privacy compliance, audits and the bug bounty program.
## ---------------------------------------------------------------------------

static func is_compliant(s: Dictionary, loc: String) -> bool:
	return bool(s.legal.compliance.get(loc, false))

static func toggle_compliance(s: Dictionary, loc: String) -> String:
	var on: bool = is_compliant(s, loc)
	s.legal.compliance[loc] = not on
	if not on:
		Bus.notify.emit("Compliance enabled for %s (%s)." % [DB.loc_name(loc), DB.LOCATIONS[loc].law], "good")
	else:
		Bus.notify.emit("Compliance disabled for %s. Audit risk up." % DB.loc_name(loc), "warn")
	return "Compliance %s." % ("enabled" if not on else "disabled")

static func compliance_cost(s: Dictionary) -> float:
	var n := 0
	for loc in s.locations:
		if is_compliant(s, loc):
			n += 1
	return n * 95.0

static func audit_ready(s: Dictionary) -> bool:
	for loc in s.locations:
		if not is_compliant(s, loc):
			return false
	return true

static func missing_compliance(s: Dictionary) -> Array:
	var out: Array = []
	for loc in s.locations:
		if not is_compliant(s, loc):
			out.append(loc)
	return out


# ---------------------------------------------------------------------------
# BUG BOUNTY
# ---------------------------------------------------------------------------
static func bounty_cost(s: Dictionary) -> float:
	return floor(2200.0 * pow(1.75, int(s.bounty.level)))

static func buy_bounty(s: Dictionary) -> String:
	if int(s.bounty.level) >= 5:
		return "Bounty program is at maximum."
	var c := bounty_cost(s)
	if float(s.money) < c:
		return "Not enough money."
	s.money = float(s.money) - c
	s.bounty.level = int(s.bounty.level) + 1
	Game.add_reputation(0.5)
	Bus.notify.emit("Bug bounty program level %d. Fewer successful attacks." % int(s.bounty.level), "good")
	return "Bounty program upgraded."

static func tick(s: Dictionary, dt: float) -> void:
	if int(s.bounty.level) <= 0:
		return
	s.bounty.timer = float(s.bounty.get("timer", 90.0)) - dt
	if float(s.bounty.timer) > 0.0:
		return
	s.bounty.timer = 150.0 - float(s.bounty.level) * 12.0
	var holes: Array = s.bounty.holes
	if holes.size() >= 5:
		return
	var sev: float = 1.0 + randf() * 2.0
	holes.append({"id": ContractsSys.new_id(),
		"name": ["Open port", "Weak TLS", "Old firmware", "Default password", "SQL injection"][randi() % 5],
		"fix": roundf(600.0 * sev * (1.0 + float(s.level) * 0.1)), "sev": sev})
	Bus.notify.emit("Ethical hackers found a vulnerability.", "warn")

static func patch(s: Dictionary, hole_id: String) -> String:
	for i in range(s.bounty.holes.size()):
		var h: Dictionary = s.bounty.holes[i]
		if h.id != hole_id:
			continue
		if float(s.money) < float(h.fix):
			return "Not enough money to patch."
		s.money = float(s.money) - float(h.fix)
		s.bounty.holes.remove_at(i)
		s.bounty.patched = int(s.bounty.patched) + 1
		s.stats.patches = int(s.stats.patches) + 1
		Game.add_reputation(0.4)
		Game.track_mission(s, "patches", 1.0)
		Bus.notify.emit("Vulnerability patched.", "good")
		Progression.check_achievements(s)
		return "Patched."
	return "Vulnerability already fixed."

static func defense_bonus(s: Dictionary) -> float:
	return float(s.bounty.level) * 0.7 + float(s.bounty.patched) * 0.05
