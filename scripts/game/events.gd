class_name Events
extends Node3D
## City events that keep things fresh: a random one starts every couple of
## minutes (the first one soon after you arrive).
##   frenzy   - all Chaos x3 for 30 s
##   golden   - one building glows gold; wreck it in time for a jackpot
##   rampage  - destroy N blocks before the timer runs out
##   supply   - a crate parachutes in with a free trial of a locked weapon
##   blimps   - blimps drift over the city; shoot them down

signal changed

const KINDS := ["frenzy", "golden", "rampage", "supply", "blimps"]

var game: Node
var kind := ""
var time_left := 0.0
var duration := 1.0
var progress := 0.0
var goal := 1.0
var title := ""
var detail := ""
var mult := 1.0
var next_in := 40.0
var golden_id := 0
var trial_id := ""
var trial_left := 0.0
var _nodes: Array[Node3D] = []
var _blimps: Array = []    # [node, hp, vel]
var _crate: Node3D
var _crate_vel := 0.0
var _last_kind := ""
var _start_voxels := 0
var _rng := RandomNumberGenerator.new()

func setup(g: Node) -> void:
	game = g
	_rng.randomize()
	game.chaos.building_wrecked.connect(_on_wrecked)

func active() -> bool:
	return kind != ""

func start(k := "") -> void:
	if active():
		_end(false)
	if k == "":
		var pool := KINDS.filter(func(x): return x != _last_kind)
		k = pool[_rng.randi() % pool.size()]
	kind = k
	_last_kind = k
	progress = 0.0
	match k:
		"frenzy":
			duration = 30.0
			mult = 3.0
			title = "CHAOS FRENZY"
			detail = "Everything is worth 3x Chaos!"
			Sfx.play("rebirth", null, -4.0, 1.3)
		"golden":
			if not _pick_golden():
				kind = ""
				next_in = 5.0
				return
			duration = 120.0
			var b: Dictionary = game.city.buildings[golden_id - 1]
			title = "GOLDEN TARGET"
			detail = "Wreck %s for a 10x jackpot!" % b.label
		"rampage":
			duration = 45.0
			goal = 15000.0 * (1.0 + Save.rebirths * 0.5)
			_start_voxels = int(Save.stats.voxels)
			title = "RAMPAGE"
			detail = "Destroy %s blocks!" % Catalog.fmt(goal)
		"supply":
			duration = 60.0
			_drop_crate()
			title = "SUPPLY DROP"
			detail = "Grab the crate for a free weapon trial!"
		"blimps":
			duration = 90.0
			_spawn_blimps(3)
			goal = 3.0
			title = "BLIMP HUNT"
			detail = "Shoot down the blimps!"
	time_left = duration
	game.banner(title, detail)
	Sfx.play("challenge", null, -2.0, 0.8)
	changed.emit()

func _end(success: bool) -> void:
	if kind == "":
		return
	var k := kind
	kind = ""
	mult = 1.0
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	_blimps.clear()
	_crate = null
	golden_id = 0
	next_in = _rng.randf_range(80.0, 140.0)
	if success:
		var reward := 4000.0 * pow(1.0 + Save.rebirths, 1.4) * (1.0 + Save.lifetime_chaos / 2.0e6)
		match k:
			"rampage": game.chaos.award(reward, Vector3.ZERO, "RAMPAGE COMPLETE", 2)
			"blimps": game.chaos.award(reward * 1.5, Vector3.ZERO, "ALL BLIMPS DOWN", 2)
		Sfx.play("challenge")
	elif k in ["rampage", "blimps", "golden"]:
		game.banner("EVENT OVER", "Better luck next time")
	changed.emit()

func _process(dt: float) -> void:
	if game.player == null or game.paused:
		return
	if trial_left > 0.0:
		trial_left -= dt
		if trial_left <= 0.0:
			_end_trial()
	if not active():
		next_in -= dt
		if next_in <= 0.0:
			start()
		return
	time_left -= dt
	match kind:
		"rampage":
			progress = float(int(Save.stats.voxels) - _start_voxels)
			if progress >= goal:
				_end(true)
				return
		"supply":
			_tick_crate(dt)
		"blimps":
			_tick_blimps(dt)
			if not active():
				return
		"golden":
			if golden_id > 0:
				progress = 1.0 - game.chaos.building_health(golden_id)
				goal = 1.0
	if time_left <= 0.0:
		_end(kind == "frenzy")

# ---------------------------------------------------------------- golden building

