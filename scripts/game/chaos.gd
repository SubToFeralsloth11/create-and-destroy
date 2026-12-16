class_name Chaos
extends Node
## The destruction economy: Chaos points, combos, building damage,
## challenges and rebirth.

signal popup(text: String, value: float, pos: Vector3, kind: int)   # kind: 0 small, 1 big, 2 huge
signal combo_changed(combo: int, mult: float, frac: float)
signal challenge_done(text: String, reward: float)
signal banner(title: String, sub: String)
signal building_wrecked(id: int)

const COMBO_TIME := 2.6

var game: Node
var combo := 0
var combo_t := 0.0
var combo_chaos := 0.0
var damage := {}
var wrecked := {}
var _pending_pop := 0.0
var _pending_pos := Vector3.ZERO
var _pop_t := 0.0

func _ready() -> void:
	if Save.challenges.size() < 3:
		while Save.challenges.size() < 3:
			Save.challenges.append(_new_challenge())

func _process(dt: float) -> void:
	if not Prof.on:
		_p__process(dt)
		return
	var _t := Time.get_ticks_usec()
	_p__process(dt)
	Prof.add("chaos", Time.get_ticks_usec() - _t)

func _p__process(dt: float) -> void:
	if combo > 0:
		combo_t -= dt
		if combo_t <= 0.0:
			if combo >= 10:
				popup.emit("COMBO x%d ENDED" % combo, combo_chaos, Vector3.ZERO, 1)
			combo = 0
			combo_chaos = 0.0
		combo_changed.emit(combo, combo_mult(), clampf(combo_t / combo_time(), 0.0, 1.0))
	_pop_t -= dt
	if _pending_pop > 0.0 and _pop_t <= 0.0:
		popup.emit("", _pending_pop, _pending_pos, 0)
		_pending_pop = 0.0
		_pop_t = 0.12
	Save.stats.time += dt

func combo_time() -> float:
	return COMBO_TIME + Save.level("combo") * 0.5

func combo_mult() -> float:
	var cap := 40 + Save.level("combo") * 25
	return 1.0 + mini(combo, cap) * 0.1

func multiplier() -> float:
	var ev: float = game.events.mult if game and game.events else 1.0
	return ev * (1.0 + 0.25 * Save.level("mult")) * (1.0 + 0.2 * Save.perk("star_mult")) * (1.0 + 0.05 * Save.stars_total) * combo_mult()

func bump_combo(n := 1) -> void:
	combo += n
	combo_t = combo_time()
	if combo > int(Save.stats.best_combo):
		Save.stats.best_combo = combo
	_progress("combo", combo, true)

func award(base: float, pos: Vector3, label := "", kind := 0) -> float:
	var v := base * multiplier()
	Save.add_chaos(v)
	combo_chaos += v
	_progress("combo_chaos", combo_chaos, true)
	if label != "":
		popup.emit(label, v, pos, kind)
	else:
		_pending_pop += v
		_pending_pos = pos
	return v

func on_destroy(stats: Dictionary, pos: Vector3) -> void:
	var n: int = stats.removed
	if n <= 0:
		return
	var glass: int = stats.glass
	bump_combo()
	var ground: int = stats.get("ground", 0)
	award((n - ground) + ground * 0.08 + glass * 2.0 * (1.0 + Save.perk("glass_cannon") * 2.0), pos)
	Save.stats.voxels += n
	Save.stats.glass += glass
	_progress("voxels", n)
	_progress("glass", glass)
	for id in stats.buildings:
		var st: Array = stats.buildings[id]
		_damage(id, st[0])

func _damage(id: int, n: int) -> void:
	damage[id] = int(damage.get(id, 0)) + n
	if not wrecked.has(id) and building_health(id) <= 0.0:
		wreck(id)

func add_structural_damage(_pos: Vector3, mn: Vector3i, mx: Vector3i, n: int) -> void:
	## Blocks that broke off count towards the buildings they came from.
	var ids: Array[int] = game.world.buildings_near(mn, mx - Vector3i.ONE)
	if ids.is_empty():
		return
	for id in ids:
		_damage(id, n / ids.size())

func building_health(id: int) -> float:
	## Integrity: 1.0 = untouched, 0.0 = wrecked (most of its shell is gone).
	if wrecked.has(id):
		return 0.0
	return clampf(1.0 - float(damage.get(id, 0)) / _shell(id), 0.0, 1.0)

