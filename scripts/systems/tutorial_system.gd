class_name TutorialSys
## ---------------------------------------------------------------------------
## Tutorial tracking. Each feature has one short card, shown the first time the
## feature is relevant. The intro runs on a fresh save. Everything is replayable
## from Settings -> Replay tutorials.
## ---------------------------------------------------------------------------

static func has_done(s: Dictionary, id: String) -> bool:
	return id in s.tutorials.done

static func mark_done(s: Dictionary, id: String) -> void:
	if not has_done(s, id):
		s.tutorials.done.append(id)

static func get_def(id: String) -> Dictionary:
	for t in DB.TUTORIALS:
		if t.id == id:
			return t
	return {}

## Called by systems when a feature is first used or unlocked.
static func check_feature(s: Dictionary, feature: String) -> void:
	if not bool(s.settings.get("tutorial", true)):
		return
	if feature == "" or has_done(s, feature):
		return
	var def := get_def(feature)
	if def.is_empty():
		return
	Bus.tutorial_feature.emit(feature)

## Level-driven unlocks. Called after every level up.
static func check_unlocks(s: Dictionary) -> void:
	var level: int = int(s.level)
	var unlocks := [
		[2, "hardware"], [2, "contracts"], [2, "stats"], [2, "power"],
		[3, "cooling"], [3, "security"], [4, "staff"], [4, "research"],
		[4, "warehouse"], [5, "rivals"], [5, "market"], [6, "tickets"],
		[6, "insurance"], [7, "legal"], [7, "buildings"], [8, "maintenance"],
		[8, "locations"], [8, "bounty"], [9, "green"], [10, "ai"],
		[12, "ma"], [14, "events"], [18, "challenges"], [20, "photo"],
		[25, "prestige"],
	]
	for pair in unlocks:
		if level >= int(pair[0]) and not has_done(s, pair[1]):
			Bus.tutorial_feature.emit(pair[1])
			return

static func reset_all(s: Dictionary) -> void:
	s.tutorials.done.clear()

## Queue used by the settings "Replay tutorial" button.
static func all_ids() -> Array:
	var out: Array = []
	for t in DB.TUTORIALS:
		out.append(t.id)
	return out
