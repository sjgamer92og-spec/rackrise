class_name ResearchSys
## ---------------------------------------------------------------------------
## Research tree: spend points, wait, gain a permanent multiplier.
## ---------------------------------------------------------------------------

static func is_done(s: Dictionary, id: String) -> bool:
	return id in s.research.done


static func can_start(s: Dictionary, id: String) -> Dictionary:
	if not DB.RESEARCH.has(id):
		return {"ok": false, "msg": "Unknown research."}
	var node: Dictionary = DB.RESEARCH[id]
	if is_done(s, id):
		return {"ok": false, "msg": "Already researched."}
	if not s.research.active.is_empty():
		return {"ok": false, "msg": "Lab busy with %s." % s.research.active.id}
	if int(s.level) < int(node.unlock):
		return {"ok": false, "msg": "Unlocks at level %d." % int(node.unlock)}
	for req in node.req:
		if not is_done(s, req):
			return {"ok": false, "msg": "Needs %s first." % DB.RESEARCH[req].name}
	if float(s.rp) < float(node.rp):
		return {"ok": false, "msg": "Need %.0f RP." % node.rp}
	return {"ok": true, "msg": ""}


static func duration(s: Dictionary, id: String) -> float:
	var base: float = float(DB.RESEARCH[id].time)
	base *= (1.0 - float(s.buildings.rd) * 0.05)
	return maxf(8.0, base)


static func start(s: Dictionary, id: String) -> String:
	var chk := can_start(s, id)
	if not bool(chk.ok):
		return chk.msg
	var node: Dictionary = DB.RESEARCH[id]
	s.rp = float(s.rp) - float(node.rp)
	var total := duration(s, id)
	s.research.active = {"id": id, "t": total, "total": total}
	Bus.notify.emit("Research started: %s" % node.name, "info")
	return "Research started."


static func tick(s: Dictionary, dt: float) -> void:
	if s.research.active.is_empty():
		# Passive research points from uptime and clients.
		var gain: float = (0.025 + float(s.contracts.active.size()) * 0.012)
		gain *= (1.0 + float(s.buildings.rd) * 0.10 + Simulation.res_sum(s, "rp"))
		gain *= float(s.prestige.mult)
		s.rp = float(s.rp) + gain * dt
		return
	var a: Dictionary = s.research.active
	a.t = float(a.t) - dt
	if float(a.t) > 0.0:
		return
	var id: String = a.id
	s.research.active = {}
	if not is_done(s, id):
		s.research.done.append(id)
	var node: Dictionary = DB.RESEARCH[id]
	Game.xp_gain(40.0)
	Game.add_reputation(0.5)
	Bus.notify.emit("Research complete: %s" % node.name, "good")
	Progression.check_achievements(s)


static func branch_progress(s: Dictionary, branch: String) -> Array:
	var done := 0
	var total := 0
	for id in DB.RESEARCH:
		if DB.RESEARCH[id].branch != branch:
			continue
		total += 1
		if is_done(s, id):
			done += 1
	return [done, total]