func _shell(id: int) -> float:
	## Rough count of a building's solid voxels (walls + floors), the wreck target.
	var b: Dictionary = game.city.buildings[id - 1]
	var sz: Vector3i = b.max - b.min
	var perim := 2 * (sz.x + sz.z)
	var shell := float(perim * 2 * sz.y + sz.x * sz.z * maxi(sz.y / 12, 1))
	return maxf(shell * 0.45 * (1.0 - 0.1 * Save.level("fragile")), 400.0)

func wreck(id: int) -> void:
	wrecked[id] = true
	var b: Dictionary = game.city.buildings[id - 1]
	var sz: Vector3i = b.max - b.min
	var bonus := 300.0 + 2.0 * (sz.x + sz.z) * 2.0 * sz.y * 0.25
	var ctr := (Vector3(b.min) + Vector3(b.max)) * 0.5 * Vox.VS
	bump_combo(5)
	award(bonus, ctr, "%s WRECKED!" % String(b.label).to_upper(), 2)
	Save.stats.buildings += 1
	_progress("buildings", 1)
	building_wrecked.emit(id)

func event(kind: String, pos: Vector3) -> void:
	## Non-voxel destruction: "car", "person", "plane".
	match kind:
		"car":
			bump_combo(2)
			award(350, pos, "VEHICLE WRECKED", 1)
			Save.stats.cars += 1
			_progress("cars", 1)
		"person":
			bump_combo()
			award(60, pos, "", 0)
			Save.stats.people += 1
			_progress("people", 1)
		"plane":
			bump_combo(4)
			award(2500, pos, "AIRCRAFT DOWN!", 2)
			Save.stats.planes += 1
			_progress("planes", 1)
			Save.stats.cars += 1
			_progress("cars", 1)

# ---------------------------------------------------------------- challenges

func _new_challenge() -> Dictionary:
	var used := []
	for c in Save.challenges:
		used.append(c.id)
	var pool := Catalog.CHALLENGES.filter(func(c): return not used.has(c.id))
	var c: Dictionary = pool[randi() % pool.size()]
	var tier := 1.0 + Save.rebirths * 0.8 + float(Save.stats.get("challenges_done", 0)) * 0.15
	var goal := int(ceil(c.base * tier))
	if c.id == "combo":
		goal = int(c.base + 5 * floor(tier - 1.0))
	var reward := roundf(250.0 * pow(tier, 1.6) * (1.0 + c.base * 0.0) * (4.0 if c.id in ["buildings", "planes"] else 1.0))
	return {"id": c.id, "stat": c.stat, "text": c.text % Catalog.fmt(goal), "goal": goal, "progress": 0, "reward": reward}

func _progress(stat: String, amount: float, is_max := false) -> void:
	for i in Save.challenges.size():
		var c: Dictionary = Save.challenges[i]
		if c.stat != stat:
			continue
		if is_max:
			c.progress = maxf(c.progress, amount)
		else:
			c.progress += amount
		if c.progress >= c.goal:
			var r: float = c.reward * (1.0 + 0.2 * Save.perk("star_mult"))
			Save.add_chaos(r)
			Save.stats["challenges_done"] = int(Save.stats.get("challenges_done", 0)) + 1
			challenge_done.emit(c.text, r)
			Save.challenges[i] = _new_challenge()
			Save.save_game()

# ---------------------------------------------------------------- rebirth

func can_rebirth() -> bool:
	return Save.run_chaos >= Catalog.rebirth_need(Save.rebirths)

func rebirth() -> int:
	var s := Catalog.rebirth_stars(Save.run_chaos, Save.rebirths)
	if s <= 0:
		return 0
	Save.stars += s
	Save.stars_total += s
	Save.rebirths += 1
	Save.chaos = 5000.0 * Save.perk("head_start")
	Save.run_chaos = 0.0
	var keep := {"hammer": 1, "car": 1}
	if Save.perk("keep_rocket") > 0:
		keep["rocket"] = 1
	Save.owned = keep
	Save.equipped = "hammer"
	Save.city_seed = randi() % 1000000 + 1
	Save.challenges = []
	while Save.challenges.size() < 3:
		Save.challenges.append(_new_challenge())
	Save.save_game()
	return s
