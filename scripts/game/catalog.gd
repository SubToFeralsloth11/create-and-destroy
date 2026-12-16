class_name Catalog
## Everything you can unlock. Prices are in Chaos.

# id, name, price, description, colour, kind-specific stats
const WEAPONS := [
	{"id": "hammer", "short": "HAMMER", "name": "Sledgehammer", "price": 0, "color": "c8a070", "desc": "Smash walls up close. Every journey starts with a swing.",
		"mode": "melee", "radius": 1.0, "cooldown": 0.32, "range": 3.2},
	{"id": "blaster", "short": "BLASTER", "name": "Pulse Blaster", "price": 300, "color": "4fb4ff", "desc": "Rapid energy bolts that pop small holes.",
		"mode": "bolt", "radius": 1.0, "cooldown": 0.16, "speed": 90.0},
	{"id": "shotgun", "short": "SCATTER", "name": "Scatter Cannon", "price": 2500, "color": "ef8a2e", "desc": "Eight explosive pellets. Shreds facades.",
		"mode": "scatter", "radius": 0.75, "cooldown": 0.7, "pellets": 8, "spread": 0.09},
	{"id": "grenade", "short": "GRENADE", "name": "Grenades", "price": 7500, "color": "5fa043", "desc": "Bouncy, sticky-fused and loud. Throw arc, 2 s fuse.",
		"mode": "throw", "radius": 2.6, "cooldown": 0.55, "speed": 22.0},
	{"id": "rocket", "short": "ROCKET", "name": "Rocket Launcher", "price": 20000, "color": "d83a34", "desc": "The classic. Big holes, bigger smiles.",
		"mode": "rocket", "radius": 3.3, "cooldown": 0.85, "speed": 55.0},
	{"id": "megahammer", "short": "M.HAMMER", "name": "Mega Hammer", "price": 30000, "color": "d9a830", "desc": "A hammer the size of a car. Every swing caves in a wall.",
		"mode": "melee", "radius": 3.0, "cooldown": 0.6, "range": 5.0},
	{"id": "flamethrower", "short": "FLAMER", "name": "Flamethrower", "price": 40000, "color": "ef8a2e", "desc": "Sets wood, trees and grass on fire. Fire spreads on its own!",
		"mode": "flame", "radius": 0.6, "cooldown": 0.05, "range": 22.0},
	{"id": "minigun", "short": "MINIGUN", "name": "Voxel Minigun", "price": 60000, "color": "f5cf3a", "desc": "18 rounds a second of pure erosion.",
		"mode": "hitscan", "radius": 0.7, "cooldown": 0.055, "range": 220.0, "spread": 0.018},
	{"id": "acid", "short": "ACID", "name": "Acid Launcher", "price": 70000, "color": "5cff7a", "desc": "Glowing globs that eat straight down through floors.",
		"mode": "acid", "radius": 1.1, "cooldown": 0.45, "speed": 30.0},
	{"id": "railgun", "short": "RAIL", "name": "Railgun", "price": 90000, "color": "9fe0c0", "desc": "A slug that pierces straight through whole buildings.",
		"mode": "rail", "radius": 1.1, "cooldown": 1.1, "range": 240.0},
	{"id": "c4", "short": "C4", "name": "Sticky C4", "price": 140000, "color": "8a4fd0", "desc": "Stick up to 10 charges, then right-click to blow them all.",
		"mode": "c4", "radius": 4.2, "cooldown": 0.3, "max": 10},
	{"id": "gravity", "short": "GRAVITY", "name": "Gravity Gun", "price": 160000, "color": "4fb4ff", "desc": "Grab cars, barrels and boats, then hurl them. LMB grab/throw, RMB drop.",
		"mode": "gravity", "radius": 2.6, "cooldown": 0.3, "range": 50.0},
	{"id": "cluster", "short": "CLUSTER", "name": "Cluster Bomb", "price": 220000, "color": "ef7fb0", "desc": "Bursts into ten bomblets that pepper a whole street.",
		"mode": "cluster", "radius": 2.0, "cooldown": 1.4, "speed": 26.0},
	{"id": "shock", "short": "SHOCK", "name": "Shockwave Gauntlet", "price": 260000, "color": "9fd4f0", "desc": "A cone of force that blasts everything in front of you away.",
		"mode": "shock", "radius": 1.4, "cooldown": 1.0},
	{"id": "laser", "short": "LASER", "name": "Laser Cannon", "price": 350000, "color": "ff3b5c", "desc": "A continuous beam that slices through anything.",
		"mode": "beam", "radius": 0.9, "cooldown": 0.04, "range": 260.0},
	{"id": "drill", "short": "DRILL", "name": "Tunnel Drill", "price": 550000, "color": "c49a6c", "desc": "Burrows straight through anything for 4 seconds, then blows.",
		"mode": "drill", "radius": 2.0, "cooldown": 3.0, "speed": 16.0},
	{"id": "swarm", "short": "SWARM", "name": "Missile Swarm", "price": 700000, "color": "ff3b5c", "desc": "Twelve homing missiles that curl onto your target.",
		"mode": "swarm", "radius": 1.8, "cooldown": 2.5},
	{"id": "blackhole", "short": "B.HOLE", "name": "Black Hole Gun", "price": 900000, "color": "2a1a40", "desc": "Fires a slow singularity that swallows the city.",
		"mode": "blackhole", "radius": 6.0, "cooldown": 6.0, "speed": 9.0},
	{"id": "wreckball", "short": "W.BALL", "name": "Wrecking Ball", "price": 1400000, "color": "5d646c", "desc": "A giant steel ball that bounces and rolls through the city.",
		"mode": "wreckball", "radius": 3.2, "cooldown": 4.0, "speed": 40.0},
	{"id": "airstrike", "short": "STRIKE", "name": "Airstrike", "price": 2000000, "color": "8d9096", "desc": "Mark a street. Jets carpet-bomb it.",
		"mode": "airstrike", "radius": 4.6, "cooldown": 7.0},
	{"id": "tornado", "short": "TORNADO", "name": "Tornado", "price": 3500000, "color": "b9a6e0", "desc": "Summons a twister that tears through everything in its path.",
		"mode": "tornado", "radius": 3.0, "cooldown": 14.0},
	{"id": "lightning", "short": "STORM", "name": "Thunder Storm", "price": 4200000, "color": "ffe03b", "desc": "Calls down a dozen lightning strikes around your target.",
		"mode": "lightning", "radius": 3.6, "cooldown": 10.0},
	{"id": "meteor", "short": "METEOR", "name": "Meteor Shower", "price": 5000000, "color": "c8693f", "desc": "Calls a storm of flaming rocks onto the target.",
		"mode": "meteor", "radius": 5.5, "cooldown": 9.0},
	{"id": "nuke", "short": "NUKE", "name": "Pocket Nuke", "price": 15000000, "color": "a5d63f", "desc": "Deletes a city block. Please stand back.",
		"mode": "nuke", "radius": 17.0, "cooldown": 22.0},
	{"id": "orbital", "short": "ORBITAL", "name": "Orbital Laser", "price": 40000000, "color": "3bb4ff", "desc": "A satellite burns a glowing column from the sky to bedrock.",
		"mode": "orbital", "radius": 7.0, "cooldown": 25.0},
]

