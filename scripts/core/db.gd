extends Node
## ---------------------------------------------------------------------------
## DB - every static game table and every balance number lives here.
## Systems read these tables; nothing else hard-codes content.
## ---------------------------------------------------------------------------

const SAVE_VERSION := 1
const START_MONEY := 6500.0
const DAY_SECONDS := 1440.0      ## one in-game day = 24 real minutes
const TICK := 1.0

# ---------------------------------------------------------------------------
# HARDWARE
# cost: price of level 1. Price of level L = cost * growth^(L-1).
# time: build seconds for level 1 (grows with level).
# unlock: company level needed to buy it.
# ---------------------------------------------------------------------------
const HW := {
	"rack": {"name": "Server Rack", "cost": 300.0, "growth": 1.29, "max": 40, "time": 6.0, "unlock": 1,
		"desc": "Every rack adds compute slots, heat and power draw. Racks appear in the 3D hall."},
	"cpu": {"name": "CPU Modules", "cost": 420.0, "growth": 1.32, "max": 30, "time": 8.0, "unlock": 1,
		"desc": "12 compute per rack. Cheap and reliable. Uses more power when hot."},
	"gpu": {"name": "GPU Modules", "cost": 1250.0, "growth": 1.35, "max": 24, "time": 14.0, "unlock": 3,
		"desc": "28 compute per rack and needed for AI clients. Runs hot."},
	"ram": {"name": "RAM Modules", "cost": 360.0, "growth": 1.30, "max": 30, "time": 6.0, "unlock": 1,
		"desc": "16 GB per rack. Streaming and game clients need memory."},
	"storage": {"name": "Storage Array", "cost": 500.0, "growth": 1.31, "max": 30, "time": 8.0, "unlock": 1,
		"desc": "8 TB per level. Banks and AI training need a lot of it."},
	"switch": {"name": "Network Switch", "cost": 680.0, "growth": 1.33, "max": 20, "time": 10.0, "unlock": 2,
		"desc": "Adds bandwidth. Pair it with better cable to get full speed."},
	"router": {"name": "Core Router", "cost": 900.0, "growth": 1.34, "max": 20, "time": 12.0, "unlock": 3,
		"desc": "Cuts latency and routes client traffic."},
	"firewall": {"name": "Firewall", "cost": 820.0, "growth": 1.34, "max": 20, "time": 10.0, "unlock": 2,
		"desc": "Security score. Stops attacks before they reach a rack."},
	"cable": {"name": "Network Cable", "cost": 2600.0, "growth": 3.0, "max": 4, "time": 20.0, "unlock": 2,
		"desc": "Cat5 > Cat6 > Fiber > Multi-core Fiber. Each tier multiplies bandwidth."},
}

## Cable tiers: multiplier on switch bandwidth.
const CABLES := [
	{"name": "Cat5", "mult": 1.0},
	{"name": "Cat6", "mult": 2.2},
	{"name": "Fiber", "mult": 5.0},
	{"name": "Multi-core Fiber", "mult": 11.0},
]

# ---------------------------------------------------------------------------
# COOLING
# ---------------------------------------------------------------------------
const COOLING := {
	"ac": {"name": "AC Unit", "cost": 600.0, "growth": 1.30, "max": 26, "time": 7.0, "unlock": 1, "cap": 130.0,
		"desc": "Basic cooling. 130 W of heat removal per level."},
	"airflow": {"name": "Hot/Cold Aisle", "cost": 2100.0, "growth": 1.34, "max": 16, "time": 14.0, "unlock": 3, "cap": 320.0,
		"desc": "Airflow layout. Adds big cooling and reduces heat gain."},
	"liquid": {"name": "Liquid Cooling", "cost": 9500.0, "growth": 1.36, "max": 12, "time": 26.0, "unlock": 6, "cap": 1500.0,
		"desc": "Direct-to-chip loops. Handles GPU racks without throttling."},
	"quantum": {"name": "Quantum Cooling", "cost": 52000.0, "growth": 1.40, "max": 8, "time": 45.0, "unlock": 13, "cap": 6000.0,
		"desc": "Research-grade cooling. Near-zero heat penalty."},
}

# ---------------------------------------------------------------------------
# POWER
# ---------------------------------------------------------------------------
const POWER := {
	"grid": {"name": "Grid Contract", "cost": 850.0, "growth": 1.30, "max": 25, "time": 9.0, "unlock": 1, "kw": 14.0,
		"desc": "Cheap capacity, but the price moves and the grid can go down."},
	"solar": {"name": "Solar Array", "cost": 3200.0, "growth": 1.32, "max": 20, "time": 18.0, "unlock": 3, "kw": 10.0,
		"desc": "Free power in daylight and a big eco score bonus."},
	"gen": {"name": "Diesel Generator", "cost": 4200.0, "growth": 1.33, "max": 12, "time": 22.0, "unlock": 4, "kw": 26.0,
		"desc": "Backup power. Needs fuel, costs money, hurts eco score."},
	"battery": {"name": "Battery Bank", "cost": 2700.0, "growth": 1.33, "max": 16, "time": 16.0, "unlock": 3, "kwh": 45.0,
		"desc": "Stores energy for blackouts and price spikes."},
}

