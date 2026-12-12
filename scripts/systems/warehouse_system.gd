class_name WarehouseSys
## ---------------------------------------------------------------------------
## Warehouse logistics: spare parts, supplier orders, shipping delays,
## storage capacity and preventive maintenance.
## ---------------------------------------------------------------------------

const PARTS := {
	"cpu": {"name": "CPU Module", "price": 190.0},
	"gpu": {"name": "GPU Module", "price": 950.0},
	"ram": {"name": "RAM Stick", "price": 120.0},
	"storage": {"name": "SSD Array", "price": 260.0},
	"cable": {"name": "Cable Spool", "price": 90.0},
	"psu": {"name": "Power Supply", "price": 150.0},
	"fan": {"name": "Cooling Fan", "price": 70.0},
}

const SUPPLIERS := {
	"fast": {"name": "Air Express", "mult": 1.6, "eta": 25.0, "delay": 0.10},
	"standard": {"name": "Standard Freight", "mult": 1.0, "eta": 60.0, "delay": 0.22},
	"bulk": {"name": "Bulk Sea Freight", "mult": 0.78, "eta": 120.0, "delay": 0.35},
}

static func capacity(s: Dictionary) -> int:
	return 40 + int(s.warehouse.cap_lvl) * 40

static func used(s: Dictionary) -> int:
	var n := 0
	for k in s.warehouse.parts:
		n += int(s.warehouse.parts[k])
	return n

static func cap_upgrade_cost(s: Dictionary) -> float:
	return floor(4500.0 * pow(1.45, int(s.warehouse.cap_lvl) - 1))

static func upgrade_capacity(s: Dictionary) -> String:
	var c := cap_upgrade_cost(s)
	if float(s.money) < c:
		return "Not enough money."
	s.money = float(s.money) - c
	s.warehouse.cap_lvl = int(s.warehouse.cap_lvl) + 1
	Bus.notify.emit("Warehouse expanded to %d slots." % capacity(s), "good")
	return "Warehouse expanded."

static func order(s: Dictionary, part: String, qty: int, supplier: String) -> String:
	if not PARTS.has(part) or not SUPPLIERS.has(supplier):
		return "Unknown item."
	if used(s) + qty > capacity(s):
		return "Warehouse is full. Expand it first."
	if int(s.warehouse.orders.size()) >= 6:
		return "Too many open orders."
	var sup: Dictionary = SUPPLIERS[supplier]
	var unit: float = float(PARTS[part].price) * float(sup.mult) * Game.market_mod("hw_price", 1.0)
	var total := unit * qty
	if float(s.money) < total:
		return "Not enough money."
	s.money = float(s.money) - total
	var delayed: bool = randf() < float(sup.delay)
	var eta: float = float(sup.eta) * (1.5 if delayed else 1.0) * (0.85 + randf() * 0.4)
	s.warehouse.orders.append({"id": ContractsSys.new_id(), "part": part, "qty": qty,
		"eta": eta, "total": total, "delayed": delayed})
	Bus.notify.emit("Ordered %d x %s (%s)" % [qty, PARTS[part].name, sup.name], "info")
	return "Order placed: %.0fs ETA." % eta

static func tick(s: Dictionary, dt: float) -> void:
	for i in range(s.warehouse.orders.size() - 1, -1, -1):
		var o: Dictionary = s.warehouse.orders[i]
		o.eta = float(o.eta) - dt
		if float(o.eta) > 0.0:
			continue
		var room: int = capacity(s) - used(s)
		var add: int = mini(room, int(o.qty))
		s.warehouse.parts[o.part] = int(s.warehouse.parts.get(o.part, 0)) + add
		s.warehouse.orders.remove_at(i)
		s.warehouse.orders_done = int(s.warehouse.orders_done) + 1
		if add < int(o.qty):
			Bus.notify.emit("Delivery lost %d items: warehouse full." % (int(o.qty) - add), "warn")
		else:
			Bus.notify.emit("Delivery arrived: %d x %s" % [add, PARTS[o.part].name], "good")
		Progression.check_achievements(s)

static func has_part(s: Dictionary, part: String, n := 1) -> bool:
	return int(s.warehouse.parts.get(part, 0)) >= n

static func take_part(s: Dictionary, part: String, n := 1) -> bool:
	if not has_part(s, part, n):
		return false
	s.warehouse.parts[part] = int(s.warehouse.parts[part]) - n
	return true

static func part_for(table: String, key: String) -> String:
	if table == "hw":
		match key:
			"rack": return ""
			"cpu": return "cpu"
			"gpu": return "gpu"
			"ram": return "ram"
			"storage": return "storage"
			"cable": return "cable"
			"switch", "router", "firewall": return "cpu"
			_: return "psu"
	if table == "cooling":
		return "fan"
	if table == "power":
		return "psu"
	return ""

## Repair one hardware group. Needs parts and money.
static func repair_cost(s: Dictionary, group: String) -> float:
	var cond: float = float(s.condition.get(group, 100.0))
	return roundf((100.0 - cond) * 45.0 + 250.0)

static func repair(s: Dictionary, group: String) -> String:
	if not s.condition.has(group):
		return "Unknown system."
	if float(s.condition[group]) >= 99.5:
		return "Already in perfect condition."
	var cost := repair_cost(s, group)
	if float(s.money) < cost:
		return "Not enough money."
	if not take_part(s, "psu"):
		return "No power supply part in stock. Order one."
	s.money = float(s.money) - cost
	var add: float = 35.0 + Simulation.staff_effect(s, "network_engineer") * 20.0
	s.condition[group] = minf(100.0, float(s.condition[group]) + add)
	Game.add_reputation(0.1)
	Bus.notify.emit("Repaired %s. Condition %.0f%%." % [group, s.condition[group]], "good")
	return "Repair done. Condition %.0f%%." % float(s.condition[group])

static func preventive_cost(s: Dictionary) -> float:
	return 2800.0 + float(s.level) * 400.0

static func preventive(s: Dictionary) -> String:
	var cost := preventive_cost(s)
	if float(s.money) < cost:
		return "Not enough money."
	if not take_part(s, "fan") or not take_part(s, "psu"):
		return "Need 1 fan and 1 power supply part."
	s.money = float(s.money) - cost
	for g in s.condition:
		s.condition[g] = minf(100.0, float(s.condition[g]) + 18.0)
	s.preventive_t = 600.0
	s.stats.preventive = int(s.stats.preventive) + 1
	Bus.notify.emit("Preventive maintenance completed. All systems +18%.", "good")
	return "All systems serviced."

static func wear(s: Dictionary, dt: float, stats: Dictionary) -> void:
	var heat: float = float(stats.temp)
	var rate: float = 0.012 + maxf(0.0, heat - 65.0) * 0.0012
	rate *= (1.0 + float(s.contracts.active.size()) * 0.05)
	s.condition.rack = maxf(20.0, float(s.condition.rack) - rate * dt)
	s.condition.cpu = maxf(20.0, float(s.condition.cpu) - rate * 1.15 * dt)
	s.condition.cooling = maxf(20.0, float(s.condition.cooling) - rate * 0.8 * dt)
	s.preventive_t = maxf(0.0, float(s.preventive_t) - dt)