const POWERS := [
	{"id": "superjump", "name": "Super Jump", "price": 1500, "color": "9fd4f0", "desc": "Jump three times higher and never take a hard landing. (passive)"},
	{"id": "dash", "name": "Rocket Dash", "price": 9000, "color": "4fb4ff", "desc": "Press Q to blast forward, smashing through thin walls."},
	{"id": "wingsuit", "name": "Wingsuit", "price": 20000, "color": "ef7fb0", "desc": "Hold Space while falling to glide across the city."},
	{"id": "slam", "name": "Ground Slam", "price": 30000, "color": "ef8a2e", "desc": "Press F in mid-air to slam down and crater the ground."},
	{"id": "jetpack", "name": "Jetpack", "price": 80000, "color": "f5cf3a", "desc": "Hold Space in the air to fly."},
	{"id": "bullet_time", "name": "Bullet Time", "price": 200000, "color": "b9a6e0", "desc": "Press Y to slow the world for 6 seconds. You stay fast."},
	{"id": "titan", "name": "Titan Mode", "price": 600000, "color": "d83a34", "desc": "Press G to grow 6x for 20 s and stomp the city flat."},
	{"id": "laser_eyes", "name": "Laser Eyes", "price": 1200000, "color": "ff3b5c", "desc": "Hold J to burn through anything you look at."},
]

const VEHICLES := [
	{"id": "car", "name": "Hatchback", "price": 0, "color": "3a72d8", "desc": "Spawn a car anywhere from the Create menu."},
	{"id": "sports", "name": "Sports Car", "price": 12000, "color": "d83a34", "desc": "Fast. Very fast. Great for ramming."},
	{"id": "monster", "name": "Monster Truck", "price": 45000, "color": "5fa043", "desc": "Huge wheels that crush whatever they roll over."},
	{"id": "heli", "name": "Helicopter", "price": 110000, "color": "f5cf3a", "desc": "Spawn a chopper with rocket pods."},
	{"id": "tank", "name": "Tank", "price": 250000, "color": "7d8a3a", "desc": "A tracked monster with a cannon. Click to fire."},
	{"id": "jet", "name": "Fighter Jet", "price": 750000, "color": "8d9096", "desc": "Spawn a jet with bombs, mid-air if you like."},
]

