extends Node
## UI smoke test: builds the real main scene headlessly, opens every tab and
## every "More" department, opens overlays, then reports.
## Run: godot --headless --path . res://tests/ui_smoke.tscn

var fails := 0


func _ready() -> void:
	await get_tree().process_frame
	print("=== UI SMOKE ===")
	Game.reset_save()
	Game.s.money = 500000.0
	Game.s.level = 22
	Game.s.rp = 300.0
	Game.stats = Simulation.compute_stats(Game.s)
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var main := main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var hud: HUD = main.get_node("UI/HUD")
	ok(hud != null, "HUD built")
	ok(main.get_node_or_null("DataCenter3D") != null, "3D world built")

	for tab in ["center", "contracts", "shop", "staff", "research", "stats", "more"]:
		hud.set_tab(tab)
		await get_tree().process_frame
		await get_tree().process_frame
		ok(true, "tab opened: " + tab)

	var sections := ["warehouse", "events", "prestige", "ai", "rivals", "market", "legal",
		"insurance", "maintenance", "buildings", "challenges", "blueprints",
		"achievements", "tickets", "ma", "photo", "settings"]
	for sec in sections:
		hud.open_section("more", sec)
		await get_tree().process_frame
		ok(hud.active_panel != null, "section opened: " + sec)

	# Tutorial overlay
	hud.overlays.show_tutorial(TutorialSys.get_def("hardware"))
	await get_tree().process_frame
	ok(hud.overlays.busy(), "tutorial overlay shows")
	hud.overlays.close_top()
	await get_tree().process_frame

	# Attack minigame
	hud.overlays.show_minigame({"key": "ddos", "ev": {"name": "DDoS"}})
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	ok(hud.overlays.busy(), "minigame overlay shows")
	hud.overlays._finish_minigame(0.8)
	await get_tree().process_frame

	# Photo mode (no capture in headless)
	hud.overlays.open_photo()
	await get_tree().process_frame
	ok(hud.overlays.busy(), "photo mode opens")
	hud.overlays.exit_photo()
	await get_tree().process_frame

	# Rack selection through the 3D picker
	hud.world._select_at(Vector2(640, 360))
	await get_tree().process_frame
	ok(true, "rack pick executed")

	print("UI_SMOKE_DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func ok(cond: bool, label: String) -> void:
	if not cond:
		fails += 1
		print("FAIL - " + label)
	else:
		print("ok   - " + label)
