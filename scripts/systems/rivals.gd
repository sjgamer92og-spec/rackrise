class_name RivalsSys
## ---------------------------------------------------------------------------
## Rival data center companies. They grow, they take clients and they show up
## on the leaderboard.
## ---------------------------------------------------------------------------

const RIVAL_NAMES := ["NordByte", "Hyperscale One", "Kestrel Cloud", "Zephyr DC", "IronVault", "Cirrus Host"]

static func init(s: Dictionary) -> void:
	if not s.rivals.is_empty():
		return
	s.rivals = []
	for i in range(5):
		s.rivals.append({
			"id": i,
			"name": RIVAL_NAMES[i % RIVAL_NAMES.size()],
			"score": 9000.0 * pow(1.55, i),
			"clients": 2 + i * 3,
			"aggression": 0.6 + float(i) * 0.15,
		})


static func tick(s: Dictionary, dt: float, stats: Dictionary) -> void:
	init(s)
	var player_score: float = float(stats.score)
	for r in s.rivals:
		# Rivals compound their score, and grow faster when the player leads.
		var growth: float = float(r.score) * 0.0008 * (1.0 + float(r.aggression)) * (1.0 + player_score / 20000.0)
		r.score = float(r.score) + growth * dt
	# Churn: only a real outage loses a client, and only if you have others.
	if float(s.uptime) < 90.0 and s.contracts.active.size() > 1:
		s.rival_churn_t = float(s.rival_churn_t) + dt
		if float(s.rival_churn_t) > 120.0:
			s.rival_churn_t = 0.0
			var c: Dictionary = s.contracts.active[randi() % s.contracts.active.size()]
			s.contracts.active.erase(c)
			Game.add_reputation(-1.5)
			Bus.notify.emit("%s moved to a rival after poor uptime." % c.name, "bad")
			add_log(s, "%s switched to a rival." % c.name)


static func add_log(s: Dictionary, text: String) -> void:
	s.event_log.push_front({"t": Time.get_unix_time_from_system(), "text": text})
	if s.event_log.size() > 30:
		s.event_log.pop_back()


static func on_client_lost(s: Dictionary) -> void:
	if s.rivals.is_empty():
		return
	var r: Dictionary = s.rivals[randi() % s.rivals.size()]
	r.clients = int(r.clients) + 1
	r.score = float(r.score) + 250.0


## Rank list (1 = best) built from the player plus the rivals.
static func leaderboard(s: Dictionary, stats: Dictionary) -> Array:
	init(s)
	var arr: Array = []
	arr.append({"name": Game.company_name(s), "score": float(stats.score), "you": true,
		"clients": s.contracts.active.size(), "id": -1})
	for r in s.rivals:
		arr.append({"name": r.name, "score": float(r.score), "you": false,
			"clients": int(r.clients), "id": int(r.id)})
	arr.sort_custom(func(a, b): return float(a.score) > float(b.score))
	for i in range(arr.size()):
		arr[i]["rank"] = i + 1
	return arr


static func player_rank(s: Dictionary, stats: Dictionary) -> int:
	for row in leaderboard(s, stats):
		if bool(row.you):
			return int(row.rank)
	return 1


static func buyout_price(s: Dictionary, id: int) -> float:
	for r in s.rivals:
		if int(r.id) == id:
			return roundf(float(r.score) * 55.0 + 25000.0)
	return 0.0