# ---------------------------------------------------------------------------
# COMPANY BUILDINGS (permanent bonuses)
# ---------------------------------------------------------------------------
const BUILDINGS := {
	"office": {"name": "Office", "cost": 6000.0, "growth": 1.55, "max": 10, "time": 30.0, "unlock": 2,
		"desc": "+4% contract income per level."},
	"training": {"name": "Training Center", "cost": 7500.0, "growth": 1.55, "max": 10, "time": 30.0, "unlock": 4,
		"desc": "+12% staff training speed and +2 staff morale per level."},
	"rd": {"name": "R&D Lab", "cost": 9000.0, "growth": 1.55, "max": 10, "time": 35.0, "unlock": 5,
		"desc": "+10% research points and -5% research time per level."},
	"soc": {"name": "Security Ops Center", "cost": 8500.0, "growth": 1.55, "max": 10, "time": 35.0, "unlock": 6,
		"desc": "+8 security score and earlier attack warnings per level."},
}

# ---------------------------------------------------------------------------
# STAFF
# ---------------------------------------------------------------------------
const STAFF := {
	"network_engineer": {"name": "Network Engineer", "salary": 340.0, "unlock": 2,
		"desc": "Lower latency, faster hardware repairs and faster builds."},
	"security_manager": {"name": "Security Manager", "salary": 380.0, "unlock": 3,
		"desc": "Blocks attacks and auto-runs defence minigames."},
	"support_team": {"name": "Support Team", "salary": 260.0, "unlock": 4,
		"desc": "Answers client tickets automatically."},
	"power_manager": {"name": "Power Manager", "salary": 330.0, "unlock": 5,
		"desc": "Cuts energy cost and keeps batteries charged."},
	"finance_manager": {"name": "Finance Manager", "salary": 420.0, "unlock": 6,
		"desc": "Boosts income, lowers loan interest."},
	"legal_counsel": {"name": "Legal Counsel", "salary": 450.0, "unlock": 7,
		"desc": "Lowers privacy fines and audit risk."},
	"ceo": {"name": "CEO", "salary": 700.0, "unlock": 10,
		"desc": "Small bonus to every department. Burns out fast at max salary."},
}

# ---------------------------------------------------------------------------
# LOCATIONS
# latency: base ms to client regions. energy: electricity price factor.
# tax: share of income. risk: disaster chance factor. law: privacy regime.
# ---------------------------------------------------------------------------
const LOCATIONS := {
	"pakistan": {"name": "Pakistan", "unlock": 1, "cost": 0.0, "latency": 28, "energy": 0.8, "tax": 0.05, "risk": 1.25,
		"law": "PECA data rules", "x": 0.62, "y": 0.44},
	"uae": {"name": "UAE", "unlock": 5, "cost": 55000.0, "latency": 55, "energy": 1.0, "tax": 0.02, "risk": 0.75,
		"law": "UAE PDPL", "x": 0.58, "y": 0.47},
	"germany": {"name": "Germany", "unlock": 8, "cost": 190000.0, "latency": 92, "energy": 1.65, "tax": 0.32, "risk": 0.6,
		"law": "GDPR", "x": 0.5, "y": 0.32},
	"singapore": {"name": "Singapore", "unlock": 11, "cost": 420000.0, "latency": 120, "energy": 1.35, "tax": 0.17, "risk": 0.7,
		"law": "PDPA", "x": 0.75, "y": 0.58},
	"usa": {"name": "USA", "unlock": 14, "cost": 950000.0, "latency": 160, "energy": 1.15, "tax": 0.28, "risk": 0.9,
		"law": "CCPA", "x": 0.18, "y": 0.36},
}

const LOCATION_ORDER := ["pakistan", "uae", "germany", "singapore", "usa"]

