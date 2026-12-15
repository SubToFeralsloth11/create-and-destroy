class_name Arsenal
extends Node3D
## All weapons: firing, projectiles, beams, sticky charges, black holes,
## airstrikes, meteors and the nuke. Owned by the player.

var game: Node
var weapon_id := "hammer"
var cooldown := 0.0
var projectiles: Array = []   # dictionaries
var charges: Array = []       # C4: [MeshInstance3D, Vector3]
var beam: MeshInstance3D
var beam_sound: AudioStreamPlayer3D
var beam_on := false
var _rng := RandomNumberGenerator.new()
var _mats := {}

func setup(g: Node) -> void:
	game = g
	beam = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 1.0)
	beam.mesh = bm
	beam.material_override = _glow_mat(Color(1.0, 0.15, 0.25), 6.0)
	beam.visible = false
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)

func _glow_mat(c: Color, e: float) -> StandardMaterial3D:
	var key := "%s_%s" % [c.to_html(), e]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	_mats[key] = m
	return m

func def() -> Dictionary:
	return Catalog.weapon(weapon_id)

func radius_mult() -> float:
	var m := (1.0 + 0.12 * Save.level("radius")) * (1.0 + 0.08 * Save.perk("mega_radius"))
	if weapon_id == "hammer" and Save.perk("golden") > 0:
		m *= 2.0
	return m

func rate_mult() -> float:
	return 1.0 + 0.1 * Save.level("rate")

# ---------------------------------------------------------------- input from player

func trigger(held: bool, just: bool, alt_just: bool, muzzle: Vector3, aim_from: Vector3, aim_dir: Vector3) -> void:
	var d := def()
	var mode: String = d.mode
	if mode == "beam":
		_beam(held, muzzle, aim_from, aim_dir)
		return
	if alt_just and mode == "c4":
		detonate_charges()
	if cooldown > 0.0:
		return
	var auto := mode in ["hitscan", "bolt"]
	if not (just or (held and auto)):
		return
	cooldown = d.cooldown / rate_mult()
	var target := _aim_point(aim_from, aim_dir, d.get("range", 400.0))
	var dir := (target - muzzle).normalized()
	var r: float = d.radius * radius_mult()
	match mode:
		"melee":
			var hit: Dictionary = game.world.raycast(aim_from, aim_dir, d.range + 1.5)
			var p: Vector3 = hit.point if hit.hit else aim_from + aim_dir * d.range
			game.hit_entities(p, 1.6, 9.0)
			if hit.hit:
				game.explode(p, r, {"fx": "hit", "sound": "hammer"})
				game.shake(0.12)
			else:
				Sfx.play("throw", muzzle, -6.0)
		"bolt":
			_spawn("bolt", muzzle, dir * d.speed, r)
			Sfx.play("blaster", muzzle, -4.0)
		"scatter":
			for i in d.pellets:
				var sd := (dir + Vector3(_rng.randfn(0, d.spread), _rng.randfn(0, d.spread), _rng.randfn(0, d.spread))).normalized()
				_spawn("pellet", muzzle, sd * 120.0, r)
			Sfx.play("shotgun", muzzle)
			game.shake(0.2)
		"throw":
			_spawn("grenade", muzzle, dir * d.speed + Vector3(0, 4.0, 0), r)
			Sfx.play("throw", muzzle)
		"rocket":
			_spawn("rocket", muzzle, dir * d.speed, r)
			Sfx.play("rocket", muzzle)
			game.shake(0.15)
		"hitscan":
			var sd := (aim_dir + Vector3(_rng.randfn(0, d.spread), _rng.randfn(0, d.spread), _rng.randfn(0, d.spread))).normalized()
			var hit: Dictionary = game.world.raycast(aim_from, sd, d.range)
			Sfx.play("minigun", muzzle, -6.0, 1.0, 0.15)
			_tracer(muzzle, hit.point if hit.hit else aim_from + sd * d.range)
			if hit.hit:
				game.explode(hit.point, r, {"fx": "hit", "sound": ""})
				game.hit_entities(hit.point, 1.2, 6.0)
			game.shake(0.04)
		"c4":
			if charges.size() >= d.max:
				Sfx.play("error")
				return
			_spawn("c4", muzzle, dir * 24.0 + Vector3(0, 3, 0), r)
			Sfx.play("throw", muzzle)
		"blackhole":
			_spawn("blackhole", muzzle + dir * 2.0, dir * d.speed, r)
			Sfx.play("rocket", muzzle, 0.0, 0.5)
		"airstrike":
			_airstrike(target, dir, r)
		"meteor":
			_meteors(target, r)
		"nuke":
			_spawn("nuke", muzzle, dir * 30.0 + Vector3(0, 6, 0), r)
			Sfx.play("throw", muzzle, 0.0, 0.7)

