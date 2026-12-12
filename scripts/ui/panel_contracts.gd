class_name ContractsPanel
extends PanelBase
## Offers, active contracts, SLA state and support tickets.


func _build() -> void:
	var s: Dictionary = Game.s
	var st: Dictionary = Game.stats
	var cap: int = 2 + int(s.halls) + int(s.level) / 5
	var head := UITheme.hbox(8)
	head.add_child(UITheme.label("Active %d/%d" % [s.contracts.active.size(), cap], 16, UITheme.TEXT))
	head.add_child(UITheme.label("Completed %d · Breaches %d" % [int(s.contracts.completed), int(s.contracts.breaches)], 12, UITheme.DIM))
	list.add_child(head)
	list.add_child(UITheme.label("Reputation %.0f · Uptime %.2f%% · Clients pay per hour and hold you to the SLA." % [
		float(s.reputation), float(s.uptime)], 12, UITheme.DIM))

	if not s.contracts.active.is_empty():
		list.add_child(UITheme.section("Active contracts"))
		for c in s.contracts.active:
			list.add_child(_active_card(c))

	list.add_child(UITheme.section("New offers"))
	if s.contracts.offers.is_empty():
		list.add_child(UITheme.label("No offers right now. New clients arrive every ~35s.", 13, UITheme.DIM))
	for o in s.contracts.offers:
		list.add_child(_offer_card(o, st))

	if not s.tickets.is_empty():
		list.add_child(UITheme.section("Support tickets"))
		for t in s.tickets:
			list.add_child(_ticket_card(t))
	else:
		list.add_child(UITheme.section("Support tickets"))
		list.add_child(UITheme.label("No open tickets. Support staff answer clients automatically.", 13, UITheme.DIM))


func _active_card(c: Dictionary) -> PanelContainer:
	var ok: bool = String(c.get("state", "ok")) == "ok"
	var accent := UITheme.GOOD if ok else UITheme.BAD
	var card := UITheme.card(12)
	var v := UITheme.vbox(5)
	card.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(UITheme.label(String(c.name), 16, UITheme.TEXT))
	var chip := UITheme.chip("SLA OK" if ok else "SLA WARN", accent)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	head.add_child(chip)
	head.add_child(UITheme.spacer())
	var cancel := UITheme.small_button("END", func(): _cancel(c.id), UITheme.BAD)
	head.add_child(cancel)

	v.add_child(UITheme.label("%s · %s · %d Mbps · %.1f TB · pay %s/h" % [
		c.client_type, DB.loc_name(String(c.location)), int(c.bw), float(c.storage),
		DB.fmt_money(float(c.pay_h))], 12, UITheme.DIM))
	var sat := UITheme.bar(float(c.satisfaction), 100.0, UITheme.GOOD if float(c.satisfaction) > 60.0 else UITheme.WARN, 8)
	v.add_child(sat)
	v.add_child(UITheme.label("Satisfaction %.0f%% · %.0f min left of %.0f · %.0f ms max latency" % [
		float(c.satisfaction), float(c.left) / 60.0, float(c.total) / 60.0, float(c.latency)], 12, UITheme.DIM))
	return card


func _offer_card(o: Dictionary, st: Dictionary) -> PanelContainer:
	var chk := ContractsSys.check_offer(Game.s, o, st)
	var ok: bool = bool(chk.ok)
	var card := UITheme.card(12)
	var h := UITheme.hbox(10)
	card.add_child(h)
	var v := UITheme.vbox(4)
	h.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(UITheme.label(String(o.name), 16, UITheme.TEXT))
	var type_chip := UITheme.chip(String(o.client_type), Color(String(o.color)))
	head.add_child(type_chip)

	v.add_child(UITheme.label("%d Mbps · %.1f TB storage · %.0f GB RAM · %.0f compute · ≤%d ms · %.2f%% uptime · sec %.0f" % [
		int(o.bw), float(o.storage), float(o.ram), float(o.compute), int(o.latency),
		float(o.uptime), float(o.security)], 12, UITheme.DIM))
	v.add_child(UITheme.label("Pays %s/hour for %.0f min · %s" % [
		DB.fmt_money(float(o.pay_h)), float(o.hours) * 60.0, DB.loc_name(String(o.location))], 13, UITheme.WARN))

	if not ok:
		var probs: Array = chk.problems
		var missing := UITheme.label("Missing: " + ", ".join(probs), 12, UITheme.BAD)
		v.add_child(missing)

	var b := UITheme.button("ACCEPT", func(): _accept(o.id), true)
	b.custom_minimum_size = Vector2(150, 48)
	if not ok:
		b.disabled = true
	h.add_child(action_col(b, "%.0fs left" % float(o.expires)))
	return card


func _ticket_card(t: Dictionary) -> PanelContainer:
	var sep := float(t.age) > 90.0
	var card := UITheme.card(10)
	var h := UITheme.hbox(8)
	card.add_child(h)
	var v := UITheme.vbox(3)
	h.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(UITheme.label(String(t.client), 15, UITheme.TEXT))
	head.add_child(UITheme.chip(String(t.kind).to_upper(), UITheme.BAD if sep else UITheme.WARN))
	v.add_child(UITheme.label(String(t.text) + " · open %.0fs" % float(t.age), 12, UITheme.DIM))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	v.add_child(actions)
	actions.add_child(UITheme.small_button("FIX", func(): say(ContractsSys.handle_ticket(Game.s, t.id, "fix")), UITheme.GOOD))
	actions.add_child(UITheme.small_button("COMP", func(): say(ContractsSys.handle_ticket(Game.s, t.id, "compensate")), UITheme.WARN))
	actions.add_child(UITheme.small_button("IGNORE", func(): say(ContractsSys.handle_ticket(Game.s, t.id, "ignore")), UITheme.BAD))
	return card


func _accept(id: String) -> void:
	var res := ContractsSys.accept(Game.s, id)
	say(String(res.msg))
	Game.stats = Simulation.compute_stats(Game.s)


func _cancel(id: String) -> void:
	ContractsSys.cancel(Game.s, id)
	Game.stats = Simulation.compute_stats(Game.s)
	say("Contract cancelled with a fee.")