# ---------------------------------------------------------------------------
# CLIENT TYPES
# demand values are per contract "scale" unit. pay is per hour per scale.
# ---------------------------------------------------------------------------
const CLIENTS := {
	"website": {"name": "Website Hosting", "bw": 90.0, "storage": 3.0, "ram": 20.0, "compute": 6.0, "gpu": 0.0,
		"latency": 140, "uptime": 97.5, "security": 5.0, "pay": 3600.0, "hours": 6.0, "unlock": 1, "risk": 1.0,
		"color": "#4dd6ff", "icon": "web"},
	"enterprise": {"name": "Enterprise IT", "bw": 140.0, "storage": 5.0, "ram": 30.0, "compute": 10.0, "gpu": 0.0,
		"latency": 100, "uptime": 98.5, "security": 18.0, "pay": 6200.0, "hours": 8.0, "unlock": 3, "risk": 1.1,
		"color": "#8dff6a", "icon": "office"},
	"game": {"name": "Game Servers", "bw": 210.0, "storage": 8.0, "ram": 55.0, "compute": 16.0, "gpu": 0.0,
		"latency": 48, "uptime": 99.0, "security": 12.0, "pay": 8200.0, "hours": 5.0, "unlock": 2, "risk": 1.3,
		"color": "#b98cff", "icon": "game"},
	"stream": {"name": "Streaming CDN", "bw": 520.0, "storage": 20.0, "ram": 40.0, "compute": 12.0, "gpu": 0.0,
		"latency": 90, "uptime": 98.8, "security": 20.0, "pay": 13500.0, "hours": 7.0, "unlock": 4, "risk": 1.2,
		"color": "#ff8fb1", "icon": "play"},
	"ai": {"name": "AI Training", "bw": 260.0, "storage": 34.0, "ram": 90.0, "compute": 22.0, "gpu": 3.0,
		"latency": 110, "uptime": 98.0, "security": 30.0, "pay": 18000.0, "hours": 9.0, "unlock": 6, "risk": 1.4,
		"color": "#2ce8f5", "icon": "ai"},
	"bank": {"name": "Bank / Enterprise", "bw": 300.0, "storage": 26.0, "ram": 70.0, "compute": 20.0, "gpu": 1.0,
		"latency": 75, "uptime": 99.99, "security": 60.0, "pay": 22000.0, "hours": 10.0, "unlock": 8, "risk": 1.6,
		"color": "#ffd166", "icon": "bank"},
}

const CLIENT_ORDER := ["website", "enterprise", "game", "stream", "ai", "bank"]

const CLIENT_NAMES := [
	"Nomad Games", "FinNova Bank", "StreamHaus", "PixelForge", "Vertex AI Labs", "BlueCart",
	"Orbit Telecom", "Nimbus Health", "Kite Studios", "QuantumLedger", "MediaPulse", "SaaSly",
	"Redline Esports", "Cargo42", "StarBank", "DeepMint", "CloudKit", "Voxel Media",
]