func _aim_point(from: Vector3, dir: Vector3, rng: float) -> Vector3:
	var hit: Dictionary = game.world.raycast(from, dir, rng)
	if hit.hit:
		return hit.point
	return from + dir * rng

# ---------------------------------------------------------------- projectiles

func _spawn(kind: String, pos: Vector3, vel: Vector3, r: float) -> Dictionary:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var col := Color.WHITE
	var e := 0.0
	match kind:
		"bolt": bm.size = Vector3(0.18, 0.18, 0.6); col = Color(0.3, 0.75, 1.0); e = 5.0
		"pellet": bm.size = Vector3(0.1, 0.1, 0.3); col = Color(1.0, 0.7, 0.3); e = 4.0
		"grenade": bm.size = Vector3(0.3, 0.3, 0.3); col = Color(0.25, 0.45, 0.2)
		"rocket": bm.size = Vector3(0.25, 0.25, 0.9); col = Color(0.85, 0.2, 0.15)
		"c4": bm.size = Vector3(0.4, 0.25, 0.3); col = Color(0.55, 0.3, 0.8); e = 0.5
		"blackhole": bm.size = Vector3(1.2, 1.2, 1.2); col = Color(0.05, 0.0, 0.1)
		"bomb": bm.size = Vector3(0.5, 0.5, 1.4); col = Color(0.3, 0.32, 0.35)
		"meteor": bm.size = Vector3(2.2, 2.2, 2.2); col = Color(1.0, 0.45, 0.1); e = 3.0
		"nuke": bm.size = Vector3(0.5, 0.5, 0.8); col = Color(0.65, 0.85, 0.25); e = 1.5
	mi.mesh = bm
	mi.material_override = _glow_mat(col, e) if e > 0.0 else _glow_mat(col, 0.0)
	mi.position = pos
	if vel.length_squared() > 0.01:
		mi.look_at_from_position(pos, pos + vel, Vector3.UP if absf(vel.normalized().y) < 0.99 else Vector3.RIGHT)
	game.add_child(mi)
	var p := {"kind": kind, "pos": pos, "vel": vel, "r": r, "mi": mi, "t": 0.0, "stuck": false}
	projectiles.append(p)
	return p

func _process(dt: float) -> void:
	if not Prof.on:
		_p__process(dt)
		return
	var _t := Time.get_ticks_usec()
	_p__process(dt)
	Prof.add("arsenal", Time.get_ticks_usec() - _t)

func _p__process(dt: float) -> void:
	cooldown = maxf(cooldown - dt, 0.0)
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		if _step(p, dt):
			if is_instance_valid(p.mi):
				p.mi.queue_free()
			projectiles.remove_at(i)