func _pick_golden() -> bool:
	var p: Vector3 = game.player.global_position / Vox.VS
	var best := []
	for b in game.city.buildings:
		if game.chaos.wrecked.has(b.id):
			continue
		var c := (Vector3(b.min) + Vector3(b.max)) * 0.5
		var size: Vector3i = b.max - b.min
		if size.y < 40 or Vector2(c.x - p.x, c.z - p.z).length() > 600.0:
			continue
		best.append(b)
	if best.is_empty():
		return false
	var b: Dictionary = best[_rng.randi() % best.size()]
	golden_id = b.id
	# a tall golden beacon on top of it
	var top := Vector3((b.min.x + b.max.x) * 0.5, b.max.y, (b.min.z + b.max.z) * 0.5) * Vox.VS
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.2
	cm.bottom_radius = 1.2
	cm.height = 200.0
	cm.radial_segments = 6
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.8, 0.2, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = Color(1.0, 0.75, 0.2)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = top + Vector3(0, 100.0, 0)
	add_child(mi)
	_nodes.append(mi)
	return true

func golden_target() -> Vector3:
	if golden_id == 0:
		return Vector3.INF
	var b: Dictionary = game.city.buildings[golden_id - 1]
	return (Vector3(b.min) + Vector3(b.max)) * 0.5 * Vox.VS

func _on_wrecked(id: int) -> void:
	if kind == "golden" and id == golden_id:
		var b: Dictionary = game.city.buildings[id - 1]
		var sz: Vector3i = b.max - b.min
		var bonus := (300.0 + 2.0 * (sz.x + sz.z) * 2.0 * sz.y * 0.25) * 10.0
		game.chaos.award(bonus, Vector3.ZERO, "GOLDEN JACKPOT", 2)
		_end(true)

# ---------------------------------------------------------------- supply drop

func _drop_crate() -> void:
	var p: Player = game.player
	var fwd := Basis(Vector3.UP, p.yaw) * Vector3(0, 0, -1)
	var at := p.global_position + fwd * 22.0 + Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6))
	_crate = Node3D.new()
	var box := ModelKit.mesh_instance(ModelKit.build([
		[0, 0, 0, 8, 8, 8, Pal.WOOD], [0, 3, 0, 8, 2, 8, Pal.WOOD_D], [3, 0, 0, 2, 8, 8, Pal.WOOD_D],
		[2, 8, 2, 4, 1, 4, Pal.NEON_Y],
	], 0.25, Vector3(4, 0, 4)))
	_crate.add_child(box)
	var chute := ModelKit.mesh_instance(ModelKit.build([
		[0, 0, 0, 24, 3, 24, Pal.RED], [3, 3, 3, 18, 2, 18, Pal.WHITE], [8, 5, 8, 8, 1, 8, Pal.RED],
	], 0.25, Vector3(12, -12, 12)))
	chute.name = "chute"
	_crate.add_child(chute)
	_crate.position = at + Vector3(0, 70, 0)
	game.add_child(_crate)
	_nodes.append(_crate)
	_crate_vel = -5.0

func _tick_crate(dt: float) -> void:
	if _crate == null or not is_instance_valid(_crate):
		return
	var gy: float = game.world.ground_y(_crate.position.x, _crate.position.z, _crate.position.y + 1.0)
	if _crate.position.y > gy + 0.01:
		_crate.position.y = maxf(_crate.position.y + _crate_vel * dt, gy)
		_crate.rotate_y(dt * 0.6)
		if _crate.position.y <= gy:
			var ch := _crate.get_node_or_null("chute")
			if ch:
				ch.queue_free()
			game.fx.dust(_crate.position, Vector3(3, 1, 3), 12)
			Sfx.play("land", _crate.position)
	if randf() < 0.2:
		game.fx.puff(_crate.position + Vector3(0, 2.4, 0), Vector3(0, 3, 0), 0, 0.3, 0.6)
	if game.player.global_position.distance_to(_crate.position) < 3.5 and game.player.vehicle == null:
		_open_crate()

func _open_crate() -> void:
	var locked := Catalog.WEAPONS.filter(func(w): return Save.level(w.id) == 0)
	game.fx.explosion(_crate.position + Vector3(0, 1, 0), 1.2)
	if locked.is_empty():
		game.chaos.award(25000.0, _crate.position, "SUPPLY CACHE", 2)
	else:
		var w: Dictionary = locked[_rng.randi() % locked.size()]
		_end_trial()
		trial_id = w.id
		trial_left = 90.0
		Save.owned[w.id] = 1
		Save.trial_id = w.id
		game.player.equip(w.id)
		game.banner("TRIAL: %s" % String(w.name).to_upper(), "Yours for 90 seconds. Unlock it for good in the Arsenal.")
	Sfx.play("unlock")
	_end(false)
	next_in = _rng.randf_range(80.0, 140.0)