# ---------------------------------------------------------------------------
# RESEARCH TREE
# effects: compute, gpu, bandwidth, cooling, security, income, green, repair,
#          ai, offline, uptime, rp
# ---------------------------------------------------------------------------
const RESEARCH := {
	"cpu_arch": {"name": "CPU Architecture", "branch": "Compute", "rp": 12.0, "time": 45.0, "unlock": 2,
		"effect": {"compute": 0.15}, "desc": "+15% compute from CPU modules.", "req": []},
	"gpu_cluster": {"name": "GPU Clustering", "branch": "Compute", "rp": 35.0, "time": 90.0, "unlock": 3,
		"effect": {"gpu": 0.20}, "desc": "+20% compute from GPU modules.", "req": ["cpu_arch"]},
	"ddr5": {"name": "DDR5 Memory", "branch": "Compute", "rp": 28.0, "time": 70.0, "unlock": 4,
		"effect": {"ram": 0.25}, "desc": "+25% RAM per module.", "req": ["cpu_arch"]},
	"nvme": {"name": "NVMe Arrays", "branch": "Compute", "rp": 40.0, "time": 85.0, "unlock": 5,
		"effect": {"storage": 0.30}, "desc": "+30% storage per array.", "req": ["ddr5"]},
	"silicon_photonics": {"name": "Silicon Photonics", "branch": "Compute", "rp": 160.0, "time": 200.0, "unlock": 12,
		"effect": {"compute": 0.40, "bandwidth": 0.25}, "desc": "+40% compute, +25% bandwidth.", "req": ["gpu_cluster"]},
	"smart_airflow": {"name": "Smart Airflow", "branch": "Cooling", "rp": 18.0, "time": 55.0, "unlock": 3,
		"effect": {"cooling": 0.15}, "desc": "+15% cooling capacity.", "req": []},
	"liquid_loop": {"name": "Liquid Loop Design", "branch": "Cooling", "rp": 55.0, "time": 120.0, "unlock": 6,
		"effect": {"cooling": 0.25}, "desc": "+25% cooling and less heat damage.", "req": ["smart_airflow"]},
	"immersion": {"name": "Immersion Cooling", "branch": "Cooling", "rp": 110.0, "time": 170.0, "unlock": 9,
		"effect": {"cooling": 0.35}, "desc": "+35% cooling capacity.", "req": ["liquid_loop"]},
	"quantum_cooling": {"name": "Quantum Cooling", "branch": "Cooling", "rp": 300.0, "time": 300.0, "unlock": 13,
		"effect": {"cooling": 0.60, "green": 10.0}, "desc": "+60% cooling. Unlocks quantum coolers.", "req": ["immersion"]},
	"fiber_upgrade": {"name": "Fiber Upgrade", "branch": "Network", "rp": 20.0, "time": 60.0, "unlock": 3,
		"effect": {"bandwidth": 0.15, "latency": 3.0}, "desc": "+15% bandwidth, -3 ms latency.", "req": []},
	"edge_5g": {"name": "5G Edge Nodes", "branch": "Network", "rp": 65.0, "time": 130.0, "unlock": 7,
		"effect": {"bandwidth": 0.20, "latency": 6.0}, "desc": "+20% bandwidth, -6 ms latency.", "req": ["fiber_upgrade"]},
	"tera_switch": {"name": "Tera-scale Switch", "branch": "Network", "rp": 120.0, "time": 190.0, "unlock": 10,
		"effect": {"bandwidth": 0.30}, "desc": "+30% bandwidth from switches.", "req": ["edge_5g"]},
	"multi_path": {"name": "Multi-path Routing", "branch": "Network", "rp": 90.0, "time": 150.0, "unlock": 8,
		"effect": {"uptime": 0.5, "latency": 4.0}, "desc": "ISP outages hurt 50% less.", "req": ["fiber_upgrade"]},
	"ai_firewall": {"name": "AI Firewall", "branch": "Security", "rp": 25.0, "time": 65.0, "unlock": 4,
		"effect": {"security": 12.0}, "desc": "+12 security score.", "req": []},
	"ids": {"name": "Intrusion Detection", "branch": "Security", "rp": 50.0, "time": 115.0, "unlock": 6,
		"effect": {"security": 18.0}, "desc": "+18 security score, earlier warnings.", "req": ["ai_firewall"]},
	"zero_trust": {"name": "Zero Trust", "branch": "Security", "rp": 100.0, "time": 175.0, "unlock": 9,
		"effect": {"security": 26.0}, "desc": "+26 security score.", "req": ["ids"]},
	"honeypot": {"name": "Honeypot Network", "branch": "Security", "rp": 150.0, "time": 210.0, "unlock": 11,
		"effect": {"security": 35.0}, "desc": "+35 security and attack damage -20%.", "req": ["zero_trust"]},
	"ai_framework": {"name": "AI Framework", "branch": "AI", "rp": 80.0, "time": 160.0, "unlock": 9,
		"effect": {"ai": 0.15}, "desc": "+15% AI model income.", "req": []},
	"gpu_optimizer": {"name": "GPU Optimizer", "branch": "AI", "rp": 130.0, "time": 200.0, "unlock": 11,
		"effect": {"ai": 0.25, "gpu": 0.10}, "desc": "+25% AI income, +10% GPU compute.", "req": ["ai_framework"]},
	"model_distill": {"name": "Model Distillation", "branch": "AI", "rp": 210.0, "time": 260.0, "unlock": 13,
		"effect": {"ai": 0.35}, "desc": "+35% AI income and faster training.", "req": ["gpu_optimizer"]},
	"ai_chips": {"name": "Custom AI Chips", "branch": "AI", "rp": 340.0, "time": 330.0, "unlock": 15,
		"effect": {"ai": 0.50, "compute": 0.20}, "desc": "+50% AI income, +20% compute.", "req": ["model_distill"]},
	"solar_efficiency": {"name": "Solar Efficiency", "branch": "Green", "rp": 30.0, "time": 80.0, "unlock": 4,
		"effect": {"solar": 0.30, "green": 6.0}, "desc": "+30% solar output.", "req": []},
	"heat_reuse": {"name": "Waste Heat Reuse", "branch": "Green", "rp": 70.0, "time": 140.0, "unlock": 7,
		"effect": {"green": 12.0, "cooling": 0.10}, "desc": "+12 eco score, +10% cooling.", "req": ["solar_efficiency"]},
	"eco_firmware": {"name": "Eco Firmware", "branch": "Green", "rp": 95.0, "time": 160.0, "unlock": 8,
		"effect": {"green": 9.0, "power": 0.12}, "desc": "-12% power draw, +9 eco score.", "req": ["solar_efficiency"]},
	"offline_ops": {"name": "Remote Operations", "branch": "Business", "rp": 45.0, "time": 100.0, "unlock": 5,
		"effect": {"offline": 4.0}, "desc": "+4 hours of offline earnings cap.", "req": []},
	"sla_boost": {"name": "SLA Automation", "branch": "Business", "rp": 75.0, "time": 140.0, "unlock": 7,
		"effect": {"reputation": 0.25}, "desc": "Reputation recovers 25% faster.", "req": ["offline_ops"]},
	"marketing": {"name": "Growth Marketing", "branch": "Business", "rp": 60.0, "time": 120.0, "unlock": 6,
		"effect": {"income": 0.12}, "desc": "+12% contract income and better offers.", "req": ["offline_ops"]},
	"rp_automation": {"name": "Research Automation", "branch": "Business", "rp": 140.0, "time": 220.0, "unlock": 11,
		"effect": {"rp": 0.30}, "desc": "+30% research point gain.", "req": ["marketing"]},
}

const RESEARCH_BRANCHES := ["Compute", "Cooling", "Network", "Security", "AI", "Green", "Business"]