func _step(p: Dictionary, dt: float) -> bool:
	## Returns true when the projectile is finished.
	p.t += dt
	var kind: String = p.kind
	var w: VoxelWorld = game.world
	if p.stuck:
		if kind == "blackhole":
			return _blackhole_tick(p, dt)
		return false
	var grav := 0.0
	match kind:
		"grenade", "c4", "nuke": grav = 22.0
		"bomb": grav = 14.0
		"pellet": grav = 4.0
		"meteor": grav = 0.0
	p.vel.y -= grav * dt
	var v: Vector3 = p.vel
	var step := v * dt
	var hit: Dictionary = w.raycast(p.pos, v, step.length() + 0.05) if step.length() > 0.0001 else {"hit": false}
	var ent: bool = kind in ["bolt", "pellet", "rocket", "meteor", "bomb", "nuke"] and game.entity_at(p.pos, 1.3)
	if kind == "rocket" or kind == "meteor":
		if randf() < 0.8:
			game.fx.puff(p.pos - v.normalized() * 0.6, -v * 0.05 + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5), 0 if kind == "rocket" else 0, 0.35 if kind == "rocket" else 1.4, 0.25)
			game.fx.puff(p.pos - v.normalized() * 0.9, Vector3(0, 0.8, 0), 1, 0.4 if kind == "rocket" else 1.8, 1.2)
	if kind == "blackhole":
		if hit.hit or p.t > 1.2:
			p.stuck = true
			p.pos = hit.point if hit.hit else p.pos
			p.mi.position = p.pos
			p.sound = Sfx.loop_player("blackhole", p.mi, 2.0)
			return false
	if hit.hit or ent:
		var hp: Vector3 = hit.point if hit.hit else p.pos
		match kind:
			"grenade":
				var n: Vector3 = Vector3(hit.normal) if hit.hit else Vector3.UP
				if n == Vector3.ZERO:
					n = Vector3.UP
				p.vel = v.bounce(n) * 0.45
				p.pos = hp + n * 0.15
				if p.vel.length() > 3.0:
					Sfx.play("land", p.pos, -10.0, 2.0)
				p.mi.position = p.pos
				return _fuse(p, 2.0)
			"c4":
				p.stuck = true
				p.pos = hp
				p.mi.position = hp
				charges.append(p)
				Sfx.play("beep", hp, -4.0)
				return false
			"nuke":
				nuke(hp, p.r)
				return true
			_:
				var big := kind == "meteor"
				game.explode(hp, p.r, {"fx": "boom" if p.r > 1.5 else "pop", "big": big})
				if kind != "pellet" and kind != "bolt":
					game.shake(clampf(p.r * 0.15, 0.1, 0.8))
				return true
	p.pos += step
	p.mi.position = p.pos
	if v.length_squared() > 1.0:
		p.mi.look_at(p.pos + v, Vector3.UP if absf(v.normalized().y) < 0.99 else Vector3.RIGHT)
	if kind == "grenade":
		return _fuse(p, 2.0)
	return p.t > (12.0 if kind != "blackhole" else 30.0) or p.pos.y < -20.0

func _fuse(p: Dictionary, t: float) -> bool:
	if p.t >= t:
		game.explode(p.pos, p.r, {"fx": "boom"})
		game.shake(0.3)
		return true
	return false

func detonate_charges() -> void:
	var list := projectiles.filter(func(p): return p.kind == "c4" and p.stuck)
	var delay := 0.0
	for p in list:
		get_tree().create_timer(delay).timeout.connect(func():
			if is_instance_valid(p.mi):
				p.mi.queue_free()
			game.explode(p.pos, p.r, {"fx": "boom"})
			game.shake(0.35))
		delay += 0.12
		projectiles.erase(p)
	charges.clear()

func _blackhole_tick(p: Dictionary, dt: float) -> bool:
	var life := 6.0
	var f: float = clampf((p.t - 1.2) / life, 0.0, 1.0)
	var r: float = lerpf(1.0, p.r, minf(f * 1.6, 1.0))
	p.mi.scale = Vector3.ONE * (r * 0.8)
	p.mi.rotate_y(dt * 6.0)
	p["acc"] = p.get("acc", 0.0) + dt
	if p.acc >= 0.15:
		p.acc = 0.0
		game.explode(p.pos, r, {"fx": "suck", "sound": ""})
		game.pull_entities(p.pos, r * 4.0, 18.0)
	if f >= 1.0:
		game.explode(p.pos, p.r * 1.2, {"fx": "boom", "big": true})
		game.shake(0.8)
		return true
	return false