func _end_trial() -> void:
	if trial_id == "":
		return
	if Save.trial_id == trial_id:
		Save.owned.erase(trial_id)
		Save.trial_id = ""
	if game.player.arsenal.weapon_id == trial_id:
		game.player.equip("hammer")
	trial_id = ""
	trial_left = 0.0

func is_trial(id: String) -> bool:
	return id == trial_id

# ---------------------------------------------------------------- blimps

func _spawn_blimps(n: int) -> void:
	var p: Vector3 = game.player.global_position
	for i in n:
		var node := Node3D.new()
		var body := ModelKit.mesh_instance(ModelKit.build([
			[0, 2, 0, 12, 8, 36, "paint"], [1, 1, 2, 10, 10, 32, "paint"], [2, 0, 4, 8, 12, 28, "paint"],
			[3, 3, -2, 6, 6, 2, "paint"], [3, 3, 36, 6, 6, 2, "paint"],
			[5, 10, -3, 2, 6, 6, Pal.RED], [5, -4, -3, 2, 6, 6, Pal.RED], [-3, 5, -3, 6, 2, 6, Pal.RED], [9, 5, -3, 6, 2, 6, Pal.RED],
			[4, -3, 14, 4, 3, 8, Pal.CHARCOAL], [4, -2, 15, 4, 1, 6, "light"],
			[0, 5, 10, 1, 3, 16, Pal.NEON_Y], [11, 5, 10, 1, 3, 16, Pal.NEON_Y],
		], 0.5, Vector3(6, 6, 18)))
		var col := Color.from_hsv(_rng.randf(), 0.5, 0.9).srgb_to_linear()
		body.set_instance_shader_parameter("paint", Vector3(col.r, col.g, col.b))
		node.add_child(body)
		var a := _rng.randf() * TAU
		node.position = p + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(50, 110) + Vector3(0, _rng.randf_range(45, 80), 0)
		var vel := Vector3(-sin(a), 0, cos(a)) * _rng.randf_range(3.0, 6.0)
		node.rotation.y = atan2(vel.x, vel.z)
		game.add_child(node)
		_nodes.append(node)
		_blimps.append([node, 12, vel])

func blimp_near(p: Vector3, r: float) -> bool:
	for b in _blimps:
		var n = b[0]
		if is_instance_valid(n) and b[1] > 0 and n.position.distance_to(p) < r + 8.0:
			return true
	return false

func ray_blimp(from: Vector3, dir: Vector3, rng: float) -> float:
	## Distance along the ray to the first blimp (INF if none).
	var best := INF
	for b in _blimps:
		var n = b[0]
		if not is_instance_valid(n) or b[1] <= 0:
			continue
		var t: float = (n.position - from).dot(dir)
		if t > 0.0 and t < rng and (from + dir * t).distance_to(n.position) < 7.0:
			best = minf(best, t)
	return best

func blimp_hit(p: Vector3, r: float) -> void:
	## Called by explosions: damage any blimp in range.
	for b in _blimps:
		var n = b[0]
		if is_instance_valid(n) and b[1] > 0 and n.position.distance_to(p) < r + 9.0:
			b[1] -= 4 if r >= 2.0 else 1
			game.fx.puff(n.position, Vector3(0, -2, 0), 1, 3.0, 3.0)
			if b[1] <= 0:
				_pop_blimp(b)

func _pop_blimp(b: Array) -> void:
	var n: Node3D = b[0]
	progress += 1.0
	game.fx.explosion(n.position, 6.0, true)
	game.fx.chunk_burst(n.position, Color(0.9, 0.9, 0.9), 40, 14.0, 0.5)
	Sfx.play("boom_big", n.position, 6.0)
	game.chaos.event("plane", n.position)
	n.queue_free()

func _tick_blimps(dt: float) -> void:
	var alive := 0
	for b in _blimps:
		var n = b[0]
		if not is_instance_valid(n) or b[1] <= 0:
			continue
		alive += 1
		n.position += b[2] * dt
		n.position.y += sin(Time.get_ticks_msec() * 0.001 + n.position.x) * dt * 0.5
	if alive == 0 and progress >= goal:
		_end(true)