# ---------------------------------------------------------------------------
# EVENTS
# defense: "security", "cooling", "power", "maintenance", "legal"
# ---------------------------------------------------------------------------
const EVENTS := {
	"ddos": {"name": "DDoS Attack", "kind": "attack", "defense": "security", "weight": 10, "min_level": 2,
		"warn": 8.0, "desc": "A botnet floods your network. Bandwidth drops.", "minigame": true},
	"ransomware": {"name": "Ransomware", "kind": "attack", "defense": "security", "weight": 7, "min_level": 3,
		"warn": 6.0, "desc": "Files are encrypted. You must pay or restore from backup.", "minigame": true},
	"breach": {"name": "Data Breach", "kind": "attack", "defense": "security", "weight": 5, "min_level": 5,
		"warn": 5.0, "desc": "Client data leaks. Fines and reputation loss follow.", "minigame": true},
	"malware": {"name": "Malware", "kind": "attack", "defense": "security", "weight": 8, "min_level": 2,
		"warn": 6.0, "desc": "Crypto miner installed. Compute drops until cleaned.", "minigame": true},
	"hardware_failure": {"name": "Hardware Failure", "kind": "failure", "defense": "maintenance", "weight": 9, "min_level": 1,
		"warn": 0.0, "desc": "A worn rack fails. Repair it with spare parts.", "minigame": false},
	"overheat": {"name": "Overheat Shutdown", "kind": "failure", "defense": "cooling", "weight": 9, "min_level": 2,
		"warn": 10.0, "desc": "Heat spikes past the limit. Cooling must hold.", "minigame": false},
	"fire": {"name": "Fire Alarm", "kind": "disaster", "defense": "cooling", "weight": 4, "min_level": 4,
		"warn": 12.0, "desc": "A PSU catches fire. Damage unless suppression is ready.", "minigame": false},
	"flood": {"name": "Flood", "kind": "disaster", "defense": "maintenance", "weight": 3, "min_level": 6,
		"warn": 20.0, "desc": "Water in the hall. Location risk makes it worse.", "minigame": false},
	"surge": {"name": "Power Surge", "kind": "power", "defense": "power", "weight": 7, "min_level": 3,
		"warn": 4.0, "desc": "A spike burns hardware. Batteries and protection help.", "minigame": false},
	"isp_outage": {"name": "ISP Outage", "kind": "network", "defense": "security", "weight": 8, "min_level": 2,
		"warn": 3.0, "desc": "Your uplink drops. Multi-path routing softens it.", "minigame": false},
	"audit": {"name": "Government Audit", "kind": "legal", "defense": "legal", "weight": 5, "min_level": 7,
		"warn": 25.0, "desc": "Privacy regulators inspect your data handling.", "minigame": false},
	"lawsuit": {"name": "Client Lawsuit", "kind": "legal", "defense": "legal", "weight": 4, "min_level": 8,
		"warn": 15.0, "desc": "An SLA breach ends in court. Legal counsel lowers the fine.", "minigame": false},
}

const EVENT_KEYS := ["ddos", "ransomware", "breach", "malware", "hardware_failure", "overheat", "fire",
	"flood", "surge", "isp_outage", "audit", "lawsuit"]

# ---------------------------------------------------------------------------
# MARKET NEWS
# ---------------------------------------------------------------------------
const MARKET := {
	"crypto_boom": {"name": "Crypto Boom", "text": "GPU demand is up. GPU prices and AI contract pay rise.",
		"gpu_price": 1.35, "pay": 1.15, "energy": 1.0, "ai": 1.1, "dur": 150.0},
	"chip_shortage": {"name": "Chip Shortage", "text": "Chip shortage: hardware costs +30% and build times +25%.",
		"gpu_price": 1.0, "hw_price": 1.3, "build": 1.25, "dur": 180.0},
	"ai_hype": {"name": "AI Hype Wave", "text": "AI hype wave: more AI clients and higher AI pay.",
		"pay": 1.1, "ai_offers": 2.0, "ai": 1.4, "dur": 160.0},
	"recession": {"name": "Recession", "text": "Recession: contract pay -20% and clients churn faster.",
		"pay": 0.8, "churn": 1.6, "dur": 200.0},
	"energy_spike": {"name": "Energy Price Spike", "text": "Energy prices doubled. Batteries and solar pay off.",
		"energy": 2.0, "dur": 140.0},
	"boom": {"name": "Tech Boom", "text": "Tech boom: contract pay +15% and reputation gains up.",
		"pay": 1.15, "rep": 1.2, "dur": 130.0},
}

# ---------------------------------------------------------------------------
# LIMITED-TIME EVENTS CALENDAR (repeat on a cycle of 30 real minutes)
# ---------------------------------------------------------------------------
const CALENDAR := [
	{"id": "holiday", "name": "Holiday Traffic", "text": "Traffic spike: streaming pay +40%.",
		"cycle": 0, "pay_type": "stream", "pay": 1.4, "dur": 420.0, "reward": 2500.0},
	{"id": "launch", "name": "Product Launch", "text": "Game launch: game servers pay +35%.",
		"cycle": 1, "pay_type": "game", "pay": 1.35, "dur": 480.0, "reward": 4000.0},
	{"id": "hackweek", "name": "Hack Week", "text": "Hack week: attacks +80%, bounty rewards doubled.",
		"cycle": 2, "pay_type": "", "pay": 1.0, "attack": 1.8, "dur": 600.0, "reward": 6000.0},
]