func nuke(p: Vector3, r: float) -> void:
	Sfx.play("nuke", null, 4.0)
	game.flash_screen(1.0)
	game.explode(p, r, {"fx": "boom", "big": true, "sound": ""})
	game.shake(1.6)
	for k in 3:
		get_tree().create_timer(0.25 * (k + 1)).timeout.connect(func():
			game.fx.ring(p + Vector3(0, k * 2.0, 0), r * (4.0 + k * 2.0), 1.5 + k * 0.4))
	# mushroom cloud
	for i in 60:
		var a := randf() * TAU
		var rr := randf() * r * 0.6
		game.fx.puff(p + Vector3(cos(a) * rr, randf() * 4.0, sin(a) * rr), Vector3(0, randf_range(10.0, 22.0), 0), 0, randf_range(3.0, 6.0), randf_range(1.5, 3.0))
		game.fx.puff(p + Vector3(cos(a) * rr, 30.0 + randf() * 10.0, sin(a) * rr), Vector3(cos(a) * 6.0, randf_range(2.0, 6.0), sin(a) * 6.0), 1, randf_range(5.0, 9.0), randf_range(5.0, 9.0))

func _airstrike(target: Vector3, dir: Vector3, r: float) -> void:
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	if flat.length_squared() < 0.01:
		flat = Vector3.FORWARD
	Sfx.play("rocket", null, 0.0, 0.6)
	game.banner("AIRSTRIKE INBOUND", "")
	for i in 7:
		var off := flat * (i - 3) * 9.0
		var start := target + off - flat * 60.0 + Vector3(0, 110, 0)
		get_tree().create_timer(0.8 + i * 0.18).timeout.connect(func():
			_spawn("bomb", start, flat * 34.0 + Vector3(0, -40, 0), r))

func _meteors(target: Vector3, r: float) -> void:
	game.banner("METEOR SHOWER", "")
	for i in 12:
		var off := Vector3(randf_range(-28, 28), 0, randf_range(-28, 28))
		var start := target + off + Vector3(randf_range(-80, 80), 220, randf_range(-80, 80))
		var end := target + off
		get_tree().create_timer(0.3 + i * 0.35).timeout.connect(func():
			_spawn("meteor", start, (end - start).normalized() * 85.0, r * randf_range(0.7, 1.2)))

# ---------------------------------------------------------------- beam

func _beam(held: bool, muzzle: Vector3, from: Vector3, dir: Vector3) -> void:
	if not held:
		if beam_on:
			beam_on = false
			beam.visible = false
			if beam_sound:
				beam_sound.queue_free()
				beam_sound = null
		return
	var d := def()
	var hit: Dictionary = game.world.raycast(from, dir, d.range)
	var end: Vector3 = hit.point if hit.hit else from + dir * d.range
	if not beam_on:
		beam_on = true
		beam.visible = true
		beam_sound = Sfx.loop_player("laser", self, -2.0)
	if beam_sound:
		beam_sound.global_position = muzzle
	var len := muzzle.distance_to(end)
	beam.global_position = (muzzle + end) * 0.5
	if len > 0.01:
		beam.look_at(end, Vector3.UP if absf((end - muzzle).normalized().y) < 0.99 else Vector3.RIGHT)
	beam.scale = Vector3(1.0 + randf() * 0.5, 1.0 + randf() * 0.5, len)
	if cooldown <= 0.0:
		cooldown = d.cooldown / rate_mult()
		if hit.hit:
			game.explode(hit.point, d.radius * radius_mult(), {"fx": "laser", "sound": ""})
		game.hit_entities(end, 1.5, 8.0)

func _tracer(a: Vector3, b: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, 1.0)
	mi.mesh = bm
	mi.material_override = _glow_mat(Color(1.0, 0.85, 0.4), 4.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(mi)
	var len := a.distance_to(b)
	mi.global_position = (a + b) * 0.5
	if len > 0.01:
		mi.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	mi.scale = Vector3(1, 1, len)
	get_tree().create_timer(0.04).timeout.connect(mi.queue_free)