# upgrades: id, name, base price, growth, max level, description
const UPGRADES := [
	{"id": "radius", "name": "Bigger Booms", "price": 2000, "growth": 2.1, "max": 10, "color": "ef8a2e", "desc": "+12% blast radius per level."},
	{"id": "mult", "name": "Chaos Multiplier", "price": 3000, "growth": 2.3, "max": 15, "color": "f5cf3a", "desc": "+25% Chaos from everything per level."},
	{"id": "rate", "name": "Trigger Finger", "price": 2500, "growth": 2.0, "max": 8, "color": "4fb4ff", "desc": "+10% fire rate per level."},
	{"id": "combo", "name": "Combo Keeper", "price": 5000, "growth": 2.4, "max": 6, "color": "d65cff", "desc": "Combos last longer and climb higher."},
	{"id": "speed", "name": "Sneakers", "price": 1200, "growth": 1.9, "max": 6, "color": "5fa043", "desc": "+10% run speed per level."},
	{"id": "fragile", "name": "Cheap Concrete", "price": 15000, "growth": 2.6, "max": 5, "color": "b0aca4", "desc": "Buildings count as wrecked sooner (bigger bonuses, faster)."},
]

# rebirth star perks (bought with Stars)
const PERKS := [
	{"id": "star_mult", "name": "Star Power", "price": 1, "max": 50, "desc": "+20% Chaos forever per level."},
	{"id": "head_start", "name": "Head Start", "price": 1, "max": 10, "desc": "Start each life with 5,000 x level Chaos."},
	{"id": "keep_rocket", "name": "Keep the Rocket", "price": 3, "max": 1, "desc": "Rockets stay unlocked after rebirth."},
	{"id": "mega_radius", "name": "Mega Radius", "price": 2, "max": 10, "desc": "+8% blast radius forever per level."},
	{"id": "glass_cannon", "name": "Glass Cannon", "price": 2, "max": 5, "desc": "Glass is worth 3x more per level."},
	{"id": "golden", "name": "Golden Hammer", "price": 5, "max": 1, "desc": "A shiny gold hammer that hits twice as wide."},
]

const RANKS := [
	[0, "Litterbug"], [2000, "Vandal"], [15000, "Troublemaker"], [80000, "Wrecker"], [400000, "Demolisher"],
	[1500000, "Destroyer"], [6000000, "Kaiju"], [25000000, "Cataclysm"], [100000000, "Apocalypse"], [500000000, "Voxel God"],
]

const CHALLENGES := [
	{"id": "voxels", "text": "Destroy %s voxels", "base": 4000, "stat": "voxels"},
	{"id": "glass", "text": "Shatter %s glass voxels", "base": 600, "stat": "glass"},
	{"id": "buildings", "text": "Wreck %s buildings", "base": 2, "stat": "buildings"},
	{"id": "cars", "text": "Blow up %s vehicles", "base": 6, "stat": "cars"},
	{"id": "people", "text": "Send %s people flying", "base": 12, "stat": "people"},
	{"id": "combo", "text": "Reach a x%s combo", "base": 15, "stat": "combo"},
	{"id": "planes", "text": "Crash %s aircraft", "base": 1, "stat": "planes"},
	{"id": "airtime", "text": "Earn %s Chaos in one combo", "base": 5000, "stat": "combo_chaos"},
]

static func find(id: String) -> Dictionary:
	for list in [WEAPONS, POWERS, VEHICLES, UPGRADES, PERKS]:
		for it in list:
			if it.id == id:
				return it
	return {}

static func weapon(id: String) -> Dictionary:
	for w in WEAPONS:
		if w.id == id:
			return w
	return WEAPONS[0]

static func upgrade_price(u: Dictionary, lvl: int) -> float:
	return roundf(u.price * pow(u.growth, lvl))

static func rank(lifetime: float) -> Array:
	## [index, name, next_threshold]
	var idx := 0
	for i in RANKS.size():
		if lifetime >= RANKS[i][0]:
			idx = i
	var nxt: float = RANKS[idx + 1][0] if idx + 1 < RANKS.size() else -1.0
	return [idx, RANKS[idx][1], nxt]

static func rebirth_need(rebirths: int) -> float:
	return 1000000.0 * pow(3.0, rebirths)

static func rebirth_stars(run_chaos: float, rebirths: int) -> int:
	var need := rebirth_need(rebirths)
	if run_chaos < need:
		return 0
	return 3 + int(floor(sqrt(run_chaos / need) * 3.0)) + rebirths

static func fmt(v: float) -> String:
	## 1234 -> "1,234", 1.2M -> "1.2M"
	var a := absf(v)
	if a >= 1e12: return "%.2fT" % (v / 1e12)
	if a >= 1e9: return "%.2fB" % (v / 1e9)
	if a >= 1e6: return "%.2fM" % (v / 1e6)
	var s := str(int(v))
	var out := ""
	var n := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		n += 1
		if n % 3 == 0 and i > 0 and s[i - 1] != "-":
			out = "," + out
	return out