# ---------------------------------------------------------------------------
# ACHIEVEMENTS (checked by progression.gd)
# ---------------------------------------------------------------------------
const ACHIEVEMENTS := [
	{"id": "first_contract", "name": "First Client", "desc": "Sign your first hosting contract.", "reward": 1500.0},
	{"id": "ten_racks", "name": "Rack City", "desc": "Own 10 server racks.", "reward": 5000.0},
	{"id": "millionaire", "name": "Millionaire", "desc": "Hold $1,000,000.", "reward": 25000.0},
	{"id": "uptime_king", "name": "Five Nines", "desc": "Reach 99.99% uptime score.", "reward": 12000.0},
	{"id": "ai_launch", "name": "Model Deployed", "desc": "Deploy your own AI model.", "reward": 15000.0},
	{"id": "first_patch", "name": "Bug Hunter", "desc": "Patch your first vulnerability.", "reward": 3000.0},
	{"id": "green_hero", "name": "Green Machine", "desc": "Reach an eco score of 80.", "reward": 9000.0},
	{"id": "no_fires", "name": "Cool Operator", "desc": "Keep temperature under 60C for 10 minutes.", "reward": 6000.0},
	{"id": "three_locations", "name": "Global Reach", "desc": "Own 3 locations.", "reward": 30000.0},
	{"id": "ten_contracts", "name": "Portfolio", "desc": "Complete 10 contracts.", "reward": 8000.0},
	{"id": "rival_beaten", "name": "Market Leader", "desc": "Reach #1 on the rival leaderboard.", "reward": 20000.0},
	{"id": "prestige", "name": "Tier 2", "desc": "Prestige into a Tier 2 company.", "reward": 50000.0},
	{"id": "warehouse", "name": "Logistics Pro", "desc": "Receive 10 warehouse orders.", "reward": 4000.0},
	{"id": "tickets_50", "name": "Customer Love", "desc": "Resolve 50 support tickets.", "reward": 7000.0},
	{"id": "challenge_win", "name": "Challenge Accepted", "desc": "Complete any challenge.", "reward": 10000.0},
	{"id": "photo", "name": "Data Center Tour", "desc": "Take a photo in photo mode.", "reward": 2000.0},
	{"id": "insurance", "name": "Covered", "desc": "Buy insurance.", "reward": 3000.0},
	{"id": "quarter_billion", "name": "Quarter Billion", "desc": "Hold $250,000,000.", "reward": 100000.0},
	{"id": "full_research", "name": "Innovator", "desc": "Finish 10 research projects.", "reward": 25000.0},
	{"id": "merge", "name": "Acquisition", "desc": "Buy out a rival company.", "reward": 40000.0},
]

# ---------------------------------------------------------------------------
# DAILY MISSIONS
# ---------------------------------------------------------------------------
const MISSIONS := [
	{"id": "earn", "text": "Earn ${target} from contracts", "target": 20000.0, "reward": 3000.0},
	{"id": "tickets", "text": "Resolve {target} support tickets", "target": 3.0, "reward": 2500.0},
	{"id": "upgrades", "text": "Buy {target} hardware upgrades", "target": 4.0, "reward": 4000.0},
	{"id": "patches", "text": "Patch {target} vulnerabilities", "target": 1.0, "reward": 3500.0},
	{"id": "power", "text": "Keep power stable for {target} minutes", "target": 5.0, "reward": 3000.0},
]

# ---------------------------------------------------------------------------
# CHALLENGES
# ---------------------------------------------------------------------------
const CHALLENGES := [
	{"id": "hackwave", "name": "Survive the Hack Wave", "desc": "Reach $60,000 while attacks hit 3x as often.",
		"goal": "money", "target": 60000.0, "time": 900.0, "reward": 25000.0, "mods": {"attack": 3.0}},
	{"id": "blackout", "name": "No-Blackout Week", "desc": "Reach $100,000 without a single blackout.",
		"goal": "money", "target": 100000.0, "time": 1200.0, "reward": 40000.0, "mods": {"blackout": 2.0}},
	{"id": "airspeed", "name": "AI Sprint", "desc": "Deploy an AI model in 10 minutes.",
		"goal": "ai", "target": 1.0, "time": 600.0, "reward": 30000.0, "mods": {"ai_unlock": true}},
	{"id": "lean", "name": "Lean Uptime", "desc": "Reach 99.9% uptime with starting money only.",
		"goal": "uptime", "target": 99.9, "time": 900.0, "reward": 35000.0, "mods": {"start_money": 8000.0}},
]

# ---------------------------------------------------------------------------
# BLUEPRINTS / COSMETICS
# ---------------------------------------------------------------------------
const BLUEPRINTS := [
	{"id": "rack_cyan", "name": "Cyan Rack", "kind": "rack", "value": "#2ce8f5", "cost": "start"},
	{"id": "rack_lime", "name": "Lime Rack", "kind": "rack", "value": "#8dff6a", "cost": "ach:green_hero"},
	{"id": "rack_violet", "name": "Violet Rack", "kind": "rack", "value": "#b98cff", "cost": "ach:ai_launch"},
	{"id": "rack_gold", "name": "Gold Rack", "kind": "rack", "value": "#ffd166", "cost": "ach:millionaire"},
	{"id": "rack_red", "name": "Crimson Rack", "kind": "rack", "value": "#ff5c7a", "cost": "prestige"},
	{"id": "ui_neon", "name": "Neon Blue UI", "kind": "ui", "value": "#2ce8f5", "cost": "start"},
	{"id": "ui_lime", "name": "Matrix UI", "kind": "ui", "value": "#8dff6a", "cost": "ach:full_research"},
	{"id": "ui_violet", "name": "Synth UI", "kind": "ui", "value": "#b98cff", "cost": "ach:prestige"},
	{"id": "led_pulse", "name": "Pulse LEDs", "kind": "led", "value": "pulse", "cost": "ach:ten_racks"},
	{"id": "led_chase", "name": "Chase LEDs", "kind": "led", "value": "chase", "cost": "event:holiday"},
]

# ---------------------------------------------------------------------------
# TUTORIALS - one focused card per feature, shown when it first unlocks.
# target: UI node name to highlight (optional).
# ---------------------------------------------------------------------------
const TUTORIALS := [
	{"id": "intro", "title": "Welcome, Founder", "target": "NavCenter",
		"text": "You run a small data center in Pakistan. Tap the hall to inspect racks, and use the bottom tabs to build, sign clients and grow."},
	{"id": "hardware", "title": "Build Hardware", "target": "NavShop",
		"text": "Open Shop and buy racks, CPUs, RAM and storage. Every buy changes the 3D hall. Upgrades finish after a build timer."},
	{"id": "cooling", "title": "Cooling", "target": "NavShop",
		"text": "Servers make heat. Hot racks throttle and then shut down. Add AC units and watch the temperature in the top bar."},
	{"id": "power", "title": "Power", "target": "TopPower",
		"text": "Your grid contract is limited. Add solar, generators and batteries before demand passes supply. Empty batteries mean downtime."},
	{"id": "contracts", "title": "Sign Contracts", "target": "NavContracts",
		"text": "Clients pay per hour, but they require bandwidth, storage, latency and uptime. Miss the SLA and you pay fines."},
	{"id": "stats", "title": "Live Dashboard", "target": "NavStats",
		"text": "The dashboard shows the real numbers from your hardware: speed, ping, load, heat and uptime."},
	{"id": "staff", "title": "Hire Staff", "target": "NavStaff",
		"text": "Staff automate work. Use the salary slider: low pay kills morale, max pay burns people out."},
	{"id": "research", "title": "Research", "target": "NavResearch",
		"text": "Earn research points from uptime and contracts. Spend them on permanent upgrades."},
	{"id": "rivals", "title": "Rivals", "target": "NavMore",
		"text": "Rival companies fight for your clients. Keep uptime high and prices fair, or clients switch."},
	{"id": "warehouse", "title": "Warehouse", "target": "NavMore",
		"text": "Order spare parts before you need them. Shipping takes time and can be delayed. No parts means long downtime."},
	{"id": "events", "title": "Events", "target": "NavMore",
		"text": "The event calendar shows limited-time events. Special contracts and rewards appear there."},
	{"id": "prestige", "title": "Prestige", "target": "NavMore",
		"text": "At level 25 you can reset into Tier 2 for a permanent income multiplier. Research milestones and cosmetics stay."},
	{"id": "insurance", "title": "Insurance & Loans", "target": "NavMore",
		"text": "Insurance cuts disaster losses. Loans give fast cash but interest and missed payments hurt your credit."},
	{"id": "security", "title": "Security", "target": "NavMore",
		"text": "Firewalls, security staff and research stop attacks. During an attack you can tap to block the damage."},
	{"id": "bounty", "title": "Bug Bounty", "target": "NavMore",
		"text": "Pay ethical hackers to find holes before attackers do. Patch the holes for a smaller, safer bill."},
	{"id": "legal", "title": "Privacy & Legal", "target": "NavMore",
		"text": "Each location has privacy law. Keep compliance paid and hire legal counsel, or audits cost you."},
	{"id": "maintenance", "title": "Maintenance", "target": "NavMore",
		"text": "Hardware wears out. Watch condition % and run preventive maintenance with spare parts."},
	{"id": "market", "title": "Market News", "target": "Ticker",
		"text": "Market events change prices and demand. Read the ticker and prepare."},
	{"id": "ai", "title": "Your Own AI", "target": "NavMore",
		"text": "With GPU racks, cooling and storage you can train your own model and sell API access."},
	{"id": "tickets", "title": "Support Tickets", "target": "NavMore",
		"text": "Clients open tickets. Answer fast to raise satisfaction and unlock renewals."},
	{"id": "green", "title": "Eco Score", "target": "TopGreen",
		"text": "Solar, liquid cooling and efficient hardware raise your eco score. High scores unlock subsidies."},
	{"id": "buildings", "title": "Company Buildings", "target": "NavMore",
		"text": "Office, Training Center, R&D Lab and SOC give permanent bonuses to the whole company."},
	{"id": "locations", "title": "New Locations", "target": "NavMore",
		"text": "New locations unlock at higher levels. Each has its own power price, taxes and disaster risk."},
	{"id": "ma", "title": "Mergers", "target": "NavMore",
		"text": "Buy a rival to absorb their clients, or sell the company late-game for a huge payout."},
	{"id": "challenges", "title": "Challenges", "target": "NavMore",
		"text": "Try challenge runs and sandbox mode. Challenges pay big rewards."},
	{"id": "photo", "title": "Photo Mode", "target": "NavMore",
		"text": "Hide the UI, move the camera, add a filter and save a screenshot to your gallery."},
]

const LANG := {
	"en": {"center": "Data Center", "contracts": "Contracts", "shop": "Shop", "staff": "Staff",
		"research": "Research", "stats": "Stats", "more": "More", "close": "Close", "buy": "Buy",
		"upgrade": "Upgrade", "level": "Level", "back": "Back", "ok": "OK"},
	"ur": {"center": "ڈیٹا سینٹر", "contracts": "معاہدے", "shop": "دکان", "staff": "عملہ",
		"research": "تحقیق", "stats": "اعداد و شمار", "more": "مزید", "close": "بند", "buy": "خریدیں",
		"upgrade": "اپ گریڈ", "level": "لیول", "back": "واپس", "ok": "ٹھیک"},
	"es": {"center": "Centro de Datos", "contracts": "Contratos", "shop": "Tienda", "staff": "Personal",
		"research": "Investigación", "stats": "Estadísticas", "more": "Más", "close": "Cerrar", "buy": "Comprar",
		"upgrade": "Mejorar", "level": "Nivel", "back": "Atrás", "ok": "OK"},
}

# ---------------------------------------------------------------------------
# HELPERS
# ---------------------------------------------------------------------------

## Price of the next level for a hardware/cooling/power/building key.
func cost(table: Dictionary, key: String, level: int) -> float:
	var row: Dictionary = table.get(key, {})
	if row.is_empty():
		return 0.0
	var base: float = row["cost"] * pow(row["growth"], max(0, level - 1))
	var mod: float = 1.0
	if table == HW or table == COOLING or table == POWER:
		mod = Game.market_mod("hw_price", 1.0)
		# Chip shortage raises the price of compute parts harder.
		if key in ["cpu", "gpu", "ram"]:
			mod *= Game.market_mod("gpu_price", 1.0)
	return floor(base * mod)

func build_time(table: Dictionary, key: String, level: int) -> float:
	var row: Dictionary = table.get(key, {})
	if row.is_empty():
		return 0.0
	var t: float = row["time"] * (1.0 + (level - 1) * 0.14)
	return t * Game.market_mod("build", 1.0)

func cable_name(tier: int) -> String:
	return CABLES[clamp(tier, 1, 4) - 1]["name"]

func cable_mult(tier: int) -> float:
	return CABLES[clamp(tier, 1, 4) - 1]["mult"]

func hw_name(key: String) -> String:
	if HW.has(key):
		return HW[key]["name"]
	return key

func loc_name(id: String) -> String:
	return LOCATIONS[id]["name"] if LOCATIONS.has(id) else id

func fmt_money(v: float) -> String:
	var neg: bool = v < 0.0
	v = absf(v)
	var out: String
	if v >= 1e9:
		out = "%.2fB" % (v / 1e9)
	elif v >= 1e6:
		out = "%.2fM" % (v / 1e6)
	elif v >= 1e4:
		out = "%.1fK" % (v / 1e3)
	else:
		out = "%.0f" % v
	return ("-$" if neg else "$") + out

func fmt_num(v: float) -> String:
	if v >= 1e9:
		return "%.2fB" % (v / 1e9)
	if v >= 1e6:
		return "%.2fM" % (v / 1e6)
	if v >= 1e4:
		return "%.1fK" % (v / 1e3)
	return "%.0f" % v

func fmt_time(sec: float) -> String:
	sec = maxf(0.0, sec)
	var m := int(sec) / 60
	var s := int(sec) % 60
	if m >= 60:
		return "%dh %02dm" % [m / 60, m % 60]
	return "%d:%02d" % [m, s]

func client_ids_for_level(level: int) -> Array:
	var out: Array = []
	for id in CLIENT_ORDER:
		if level >= int(CLIENTS[id]["unlock"]):
			out.append(id)
	return out
